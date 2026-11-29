#include "audiostream.h"

#include <QDebug>
#include <QAudioDevice>
#include <QMediaDevices>
#include <unistd.h>
#include <poll.h>
#include <errno.h>

AudioStream::AudioStream(QObject *parent)
    : QObject(parent)
{
}

AudioStream::~AudioStream()
{
    stop();
}

void AudioStream::start(int audioFd)
{
    if (m_running)
        return;

    m_audioFd = audioFd;
    m_running = true;

    m_thread = QThread::create([this] { run(); });
    m_thread->start();

    emit started();
}

void AudioStream::stop()
{
    m_running = false;

    if (m_thread) {
        m_thread->wait(3000);
        delete m_thread;
        m_thread = nullptr;
    }

    if (m_audioSink) {
        m_audioSink->stop();
        delete m_audioSink;
        m_audioSink = nullptr;
    }

    if (m_audioFd >= 0) {
        ::close(m_audioFd);
        m_audioFd = -1;
    }

    emit stopped();
}

void AudioStream::run()
{
    // Set up audio format: raw PCM S16LE, 48kHz, stereo
    QAudioFormat format;
    format.setSampleRate(48000);
    format.setChannelCount(2);
    format.setSampleFormat(QAudioFormat::Int16);

    QAudioDevice device = QMediaDevices::defaultAudioOutput();
    if (!device.isFormatSupported(format)) {
        // Try mono
        format.setChannelCount(1);
        if (!device.isFormatSupported(format)) {
            emit error(QStringLiteral("Audio format not supported by output device"));
            m_running = false;
            return;
        }
    }

    m_audioSink = new QAudioSink(device, format);
    m_audioSink->setBufferSize(4096);
    m_audioDevice = m_audioSink->start();

    if (!m_audioDevice) {
        emit error(QStringLiteral("Failed to start audio output"));
        m_running = false;
        delete m_audioSink;
        m_audioSink = nullptr;
        return;
    }

    // Read and play audio
    char buffer[4096];
    while (m_running) {
        struct pollfd pfd { m_audioFd, POLLIN, 0 };
        const int pr = ::poll(&pfd, 1, 100);
        if (pr < 0) {
            if (errno == EINTR)
                continue;
            break;
        }
        if (pr == 0)
            continue;

        const ssize_t n = ::read(m_audioFd, buffer, sizeof(buffer));
        if (n <= 0) {
            if (n < 0 && errno == EINTR)
                continue;
            break;
        }

        if (m_audioDevice && m_audioDevice->isOpen()) {
            m_audioDevice->write(buffer, n);
        }
    }

    if (m_audioSink) {
        m_audioSink->stop();
    }
}
