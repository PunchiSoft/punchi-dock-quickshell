// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QHash>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <qqmlintegration.h>

#include <cstdint>
#include <memory>

// Passive PipeWire video-node monitor for the top-panel camera-in-use privacy
// indicator. Observes PipeWire registry metadata only (Video/Source hardware
// nodes and Stream/Input/Video client nodes, excluding screen captures); never
// opens camera hardware or captures video frames.
class CameraMonitorControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool hasCameras READ hasCameras NOTIFY stateChanged)
    Q_PROPERTY(bool inUse READ inUse NOTIFY stateChanged)
    Q_PROPERTY(int cameraCount READ cameraCount NOTIFY stateChanged)
    Q_PROPERTY(int activeCameraCount READ activeCameraCount NOTIFY stateChanged)
    Q_PROPERTY(QVariantList cameras READ cameras NOTIFY stateChanged)
    Q_PROPERTY(QVariantList activeApps READ activeApps NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
public:
    enum class NodeState {
        Error = -1,
        Creating = 0,
        Suspended = 1,
        Idle = 2,
        Running = 3
    };

    struct NodeRecord {
        std::uint32_t id = 0;
        bool isCameraSource = false;
        bool isVideoClient = false;
        QString name;
        QString description;
        QString appName;
        NodeState state = NodeState::Suspended;
    };

    explicit CameraMonitorControl(QObject *parent = nullptr);
    ~CameraMonitorControl() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool available() const { return m_available; }
    bool hasCameras() const { return !m_cameras.isEmpty(); }
    bool inUse() const { return m_activeCameraCount > 0; }
    int cameraCount() const { return static_cast<int>(m_cameras.size()); }
    int activeCameraCount() const { return m_activeCameraCount; }
    QVariantList cameras() const { return m_cameras; }
    QVariantList activeApps() const { return m_activeApps; }
    QString statusText() const { return m_statusText; }

    // Pure classification and aggregation helpers shared by the PipeWire
    // backend and deterministic unit tests.
    static bool isCameraMediaClass(const QString &mediaClass, const QString &mediaRole);
    static bool isVideoInputClientClass(const QString &mediaClass, const QString &mediaRole);
    static QString sanitizeLabel(const QString &raw, int maxLen = 160);

    void applySnapshot(bool available, const QList<NodeRecord> &records);

signals:
    void activeChanged();
    void stateChanged();

private:
    static constexpr int kMaxEntries = 32;

    static QString stateKeyFor(NodeState state);
    static QString stateTextFor(NodeState state);

    class Backend;
    std::unique_ptr<Backend> m_backend;
    bool m_active = false;
    bool m_available = false;
    int m_activeCameraCount = 0;
    QVariantList m_cameras;
    QVariantList m_activeApps;
    QString m_statusText;
};
