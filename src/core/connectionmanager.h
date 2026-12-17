#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QImage>
#include <QProcess>
#include <QTimer>
#include <QElapsedTimer>
#include <QSettings>

#include "adb.h"
#include "scrcpyserver.h"
#include "videostream.h"
#include "audiostream.h"
#include "controlchannel.h"
#include "profiles.h"

/**
 * Owns the connection state machine and the streaming session.
 *
 * States: disconnected -> connecting -> streaming (-> disconnected | error)
 * Transports: usb, wireless. Mode: auto, usb, wireless.
 */
class ConnectionManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString state READ state NOTIFY stateChanged)
    Q_PROPERTY(QString transport READ transport NOTIFY transportChanged)
    Q_PROPERTY(QString mode READ mode WRITE setMode NOTIFY modeChanged)
    Q_PROPERTY(QString deviceModel READ deviceModel NOTIFY deviceChanged)
    Q_PROPERTY(QString deviceName READ deviceName NOTIFY deviceChanged)
    Q_PROPERTY(QString deviceSerial READ deviceSerial NOTIFY deviceChanged)
    Q_PROPERTY(bool streaming READ isStreaming NOTIFY streamingChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(QString profile READ profile WRITE setProfile NOTIFY profileChanged)
    Q_PROPERTY(QVariantList profiles READ profiles CONSTANT)
    Q_PROPERTY(int maxFps READ maxFps NOTIFY settingsChanged)
    Q_PROPERTY(int bitRate READ bitRate NOTIFY settingsChanged)
    Q_PROPERTY(int maxSize READ maxSize NOTIFY settingsChanged)
    Q_PROPERTY(double fps READ fps NOTIFY fpsChanged)
    Q_PROPERTY(int videoWidth READ videoWidth NOTIFY videoSizeChanged)
    Q_PROPERTY(int videoHeight READ videoHeight NOTIFY videoSizeChanged)
    Q_PROPERTY(bool usbAvailable READ usbAvailable NOTIFY devicesChanged)
    Q_PROPERTY(bool wirelessAvailable READ wirelessAvailable NOTIFY devicesChanged)
    Q_PROPERTY(QString wirelessHost READ wirelessHost NOTIFY wirelessHostChanged)
    Q_PROPERTY(QStringList deviceList READ deviceList NOTIFY devicesChanged)
    Q_PROPERTY(bool busy READ isBusy NOTIFY stateChanged)
    Q_PROPERTY(bool sidebarCompact READ sidebarCompact WRITE setSidebarCompact
               NOTIFY sidebarCompactChanged)
    Q_PROPERTY(int sidebarWidth READ sidebarWidth WRITE setSidebarWidth
               NOTIFY sidebarWidthChanged)
    Q_PROPERTY(bool sideControlsVisible READ sideControlsVisible WRITE setSideControlsVisible
               NOTIFY sideControlsVisibleChanged)

    // Device status (battery) and audio state, polled over adb.
    Q_PROPERTY(int batteryLevel READ batteryLevel NOTIFY deviceStatusChanged)
    Q_PROPERTY(int batteryTemperature READ batteryTemperature NOTIFY deviceStatusChanged)
    Q_PROPERTY(bool charging READ charging NOTIFY deviceStatusChanged)
    Q_PROPERTY(int volume READ volume NOTIFY volumeChanged)
    Q_PROPERTY(int volumeMax READ volumeMax NOTIFY volumeChanged)
    Q_PROPERTY(bool volumeLocked READ volumeLocked NOTIFY volumeChanged)
    Q_PROPERTY(bool screenOn READ screenOn WRITE setScreenOn NOTIFY screenOnChanged)
    Q_PROPERTY(bool mirrorOn READ mirrorOn WRITE setMirrorOn NOTIFY mirrorOnChanged)
    Q_PROPERTY(bool castingOn READ castingOn WRITE setCasting NOTIFY castingOnChanged)
    Q_PROPERTY(QString audioMode READ audioMode WRITE setAudioMode NOTIFY audioModeChanged)
    Q_PROPERTY(bool clipboardSyncEnabled READ clipboardSyncEnabled WRITE setClipboardSyncEnabled NOTIFY clipboardSyncEnabledChanged)
    Q_PROPERTY(QString lastAction READ lastAction NOTIFY lastActionChanged)
    Q_PROPERTY(QString lastScreenshot READ lastScreenshot NOTIFY lastActionChanged)
    Q_PROPERTY(QString transferStatus READ transferStatus NOTIFY transferStatusChanged)
    Q_PROPERTY(int transferProgress READ transferProgress NOTIFY transferProgressChanged)
    Q_PROPERTY(QString transferFileName READ transferFileName NOTIFY transferFileNameChanged)
    Q_PROPERTY(qint64 transferBytes READ transferBytes NOTIFY transferBytesChanged)
    Q_PROPERTY(qint64 transferTotal READ transferTotal NOTIFY transferTotalChanged)

public:
    explicit ConnectionManager(QObject *parent = nullptr);
    ~ConnectionManager() override;

    QString state() const { return m_state; }
    QString transport() const { return m_transport; }
    QString mode() const { return m_mode; }
    QString deviceModel() const { return m_deviceModel; }
    QString deviceName() const { return m_deviceName; }
    QString deviceSerial() const { return m_serial; }
    bool isStreaming() const { return m_state == QLatin1String("streaming"); }
    bool isBusy() const { return m_state == QLatin1String("connecting"); }
    QString error() const { return m_error; }
    QString profile() const { return m_profile; }
    QVariantList profiles() const;
    int maxFps() const { return m_params.maxFps; }
    int bitRate() const { return m_params.bitRate; }
    int maxSize() const { return m_params.maxSize; }
    double fps() const { return m_fps; }
    int videoWidth() const { return m_videoW; }
    int videoHeight() const { return m_videoH; }
    bool usbAvailable() const { return m_usbAvailable; }
    bool wirelessAvailable() const { return m_wirelessAvailable; }
    QString wirelessHost() const { return m_wirelessHost; }
    QStringList deviceList() const { return m_deviceList; }
    bool sidebarCompact() const { return m_sidebarCompact; }
    Q_INVOKABLE void setSidebarCompact(bool compact);
    int sidebarWidth() const { return m_sidebarWidth; }
    Q_INVOKABLE void setSidebarWidth(int width);
    bool sideControlsVisible() const { return m_sideControlsVisible; }
    Q_INVOKABLE void setSideControlsVisible(bool visible);
    int batteryLevel() const { return m_batteryLevel; }
    int batteryTemperature() const { return m_batteryTemperature; }
    bool charging() const { return m_charging; }
    int volume() const { return m_volume; }
    int volumeMax() const { return m_volumeMax; }
    bool volumeLocked() const { return m_volumeLocked; }
    bool screenOn() const { return m_screenOn; }
    Q_INVOKABLE void setScreenOn(bool on);
    bool mirrorOn() const { return m_mirrorOn; }
    Q_INVOKABLE void setMirrorOn(bool on);
    bool castingOn() const { return m_castingOn; }
    Q_INVOKABLE void setCasting(bool on);
    Q_INVOKABLE void setBothDisplaysOn(bool on);
    QString audioMode() const { return m_audioMode; }
    void setAudioMode(const QString &mode);
    QString lastAction() const { return m_lastAction; }
    QString lastScreenshot() const { return m_lastScreenshot; }
    QString transferStatus() const { return m_transferStatus; }
    int transferProgress() const { return m_transferProgress; }
    QString transferFileName() const { return m_transferFileName; }
    qint64 transferBytes() const { return m_transferBytes; }
    qint64 transferTotal() const { return m_transferTotal; }

    Q_INVOKABLE void cancelTransfer();
    Q_INVOKABLE void sendFiles(const QVariantList &fileUrls);
    bool clipboardSyncEnabled() const { return m_clipboardSyncEnabled; }
    void setClipboardSyncEnabled(bool enabled);

    void setMode(const QString &mode);
    Q_INVOKABLE void setProfile(const QString &profile);

public slots:
    void refresh();
    void connectDevice();
    void disconnectDevice();
    void enableWireless();
    void connectToHost(const QString &hostPort);
    void setCustomSettings(int maxSize, int maxFps, int bitRate);

    void handleKey(int key, bool down, int modifiers);
    void handleAndroidKey(int keycode, bool down, int modifiers);
    void handleText(const QString &text);
    void handleTouch(int action, double x, double y, int buttons,
                     int actionButton, double pressure);
    void handleScroll(double x, double y, double h, double v, int buttons);
    void handleBack(bool down);
    void setDisplayPower(bool on);

    // KDE-Connect-style extras, implemented natively over the ADB channel.
    void refreshDeviceStatus();
    void refreshVolume();
    void setVolume(int value);
    void sendClipboard(const QString &text);
    void sendHostClipboard();
    void pullClipboard();
    void copyToHostClipboard(const QString &text);
    void sendFile(const QUrl &fileUrl);
    void takeScreenshot(const QUrl &fileUrl);
    void mediaAction(const QString &action);

signals:
    void stateChanged();
    void transportChanged();
    void modeChanged();
    void deviceChanged();
    void streamingChanged();
    void errorChanged();
    void profileChanged();
    void settingsChanged();
    void fpsChanged();
    void videoSizeChanged();
    void devicesChanged();
    void wirelessHostChanged();
    void sidebarCompactChanged();
    void sidebarWidthChanged();
    void sideControlsVisibleChanged();
    void frameReady(const QImage &image);
    void logMessage(const QString &message);
    void clipboardReceived(const QString &text);
    void deviceStatusChanged();
    void volumeChanged();
    void screenOnChanged();
    void mirrorOnChanged();
    void castingOnChanged();
    void audioModeChanged();
    void clipboardSyncEnabledChanged();
    void lastActionChanged();
    void transferStatusChanged();
    void transferProgressChanged();
    void transferFileNameChanged();
    void transferBytesChanged();
    void transferTotalChanged();

private slots:
    void onTrackOutput();

private:
    void startTrackProcess();
    void stopTrackProcess();
    void startSession(const QString &serial, bool isUsb);
    void stopSession(const QString &reason = QString());
    void setState(const QString &state, const QString &error = QString());
    void setTransport(const QString &transport);
    void updateDevices();
    void maybeAutoConnect();
    void evaluateTransportSwitch();
    void attemptWirelessConnect(const QString &hostPort, int attemptsLeft, bool quiet);
    QString pickSerial() const;
    static int androidKeycode(int qtKey);
    static int androidMeta(int qtModifiers);
    QString deviceIp(const QString &serial) const;
    void runAdb(const QStringList &args,
                std::function<void(bool, const QByteArray &, const QString &)> done);
    void setLastAction(const QString &message);

    QString m_state = QStringLiteral("disconnected");
    QString m_transport = QStringLiteral("none");
    QString m_mode = QStringLiteral("auto");
    QString m_deviceModel;
    QString m_deviceName;
    QString m_serial;
    QString m_error;
    QString m_wirelessHost;
    QString m_profile = QStringLiteral("balanced");
    ScrcpyServer::Params m_params;
    double m_fps = 0.0;
    int m_videoW = 0;
    int m_videoH = 0;
    bool m_usbAvailable = false;
    bool m_wirelessAvailable = false;
    QStringList m_deviceList;
    bool m_userDisconnected = false;
    bool m_sidebarCompact = false;
    int m_sidebarWidth = 320;
    bool m_sideControlsVisible = true;

    int m_batteryLevel = -1;
    int m_batteryTemperature = -1;
    bool m_charging = false;
    int m_volume = -1;
    int m_volumeMax = 15;
    bool m_volumeLocked = false;
    int m_volumeStepsRemaining = 0;
    bool m_volumeStepUp = true;
    bool m_screenOn = true;
    bool m_mirrorOn = true;
    bool m_castingOn = true;
    QString m_audioMode = QStringLiteral("phone");
    QString m_lastAction;
    QString m_lastScreenshot;
    bool m_clipboardSyncEnabled = false;
    QTimer m_clipboardSyncTimer;

    // File transfer state
    QString m_transferStatus = QStringLiteral("idle");
    int m_transferProgress = 0;
    QString m_transferFileName;
    qint64 m_transferBytes = 0;
    qint64 m_transferTotal = 0;
    QProcess *m_transferProcess = nullptr;
    QStringList m_transferQueue;
    int m_transferIndex = 0;

    ScrcpyServer m_server;
    VideoStream m_video;
    AudioStream m_audio;
    ControlChannel m_control;

    QProcess m_track;
    QTimer m_refreshDebounce;
    QTimer m_switchTimer;
    QTimer m_linkLossTimer;
    QTimer m_reconnectTimer;
    QTimer m_wirelessRetryTimer;
    QTimer m_trackRestart;
    QTimer m_statusTimer;
    bool m_switching = false;
    QTimer m_volumeStepTimer;
    QTimer m_volumeVerifyTimer;
    QTimer m_clipboardTimeout;
    QElapsedTimer m_connectingSince;
};
