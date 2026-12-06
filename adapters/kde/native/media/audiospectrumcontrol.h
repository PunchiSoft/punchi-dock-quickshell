// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QVariantList>
#include <qqmlintegration.h>

class AudioSpectrumManager;

// Passive PipeWire monitor controller gated on `enabled`. Starts capturing
// audio spectrum bands only while a visible media consumer enables it.
class AudioSpectrumControl : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)
    Q_PROPERTY(QVariantList levels READ levels NOTIFY levelsChanged)

public:
    explicit AudioSpectrumControl(QObject *parent = nullptr);
    ~AudioSpectrumControl() override;

    bool enabled() const { return m_enabled; }
    void setEnabled(bool enabled);

    bool available() const { return m_available; }
    bool active() const { return m_active; }
    QVariantList levels() const { return m_levels; }

signals:
    void enabledChanged();
    void availableChanged();
    void activeChanged();
    void levelsChanged();

private:
    friend class AudioSpectrumManager;
    void applySnapshot(const QVariantList &levels, bool available, bool active);
    void clearSnapshot();

    bool m_enabled = false;
    bool m_available = false;
    bool m_active = false;
    QVariantList m_levels;
};
