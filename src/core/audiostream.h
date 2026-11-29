#pragma once

#include <QObject>
#include <QThread>
#include <QAudioSink>
#include <QAudioFormat>
#include <QAudioDevice>
#include <QIODevice>
#include <QBuffer>
#include <QMutex>

/**
 * Reads raw PCM audio from the scrcpy audio socket and plays it
 * through the system's default audio output device.
 *
 * Uses Qt Multimedia's QAudioSink for playback.
 */
class AudioStream : public QObject
{
    Q_OBJECT
public:
    explicit AudioStream(QObject *parent = nullptr);
    ~AudioStream() override;

    void start(int audioFd);
    void stop();
    bool isRunning() const { return m_running; }

signals:
    void error(const QString &message);
    void started();
    void stopped();

private:
    void run();

    int m_audioFd = -1;
    bool m_running = false;
    QThread *m_thread = nullptr;
    QAudioSink *m_audioSink = nullptr;
    QIODevice *m_audioDevice = nullptr;
    QMutex m_mutex;
};
