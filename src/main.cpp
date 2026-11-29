#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QDebug>
#include <QSettings>
#include <QSocketNotifier>

#include <csignal>
#include <unistd.h>

#include "core/connectionmanager.h"
#include "ui/videoitem.h"

namespace {
int quitPipe[2] = { -1, -1 };

void signalHandler(int)
{
    const char byte = 'q';
    if (quitPipe[1] >= 0)
        ::write(quitPipe[1], &byte, 1);
}
} // namespace

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    // Route SIGINT/SIGTERM through the event loop so Qt runs its normal
    // shutdown path (session teardown, screen restore, settings save).
    if (::pipe(quitPipe) == 0) {
        std::signal(SIGINT, signalHandler);
        std::signal(SIGTERM, signalHandler);
        auto *notifier = new QSocketNotifier(quitPipe[0], QSocketNotifier::Read, &app);
        QObject::connect(notifier, &QSocketNotifier::activated, &app, [&app] {
            app.quit();
        });
    }
    QGuiApplication::setApplicationName(QStringLiteral("Xaga Connect"));
    QGuiApplication::setApplicationDisplayName(QStringLiteral("Xaga Connect"));
    QGuiApplication::setApplicationVersion(QStringLiteral("0.1.0"));
    QGuiApplication::setOrganizationName(QStringLiteral("Xaga Connect"));

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    qmlRegisterType<VideoItem>("Xaga", 1, 0, "VideoItem");

    ConnectionManager manager;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("backend"), &manager);

    // Restore window geometry
    QSettings settings;
    const QRect geometry = settings.value(QStringLiteral("window/geometry")).toRect();
    const bool maximized = settings.value(QStringLiteral("window/maximized"), false).toBool();

    const QUrl url(QStringLiteral("qrc:/qml/main.qml"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreated, &app,
                     [url, geometry, maximized](QObject *obj, const QUrl &objUrl) {
        if (!obj && url == objUrl)
            qCritical() << "Failed to load" << url;

        if (auto *window = qobject_cast<QQuickWindow *>(obj)) {
            if (geometry.isValid())
                window->setGeometry(geometry);
            if (maximized)
                window->showMaximized();
        }
    }, Qt::QueuedConnection);

    engine.load(url);

    if (engine.rootObjects().isEmpty())
        return 1;

    // Save window geometry on close
    QObject::connect(&app, &QGuiApplication::aboutToQuit, [&engine, &settings] {
        if (!engine.rootObjects().isEmpty()) {
            if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first())) {
                settings.setValue(QStringLiteral("window/geometry"), window->geometry());
                settings.setValue(QStringLiteral("window/maximized"), window->windowState() == Qt::WindowMaximized);
            }
        }
    });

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
