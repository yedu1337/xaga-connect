#include "connectionmanager.h"

#include <QDebug>
#include <QThread>
#include <QVariantMap>
#include <QRegularExpression>
#include <QClipboard>
#include <QGuiApplication>
#include <QFile>
#include <QFileInfo>
#include <QDir>
#include <QStandardPaths>
#include <QSharedPointer>
#include <QDateTime>
#include <QUrl>

ConnectionManager::ConnectionManager(QObject *parent)
    : QObject(parent)
{
    const QualityProfile p = profileById(m_profile);
    m_params.maxSize = p.maxSize;
    m_params.maxFps = p.maxFps;
    m_params.bitRate = p.bitRate;
    m_params.codec = QStringLiteral("h264");
    m_params.audio = false;

    // Load persisted settings
    QSettings settings;
    m_mode = settings.value(QStringLiteral("connection/mode"), m_mode).toString();
    m_profile = settings.value(QStringLiteral("connection/profile"), m_profile).toString();
    const QualityProfile persisted = profileById(m_profile);
    m_params.maxSize = persisted.maxSize;
    m_params.maxFps = persisted.maxFps;
    m_params.bitRate = persisted.bitRate;
    m_sidebarCompact = settings.value(QStringLiteral("ui/sidebarCompact"), false).toBool();
    m_sideControlsVisible = settings.value(QStringLiteral("ui/sideControlsVisible"), true).toBool();

    connect(&m_video, &VideoStream::frameReady, this, &ConnectionManager::frameReady);
    connect(&m_video, &VideoStream::videoSizeChanged, this, [this](int w, int h) {
        m_videoW = w;
        m_videoH = h;
        emit videoSizeChanged();
    });
    connect(&m_video, &VideoStream::statsChanged, this, [this](double fps) {
        m_fps = fps;
        emit fpsChanged();
        qInfo() << "[stats] fps=" << fps;
    });
    connect(&m_video, &VideoStream::error, this, [this](const QString &msg) {
        setState(QStringLiteral("error"), msg);
    });

    connect(&m_server, &ScrcpyServer::logLine, this, [this](const QString &line) {
        if (line.contains(QLatin1String("ERROR"), Qt::CaseInsensitive)
                || line.contains(QLatin1String("WARN"), Qt::CaseInsensitive))
            emit logMessage(line);
    });

    m_refreshDebounce.setSingleShot(true);
    m_refreshDebounce.setInterval(250);
    connect(&m_refreshDebounce, &QTimer::timeout, this, &ConnectionManager::updateDevices);

    m_switchTimer.setSingleShot(true);
    connect(&m_switchTimer, &QTimer::timeout, this, [this] {
        if (m_state != QLatin1String("streaming"))
            return;
        const QString serial = pickSerial();
        if (serial.isEmpty())
            return;

        if (m_transport == QLatin1String("wireless") && m_usbAvailable
                && m_mode != QLatin1String("wireless")) {
            emit logMessage(QStringLiteral("USB available — switching from wireless to USB"));
            m_video.stop();
            m_control.close();
            m_server.stop();
            setTransport(QStringLiteral("none"));
            startSession(serial, true);
        } else if (m_transport == QLatin1String("usb") && !m_usbAvailable
                   && m_mode != QLatin1String("usb") && m_wirelessAvailable) {
            emit logMessage(QStringLiteral("USB lost — falling back to wireless"));
            m_video.stop();
            m_control.close();
            m_server.stop();
            setTransport(QStringLiteral("none"));
            startSession(serial, false);
        }
    });

    m_trackRestart.setSingleShot(true);
    m_trackRestart.setInterval(2000);
    connect(&m_trackRestart, &QTimer::timeout, this, &ConnectionManager::startTrackProcess);

    m_statusTimer.setInterval(30000);
    connect(&m_statusTimer, &QTimer::timeout, this, &ConnectionManager::refreshDeviceStatus);

    // Volume is changed by injecting the same key events the hardware buttons
    // produce. `cmd media_session volume --set` is refused for the shell uid on
    // hardened ROMs (verified on the target device), while key injection works.
    m_volumeStepTimer.setInterval(70);
    connect(&m_volumeStepTimer, &QTimer::timeout, this, [this] {
        if (m_volumeStepsRemaining <= 0) {
            m_volumeStepTimer.stop();
            m_volumeVerifyTimer.start();
            return;
        }
        const int key = m_volumeStepUp ? 24 : 25;   // VOLUME_UP / VOLUME_DOWN
        m_control.injectKey(key, true, 0);
        m_control.injectKey(key, false, 0);
        --m_volumeStepsRemaining;
    });

    m_volumeVerifyTimer.setSingleShot(true);
    m_volumeVerifyTimer.setInterval(450);
    connect(&m_volumeVerifyTimer, &QTimer::timeout, this, [this] {
        if (m_serial.isEmpty())
            return;
        const int expected = m_volume;
        runAdb({QStringLiteral("-s"), m_serial, QStringLiteral("shell"),
                QStringLiteral("cmd"), QStringLiteral("media_session"),
                QStringLiteral("volume"), QStringLiteral("--stream"),
                QStringLiteral("3"), QStringLiteral("--get")},
               [this, expected](bool ok, const QByteArray &out, const QString &) {
            if (!ok)
                return;
            static const QRegularExpression re(
                QStringLiteral("volume is (\\d+) in range \\[(\\d+)\\.\\.(\\d+)\\]"));
            const auto m = re.match(QString::fromUtf8(out));
            if (!m.hasMatch())
                return;

            const int actual = m.captured(1).toInt();
            m_volumeMax = qMax(1, m.captured(3).toInt());
            if (actual != expected) {
                m_volume = actual;
                m_volumeLocked = true;
                setLastAction(QStringLiteral(
                    "Volume did not change — media may be idle, or this ROM restricts it"));
            } else {
                m_volumeLocked = false;
            }
            emit volumeChanged();
        });
    });

    m_clipboardTimeout.setSingleShot(true);
    m_clipboardTimeout.setInterval(2200);
    connect(&m_clipboardTimeout, &QTimer::timeout, this, [this] {
        setLastAction(QStringLiteral(
            "No clipboard received — Android restricts clipboard reads for the shell user"));
    });

    connect(&m_control, &ControlChannel::clipboardReceived, this,
            [this](const QString &text) {
        m_clipboardTimeout.stop();
        qInfo() << "[clipboard] received" << text.left(60);
        emit clipboardReceived(text);
        setLastAction(QStringLiteral("Clipboard received from phone"));
    });
    connect(&m_control, &ControlChannel::disconnected, this, [this] {
        if (m_state == QLatin1String("streaming"))
            stopSession(QStringLiteral("Control channel closed by device"));
    });

    qInfo() << "[startup] adb=" << Adb::executable();
    startTrackProcess();
    updateDevices();
    qInfo() << "[startup] devices=" << m_deviceList << "usb=" << m_usbAvailable;
}

