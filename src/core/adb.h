#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QList>

/**
 * Thin, synchronous wrapper around the host `adb` binary.
 *
 * Only the operations Xaga Connect needs are exposed. All calls are short and
 * bounded by a timeout so the UI thread is never blocked for long.
 */
class Adb
{
public:
    struct Device {
        QString serial;
        QString state;      // "device", "unauthorized", "offline", ...
        QString model;
        QString product;
        QString transport;  // "usb:3-2" or empty for tcp
        bool isUsb = false;
        bool isReady() const { return state == QLatin1String("device"); }
    };

    static QString executable();

    static bool run(const QStringList &args, QString *out, QString *err,
                    int timeoutMs = 15000);

    static QList<Device> devices(QString *err = nullptr);
    static Device findDevice(const QString &serial);

    static bool push(const QString &serial, const QString &localPath,
                     const QString &remotePath, QString *err);
    static bool shell(const QString &serial, const QString &command,
                      QString *out, QString *err);
    static bool forward(const QString &serial, quint16 localPort,
                        const QString &socketName, QString *err);
    static bool forwardRemove(const QString &serial, quint16 localPort);
    static bool connectTcp(const QString &hostPort, QString *err);
    static bool disconnectTcp(const QString &hostPort, QString *err);
    static bool enableTcpip(const QString &serial, quint16 port, QString *err);
    static QStringList mdnsServices(QString *err = nullptr);

    /** Returns a currently unused local TCP port. */
    static quint16 freePort();

private:
    static Device parseDeviceLine(const QString &line);
};
