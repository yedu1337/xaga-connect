#pragma once

#include <QObject>
#include <QString>
#include <QProcess>
#include <QRandomGenerator>
#include <QTimer>
#include <QElapsedTimer>

/**
 * Starts the on-device scrcpy server and hands back the two connected sockets
 * (video + control).
 *
 * Protocol reference: scrcpy v5.0.1, app/src/server.c and app/src/demuxer.c.
 * The server jar is the stock scrcpy server; we do not modify it.
 */
class ScrcpyServer : public QObject
{
    Q_OBJECT
public:
    struct Params {
        int maxSize = 0;        // 0 = native
        int maxFps = 60;
        int bitRate = 8000000;
        QString codec = QStringLiteral("h264");
        bool audio = false;
        QString audioSource = QStringLiteral("output");  // output, playback
        bool audioDup = false;  // playback source: keep audio on the device too
    };

    explicit ScrcpyServer(QObject *parent = nullptr);
    ~ScrcpyServer() override;

    bool start(const QString &serial, const Params &params, QString *err = nullptr);
    void stop();

    bool isRunning() const { return m_running; }
    bool isReady() const { return m_ready; }
    QString deviceName() const { return m_deviceName; }
    quint32 codecId() const { return m_codecId; }
    quint32 audioCodecId() const { return m_audioCodecId; }

    int takeVideoFd();
    int takeAudioFd();
    int takeControlFd();

signals:
    void ready();
    void failed(const QString &message);
    void logLine(const QString &line);

private:
    static QString serverJarPath();
    static bool readExactly(int fd, void *buf, size_t len, int timeoutMs);
    void tryReadHandshake();
    void onConnectTimeout();

    QProcess m_process;
    QString m_serial;
    QString m_scid;
    QString m_socketName;
    QString m_deviceName;
    quint32 m_codecId = 0;
    quint32 m_audioCodecId = 0;
    quint16 m_localPort = 0;
    int m_videoFd = -1;
    int m_audioFd = -1;
    int m_controlFd = -1;
    bool m_running = false;
    bool m_ready = false;
    bool m_forwardActive = false;
    bool m_audioEnabled = false;
    QTimer m_connectTimer;
    QElapsedTimer m_handshakeDeadline;
};
