#include "scrcpyserver.h"
#include "adb.h"

#include <QFileInfo>
#include <QStandardPaths>
#include <QThread>
#include <QElapsedTimer>
#include <QDebug>

#include <sys/socket.h>
#include <sys/types.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <arpa/inet.h>
#include <unistd.h>
#include <poll.h>
#include <fcntl.h>
#include <errno.h>
#include <cstring>
#include <cstdio>

// Must match the installed scrcpy server jar version.
static const char *kServerVersion = "5.0.1";
static const char *kRemoteServerPath = "/data/local/tmp/scrcpy-server.jar";

ScrcpyServer::ScrcpyServer(QObject *parent)
    : QObject(parent)
{
    connect(&m_process, &QProcess::readyReadStandardOutput, this, [this] {
        const QString out = QString::fromLocal8Bit(m_process.readAllStandardOutput());
        for (const QString &l : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            fprintf(stderr, "[server-out] %s\n", qPrintable(l));
            emit logLine(l);
        }
    });
    connect(&m_process, &QProcess::readyReadStandardError, this, [this] {
        const QString out = QString::fromLocal8Bit(m_process.readAllStandardError());
        for (const QString &l : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            fprintf(stderr, "[server-err] %s\n", qPrintable(l));
            emit logLine(l);
        }
    });

    // async: set up the connect timer
    m_connectTimer.setInterval(500);
    m_connectTimer.setSingleShot(false);
    connect(&m_connectTimer, &QTimer::timeout, this, &ScrcpyServer::onConnectTimeout);
}

ScrcpyServer::~ScrcpyServer()
{
    stop();
}

QString ScrcpyServer::serverJarPath()
{
    const QStringList candidates = {
        QStringLiteral("/usr/share/scrcpy/scrcpy-server"),
        QStringLiteral("/usr/local/share/scrcpy/scrcpy-server"),
    };
    for (const QString &c : candidates) {
        if (QFileInfo::exists(c))
            return c;
    }
    return QString();
}

bool ScrcpyServer::readExactly(int fd, void *buf, size_t len, int timeoutMs)
{
    char *p = static_cast<char *>(buf);
    size_t got = 0;
    while (got < len) {
        struct pollfd pfd { fd, POLLIN, 0 };
        const int pr = ::poll(&pfd, 1, timeoutMs);
        if (pr < 0) {
            if (errno == EINTR)
                continue;
            return false;
        }
        if (pr == 0)
            return false;
        const ssize_t r = ::recv(fd, p + got, len - got, 0);
        if (r <= 0)
            return false;
        got += static_cast<size_t>(r);
    }
    return true;
}

static int connectLocalhost(quint16 port, int timeoutMs)
{
    const int fd = ::socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0)
        return -1;

    sockaddr_in addr {};
    addr.sin_family = AF_INET;
    addr.sin_port = htons(port);
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);

    const int flags = fcntl(fd, F_GETFL, 0);
    fcntl(fd, F_SETFL, flags | O_NONBLOCK);
    const int rc = ::connect(fd, reinterpret_cast<sockaddr *>(&addr), sizeof(addr));
    if (rc < 0 && errno != EINPROGRESS) {
        ::close(fd);
        return -1;
    }

    struct pollfd pfd { fd, POLLOUT, 0 };
    const int pr = ::poll(&pfd, 1, timeoutMs);
    if (pr <= 0) {
        ::close(fd);
        return -1;
    }
    int soError = 0;
    socklen_t slen = sizeof(soError);
    if (::getsockopt(fd, SOL_SOCKET, SO_ERROR, &soError, &slen) < 0 || soError != 0) {
        ::close(fd);
        return -1;
    }
    fcntl(fd, F_SETFL, flags);
    int one = 1;
    ::setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
    return fd;
}

bool ScrcpyServer::start(const QString &serial, const Params &params, QString *err)
{
    stop();

    const QString jar = serverJarPath();
    if (jar.isEmpty()) {
        if (err)
            *err = QStringLiteral("scrcpy-server not found. Install the scrcpy package.");
        return false;
    }

    m_serial = serial;
    m_scid = QStringLiteral("%1").arg(QRandomGenerator::global()->bounded(0x7fffffff),
                                      8, 16, QLatin1Char('0'));
    m_socketName = QStringLiteral("scrcpy_%1").arg(m_scid);

    QString adbErr;
    if (!Adb::push(serial, jar, QString::fromLatin1(kRemoteServerPath), &adbErr)) {
        if (err)
            *err = QStringLiteral("Could not push server: %1").arg(adbErr);
        return false;
    }

    m_localPort = Adb::freePort();
    if (!m_localPort) {
        if (err)
            *err = QStringLiteral("Could not allocate a local port");
        return false;
    }

    if (!Adb::forward(serial, m_localPort, m_socketName, &adbErr)) {
        if (err)
            *err = QStringLiteral("Could not create adb forward: %1").arg(adbErr);
        return false;
    }
    m_forwardActive = true;
    m_running = true;
    m_audioEnabled = params.audio;
    m_ready = false;

    QStringList args;
    args << QStringLiteral("-s") << serial
         << QStringLiteral("shell")
         << QStringLiteral("CLASSPATH=%1").arg(QString::fromLatin1(kRemoteServerPath))
         << QStringLiteral("app_process")
         << QStringLiteral("/")
         << QStringLiteral("com.genymobile.scrcpy.Server")
         << QString::fromLatin1(kServerVersion)
         << QStringLiteral("scid=%1").arg(m_scid)
         << QStringLiteral("log_level=info")
         << QStringLiteral("tunnel_forward=true")
         << QStringLiteral("send_dummy_byte=false")
         << QStringLiteral("video=true")
         << QStringLiteral("audio=%1").arg(params.audio ? "true" : "false")
         << QStringLiteral("audio_codec=%1").arg(params.audio ? "raw" : "opus")
         << QStringLiteral("audio_source=%1").arg(params.audioSource)
         << QStringLiteral("audio_dup=%1").arg(params.audioDup ? "true" : "false")
         << QStringLiteral("control=true")
         << QStringLiteral("clipboard_autosync=false")
         << QStringLiteral("power_on=true")
         << QStringLiteral("video_codec=%1").arg(params.codec)
         << QStringLiteral("video_bit_rate=%1").arg(params.bitRate)
         << QStringLiteral("max_fps=%1").arg(params.maxFps);

    if (params.maxSize > 0)
        args << QStringLiteral("max_size=%1").arg(params.maxSize);

    m_process.setProgram(Adb::executable());
    m_process.setArguments(args);
    m_process.start();

    // ASYNC: Don't block. Start a timer to probe for the handshake.
    m_handshakeDeadline.start();
    qInfo() << "[scrcpy] starting connect timer, running=" << m_running;
    m_connectTimer.start(500);
    qInfo() << "[scrcpy] connect timer started, interval=" << m_connectTimer.interval();

    if (err)
        *err = QString();
    return true;
}