ConnectionManager::~ConnectionManager()
{
    stopTrackProcess();
    stopSession();
}

QVariantList ConnectionManager::profiles() const
{
    QVariantList list;
    for (const QualityProfile &p : qualityProfiles()) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), p.id);
        m.insert(QStringLiteral("name"), p.name);
        m.insert(QStringLiteral("description"), p.description);
        list.append(m);
    }
    return list;
}

void ConnectionManager::startTrackProcess()
{
    if (m_track.state() != QProcess::NotRunning)
        return;
    m_track.setProgram(Adb::executable());
    m_track.setArguments({QStringLiteral("track-devices"), QStringLiteral("-l")});
    m_track.start();
    if (!m_track.waitForStarted(3000)) {
        m_trackRestart.start();
        return;
    }
    connect(&m_track, &QProcess::readyReadStandardOutput,
            this, &ConnectionManager::onTrackOutput, Qt::UniqueConnection);
    connect(&m_track, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this](int, QProcess::ExitStatus) { m_trackRestart.start(); });
}

void ConnectionManager::stopTrackProcess()
{
    m_trackRestart.stop();
    if (m_track.state() != QProcess::NotRunning) {
        m_track.kill();
        m_track.waitForFinished(1000);
    }
}

void ConnectionManager::onTrackOutput()
{
    m_track.readAllStandardOutput();
    m_refreshDebounce.start();
}

void ConnectionManager::refresh()
{
    updateDevices();
}

void ConnectionManager::updateDevices()
{
    const QList<Adb::Device> devices = Adb::devices();
    bool usb = false;
    bool wireless = false;
    QStringList list;

    for (const Adb::Device &d : devices) {
        if (!d.isReady())
            continue;
        if (d.isUsb) {
            usb = true;
            list.append(QStringLiteral("usb|%1|%2").arg(d.model.isEmpty() ? d.serial : d.model,
                                                          d.serial));
        } else {
            wireless = true;
            list.append(QStringLiteral("wireless|%1|%2").arg(d.model.isEmpty() ? d.serial : d.model,
                                                              d.serial));
        }
    }

    const bool changed = (usb != m_usbAvailable) || (wireless != m_wirelessAvailable)
            || (list != m_deviceList);
    m_usbAvailable = usb;
    m_wirelessAvailable = wireless;
    m_deviceList = list;

    if (changed)
        emit devicesChanged();

    if (m_state == QLatin1String("streaming")) {
        evaluateTransportSwitch();
    } else if (m_state == QLatin1String("disconnected")) {
        maybeAutoConnect();
    }
}

QString ConnectionManager::pickSerial() const
{
    const QList<Adb::Device> devices = Adb::devices();
    QString usbSerial;
    QString wirelessSerial;
    for (const Adb::Device &d : devices) {
        if (!d.isReady())
            continue;
        if (d.isUsb && usbSerial.isEmpty())
            usbSerial = d.serial;
        else if (!d.isUsb && wirelessSerial.isEmpty())
            wirelessSerial = d.serial;
    }

    if (m_mode == QLatin1String("usb"))
        return usbSerial;
    if (m_mode == QLatin1String("wireless"))
        return wirelessSerial;
    return !usbSerial.isEmpty() ? usbSerial : wirelessSerial;
}

void ConnectionManager::maybeAutoConnect()
{
    if (m_mode == QLatin1String("usb") && !m_usbAvailable)
        return;
    if (m_mode == QLatin1String("wireless") && !m_wirelessAvailable)
        return;
    if (m_userDisconnected)
        return;

    const QString serial = pickSerial();
    if (serial.isEmpty())
        return;

    const bool isUsb = Adb::findDevice(serial).isUsb;
    startSession(serial, isUsb);
}

void ConnectionManager::evaluateTransportSwitch()
{
    if (m_state != QLatin1String("streaming") || m_switchTimer.isActive())
        return;

    if (m_transport == QLatin1String("wireless") && m_usbAvailable
            && m_mode != QLatin1String("wireless")) {
        m_switchTimer.start(1200);
        return;
    }

    if (m_transport == QLatin1String("usb") && !m_usbAvailable) {
        if (m_mode != QLatin1String("usb") && m_wirelessAvailable)
            m_switchTimer.start(700);
        else
            stopSession(QStringLiteral("USB connection lost"));
    }
}

void ConnectionManager::connectDevice()
{
    m_userDisconnected = false;
    m_error.clear();
    emit errorChanged();

    const QString serial = pickSerial();
    if (serial.isEmpty()) {
        setState(QStringLiteral("disconnected"),
                 QStringLiteral("No device available. Connect over USB or enable wireless."));
        return;
    }
    startSession(serial, Adb::findDevice(serial).isUsb);
}

