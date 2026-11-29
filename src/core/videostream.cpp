#include "videostream.h"

#include <QDebug>
#include <QElapsedTimer>

extern "C" {
#include <libavcodec/avcodec.h>
#include <libavutil/imgutils.h>
#include <libswscale/swscale.h>
}

#include <sys/socket.h>
#include <unistd.h>
#include <poll.h>
#include <errno.h>
#include <cstring>
#include <vector>

// scrcpy packet flags (app/src/demuxer.c).
static constexpr uint64_t kPacketFlagConfig   = uint64_t(1) << 62;
static constexpr uint64_t kPacketFlagKeyFrame = uint64_t(1) << 61;

static constexpr uint32_t kCodecH264 = 0x68323634; // "h264"
static constexpr uint32_t kCodecH265 = 0x68323635; // "h265"
static constexpr uint32_t kCodecAV1  = 0x00617631; // "av1"
static constexpr uint32_t kCodecVP8  = 0x00767038; // "vp8"
static constexpr uint32_t kCodecVP9  = 0x00767039; // "vp9"

static uint32_t readBe32(const uint8_t *p)
{
    return (uint32_t(p[0]) << 24) | (uint32_t(p[1]) << 16)
         | (uint32_t(p[2]) << 8) | uint32_t(p[3]);
}

VideoStream::VideoStream(QObject *parent)
    : QObject(parent)
{
}

VideoStream::~VideoStream()
{
    stop();
}

void VideoStream::setPaused(bool paused)
{
    const bool was = m_paused.exchange(paused);
    if (was && !paused)
        m_flush.store(true);
}

void VideoStream::start(int fd, quint32 codecId)
{
    stop();
    m_paused.store(false);
    m_flush.store(false);
    m_fd = fd;
    m_codecId = codecId;
    m_running.store(true);
    m_thread = std::thread([this] { run(); });
}

void VideoStream::stop()
{
    m_running.store(false);
    if (m_thread.joinable())
        m_thread.join();
    if (m_fd >= 0) {
        ::close(m_fd);
        m_fd = -1;
    }
    teardownDecoder();
}

bool VideoStream::readExactly(void *buf, size_t len)
{
    char *p = static_cast<char *>(buf);
    size_t got = 0;
    while (got < len && m_running.load()) {
        struct pollfd pfd { m_fd, POLLIN, 0 };
        const int pr = ::poll(&pfd, 1, 500);
        if (pr == 0)
            continue;
        if (pr < 0) {
            if (errno == EINTR)
                continue;
            return false;
        }
        const ssize_t r = ::recv(m_fd, p + got, len - got, 0);
        if (r == 0)
            return false; // peer closed
        if (r < 0) {
            if (errno == EINTR || errno == EAGAIN)
                continue;
            return false;
        }
        got += static_cast<size_t>(r);
    }
    return got == len;
}

void VideoStream::initDecoder(quint32 codecId)
{
    AVCodecID id = AV_CODEC_ID_H264;
    switch (codecId) {
    case kCodecH265: id = AV_CODEC_ID_HEVC; break;
    case kCodecAV1:  id = AV_CODEC_ID_AV1;  break;
    case kCodecVP8:  id = AV_CODEC_ID_VP8;  break;
    case kCodecVP9:  id = AV_CODEC_ID_VP9;  break;
    case kCodecH264:
    default:         id = AV_CODEC_ID_H264; break;
    }

    const AVCodec *codec = avcodec_find_decoder(id);
    if (!codec) {
        emit error(QStringLiteral("No decoder available for codec 0x%1")
                       .arg(codecId, 8, 16, QLatin1Char('0')));
        return;
    }

    m_ctx = avcodec_alloc_context3(codec);
    if (!m_ctx)
        return;

    m_ctx->flags |= AV_CODEC_FLAG_LOW_DELAY;
    m_ctx->thread_count = 4;
    m_ctx->thread_type = FF_THREAD_SLICE;

    if (avcodec_open2(m_ctx, codec, nullptr) < 0) {
        emit error(QStringLiteral("Could not open decoder"));
        avcodec_free_context(&m_ctx);
        return;
    }

    m_frame = av_frame_alloc();
    m_pkt = av_packet_alloc();
}

