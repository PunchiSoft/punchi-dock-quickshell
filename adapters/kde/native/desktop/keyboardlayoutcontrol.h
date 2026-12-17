// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <qqmlintegration.h>

// Async D-Bus client for KWin's org.kde.keyboard (/Layouts, org.kde.KeyboardLayouts)
// service. Exposes configured keyboard layouts and switching without shell calls.
class KeyboardLayoutControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(QVariantList layouts READ layouts NOTIFY stateChanged)
    Q_PROPERTY(int layoutCount READ layoutCount NOTIFY stateChanged)
    Q_PROPERTY(int currentIndex READ currentIndex NOTIFY stateChanged)
    Q_PROPERTY(QString currentShortName READ currentShortName NOTIFY stateChanged)
    Q_PROPERTY(QString currentDisplayName READ currentDisplayName NOTIFY stateChanged)
    Q_PROPERTY(QString currentLongName READ currentLongName NOTIFY stateChanged)
public:
    explicit KeyboardLayoutControl(QObject *parent = nullptr,
                                   const QDBusConnection &bus = QDBusConnection::sessionBus());
    ~KeyboardLayoutControl() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    bool available() const { return m_available; }
    QVariantList layouts() const { return m_layouts; }
    int layoutCount() const { return static_cast<int>(m_layouts.size()); }
    int currentIndex() const { return m_currentIndex; }
    QString currentShortName() const { return m_currentShortName; }
    QString currentDisplayName() const { return m_currentDisplayName; }
    QString currentLongName() const { return m_currentLongName; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool setLayout(int index);
    Q_INVOKABLE bool switchToNextLayout();
    Q_INVOKABLE bool switchToPreviousLayout();

signals:
    void activeChanged();
    void stateChanged();

private slots:
    void onLayoutChanged(uint index);
    void onLayoutListChanged();

private:
    static constexpr int kCallTimeoutMs = 2000;
    static constexpr int kMaxLayouts = 32;

    struct LayoutEntry {
        QString shortName;
        QString displayName;
        QString longName;
        QString badge;
    };

    void connectBus();
    void disconnectBus();
    void clearState();
    void rebuildView();

    QDBusConnection m_bus;
    QDBusServiceWatcher *m_watcher = nullptr;
    bool m_active = false;
    bool m_available = false;
    bool m_signalsConnected = false;
    quint64 m_refreshGeneration = 0;
    QList<LayoutEntry> m_entries;
    QVariantList m_layouts;
    int m_currentIndex = -1;
    QString m_currentShortName;
    QString m_currentDisplayName;
    QString m_currentLongName;
};