void ConnectionManager::disconnectDevice()
{
    m_userDisconnected = true;
    stopSession();
}

void ConnectionManager::startSession(const QString &serial, bool isUsb)
{
    if (serial.isEmpty())
        return;

    m_video.stop();
    m_audio.stop();
    m_control.close();
    m_server.stop();

    m_serial = serial;
    const Adb::Device d = Adb::findDevice(serial);
    m_deviceModel = d.model.isEmpty() ? QStringLiteral("Android device") : d.model;
    m_deviceName = m_deviceModel;
    emit deviceChanged();

    // Keep audio capture alive for the whole connection. Switching modes now
    // only mutes/unmutes the PCM locally; restarting the scrcpy server used to
    // tear down Android's capture session and mute existing media players.
    m_params.audio = true;
    // "playback" + audio_dup keeps the app playing on the phone while we also
    // receive a copy for the laptop. "output" would silence the phone speaker.
    m_params.audioSource = QStringLiteral("playback");
    m_params.audioDup = true;

    setState(QStringLiteral("connecting"));
    m_connectingSince.start();

    // Async: connect to the server's ready/failed signals before starting.
    // Use Qt::UniqueConnection to avoid duplicate connections on reconnect.
    disconnect(&m_server, &ScrcpyServer::ready, this, nullptr);
    disconnect(&m_server, &ScrcpyServer::failed, this, nullptr);

    connect(&m_server, &ScrcpyServer::ready, this, [this, isUsb]() {
        const int videoFd = m_server.takeVideoFd();
        const int controlFd = m_server.takeControlFd();
        if (videoFd < 0 || controlFd < 0) {
            m_server.stop();
            setState(QStringLiteral("error"), QStringLiteral("Server sockets unavailable"));
            return;
        }

        m_control.setFd(controlFd);
        m_video.start(videoFd, m_server.codecId());

        // Audio is always captured; AudioStream decides whether to play it.
        const int audioFd = m_server.takeAudioFd();
        if (audioFd >= 0) {
            m_audio.start(audioFd, m_audioMode == QLatin1String("laptop"));
        }

        setTransport(isUsb ? QStringLiteral("usb") : QStringLiteral("wireless"));
        setState(QStringLiteral("streaming"));

        refreshDeviceStatus();
        refreshVolume();
        m_statusTimer.start();

        if (qEnvironmentVariableIsSet("XAGA_SELFTEST")) {
            // Diagnostic: KEYCODE_WAKEUP exercises the control channel end to end.
            m_control.injectKey(224, true, 0);
            m_control.injectKey(224, false, 0);
            setVolume(5);
            sendClipboard(QStringLiteral("xaga-clipboard-selftest"));
            takeScreenshot(QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::TempLocation) + QStringLiteral("/xaga-shot.png")));
            sendFile(QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::TempLocation) + QStringLiteral("/xaga-send-test.txt")));
            QTimer::singleShot(2500, this, &ConnectionManager::pullClipboard);
            qInfo() << "[selftest] key + volume + clipboard + screenshot";
        }
    }, Qt::QueuedConnection);

    connect(&m_server, &ScrcpyServer::failed, this, [this](const QString &err) {
        m_server.stop();
        setState(QStringLiteral("error"), err);
    }, Qt::QueuedConnection);

    m_server.start(serial, m_params);
}

void ConnectionManager::stopSession(const QString &reason)
{
    // If this app turned the phone display off, restore it before the control
    // socket goes away. scrcpy's own CleanUp uses SurfaceControl, which hardened
    // ROMs may ignore (verified on Android 17 / Infinity-X), leaving the phone
    // dark after a normal disconnect or app exit.
    if (m_control.isOpen() && !m_screenOn) {
        m_control.injectKey(224, true, 0);   // KEYCODE_WAKEUP
        m_control.injectKey(224, false, 0);
    }

    m_statusTimer.stop();
    m_volumeStepTimer.stop();
    m_volumeVerifyTimer.stop();
    m_clipboardSyncTimer.stop();

    m_video.stop();
    m_audio.stop();
    m_control.close();
    m_server.stop();

    m_fps = 0.0;
    emit fpsChanged();
    m_videoW = m_videoH = 0;
    emit videoSizeChanged();

    m_batteryLevel = -1;
    m_batteryTemperature = -1;
    m_charging = false;
    m_volume = -1;
    m_volumeLocked = false;
    m_screenOn = true;
    m_mirrorOn = true;
    m_castingOn = true;
    m_video.setPaused(false);
    emit deviceStatusChanged();
    emit screenOnChanged();
    emit mirrorOnChanged();
    emit castingOnChanged();
    emit volumeChanged();

    setTransport(QStringLiteral("none"));
    if (!reason.isEmpty())
        setState(QStringLiteral("error"), reason);
    else
        setState(QStringLiteral("disconnected"));
}

void ConnectionManager::setState(const QString &state, const QString &error)
{
    const bool wasStreaming = (m_state == QLatin1String("streaming"));
    m_state = state;
    m_error = error;
    qInfo() << "[state]" << state << (error.isEmpty() ? "" : error);
    emit stateChanged();
    emit errorChanged();
    if (wasStreaming != (state == QLatin1String("streaming")))
        emit streamingChanged();
}

void ConnectionManager::setTransport(const QString &transport)
{
    if (m_transport == transport)
        return;
    m_transport = transport;
    emit transportChanged();
}

void ConnectionManager::setSidebarCompact(bool compact)
{
    if (m_sidebarCompact == compact)
        return;
    m_sidebarCompact = compact;
    emit sidebarCompactChanged();
    QSettings().setValue(QStringLiteral("ui/sidebarCompact"), m_sidebarCompact);
}

