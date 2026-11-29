// Unit test for the device-to-host message framing in ControlChannel.
//
// It uses a socketpair instead of a real phone: the reader thread and the
// parser are the parts that are easy to get wrong, and they can be verified
// without a device.
//
// Build and run:
//   cd tests && qmake6 tests.pro && make -j4 && ./controlchannel_test

#include <QCoreApplication>
#include <QEventLoop>
#include <QTimer>
#include <QDebug>

#include <sys/socket.h>
#include <unistd.h>

#include "core/controlchannel.h"

static QByteArray clipboardFrame(const QByteArray &text)
{
    QByteArray frame;
    frame.append(char(0));                       // DEVICE_MSG_TYPE_CLIPBOARD
    const quint32 len = quint32(text.size());
    frame.append(char((len >> 24) & 0xFF));
    frame.append(char((len >> 16) & 0xFF));
    frame.append(char((len >> 8) & 0xFF));
    frame.append(char(len & 0xFF));
    frame.append(text);
    return frame;
}

static QByteArray ackFrame(quint64 sequence)
{
    QByteArray frame;
    frame.append(char(1));                       // DEVICE_MSG_TYPE_ACK_CLIPBOARD
    frame.append(char(0));                       // length: 8 bytes
    frame.append(char(0));
    frame.append(char(0));
    frame.append(char(8));
    for (int shift = 56; shift >= 0; shift -= 8)
        frame.append(char((sequence >> shift) & 0xFF));
    return frame;
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);

    int fds[2];
    if (::socketpair(AF_UNIX, SOCK_STREAM, 0, fds) != 0) {
        qCritical() << "socketpair failed";
        return 1;
    }

    ControlChannel channel;
    channel.setFd(fds[0]);

    QString received;
    int receivedCount = 0;
    QObject::connect(&channel, &ControlChannel::clipboardReceived, &app,
                     [&](const QString &text) {
        received = text;
        ++receivedCount;
    });

    // A 10 KiB payload split across several writes exercises the buffering.
    const QByteArray payload(10 * 1024, 'x');
    const QByteArray frame = clipboardFrame(payload);

    // An ACK frame before it must be skipped without disturbing the parser.
    const QByteArray ack = ackFrame(42);

    ::write(fds[1], ack.constData(), ack.size());
    for (int offset = 0; offset < frame.size(); offset += 1000) {
        const int chunk = qMin(1000, frame.size() - offset);
        ::write(fds[1], frame.constData() + offset, chunk);
    }

    QEventLoop loop;
    QObject::connect(&channel, &ControlChannel::clipboardReceived, &loop,
                     &QEventLoop::quit);
    QTimer::singleShot(2000, &loop, &QEventLoop::quit);
    loop.exec();

    bool ok = (receivedCount == 1) && (received.toUtf8() == payload);

    // A second message on the same connection must also be delivered.
    if (ok) {
        const QByteArray second = clipboardFrame("second message");
        ::write(fds[1], second.constData(), second.size());
        QEventLoop loop2;
        QObject::connect(&channel, &ControlChannel::clipboardReceived, &loop2,
                         &QEventLoop::quit);
        QTimer::singleShot(2000, &loop2, &QEventLoop::quit);
        loop2.exec();
        ok = (received == QStringLiteral("second message"));
    }

    channel.close();
    ::close(fds[1]);

    if (ok) {
        qInfo() << "PASS: clipboard framing (chunked 10 KiB + ack + second message)";
        return 0;
    }

    qCritical() << "FAIL: received" << receivedCount << "messages, last size"
                << received.size();
    return 1;
}
