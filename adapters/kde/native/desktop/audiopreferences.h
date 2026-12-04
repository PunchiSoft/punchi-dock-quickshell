// SPDX-License-Identifier: GPL-2.0-or-later
// Adapted from Punchi Dock Remastered's ControlCenterVolumeOsdAdapter.
#pragma once
#include <QObject>
#include <KSharedConfig>
#include <KConfigWatcher>
#include <QtQml/qqmlregistration.h>

class AudioPreferences : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool osdVisible READ osdVisible NOTIFY stateChanged)
    Q_PROPERTY(bool osdWritable READ osdWritable NOTIFY stateChanged)
    Q_PROPERTY(bool boostEnabled READ boostEnabled NOTIFY stateChanged)
    Q_PROPERTY(bool boostWritable READ boostWritable NOTIFY stateChanged)
public:
    explicit AudioPreferences(QObject *parent = nullptr);
    bool osdVisible() const { return m_osdVisible; }
    bool osdWritable() const { return m_osdWritable; }
    bool boostEnabled() const { return m_boostEnabled; }
    bool boostWritable() const { return m_boostWritable; }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool setOsdVisible(bool value);
    Q_INVOKABLE bool setBoostEnabled(bool value);
signals:
    void stateChanged();
private:
    bool write(const char *key, bool value);
    KSharedConfig::Ptr m_config;
    KConfigWatcher::Ptr m_watcher;
    bool m_osdVisible = true;
    bool m_osdWritable = false;
    bool m_boostEnabled = false;
    bool m_boostWritable = false;
};