void ConnectionManager::setSideControlsVisible(bool visible)
{
    if (m_sideControlsVisible == visible)
        return;
    m_sideControlsVisible = visible;
    emit sideControlsVisibleChanged();
    QSettings().setValue(QStringLiteral("ui/sideControlsVisible"), m_sideControlsVisible);
}

void ConnectionManager::setMode(const QString &mode)
{
    if (mode != QLatin1String("auto") && mode != QLatin1String("usb")
            && mode != QLatin1String("wireless"))
        return;
    if (m_mode == mode)
        return;
    m_mode = mode;
    emit modeChanged();
    QSettings().setValue(QStringLiteral("connection/mode"), m_mode);
    if (m_state == QLatin1String("streaming"))
        evaluateTransportSwitch();
    else if (m_state == QLatin1String("disconnected"))
        maybeAutoConnect();
}

void ConnectionManager::setProfile(const QString &profile)
{
    if (m_profile == profile)
        return;
    const QualityProfile p = profileById(profile);
    m_profile = p.id;
    m_params.maxSize = p.maxSize;
    m_params.maxFps = p.maxFps;
    m_params.bitRate = p.bitRate;
    emit profileChanged();
    emit settingsChanged();
    QSettings().setValue(QStringLiteral("connection/profile"), m_profile);

    // The selected profile is passed to the scrcpy server at startup, so an
    // active session must be recreated for the new size/fps/bitrate to apply.
    if (m_state == QLatin1String("streaming")) {
        const QString serial = m_serial;
        const bool isUsb = (m_transport == QLatin1String("usb"));
        m_userDisconnected = false;
        startSession(serial, isUsb);
    }
}

void ConnectionManager::setCustomSettings(int maxSize, int maxFps, int bitRate)
{
    m_profile = QStringLiteral("custom");
    m_params.maxSize = maxSize;
    m_params.maxFps = maxFps;
    m_params.bitRate = bitRate;
    emit profileChanged();
    emit settingsChanged();
}

void ConnectionManager::enableWireless()
{
    const QList<Adb::Device> devices = Adb::devices();
    QString usbSerial;
    for (const Adb::Device &d : devices) {
        if (d.isReady() && d.isUsb) {
            usbSerial = d.serial;
            break;
        }
    }
    if (usbSerial.isEmpty()) {
        setState(QStringLiteral("disconnected"),
                 QStringLiteral("Connect the phone over USB first to enable wireless ADB."));
        return;
    }

    QString err;
    if (!Adb::enableTcpip(usbSerial, 5555, &err)) {
        setState(QStringLiteral("error"), QStringLiteral("adb tcpip failed: %1").arg(err));
        return;
    }

    QThread::msleep(1500);
    const QString ip = deviceIp(usbSerial);
    if (ip.isEmpty()) {
        setState(QStringLiteral("error"), QStringLiteral("Could not determine the phone's Wi-Fi IP"));
        return;
    }

    if (!Adb::connectTcp(ip + QStringLiteral(":5555"), &err)) {
        setState(QStringLiteral("error"), QStringLiteral("adb connect failed: %1").arg(err));
        return;
    }

    emit logMessage(QStringLiteral("Wireless ADB enabled at %1:5555").arg(ip));
    updateDevices();
}

void ConnectionManager::connectToHost(const QString &hostPort)
{
    QString err;
    if (!Adb::connectTcp(hostPort, &err)) {
        setState(QStringLiteral("error"), QStringLiteral("Could not connect to %1: %2")
                                             .arg(hostPort, err));
        return;
    }
    m_userDisconnected = false;
    updateDevices();
}

QString ConnectionManager::deviceIp(const QString &serial) const
{
    QString out;
    QString err;
    if (!Adb::shell(serial, QStringLiteral("ip -4 addr show wlan0"), &out, &err))
        return QString();

    static const QRegularExpression re(QStringLiteral("inet\\s+(\\d+\\.\\d+\\.\\d+\\.\\d+)"));
    const auto m = re.match(out);
    return m.hasMatch() ? m.captured(1) : QString();
}

