#include "controlchannel.h"

#include <QMutexLocker>
#include <QtEndian>
#include <QDebug>

#include <unistd.h>
#include <sys/socket.h>
#include <cerrno>
#include <cmath>

namespace {

inline void append16(QByteArray &b, quint16 v)
{
    char buf[2];
    qToBigEndian<quint16>(v, buf);
    b.append(buf, 2);
}

inline void append32(QByteArray &b, quint32 v)
{
    char buf[4];
    qToBigEndian<quint32>(v, buf);
    b.append(buf, 4);
}

inline void append64(QByteArray &b, quint64 v)
{
    char buf[8];
    qToBigEndian<quint64>(v, buf);
    b.append(buf, 8);
}

inline quint16 floatToU16Fixed(double v)
{
    if (v < 0.0) v = 0.0;
    if (v > 1.0) v = 1.0;
    return static_cast<quint16>(std::lround(v * 65535.0));
}

inline qint16 floatToI16Fixed(double v)
{
    if (v < -1.0) v = -1.0;
    if (v > 1.0) v = 1.0;
    return static_cast<qint16>(std::lround(v * 32767.0));
}

} // namespace

ControlChannel::ControlChannel(QObject *parent)
    : QObject(parent)
{
}

ControlChannel::~ControlChannel()
{
    close();
}

void ControlChannel::setFd(int fd)
{
    close();
    {
        QMutexLocker lock(&m_mutex);
        m_fd = fd;
    }
    m_reading = true;
    m_reader = std::thread(&ControlChannel::readLoop, this, fd);
}

void ControlChannel::close()
{
    m_reading = false;

    int fd = -1;
    {
        QMutexLocker lock(&m_mutex);
        fd = m_fd;
        m_fd = -1;
    }

    if (fd >= 0) {
        // shutdown() reliably wakes a recv() blocked in the reader thread.
        ::shutdown(fd, SHUT_RDWR);
        ::close(fd);
    }

    if (m_reader.joinable())
        m_reader.join();
}

void ControlChannel::readLoop(int fd)
{
    QByteArray buffer;
    char chunk[4096];

    while (m_reading) {
        const ssize_t n = ::recv(fd, chunk, sizeof(chunk), 0);
        if (n <= 0) {
            if (n < 0 && errno == EINTR)
                continue;
            break;
        }
        buffer.append(chunk, int(n));

        // Device message: 1 byte type, 4 bytes BE length, then payload.
        while (buffer.size() >= 5) {
            const quint8 type = quint8(buffer.at(0));
            const quint32 len = (quint32(quint8(buffer.at(1))) << 24)
                              | (quint32(quint8(buffer.at(2))) << 16)
                              | (quint32(quint8(buffer.at(3))) << 8)
                              |  quint32(quint8(buffer.at(4)));

            if (len > 256u * 1024u) {
                buffer.clear();
                break;
            }
            if (buffer.size() < 5 + int(len))
                break;

            const QByteArray payload = buffer.mid(5, int(len));
            buffer.remove(0, 5 + int(len));

            if (type == 0) {                       // DEVICE_MSG_TYPE_CLIPBOARD
                emit clipboardReceived(QString::fromUtf8(payload));
            }
            // type 1 (ACK_CLIPBOARD) and 2 (UHID_OUTPUT) are ignored.
        }
    }

    if (m_reading) {
        m_reading = false;
        emit disconnected();
    }
}

void ControlChannel::send(const QByteArray &payload)
{
    QMutexLocker lock(&m_mutex);
    if (m_fd < 0)
        return;

    const char *p = payload.constData();
    qsizetype remaining = payload.size();
    while (remaining > 0) {
        const ssize_t n = ::send(m_fd, p, static_cast<size_t>(remaining), MSG_NOSIGNAL);
        if (n <= 0) {
            if (n < 0 && errno == EINTR)
                continue;
            break;
        }
        p += n;
        remaining -= n;
    }
}

