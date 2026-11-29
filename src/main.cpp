#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QDebug>

#include "core/connectionmanager.h"
#include "ui/videoitem.h"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationName(QStringLiteral("Xaga Connect"));
    QGuiApplication::setApplicationDisplayName(QStringLiteral("Xaga Connect"));
    QGuiApplication::setApplicationVersion(QStringLiteral("0.1.0"));
    QGuiApplication::setOrganizationName(QStringLiteral("Xaga Connect"));

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    qmlRegisterType<VideoItem>("Xaga", 1, 0, "VideoItem");

    ConnectionManager manager;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("backend"), &manager);

    const QUrl url(QStringLiteral("qrc:/qml/main.qml"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreated, &app,
                     [url](QObject *obj, const QUrl &objUrl) {
        if (!obj && url == objUrl)
            qCritical() << "Failed to load" << url;
    }, Qt::QueuedConnection);

    engine.load(url);

    if (engine.rootObjects().isEmpty())
        return 1;

    QObject *rootObject = engine.rootObjects().first();
    auto *video = rootObject->findChild<VideoItem *>(QStringLiteral("videoItem"));
    if (video) {
        QObject::connect(&manager, &ConnectionManager::frameReady,
                         video, &VideoItem::presentFrame);
        QObject::connect(&manager, &ConnectionManager::stateChanged, video, [&manager, video] {
            if (manager.state() != QLatin1String("streaming"))
                video->clearFrame();
        });
    } else {
        qWarning() << "VideoItem not found in QML tree";
    }

    return app.exec();
}