int ConnectionManager::androidKeycode(int qtKey)
{
    switch (qtKey) {
    // Navigation
    case Qt::Key_Backspace: return 67;   // KEYCODE_DEL
    case Qt::Key_Delete:    return 112;  // KEYCODE_FORWARD_DEL
    case Qt::Key_Return:
    case Qt::Key_Enter:     return 66;   // KEYCODE_ENTER
    case Qt::Key_Tab:       return 61;   // KEYCODE_TAB
    case Qt::Key_Escape:    return 4;    // KEYCODE_BACK
    case Qt::Key_Home:      return 3;    // KEYCODE_HOME
    case Qt::Key_End:       return 123;  // KEYCODE_MOVE_END
    case Qt::Key_Menu:      return 82;   // KEYCODE_MENU
    case Qt::Key_Up:        return 19;
    case Qt::Key_Down:      return 20;
    case Qt::Key_Left:      return 21;
    case Qt::Key_Right:     return 22;
    case Qt::Key_PageUp:    return 92;
    case Qt::Key_PageDown:  return 93;
    case Qt::Key_Space:     return 62;
    case Qt::Key_Insert:    return 133;  // KEYCODE_INSERT

    // Modifiers
    case Qt::Key_Shift:     return 59;   // KEYCODE_SHIFT_LEFT
    case Qt::Key_Control:   return 113;  // KEYCODE_CTRL_LEFT
    case Qt::Key_Alt:       return 57;   // KEYCODE_ALT_LEFT
    case Qt::Key_AltGr:     return 6;    // KEYCODE_ALT_RIGHT
    case Qt::Key_Meta:      return 117;  // KEYCODE_META_LEFT

    // Function keys
    case Qt::Key_F1:        return 131;  // KEYCODE_F1
    case Qt::Key_F2:        return 132;
    case Qt::Key_F3:        return 133;
    case Qt::Key_F4:        return 134;
    case Qt::Key_F5:        return 135;
    case Qt::Key_F6:        return 136;
    case Qt::Key_F7:        return 137;
    case Qt::Key_F8:        return 138;
    case Qt::Key_F9:        return 139;
    case Qt::Key_F10:       return 140;
    case Qt::Key_F11:       return 141;
    case Qt::Key_F12:       return 142;

    // Special characters
    case Qt::Key_CapsLock:  return 115;  // KEYCODE_CAPS_LOCK
    case Qt::Key_NumLock:   return 143;  // KEYCODE_NUM_LOCK
    case Qt::Key_ScrollLock: return 144; // KEYCODE_SCROLL_LOCK
    case Qt::Key_Print:     return 120;  // KEYCODE_SYSRQ
    case Qt::Key_Pause:     return 121;  // KEYCODE_BREAK

    // Media keys
    case Qt::Key_MediaPlay:  return 85;  // KEYCODE_MEDIA_PLAY_PAUSE
    case Qt::Key_MediaStop:  return 86;  // KEYCODE_MEDIA_STOP
    case Qt::Key_MediaNext:  return 87;  // KEYCODE_MEDIA_NEXT
    case Qt::Key_MediaPrevious: return 88; // KEYCODE_MEDIA_PREVIOUS
    case Qt::Key_MediaTogglePlayPause: return 85;
    case Qt::Key_VolumeUp:  return 24;   // KEYCODE_VOLUME_UP
    case Qt::Key_VolumeDown: return 25;  // KEYCODE_VOLUME_DOWN
    case Qt::Key_VolumeMute: return 164; // KEYCODE_MUTE

    // Punctuation
    case Qt::Key_Comma:     return 55;
    case Qt::Key_Period:    return 56;
    case Qt::Key_Slash:     return 76;
    case Qt::Key_Semicolon: return 74;
    case Qt::Key_Apostrophe: return 75;
    case Qt::Key_BracketLeft: return 71;
    case Qt::Key_BracketRight: return 72;
    case Qt::Key_Backslash: return 73;
    case Qt::Key_Minus:     return 69;
    case Qt::Key_Equal:     return 70;
    case Qt::Key_Plus:      return 146;  // KEYCODE_PLUS
    case Qt::Key_Asterisk:  return 17;   // KEYCODE_STAR

    default: break;
    }

    if (qtKey >= Qt::Key_A && qtKey <= Qt::Key_Z)
        return 29 + (qtKey - Qt::Key_A);
    if (qtKey >= Qt::Key_0 && qtKey <= Qt::Key_9)
        return 7 + (qtKey - Qt::Key_0);

    return 0;
}

int ConnectionManager::androidMeta(int qtModifiers)
{
    int meta = 0;
    if (qtModifiers & Qt::ShiftModifier)   meta |= 0x1;
    if (qtModifiers & Qt::AltModifier)     meta |= 0x2;
    if (qtModifiers & Qt::ControlModifier) meta |= 0x1000;
    if (qtModifiers & Qt::MetaModifier)    meta |= 0x10000;
    return meta;
}

void ConnectionManager::handleKey(int key, bool down, int modifiers)
{
    // Keyboard shortcut: Ctrl+Shift+S toggles phone screen
    if (down && (modifiers & Qt::ControlModifier) && (modifiers & Qt::ShiftModifier)
            && key == Qt::Key_S) {
        setScreenOn(!m_screenOn);
        return;
    }

    const int code = androidKeycode(key);
    if (!code)
        return;
    m_control.injectKey(code, down, androidMeta(modifiers));
}

void ConnectionManager::handleAndroidKey(int keycode, bool down, int modifiers)
{
    if (!m_control.isOpen())
        return;
    m_control.injectKey(keycode, down, androidMeta(modifiers));
}

void ConnectionManager::handleText(const QString &text)
{
    m_control.injectText(text);
}

void ConnectionManager::handleTouch(int action, double x, double y, int buttons,
                                    int actionButton, double pressure)
{
    if (m_videoW <= 0 || m_videoH <= 0)
        return;
    m_control.injectTouch(action, quint64(-1), int(x), int(y),
                          m_videoW, m_videoH, pressure, actionButton, buttons);
}

void ConnectionManager::handleScroll(double x, double y, double h, double v, int buttons)
{
    if (m_videoW <= 0 || m_videoH <= 0)
        return;
    m_control.injectScroll(int(x), int(y), m_videoW, m_videoH, h, v, buttons);
}

void ConnectionManager::handleBack(bool down)
{
    m_control.backOrScreenOn(down);
}

void ConnectionManager::setAudioMode(const QString &mode)
{
    if (mode != QLatin1String("laptop") && mode != QLatin1String("phone"))
        return;
    if (m_audioMode == mode)
        return;

    m_audioMode = mode;
    emit audioModeChanged();

    // No session restart: the PCM socket stays open and AudioStream just
    // mutes or unmutes the laptop output.
    m_audio.setPlaybackEnabled(mode == QLatin1String("laptop"));
}

