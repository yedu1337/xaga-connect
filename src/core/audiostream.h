#pragma once

#include <QObject>
#include <QByteArray>
#include <QThread>
#include <QAudioSink>
#include <atomic>
#include <QAudioFormat>
#include <QAudioDevice>
#include <QtCore/qspan.h>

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

    void start(int audioFd, bool playbackEnabled);
    void stop();
    void setPlaybackEnabled(bool enabled);
    bool isRunning() const { return m_running; }

signals:
    void error(const QString &message);
    void started();
    void stopped();

private:
    void run();
    void fillPcm(char *dst, qsizetype len);

    int m_audioFd = -1;
    bool m_running = false;
    QThread *m_thread = nullptr;
    QAudioSink *m_audioSink = nullptr;
    QByteArray m_packet;
    qsizetype m_packetOffset = 0;
    std::atomic<bool> m_playbackEnabled { false };
    bool m_firstPacket = true;
};
