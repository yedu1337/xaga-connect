#pragma once

#include <QObject>
#include <QImage>
#include <atomic>
#include <thread>
#include <cstdint>

struct AVCodecContext;
struct AVFrame;
struct AVPacket;
struct SwsContext;

/**
 * Reads the scrcpy video stream from a socket, decodes it with libavcodec and
 * emits RGB frames. Runs on its own thread; frames are delivered through a
 * queued signal.
 */
class VideoStream : public QObject
{
    Q_OBJECT
public:
    explicit VideoStream(QObject *parent = nullptr);
    ~VideoStream() override;

    void start(int fd, quint32 codecId);
    void stop();

    // Drain the socket without decoding or painting frames. Used by the
    // privacy switch; the decoder is flushed when playback resumes.
    void setPaused(bool paused);

    bool isRunning() const { return m_running.load(); }

signals:
    void frameReady(const QImage &image);
    void videoSizeChanged(int width, int height);
    void statsChanged(double fps);
    void error(const QString &message);

private:
    void run();
    bool readExactly(void *buf, size_t len);
    void processPacket(const uint8_t *data, int size, bool config);
    void initDecoder(quint32 codecId);
    void teardownDecoder();

    int m_fd = -1;
    quint32 m_codecId = 0;
    std::atomic<bool> m_running { false };
    std::atomic<bool> m_paused { false };
    std::atomic<bool> m_flush { false };
    std::thread m_thread;

    AVCodecContext *m_ctx = nullptr;
    AVFrame *m_frame = nullptr;
    AVPacket *m_pkt = nullptr;
    SwsContext *m_sws = nullptr;
    int m_swsW = 0;
    int m_swsH = 0;
    int m_swsFmt = -1;
    int m_outW = 0;
    int m_outH = 0;
};
