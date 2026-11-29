#pragma once

#include <QObject>
#include <QMutex>
#include <QByteArray>
#include <QString>

#include <atomic>
#include <thread>

/**
 * Serializes scrcpy control messages onto the control socket and reads the
 * device-to-host messages (clipboard) coming back on the same socket.
 *
 * Message layout follows scrcpy v5.0.1 (app/src/control_msg.c and
 * app/src/device_msg.c). All integers are big-endian.
 */
class ControlChannel : public QObject
{
    Q_OBJECT
public:
    explicit ControlChannel(QObject *parent = nullptr);
    ~ControlChannel() override;

    void setFd(int fd);
    void close();
    bool isOpen() const { return m_fd >= 0; }

    void injectKey(int keycode, bool down, int metaState = 0, int repeat = 0);
    void injectText(const QString &text);
    void injectTouch(int action, quint64 pointerId, int x, int y,
                     int screenW, int screenH, double pressure,
                     int actionButton, int buttons);
    void injectScroll(int x, int y, int screenW, int screenH,
                      double hscroll, double vscroll, int buttons);
    void backOrScreenOn(bool down);
    void setDisplayPower(bool on);
    void requestClipboard();
    void setClipboard(const QString &text, bool paste);

signals:
    void clipboardReceived(const QString &text);
    void disconnected();

private:
    void send(const QByteArray &payload);
    void readLoop(int fd);

    int m_fd = -1;
    QMutex m_mutex;
    std::atomic_bool m_reading { false };
    std::thread m_reader;
    quint64 m_clipboardSequence = 0;
};