void VideoStream::teardownDecoder()
{
    if (m_sws) {
        sws_freeContext(m_sws);
        m_sws = nullptr;
    }
    if (m_pkt)
        av_packet_free(&m_pkt);
    if (m_frame)
        av_frame_free(&m_frame);
    if (m_ctx)
        avcodec_free_context(&m_ctx);
    m_swsW = m_swsH = 0;
    m_swsFmt = -1;
}

void VideoStream::processPacket(const uint8_t *data, int size, bool config)
{
    if (!m_ctx || !m_pkt)
        return;

    av_packet_unref(m_pkt);
    if (av_new_packet(m_pkt, size) < 0)
        return;
    std::memcpy(m_pkt->data, data, size);

    if (avcodec_send_packet(m_ctx, m_pkt) < 0)
        return;

    while (true) {
        const int ret = avcodec_receive_frame(m_ctx, m_frame);
        if (ret == AVERROR(EAGAIN) || ret == AVERROR_EOF)
            break;
        if (ret < 0)
            break;

        const int w = m_frame->width;
        const int h = m_frame->height;
        if (w <= 0 || h <= 0)
            continue;

        if (qEnvironmentVariableIsSet("XAGA_NO_SWS")) {
            av_frame_unref(m_frame);
            continue;
        }

        m_sws = sws_getCachedContext(m_sws, w, h,
                                     static_cast<AVPixelFormat>(m_frame->format),
                                     w, h, AV_PIX_FMT_BGRA,
                                     SWS_FAST_BILINEAR, nullptr, nullptr, nullptr);
        if (!m_sws)
            continue;

        if (w != m_outW || h != m_outH) {
            m_outW = w;
            m_outH = h;
            emit videoSizeChanged(w, h);
        }

        // swscale may write past the last row with SIMD, so the destination
        // must be an aligned, padded buffer (not a tightly packed QImage).
        uint8_t *dstData[4] = { nullptr, nullptr, nullptr, nullptr };
        int dstLinesize[4] = { 0, 0, 0, 0 };
        if (av_image_alloc(dstData, dstLinesize, w, h, AV_PIX_FMT_BGRA, 32) < 0) {
            av_frame_unref(m_frame);
            continue;
        }

        sws_scale(m_sws, m_frame->data, m_frame->linesize, 0, h, dstData, dstLinesize);

        static bool logged = false;
        if (!logged) { logged = true; qInfo() << "[decode] first frame" << w << "x" << h; }

        QImage image(dstData[0], w, h, dstLinesize[0], QImage::Format_RGB32,
                     [](void *info) {
                         uint8_t *p = static_cast<uint8_t *>(info);
                         av_freep(&p);
                     },
                     dstData[0]);

        emit frameReady(image);

        av_frame_unref(m_frame);
    }
    (void)config;
}

void VideoStream::run()
{
    initDecoder(m_codecId);

    std::vector<uint8_t> payload;
    QElapsedTimer fpsTimer;
    fpsTimer.start();
    int frames = 0;

    while (m_running.load()) {
        if (m_flush.exchange(false) && m_ctx)
            avcodec_flush_buffers(m_ctx);

        uint8_t header[12];
        if (!readExactly(header, sizeof(header)))
            break;

        if (header[0] & 0x80) {
            // Session packet: display resized.
            const uint32_t w = readBe32(&header[4]);
            const uint32_t h = readBe32(&header[8]);
            if (w && h) {
                m_outW = static_cast<int>(w);
                m_outH = static_cast<int>(h);
                emit videoSizeChanged(m_outW, m_outH);
            }
            continue;
        }

        const uint64_t ptsFlags = (uint64_t(readBe32(&header[0])) << 32)
                                | uint64_t(readBe32(&header[4]));
        const uint32_t size = readBe32(&header[8]);
        const bool config = (ptsFlags & kPacketFlagConfig) != 0;

        if (size == 0 || size > (64u * 1024u * 1024u))
            break;

        payload.resize(size);
        if (!readExactly(payload.data(), size))
            break;

        // Privacy mode: keep the socket drained but never decode or paint a
        // frame. Nothing from the phone reaches the screen while paused.
        if (m_paused.load())
            continue;

        processPacket(payload.data(), static_cast<int>(size), config);

        ++frames;
        const qint64 elapsed = fpsTimer.elapsed();
        if (elapsed >= 1000) {
            emit statsChanged(frames * 1000.0 / double(elapsed));
            frames = 0;
            fpsTimer.restart();
        }
    }

    teardownDecoder();
    m_running.store(false);
}