int ScrcpyServer::takeVideoFd()
{
    const int fd = m_videoFd;
    m_videoFd = -1;
    return fd;
}

int ScrcpyServer::takeAudioFd()
{
    const int fd = m_audioFd;
    m_audioFd = -1;
    return fd;
}

int ScrcpyServer::takeControlFd()
{
    const int fd = m_controlFd;
    m_controlFd = -1;
    return fd;
}

void ScrcpyServer::stop()
{
    m_running = false;

    if (m_videoFd >= 0) {
        ::close(m_videoFd);
        m_videoFd = -1;
    }
    if (m_audioFd >= 0) {
        ::close(m_audioFd);
        m_audioFd = -1;
    }
    if (m_controlFd >= 0) {
        ::close(m_controlFd);
        m_controlFd = -1;
    }

    if (m_process.state() != QProcess::NotRunning) {
        m_process.terminate();
        if (!m_process.waitForFinished(1500))
            m_process.kill();
        m_process.waitForFinished(1000);
    }

    if (m_forwardActive && !m_serial.isEmpty()) {
        Adb::forwardRemove(m_serial, m_localPort);
        m_forwardActive = false;
    }
    m_localPort = 0;
}

void ScrcpyServer::tryReadHandshake()
{
    qInfo() << "[scrcpy] tryReadHandshake, running=" << m_running << "ready=" << m_ready << "procState=" << m_process.state() << "port=" << m_localPort;
    if (!m_running || m_ready)
        return;

    if (m_process.state() == QProcess::NotRunning) {
        m_connectTimer.stop();
        m_running = false;
        // Keep m_forwardActive set so stop() removes the adb forward rule.
        m_ready = false;
        emit failed(QStringLiteral("Server process crashed on start"));
        return;
    }

    if (m_handshakeDeadline.elapsed() > 30000) {
        m_connectTimer.stop();
        m_running = false;
        m_ready = false;
        emit failed(QStringLiteral("Could not connect to the scrcpy server socket"));
        return;
    }

    const int v = connectLocalhost(m_localPort, 500);
    if (v < 0) {
        // Not ready yet – retry later.
        return;
    }

    // If audio is enabled, the server accepts an audio socket next
    int a = -1;
    if (m_audioEnabled) {
        a = connectLocalhost(m_localPort, 500);
        if (a < 0) {
            ::close(v);
            return;
        }
    }

    const int c = connectLocalhost(m_localPort, 500);
    if (c < 0) {
        ::close(v);
        if (a >= 0) ::close(a);
        return;
    }

    char name[64] = {0};
    if (!readExactly(v, name, sizeof(name), 6000)) {
        ::close(v);
        if (a >= 0) ::close(a);
        ::close(c);
        return;
    }
    name[63] = '\0';
    m_deviceName = QString::fromUtf8(name).trimmed();

    unsigned char codecBytes[4];
    if (!readExactly(v, codecBytes, 4, 6000)) {
        ::close(v);
        if (a >= 0) ::close(a);
        ::close(c);
        return;
    }
    m_codecId = (quint32(codecBytes[0]) << 24) | (quint32(codecBytes[1]) << 16)
              | (quint32(codecBytes[2]) << 8) | quint32(codecBytes[3]);

    // Read audio codec ID if audio is enabled
    if (m_audioEnabled && a >= 0) {
        unsigned char audioCodecBytes[4];
        if (!readExactly(a, audioCodecBytes, 4, 6000)) {
            ::close(v);
            ::close(a);
            ::close(c);
            return;
        }
        m_audioCodecId = (quint32(audioCodecBytes[0]) << 24) | (quint32(audioCodecBytes[1]) << 16)
                       | (quint32(audioCodecBytes[2]) << 8) | quint32(audioCodecBytes[3]);
    }

    m_videoFd = v;
    m_audioFd = a;
    m_controlFd = c;
    m_ready = true;
    m_connectTimer.stop();
    emit ready();
}

void ScrcpyServer::onConnectTimeout()
{
    if (!m_running || m_ready)
        return;

    tryReadHandshake();
}
