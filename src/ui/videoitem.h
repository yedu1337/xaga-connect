#pragma once

#include <QQuickItem>
#include <QImage>
#include <QMutex>
#include <QRectF>

class QSGTexture;

/**
 * Renders decoded video frames and turns mouse/keyboard events into signals
 * carrying phone-space coordinates.
 */
class VideoItem : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(int contentWidth READ contentWidth NOTIFY contentSizeChanged)
    Q_PROPERTY(int contentHeight READ contentHeight NOTIFY contentSizeChanged)

public:
    explicit VideoItem(QQuickItem *parent = nullptr);

    int contentWidth() const { return m_imageWidth; }
    int contentHeight() const { return m_imageHeight; }

    Q_INVOKABLE QPointF mapToVideo(const QPointF &local) const;

public slots:
    void presentFrame(const QImage &image);
    void clearFrame();

signals:
    void contentSizeChanged();
    void keyPressed(int key, int modifiers);
    void keyReleased(int key, int modifiers);
    void textInput(const QString &text);
    void touchInjected(int action, double x, double y, int buttons,
                    int actionButton, double pressure);
    void scrollEvent(double x, double y, double h, double v, int buttons);

protected:
    QSGNode *updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *data) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void hoverMoveEvent(QHoverEvent *event) override;
    void wheelEvent(QWheelEvent *event) override;
    void keyPressEvent(QKeyEvent *event) override;
    void keyReleaseEvent(QKeyEvent *event) override;

private:
    QRectF videoRect() const;

    mutable QMutex m_mutex;
    QImage m_image;
    bool m_dirty = false;
    int m_imageWidth = 0;
    int m_imageHeight = 0;
    bool m_pressed = false;
    QSGTexture *m_texture = nullptr;
};