void ConnectionManager::setScreenOn(bool on)
{
    if (m_serial.isEmpty()) {
        setLastAction(QStringLiteral("Not connected"));
        return;
    }

    qInfo() << "[screen] setScreenOn" << on << "from" << m_screenOn;
    m_screenOn = on;
    emit screenOnChanged();

    // Keep the stock scrcpy message for ROMs that honour it. On the test ROM
    // it only logs success, so also use the display manager's own power-off:
    // that switches the physical panel while the scrcpy virtual display keeps
    // rendering, which is exactly "phone off, laptop stays on".
    m_control.setDisplayPower(on);

    if (on) {
        // A panel power-reset only takes effect once PowerManager is awake.
        runAdb({QStringLiteral("-s"), m_serial, QStringLiteral("shell"),
                QStringLiteral("input"), QStringLiteral("keyevent"), QStringLiteral("224")},
               [this](bool, const QByteArray &, const QString &) {
            runAdb({QStringLiteral("-s"), m_serial, QStringLiteral("shell"),
                    QStringLiteral("cmd"), QStringLiteral("display"),
                    QStringLiteral("power-reset"), QStringLiteral("0")},
                 [](bool, const QByteArray &, const QString &) {});
        });
    } else {
        runAdb({QStringLiteral("-s"), m_serial, QStringLiteral("shell"),
                QStringLiteral("cmd"), QStringLiteral("display"),
                QStringLiteral("power-off"), QStringLiteral("0")},
               [](bool, const QByteArray &, const QString &) {});
    }

    setLastAction(on ? QStringLiteral("Phone screen turned ON")
                     : QStringLiteral("Phone screen turned OFF"));
}

void ConnectionManager::setBothDisplaysOn(bool on)
{
    if (!m_control.isOpen()) {
        setLastAction(QStringLiteral("Not connected"));
        return;
    }

    if (on) {
        setScreenOn(true);
        setCasting(true);
        setMirrorOn(true);
        setLastAction(QStringLiteral("Both displays turned ON"));
    } else {
        // Power down just the physical panel and hide the laptop mirror.
        // Android stays awake, so the scrcpy link is never torn down and the
        // same button can always restore both displays instantly.
        setScreenOn(false);
        setMirrorOn(false);
        setLastAction(QStringLiteral("Both displays turned OFF"));
    }
}

void ConnectionManager::setCasting(bool on)
{
    if (!isStreaming() || m_castingOn == on)
        return;

    qInfo() << "[casting] setCasting" << on;
    m_castingOn = on;
    m_video.setPaused(!on);
    emit castingOnChanged();
    setLastAction(on ? QStringLiteral("Casting resumed")
                     : QStringLiteral("Casting paused — nothing shown on laptop"));
}

void ConnectionManager::setDisplayPower(bool on)
{
    setScreenOn(on);
}

void ConnectionManager::setMirrorOn(bool on)
{
    if (m_mirrorOn == on)
        return;
    m_mirrorOn = on;
    emit mirrorOnChanged();
    setLastAction(on ? QStringLiteral("Laptop mirror shown")
                     : QStringLiteral("Laptop mirror hidden"));
}

void ConnectionManager::setClipboardSyncEnabled(bool enabled)
{
    if (m_clipboardSyncEnabled == enabled)
        return;

    m_clipboardSyncEnabled = enabled;
    emit clipboardSyncEnabledChanged();

    if (enabled) {
        // Poll the phone clipboard every 5 seconds
        m_clipboardSyncTimer.setInterval(5000);
        m_clipboardSyncTimer.setSingleShot(false);
        connect(&m_clipboardSyncTimer, &QTimer::timeout, this, &ConnectionManager::pullClipboard);
        m_clipboardSyncTimer.start();
        // Immediate first pull
        QTimer::singleShot(100, this, &ConnectionManager::pullClipboard);
    } else {
        m_clipboardSyncTimer.stop();
        disconnect(&m_clipboardSyncTimer, &QTimer::timeout, this, &ConnectionManager::pullClipboard);
    }
}

// ---------------------------------------------------------------------------
// KDE-Connect-style extras
// ---------------------------------------------------------------------------

void ConnectionManager::setLastAction(const QString &message)
{
    m_lastAction = message;
    emit lastActionChanged();
}

void ConnectionManager::runAdb(
        const QStringList &args,
        std::function<void(bool, const QByteArray &, const QString &)> done)
{
    auto *process = new QProcess(this);
    process->setProgram(Adb::executable());
    process->setArguments(args);

    auto finished = QSharedPointer<bool>::create(false);

    connect(process, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [process, finished, done](int code, QProcess::ExitStatus status) {
        if (*finished)
            return;
        *finished = true;
        const QByteArray out = process->readAllStandardOutput();
        const QString err = QString::fromUtf8(process->readAllStandardError()).trimmed();
        done(status == QProcess::NormalExit && code == 0, out, err);
        process->deleteLater();
    });

    connect(process, &QProcess::errorOccurred, this,
            [process, finished, done](QProcess::ProcessError error) {
        if (*finished)
            return;
        if (error != QProcess::FailedToStart)
            return;
        *finished = true;
        done(false, QByteArray(),
             QStringLiteral("Could not start %1").arg(Adb::executable()));
        process->deleteLater();
    });

    process->start();
}