void ControlChannel::injectKey(int keycode, bool down, int metaState, int repeat)
{
    QByteArray b;
    b.reserve(14);
    b.append(char(0));                 // SC_CONTROL_MSG_TYPE_INJECT_KEYCODE
    b.append(char(down ? 0 : 1));      // AKEY_EVENT_ACTION_DOWN / UP
    append32(b, static_cast<quint32>(keycode));
    append32(b, static_cast<quint32>(repeat));
    append32(b, static_cast<quint32>(metaState));
    send(b);
}

void ControlChannel::injectText(const QString &text)
{
    if (text.isEmpty())
        return;
    QByteArray utf8 = text.toUtf8();
    // scrcpy caps injected text at 300 bytes per message.
    while (!utf8.isEmpty()) {
        QByteArray chunk = utf8.left(300);
        utf8.remove(0, chunk.size());

        QByteArray b;
        b.append(char(1));             // SC_CONTROL_MSG_TYPE_INJECT_TEXT
        append32(b, static_cast<quint32>(chunk.size()));
        b.append(chunk);
        send(b);
    }
}

void ControlChannel::injectTouch(int action, quint64 pointerId, int x, int y,
                                 int screenW, int screenH, double pressure,
                                 int actionButton, int buttons)
{
    QByteArray b;
    b.reserve(32);
    b.append(char(2));                 // SC_CONTROL_MSG_TYPE_INJECT_TOUCH_EVENT
    b.append(char(action));
    append64(b, pointerId);
    append32(b, static_cast<quint32>(qMax(0, x)));
    append32(b, static_cast<quint32>(qMax(0, y)));
    append16(b, static_cast<quint16>(qMax(0, screenW)));
    append16(b, static_cast<quint16>(qMax(0, screenH)));
    append16(b, floatToU16Fixed(pressure));
    append32(b, static_cast<quint32>(actionButton));
    append32(b, static_cast<quint32>(buttons));
    send(b);
}

void ControlChannel::injectScroll(int x, int y, int screenW, int screenH,
                                  double hscroll, double vscroll, int buttons)
{
    QByteArray b;
    b.reserve(21);
    b.append(char(3));                 // SC_CONTROL_MSG_TYPE_INJECT_SCROLL_EVENT
    append32(b, static_cast<quint32>(qMax(0, x)));
    append32(b, static_cast<quint32>(qMax(0, y)));
    append16(b, static_cast<quint16>(qMax(0, screenW)));
    append16(b, static_cast<quint16>(qMax(0, screenH)));
    append16(b, static_cast<quint16>(floatToI16Fixed(hscroll / 16.0)));
    append16(b, static_cast<quint16>(floatToI16Fixed(vscroll / 16.0)));
    append32(b, static_cast<quint32>(buttons));
    send(b);
}

void ControlChannel::backOrScreenOn(bool down)
{
    QByteArray b;
    b.append(char(4));                 // SC_CONTROL_MSG_TYPE_BACK_OR_SCREEN_ON
    b.append(char(down ? 0 : 1));
    send(b);
}

void ControlChannel::setDisplayPower(bool on)
{
    QByteArray b;
    b.append(char(10));                // SC_CONTROL_MSG_TYPE_SET_DISPLAY_POWER
    b.append(char(on ? 1 : 0));
    send(b);
}

void ControlChannel::requestClipboard()
{
    QByteArray b;
    b.append(char(8));                 // SC_CONTROL_MSG_TYPE_GET_CLIPBOARD
    b.append(char(0));                 // SC_COPY_KEY_NONE
    send(b);
}

void ControlChannel::setClipboard(const QString &text, bool paste)
{
    QByteArray utf8 = text.toUtf8();
    if (utf8.size() > (256 * 1024 - 14))
        utf8.truncate(256 * 1024 - 14);

    QByteArray b;
    b.append(char(9));                 // SC_CONTROL_MSG_TYPE_SET_CLIPBOARD
    append64(b, ++m_clipboardSequence);
    b.append(char(paste ? 1 : 0));
    append32(b, static_cast<quint32>(utf8.size()));
    b.append(utf8);
    send(b);
}
