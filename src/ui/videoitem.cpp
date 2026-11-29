#include "videoitem.h"

#include <QSGSimpleTextureNode>
#include <QQuickWindow>
#include <QMutexLocker>
#include <QMouseEvent>
#include <QWheelEvent>
#include <QKeyEvent>
#include <QHoverEvent>

VideoItem::VideoItem(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents, true);
    setAcceptedMouseButtons(Qt::AllButtons);
    setAcceptHoverEvents(true);
    setFocus(true);
    setActiveFocusOnTab(true);
}

void VideoItem::presentFrame(const QImage &image)
{
    if (image.isNull())
        return;

    bool sizeChanged = false;
    {
        QMutexLocker lock(&m_mutex);
        m_image = image;
        m_dirty = true;
        if (image.width() != m_imageWidth || image.height() != m_imageHeight) {
            m_imageWidth = image.width();
            m_imageHeight = image.height();
            sizeChanged = true;
        }
    }
    if (sizeChanged)
        emit contentSizeChanged();
    update();
}

void VideoItem::clearFrame()
{
    {
        QMutexLocker lock(&m_mutex);
        m_image = QImage();
        m_dirty = true;
    }
    update();
}

QRectF VideoItem::videoRect() const
{
    const QSizeF itemSize(width(), height());
    if (m_imageWidth <= 0 || m_imageHeight <= 0 || itemSize.isEmpty())
        return QRectF(QPointF(0, 0), itemSize);

    const double imageAspect = double(m_imageWidth) / double(m_imageHeight);
    const double itemAspect = itemSize.width() / itemSize.height();

    double w = itemSize.width();
    double h = itemSize.height();
    if (itemAspect > imageAspect) {
        w = h * imageAspect;
    } else {
        h = w / imageAspect;
    }

    return QRectF((itemSize.width() - w) / 2.0, (itemSize.height() - h) / 2.0, w, h);
}

QPointF VideoItem::mapToVideo(const QPointF &local) const
{
    const QRectF r = videoRect();
    if (r.isEmpty() || m_imageWidth <= 0 || m_imageHeight <= 0)
        return QPointF(0, 0);

    const double sx = m_imageWidth / r.width();
    const double sy = m_imageHeight / r.height();
    return QPointF((local.x() - r.x()) * sx, (local.y() - r.y()) * sy);
}

QSGNode *VideoItem::updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *)
{
    auto *node = static_cast<QSGSimpleTextureNode *>(oldNode);
    if (!node) {
        node = new QSGSimpleTextureNode();
        node->setOwnsTexture(false);
        node->setFiltering(QSGTexture::Linear);
    }

    QImage frame;
    bool dirty = false;
    {
        QMutexLocker lock(&m_mutex);
        if (m_dirty) {
            frame = m_image;
            dirty = true;
            m_dirty = false;
        }
    }

    if (dirty) {
        if (m_texture) {
            delete m_texture;
            m_texture = nullptr;
        }
        if (!frame.isNull() && window())
            m_texture = window()->createTextureFromImage(frame, QQuickWindow::TextureIsOpaque);
        if (m_texture)
            node->setTexture(m_texture);
    }

    if (!m_texture) {
        delete node;
        return nullptr;
    }

    node->setRect(videoRect());
    return node;
}

void VideoItem::mousePressEvent(QMouseEvent *event)
{
    forceActiveFocus();
    m_pressed = true;
    const QPointF p = mapToVideo(event->position());
    emit touchInjected(0, p.x(), p.y(), 1, 1, 1.0);
    event->accept();
}

void VideoItem::mouseMoveEvent(QMouseEvent *event)
{
    const QPointF p = mapToVideo(event->position());
    if (m_pressed || (event->buttons() & Qt::LeftButton))
        emit touchInjected(2, p.x(), p.y(), 1, 0, 1.0);
    else
        emit touchInjected(7, p.x(), p.y(), 0, 0, 1.0);
    event->accept();
}

void VideoItem::mouseReleaseEvent(QMouseEvent *event)
{
    m_pressed = false;
    const QPointF p = mapToVideo(event->position());
    emit touchInjected(1, p.x(), p.y(), 0, 0, 0.0);
    event->accept();
}

void VideoItem::hoverMoveEvent(QHoverEvent *event)
{
    const QPointF p = mapToVideo(event->position());
    emit touchInjected(7, p.x(), p.y(), 0, 0, 1.0);
    event->accept();
}

void VideoItem::wheelEvent(QWheelEvent *event)
{
    const QPointF p = mapToVideo(event->position());
    const QPoint delta = event->angleDelta();
    emit scrollEvent(p.x(), p.y(), -delta.x() / 120.0, -delta.y() / 120.0, 0);
    event->accept();
}

void VideoItem::keyPressEvent(QKeyEvent *event)
{
    const QString text = event->text();
    const bool plain = !(event->modifiers() & (Qt::ControlModifier | Qt::AltModifier | Qt::MetaModifier));

    if (plain && !text.isEmpty() && text.at(0).isPrint()) {
        emit textInput(text);
        event->accept();
        return;
    }

    emit keyPressed(event->key(), int(event->modifiers()));
    event->accept();
}

void VideoItem::keyReleaseEvent(QKeyEvent *event)
{
    emit keyReleased(event->key(), int(event->modifiers()));
    event->accept();
}