void ConnectionManager::refreshDeviceStatus()
{
    if (m_serial.isEmpty())
        return;

    runAdb({QStringLiteral("-s"), m_serial, QStringLiteral("shell"),
            QStringLiteral("dumpsys"), QStringLiteral("battery")},
           [this](bool ok, const QByteArray &out, const QString &) {
        if (!ok)
            return;

        const QString text = QString::fromUtf8(out);
        auto number = [&text](const QString &key) {
            static const QString pattern = QStringLiteral(":\\s*(-?\\d+)");
            const QRegularExpression re(key + pattern);
            const auto m = re.match(text);
            return m.hasMatch() ? m.captured(1).toInt() : -1;
        };

        m_batteryLevel = number(QStringLiteral("level"));
        m_batteryTemperature = number(QStringLiteral("temperature"));
        m_charging = text.contains(QStringLiteral("AC powered: true"))
                  || text.contains(QStringLiteral("USB powered: true"))
                  || text.contains(QStringLiteral("Wireless powered: true"));
        emit deviceStatusChanged();
    });

    // The panel can sleep by itself, be woken physically, or be powered down
    // with `cmd display power-off` while Android stays awake. The Built-in
    // Screen device state reflects the physical panel in all three cases;
    // mScreenState only reflects PowerManager and misses the panel-only path.
    runAdb({QStringLiteral("-s"), m_serial, QStringLiteral("shell"),
            QStringLiteral("dumpsys"), QStringLiteral("display")},
           [this](bool ok, const QByteArray &out, const QString &) {
        if (!ok)
            return;
        static const QRegularExpression re(
            QStringLiteral("DisplayDeviceInfo\\{\"Built-in Screen\".*state (ON|OFF)"));
        const auto m = re.match(QString::fromUtf8(out));
        if (!m.hasMatch())
            return;
        const bool on = m.captured(1) == QLatin1String("ON");
        if (m_screenOn == on)
            return;
        qInfo() << "[screen] synced from device to" << on;
        m_screenOn = on;
        emit screenOnChanged();
    });
}

void ConnectionManager::refreshVolume()
{
    if (m_serial.isEmpty())
        return;

    runAdb({QStringLiteral("-s"), m_serial, QStringLiteral("shell"),
            QStringLiteral("cmd"), QStringLiteral("media_session"),
            QStringLiteral("volume"), QStringLiteral("--stream"),
            QStringLiteral("3"), QStringLiteral("--get")},
           [this](bool ok, const QByteArray &out, const QString &) {
        if (!ok)
            return;

        const QString text = QString::fromUtf8(out);
        static const QRegularExpression re(
            QStringLiteral("volume is (\\d+) in range \\[(\\d+)\\.\\.(\\d+)\\]"));
        const auto m = re.match(text);
        if (!m.hasMatch())
            return;

        m_volume = m.captured(1).toInt();
        m_volumeMax = qMax(1, m.captured(3).toInt());
        emit volumeChanged();
    });
}

void ConnectionManager::setVolume(int value)
{
    const int target = qBound(0, value, qMax(1, m_volumeMax));
    if (target == m_volume)
        return;

    const int delta = target - m_volume;
    m_volume = target;                  // optimistic; corrected after verification
    m_volumeStepsRemaining = qAbs(delta);
    m_volumeStepUp = delta > 0;
    m_volumeStepTimer.start();
    emit volumeChanged();
}

void ConnectionManager::sendClipboard(const QString &text)
{
    if (text.isEmpty()) {
        setLastAction(QStringLiteral("Host clipboard is empty"));
        return;
    }
    m_control.setClipboard(text, false);
    setLastAction(QStringLiteral("Clipboard sent to phone"));
}

void ConnectionManager::sendHostClipboard()
{
    sendClipboard(QGuiApplication::clipboard()->text());
}

void ConnectionManager::pullClipboard()
{
    if (!m_control.isOpen()) {
        setLastAction(QStringLiteral("Not connected"));
        return;
    }
    m_control.requestClipboard();
    m_clipboardTimeout.start();
    setLastAction(QStringLiteral("Requested clipboard from phone…"));
}

void ConnectionManager::copyToHostClipboard(const QString &text)
{
    QGuiApplication::clipboard()->setText(text);
    setLastAction(QStringLiteral("Copied to host clipboard"));
}

void ConnectionManager::cancelTransfer()
{
    // Mark cancelled before killing so the finished/error handlers cannot
    // overwrite the status or start the next queued file.
    m_transferStatus = QStringLiteral("cancelled");
    if (m_transferProcess && m_transferProcess->state() != QProcess::NotRunning) {
        m_transferProcess->kill();
        m_transferProcess->waitForFinished(3000);
    }
    m_transferProcess = nullptr;
    m_transferQueue.clear();
    m_transferIndex = 0;
    m_transferStatus = QStringLiteral("cancelled");
    m_transferProgress = 0;
    m_transferFileName.clear();
    m_transferBytes = 0;
    m_transferTotal = 0;
    emit transferStatusChanged();
    emit transferProgressChanged();
    emit transferFileNameChanged();
    emit transferBytesChanged();
    emit transferTotalChanged();
    setLastAction(QStringLiteral("Transfer cancelled"));
}

void ConnectionManager::sendFiles(const QVariantList &fileUrls)
{
    m_transferQueue.clear();
    for (const QVariant &v : fileUrls) {
        const QString path = v.toUrl().toLocalFile();
        if (!path.isEmpty())
            m_transferQueue.append(path);
    }
    if (m_transferQueue.isEmpty()) {
        setLastAction(QStringLiteral("No files to transfer"));
        return;
    }
    m_transferIndex = 0;
    sendFile(QUrl::fromLocalFile(m_transferQueue.first()));
}

