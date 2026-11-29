#include "adb.h"

#include <QProcess>
#include <QStandardPaths>
#include <QTcpServer>
#include <QHostAddress>
#include <QRegularExpression>
#include <QDebug>

QString Adb::executable()
{
    static const QString exe = [] {
        const QString fromPath = QStandardPaths::findExecutable(QStringLiteral("adb"));
        return fromPath.isEmpty() ? QStringLiteral("adb") : fromPath;
    }();
    return exe;
}

bool Adb::run(const QStringList &args, QString *out, QString *err, int timeoutMs)
{
    QProcess p;
    p.setProgram(executable());
    p.setArguments(args);
    p.start();
    if (!p.waitForStarted(5000)) {
        if (err)
            *err = QStringLiteral("Could not start adb (%1)").arg(p.errorString());
        return false;
    }
    if (!p.waitForFinished(timeoutMs)) {
        p.kill();
        p.waitForFinished(1000);
        if (err)
            *err = QStringLiteral("adb timed out");
        return false;
    }
    if (out)
        *out = QString::fromLocal8Bit(p.readAllStandardOutput()).trimmed();
    if (err)
        *err = QString::fromLocal8Bit(p.readAllStandardError()).trimmed();
    return p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0;
}

Adb::Device Adb::parseDeviceLine(const QString &line)
{
    Device d;
    const QStringList fields = line.split(QRegularExpression(QStringLiteral("\\s+")),
                                          Qt::SkipEmptyParts);
    if (fields.size() < 2)
        return d;

    d.serial = fields.at(0);
    d.state = fields.at(1);
    d.isUsb = line.contains(QLatin1String("usb:"));

    for (int i = 2; i < fields.size(); ++i) {
        const QString &f = fields.at(i);
        if (f.startsWith(QLatin1String("model:")))
            d.model = f.mid(6);
        else if (f.startsWith(QLatin1String("product:")))
            d.product = f.mid(8);
        else if (f.startsWith(QLatin1String("usb:")))
            d.transport = f;
    }

    // A serial containing a colon and a numeric port is a TCP device.
    static const QRegularExpression tcpRe(QStringLiteral("^.+:\\d+$"));
    if (tcpRe.match(d.serial).hasMatch())
        d.isUsb = false;

    return d;
}

QList<Adb::Device> Adb::devices(QString *err)
{
    QList<Device> result;
    QString out;
    QString e;
    if (!run({QStringLiteral("devices"), QStringLiteral("-l")}, &out, &e)) {
        if (err)
            *err = e;
        return result;
    }

    const QStringList lines = out.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString &line : lines) {
        if (line.startsWith(QLatin1String("List of devices")) || line.trimmed().isEmpty())
            continue;
        const Device d = parseDeviceLine(line);
        if (!d.serial.isEmpty())
            result.append(d);
    }
    return result;
}

Adb::Device Adb::findDevice(const QString &serial)
{
    const auto list = devices();
    for (const Device &d : list) {
        if (d.serial == serial)
            return d;
    }
    return Device{};
}

bool Adb::push(const QString &serial, const QString &localPath,
               const QString &remotePath, QString *err)
{
    QString e;
    const bool ok = run({QStringLiteral("-s"), serial, QStringLiteral("push"),
                         localPath, remotePath}, nullptr, &e, 30000);
    if (!ok && err)
        *err = e;
    return ok;
}

bool Adb::shell(const QString &serial, const QString &command,
                QString *out, QString *err)
{
    return run({QStringLiteral("-s"), serial, QStringLiteral("shell"), command},
               out, err, 15000);
}

bool Adb::forward(const QString &serial, quint16 localPort,
                  const QString &socketName, QString *err)
{
    QString e;
    const bool ok = run({QStringLiteral("-s"), serial, QStringLiteral("forward"),
                         QStringLiteral("tcp:%1").arg(localPort),
                         QStringLiteral("localabstract:%1").arg(socketName)},
                        nullptr, &e);
    if (!ok && err)
        *err = e;
    return ok;
}

bool Adb::forwardRemove(const QString &serial, quint16 localPort)
{
    return run({QStringLiteral("-s"), serial, QStringLiteral("forward"),
                QStringLiteral("--remove"), QStringLiteral("tcp:%1").arg(localPort)},
               nullptr, nullptr, 5000);
}

bool Adb::connectTcp(const QString &hostPort, QString *err)
{
    QString e;
    QString out;
    const bool ok = run({QStringLiteral("connect"), hostPort}, &out, &e, 8000);
    if (err)
        *err = ok ? out : (e.isEmpty() ? out : e);
    return ok && !out.contains(QLatin1String("failed"), Qt::CaseInsensitive)
            && !out.contains(QLatin1String("cannot"), Qt::CaseInsensitive);
}

bool Adb::disconnectTcp(const QString &hostPort, QString *err)
{
    QString e;
    const bool ok = run({QStringLiteral("disconnect"), hostPort}, nullptr, &e, 5000);
    if (!ok && err)
        *err = e;
    return ok;
}

bool Adb::enableTcpip(const QString &serial, quint16 port, QString *err)
{
    QString e;
    QString out;
    const bool ok = run({QStringLiteral("-s"), serial, QStringLiteral("tcpip"),
                         QString::number(port)}, &out, &e, 10000);
    if (err)
        *err = ok ? out : e;
    return ok;
}

QStringList Adb::mdnsServices(QString *err)
{
    QString out;
    QString e;
    if (!run({QStringLiteral("mdns"), QStringLiteral("services")}, &out, &e, 4000)) {
        if (err)
            *err = e;
        return {};
    }
    return out.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
}

quint16 Adb::freePort()
{
    QTcpServer server;
    if (!server.listen(QHostAddress::LocalHost, 0))
        return 0;
    const quint16 port = server.serverPort();
    server.close();
    return port;
}
