// SPDX-License-Identifier: GPL-2.0-or-later
// Adapted from Punchi Dock Remastered's ControlCenterVolumeOsdAdapter.
#include "audiopreferences.h"
#include <KConfigGroup>

AudioPreferences::AudioPreferences(QObject *parent) : QObject(parent),
    m_config(KSharedConfig::openConfig(QStringLiteral("plasmaparc")))
{
    m_watcher = KConfigWatcher::create(m_config);
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this,
        [this](const KConfigGroup &group, const QByteArrayList &keys) {
            if (group.name() == QLatin1String("General") && (keys.isEmpty()
                || keys.contains("VolumeOsd") || keys.contains("RaiseMaximumVolume"))) refresh();
        });
    refresh();
}
void AudioPreferences::refresh()
{
    m_config->reparseConfiguration();
    const KConfigGroup group(m_config, QStringLiteral("General"));
    m_osdVisible = group.readEntry("VolumeOsd", true);
    m_boostEnabled = group.readEntry("RaiseMaximumVolume", false);
    const bool writable = group.accessMode() == KConfigBase::ReadWrite;
    m_osdWritable = writable && !group.isEntryImmutable("VolumeOsd");
    m_boostWritable = writable && !group.isEntryImmutable("RaiseMaximumVolume");
    emit stateChanged();
}
bool AudioPreferences::write(const char *key, bool value)
{
    m_config->reparseConfiguration();
    KConfigGroup group(m_config, QStringLiteral("General"));
    if (group.accessMode() != KConfigBase::ReadWrite || group.isEntryImmutable(key)) {
        refresh();
        return false;
    }
    if (group.readEntry(key, true) == value && group.hasKey(key)) { refresh(); return true; }
    group.writeEntry(key, value, KConfig::Notify);
    const bool saved = group.sync();
    refresh();
    return saved;
}
bool AudioPreferences::setOsdVisible(bool value) { return write("VolumeOsd", value); }
bool AudioPreferences::setBoostEnabled(bool value) { return write("RaiseMaximumVolume", value); }
