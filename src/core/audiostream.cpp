#include "audiostream.h"

#include <QDebug>
#include <QAudioDevice>
#include <QMediaDevices>
#include <unistd.h>
#include <poll.h>
#include <errno.h>
#include <cstring>

#include <QtEndian>

namespace {

// scrcpy prefixes every media packet with a 12-byte header. A callback may
// need several packets (or only part of one), so reads must be exact.
bool readExactly(int fd, char *dst, size_t len)
{
    size_t got = 0;
    while (got < len) {
        struct pollfd pfd { fd, POLLIN, 0 };
        const int pr = ::poll(&pfd, 1, 50);
        if (pr < 0) {
            if (errno == EINTR)
                continue;
            return false;
        }
        if (pr == 0)
            return false;
        const ssize_t n = ::read(fd, dst + got, len - got);
        if (n == 0)
            return false;
        if (n < 0) {
            if (errno == EINTR)
                continue;
            return false;
        }
        got += static_cast<size_t>(n);
    }
    return true;
}

} // namespace

AudioStream::AudioStream(QObject *parent)
    : QObject(parent)
{
}

AudioStream::~AudioStream()
{
    stop();
}

void AudioStream::start(int audioFd, bool playbackEnabled)
{
    if (audioFd < 0)
        return;

    if (m_running || m_thread || m_audioSink || m_audioFd >= 0)
        stop();

    qInfo() << "[audio] start fd" << audioFd;
    m_audioFd = audioFd;
    m_playbackEnabled.store(playbackEnabled, std::memory_order_relaxed);
    m_running = true;
    m_packet.clear();
    m_packetOffset = 0;
    m_firstPacket = true;

    m_thread = QThread::create([this] { run(); });
    m_thread->start();

    emit started();
}

void AudioStream::setPlaybackEnabled(bool enabled)
{
    m_playbackEnabled.store(enabled, std::memory_order_relaxed);
}

void AudioStream::stop()
{
    if (!m_running && !m_thread && !m_audioSink && m_audioFd < 0)
        return;

    qInfo() << "[audio] stop";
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
        format.setChannelCount(1);
        if (!device.isFormatSupported(format)) {
            emit error(QStringLiteral("Audio format not supported by output device"));
            m_running = false;
            return;
        }
    }

    m_audioSink = new QAudioSink(device, format);
    // ~43 ms at 48 kHz stereo. The old push path needed 64 KiB to avoid
    // underruns; with the pull callback that only adds scheduling jitter
    // headroom, a smaller buffer noticeably reduces audible delay.
    m_audioSink->setBufferSize(8192);

    // Qt pulls exactly the number of samples its PipeWire driver needs. The
    // previous push loop wrote arbitrary chunks to a QIODevice, which left
    // short/overlapping writes and audible clicks. Filling the backend's span
    // directly removes that extra queue.
    m_audioSink->start([this](QSpan<int16_t> samples) {
        fillPcm(reinterpret_cast<char *>(samples.data()),
                samples.size() * static_cast<qsizetype>(sizeof(int16_t)));
    });
}

void AudioStream::fillPcm(char *dst, qsizetype len)
{
    qsizetype got = 0;
    while (got < len && m_running && m_audioFd >= 0) {
        if (m_packetOffset >= m_packet.size()) {
            char header[12];
            if (!readExactly(m_audioFd, header, sizeof(header))) {
                qWarning() << "[audio] could not read scrcpy packet header";
                break;
            }

            // Session packets are video-only; config packets carry codec setup,
            // not samples. Both must be skipped so their bytes never reach the
            // audio device (that was the source of the popping).
            if (header[0] & 0x80)
                continue;

            const quint32 packetSize = qFromBigEndian<quint32>(
                        reinterpret_cast<const uchar *>(header + 8));
            if (packetSize == 0 || packetSize > 1024 * 1024) {
                qWarning() << "[audio] invalid PCM packet size" << packetSize;
                break;
            }

            QByteArray payload(static_cast<qsizetype>(packetSize), Qt::Uninitialized);
            if (!readExactly(m_audioFd, payload.data(), payload.size())) {
                qWarning() << "[audio] truncated PCM packet" << packetSize;
                break;
            }
            if (header[0] & 0x40)
                continue;

            m_packet = payload;
            m_packetOffset = 0;
            if (m_firstPacket) {
                qInfo() << "[audio] first PCM packet" << packetSize << "bytes";
                m_firstPacket = false;
            }
        }

        const qsizetype chunk = qMin(len - got, m_packet.size() - m_packetOffset);
        ::memcpy(dst + got, m_packet.constData() + m_packetOffset, static_cast<size_t>(chunk));
        got += chunk;
        m_packetOffset += chunk;
    }

    // Phone mode still drains the audio socket (so the server never blocks),
    // but sends only silence to the laptop output.
    if (!m_playbackEnabled.load(std::memory_order_relaxed)) {
        ::memset(dst, 0, static_cast<size_t>(len));
        return;
    }

    // Never hand the driver uninitialized memory if the socket was short.
    if (got < len)
        ::memset(dst + got, 0, static_cast<size_t>(len - got));
}
