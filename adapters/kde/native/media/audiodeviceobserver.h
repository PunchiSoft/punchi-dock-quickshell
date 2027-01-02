// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QTimer>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

#include <cstdint>
#include <memory>

// Passive read-only PipeWire observer for physical Audio/Device cards,
// their active Profile and output EnumRoute/Route parameters, and `default`
// metadata. Quickshell 0.2.1 only exposes PwNode without Device/Route/Metadata
// APIs, so same-node port switching, friendly HDMI monitor names, Bluetooth
// active-profile route filtering, and HFP/HSP detection live here over the
// already-linked libpipewire-0.3 library (zero polling, zero libwireplumber).
class AudioDeviceObserver : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(quint64 generation READ generation NOTIFY stateChanged)
    Q_PROPERTY(QVariantList routes READ routes NOTIFY stateChanged)
    Q_PROPERTY(QString defaultSinkName READ defaultSinkName NOTIFY stateChanged)

public:
    struct RouteRecord {
        std::uint32_t deviceId = 0;
        std::uint32_t routeIndex = 0;
        QString deviceName;
        QString deviceDescription;
        QString deviceBus;
        QString routeName;
        QString routeDescription;
        QString portType;
        QString iconName;
        QString productName;
        QString availability; // "yes", "no", "unknown"
        bool active = false;
        bool ambiguous = false;
        bool handsFree = false;
        QString activeProfileName;
        QList<std::uint32_t> profileDevices;
        QList<std::uint32_t> profiles;
    };

    explicit AudioDeviceObserver(QObject *parent = nullptr);
    ~AudioDeviceObserver() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool available() const { return m_available; }
    quint64 generation() const { return m_generation; }
    QVariantList routes() const { return m_routes; }
    QString defaultSinkName() const { return m_defaultSinkName; }

    // Pure testable helpers shared by the PipeWire backend and unit tests.
    static QString sanitizeText(const QString &raw, int maxLen = 160);
    static QString classifyTransport(const QString &portType,
                                     const QString &deviceBus,
                                     const QString &routeName,
                                     const QString &deviceName);
    static QString friendlyLabelFor(const RouteRecord &rec);
    static QString connectorLabelFor(const RouteRecord &rec);
    static QString stableIdentityKey(const QString &deviceName, const QString &routeName);
    static QString extractMetadataNodeName(const QString &jsonValue);
    static bool isPhysicalRouteCandidate(const RouteRecord &rec);
    static bool isHandsFreeRoute(const QString &routeName,
                                 const QString &profileName,
                                 const QString &iconName);
    static bool routeMatchesActiveProfile(std::int32_t activeProfileIndex,
                                          const QList<std::uint32_t> &routeProfiles);

    void applySnapshot(bool available,
                       const QList<RouteRecord> &records,
                       const QString &defaultSink,
                       bool bumpGeneration = false);

signals:
    void activeChanged();
    void stateChanged();

private:
    static constexpr int kMaxRoutes = 64;

    static QVariantMap recordToVariantMap(const RouteRecord &rec);

    class Backend;
    std::unique_ptr<Backend> m_backend;
    void connectBackend();
    void disconnected();
    QTimer m_retry;
    int m_failures = 0;
    bool m_active = false;
    bool m_available = false;
    quint64 m_generation = 0;
    QVariantList m_routes;
    QString m_defaultSinkName;
};
