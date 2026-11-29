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
        if (pr <= 0)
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
    if (!m_process.waitForStarted(5000)) {
        if (err)
            *err = QStringLiteral("Could not start adb shell: %1").arg(m_process.errorString());
        stop();
        return false;
    }

    // The server accepts *both* sockets before it writes the device name, so
    // we must open video and control together, then read the handshake.
    int videoFd = -1;
    int controlFd = -1;
    char name[64] = {0};
    QElapsedTimer deadline;
    deadline.start();
    while (deadline.elapsed() < 12000) {
        const int v = connectLocalhost(m_localPort, 300);
        if (v >= 0) {
            const int c = connectLocalhost(m_localPort, 300);
            if (c >= 0 && readExactly(v, name, sizeof(name), 2500)) {
                videoFd = v;
                controlFd = c;
                break;
            }
            if (c >= 0)
                ::close(c);
            ::close(v);
        }
        if (m_process.state() == QProcess::NotRunning)
            break;
        QThread::msleep(100);
    }

    if (videoFd < 0 || controlFd < 0) {
        if (err)
            *err = QStringLiteral("Could not connect to the scrcpy server socket");
        stop();
        return false;
    }
    name[63] = '\0';
    m_deviceName = QString::fromUtf8(name).trimmed();

    unsigned char codecBytes[4];
    if (!readExactly(videoFd, codecBytes, 4, 5000)) {
        if (err)
            *err = QStringLiteral("Could not read codec id from server");
        ::close(videoFd);
        ::close(controlFd);
        stop();
        return false;
    }
    m_codecId = (quint32(codecBytes[0]) << 24) | (quint32(codecBytes[1]) << 16)
              | (quint32(codecBytes[2]) << 8) | quint32(codecBytes[3]);

    m_videoFd = videoFd;
    m_controlFd = controlFd;
    m_running = true;
    return true;
}

int ScrcpyServer::takeVideoFd()
{
    const int fd = m_videoFd;
    m_videoFd = -1;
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
