#pragma once

#include <QString>
#include <QList>

/**
 * Streaming quality presets. These map directly onto scrcpy server encoder
 * parameters; they are real settings, not cosmetic labels.
 */
struct QualityProfile {
    QString id;
    QString name;
    QString description;
    int maxSize;   // longest edge in px, 0 = native
    int maxFps;
    int bitRate;   // bits per second
};

inline QList<QualityProfile> qualityProfiles()
{
    return {
        { QStringLiteral("balanced"),
          QStringLiteral("Balanced"),
          QStringLiteral("1600px · 60 fps · 8 Mbps"),
          1600, 60, 8000000 },
        { QStringLiteral("high"),
          QStringLiteral("High quality"),
          QStringLiteral("Native · 60 fps · 16 Mbps"),
          0, 60, 16000000 },
        { QStringLiteral("lowlatency"),
          QStringLiteral("Low latency"),
          QStringLiteral("1280px · 60 fps · 6 Mbps"),
          1280, 60, 6000000 },
        { QStringLiteral("smooth90"),
          QStringLiteral("Smooth 90"),
          QStringLiteral("1600px · 90 fps · 12 Mbps"),
          1600, 90, 12000000 },
        { QStringLiteral("smooth120"),
          QStringLiteral("High refresh 120"),
          QStringLiteral("1600px · 120 fps · 18 Mbps"),
          1600, 120, 18000000 },
        { QStringLiteral("battery"),
          QStringLiteral("Battery efficient"),
          QStringLiteral("1024px · 30 fps · 3 Mbps"),
          1024, 30, 3000000 },
    };
}

inline QualityProfile profileById(const QString &id)
{
    const auto all = qualityProfiles();
    for (const auto &p : all) {
        if (p.id == id)
            return p;
    }
    return all.first();
}