void ConnectionManager::sendFile(const QUrl &fileUrl)
{
    const QString path = fileUrl.toLocalFile();
    if (path.isEmpty())
        return;

    const QFileInfo info(path);
    if (!info.exists() || !info.isFile()) {
        setLastAction(QStringLiteral("File not found"));
        return;
    }
    if (m_serial.isEmpty()) {
        setLastAction(QStringLiteral("No device connected"));
        return;
    }

    QString name = info.fileName();
    name.replace(QLatin1Char('/'), QLatin1Char('_'));

    // Set up transfer state
    m_transferFileName = name;
    m_transferTotal = info.size();
    m_transferBytes = 0;
    m_transferProgress = 0;
    m_transferStatus = QStringLiteral("transferring");
    emit transferFileNameChanged();
    emit transferTotalChanged();
    emit transferBytesChanged();
    emit transferProgressChanged();
    emit transferStatusChanged();

    setLastAction(QStringLiteral("Sending %1…").arg(name));

    // Clean up previous process
    if (m_transferProcess) {
        m_transferProcess->kill();
        m_transferProcess->deleteLater();
        m_transferProcess = nullptr;
    }

    m_transferProcess = new QProcess(this);
    m_transferProcess->setProgram(Adb::executable());
    m_transferProcess->setArguments({QStringLiteral("-s"), m_serial, QStringLiteral("push"),
                                    path, QStringLiteral("/sdcard/Download/") + name});

    // Track progress via readyReadStandardOutput
    connect(m_transferProcess, &QProcess::readyReadStandardOutput, this, [this]() {
        if (!m_transferProcess)
            return;
        const QString out = QString::fromUtf8(m_transferProcess->readAllStandardOutput());
        // Parse adb push output: "filename: 1 file pushed, 0 skipped. X.X MB/s (N bytes in T.TTs)"
        // or partial progress lines
        static const QRegularExpression reBytes(QStringLiteral("(\\d+)\\s+bytes"));
        const auto m = reBytes.match(out);
        if (m.hasMatch()) {
            m_transferBytes = m.captured(1).toLongLong();
            if (m_transferTotal > 0) {
                m_transferProgress = qMin(100, static_cast<int>((m_transferBytes * 100) / m_transferTotal));
                emit transferProgressChanged();
                emit transferBytesChanged();
            }
        }
    });

    connect(m_transferProcess, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this, name](int code, QProcess::ExitStatus status) {
        if (m_transferStatus == QLatin1String("cancelled"))
            return;
        if (status == QProcess::NormalExit && code == 0) {
            m_transferProgress = 100;
            m_transferBytes = m_transferTotal;
            m_transferStatus = QStringLiteral("completed");
            setLastAction(QStringLiteral("Sent %1 to Download").arg(name));
        } else {
            m_transferStatus = QStringLiteral("failed");
            setLastAction(QStringLiteral("Send failed"));
        }
        emit transferProgressChanged();
        emit transferBytesChanged();
        emit transferStatusChanged();

        if (m_transferProcess) {
            m_transferProcess->deleteLater();
            m_transferProcess = nullptr;
        }

        // Process next file in queue
        m_transferIndex++;
        if (m_transferIndex < m_transferQueue.size()) {
            QTimer::singleShot(100, this, [this]() {
                if (m_transferIndex >= m_transferQueue.size() ||
                        m_transferStatus == QLatin1String("cancelled"))
                    return;
                sendFile(QUrl::fromLocalFile(m_transferQueue.at(m_transferIndex)));
            });
        } else {
            m_transferQueue.clear();
            m_transferIndex = 0;
        }
    });

    connect(m_transferProcess, &QProcess::errorOccurred, this,
            [this](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart ||
                m_transferStatus == QLatin1String("cancelled"))
            return;
        m_transferStatus = QStringLiteral("failed");
        m_transferProgress = 0;
        setLastAction(QStringLiteral("Transfer failed: adb not found"));
        emit transferStatusChanged();
        emit transferProgressChanged();
        if (m_transferProcess) {
            m_transferProcess->deleteLater();
            m_transferProcess = nullptr;
        }
    });

    m_transferProcess->start();
}

void ConnectionManager::takeScreenshot(const QUrl &fileUrl)
{
    if (m_serial.isEmpty()) {
        setLastAction(QStringLiteral("No device connected"));
        return;
    }

    QString path = fileUrl.toLocalFile();
    if (path.isEmpty()) {
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
        path = QDir(dir).filePath(
            QStringLiteral("xaga-%1.png")
                .arg(QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss"))));
    }

    setLastAction(QStringLiteral("Capturing screenshot…"));

    auto *process = new QProcess(this);
    process->setProgram(Adb::executable());
    process->setArguments({QStringLiteral("-s"), m_serial, QStringLiteral("exec-out"),
                           QStringLiteral("screencap"), QStringLiteral("-p")});

    auto finished = QSharedPointer<bool>::create(false);
    connect(process, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this, process, finished, path](int code, QProcess::ExitStatus status) {
        if (*finished)
            return;
        *finished = true;

        const QByteArray png = process->readAllStandardOutput();
        if (status != QProcess::NormalExit || code != 0 || png.isEmpty()) {
            setLastAction(QStringLiteral("Screenshot failed"));
        } else {
            QFile file(path);
            if (file.open(QIODevice::WriteOnly) && file.write(png) == png.size()) {
                m_lastScreenshot = QUrl::fromLocalFile(path).toString();
                setLastAction(QStringLiteral("Screenshot saved to %1").arg(path));
            } else
                setLastAction(QStringLiteral("Could not write %1").arg(path));
        }
        process->deleteLater();
    });
    connect(process, &QProcess::errorOccurred, this,
            [this, process, finished](QProcess::ProcessError error) {
        if (*finished || error != QProcess::FailedToStart)
            return;
        *finished = true;
        setLastAction(QStringLiteral("Screenshot failed: adb not found"));
        process->deleteLater();
    });

    process->start();
}

void ConnectionManager::mediaAction(const QString &action)
{
    int keycode = 0;
    if (action == QLatin1String("playpause"))
        keycode = 85;   // KEYCODE_MEDIA_PLAY_PAUSE
    else if (action == QLatin1String("next"))
        keycode = 87;   // KEYCODE_MEDIA_NEXT
    else if (action == QLatin1String("prev"))
        keycode = 88;   // KEYCODE_MEDIA_PREVIOUS
    else if (action == QLatin1String("stop"))
        keycode = 86;   // KEYCODE_MEDIA_STOP

    if (!keycode)
        return;

    m_control.injectKey(keycode, true, 0);
    m_control.injectKey(keycode, false, 0);
}
