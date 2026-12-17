// Unit tests for parsing `adb devices -l` output, especially TCP/wireless
// devices and non-ready states.
//
// Build and run:
//   mkdir -p /tmp/xaga-adb-test && cd /tmp/xaga-adb-test
//   qmake6 /path/to/xaga-connect/tests/adb_parsing_test.pro && make -j4
//   ./adb_parsing_test

#include <QCoreApplication>
#include <QDebug>
#include <QFile>
#include <QProcess>
#include <QTemporaryDir>

#include "core/adb.h"

static int failures = 0;

static void check(bool condition, const QString &what)
{
    if (!condition) {
        ++failures;
        qCritical().noquote() << "FAIL:" << what;
    }
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);

    // USB device from `adb devices -l`.
    {
        const Adb::Device d = Adb::parseDeviceLine(QStringLiteral(
            "EMCQTWFUIBVOIJOF device usb:1-1 product:xaga "
            "model:Redmi_K50i_5G device:xaga transport_id:1"));
        check(d.serial == QLatin1String("EMCQTWFUIBVOIJOF"), "USB: serial");
        check(d.state == QLatin1String("device"), "USB: state");
        check(d.isUsb, "USB: isUsb true");
        check(d.model == QLatin1String("Redmi_K50i_5G"), "USB: model parsed");
        check(d.product == QLatin1String("xaga"), "USB: product parsed");
        check(d.transport == QLatin1String("usb:1-1"), "USB: transport parsed");
        check(d.isReady(), "USB: isReady true");
    }

    // TCP device from `adb devices -l`.
    {
        const Adb::Device d = Adb::parseDeviceLine(QStringLiteral(
            "10.210.44.94:5555 device product:xaga "
            "model:Redmi_K50i_5G device:xaga transport_id:2"));
        check(d.serial == QLatin1String("10.210.44.94:5555"), "TCP: serial");
        check(d.state == QLatin1String("device"), "TCP: state");
        check(!d.isUsb, "TCP: isUsb false");
        check(d.model == QLatin1String("Redmi_K50i_5G"), "TCP: model parsed");
        check(d.product == QLatin1String("xaga"), "TCP: product parsed");
        check(d.isReady(), "TCP: isReady true");
    }

    // Wireless-debugging mDNS service serial with a port suffix.
    {
        const Adb::Device d = Adb::parseDeviceLine(QStringLiteral(
            "adb-ABC123._adb-tls-connect._tcp.5555 device"));
        check(d.serial == QLatin1String("adb-ABC123._adb-tls-connect._tcp.5555"),
              "mDNS: serial");
        check(d.state == QLatin1String("device"), "mDNS: state");
        check(!d.isUsb, "mDNS: isUsb false");
        check(d.isReady(), "mDNS: isReady true");
    }

    // Wireless-debugging IP:port serial.
    {
        const Adb::Device d = Adb::parseDeviceLine(
            QStringLiteral("192.168.1.50:37123 device"));
        check(d.serial == QLatin1String("192.168.1.50:37123"),
              "wireless IP:port: serial");
        check(!d.isUsb, "wireless IP:port: isUsb false");
        check(d.isReady(), "wireless IP:port: isReady true");
    }

    // Non-ready states must parse the serial/state but not be ready.
    {
        const Adb::Device offline = Adb::parseDeviceLine(QStringLiteral(
            "10.210.44.94:5555 offline transport_id:3"));
        check(offline.serial == QLatin1String("10.210.44.94:5555"),
              "offline: serial");
        check(offline.state == QLatin1String("offline"), "offline: state");
        check(!offline.isReady(), "offline: isReady false");
        check(!offline.isUsb, "offline: isUsb false");

        const Adb::Device unauth = Adb::parseDeviceLine(
            QStringLiteral("EMCQTWFUIBVOIJOF unauthorized usb:1-1"));
        check(unauth.serial == QLatin1String("EMCQTWFUIBVOIJOF"),
              "unauthorized: serial");
        check(unauth.state == QLatin1String("unauthorized"),
              "unauthorized: state");
        check(!unauth.isReady(), "unauthorized: isReady false");
        check(unauth.isUsb, "unauthorized: isUsb true");
    }

    // Malformed and empty lines must be handled safely with an empty serial.
    {
        const QStringList malformed = {
            QString(),
            QStringLiteral("   "),
            QStringLiteral("garbage"),
            QStringLiteral("   \t  "),
        };
        for (const QString &line : malformed) {
            const Adb::Device d = Adb::parseDeviceLine(line);
            check(d.serial.isEmpty(),
                  QStringLiteral("malformed/empty line has empty serial: '%1'")
                      .arg(line));
            check(!d.isReady(), QStringLiteral("malformed/empty line not ready"));
        }
    }

    // The `adb devices -l` header must never become a device. `devices()`
    // filters it before calling parseDeviceLine(), so exercise it through a
    // fake adb on PATH.
    {
        QTemporaryDir dir;
        check(dir.isValid(), "fake adb: temporary directory");
        if (dir.isValid()) {
            const QString fakeAdb = dir.filePath(QStringLiteral("adb"));
            QFile script(fakeAdb);
            const bool opened = script.open(QIODevice::WriteOnly | QIODevice::Truncate);
            check(opened, "fake adb: create script");
            if (opened) {
                script.write(
                    "#!/bin/sh\n"
                    "printf '%s\\n' 'List of devices attached' \\\n"
                    "  'EMCQTWFUIBVOIJOF       device usb:1-1 product:xaga model:Redmi_K50i_5G device:xaga transport_id:1' \\\n"
                    "  '10.210.44.94:5555      device product:xaga model:Redmi_K50i_5G device:xaga transport_id:2' \\\n"
                    "  ''\n");
                script.close();
                script.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner
                                     | QFileDevice::ExeOwner);
                check(script.permissions().testFlag(QFileDevice::ExeOwner),
                      "fake adb: executable permission");

                qputenv("PATH", (dir.path() + QLatin1Char(':')
                                 + qEnvironmentVariable("PATH")).toLocal8Bit());
                QString err;
                const QList<Adb::Device> devices = Adb::devices(&err);
                check(err.isEmpty(), "devices(): no error");
                check(devices.size() == 2,
                      QStringLiteral("devices(): header skipped, got %1 devices")
                          .arg(devices.size()));
                if (devices.size() == 2) {
                    check(devices.at(0).serial == QLatin1String("EMCQTWFUIBVOIJOF")
                              && devices.at(0).isUsb && devices.at(0).isReady(),
                          "devices(): first is USB device");
                    check(devices.at(1).serial == QLatin1String("10.210.44.94:5555")
                              && !devices.at(1).isUsb && devices.at(1).isReady(),
                          "devices(): second is TCP device");
                }
            }
        }
    }

    if (failures == 0) {
        qInfo() << "PASS: adb device-line parsing (USB, TCP, wireless, "
                   "offline/unauthorized, malformed/header)";
        return 0;
    }

    qCritical() << "FAIL:" << failures << "check(s) failed";
    return 1;
}
