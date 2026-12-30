// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>
#include <KConfigWatcher>
#include <KSharedConfig>

class KWinRadialSwitcherController : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool packageInstalled READ packageInstalled NOTIFY stateChanged)
    Q_PROPERTY(bool active READ active NOTIFY stateChanged)
    Q_PROPERTY(bool ownedByPunchi READ ownedByPunchi NOTIFY stateChanged)
    Q_PROPERTY(bool previousStyleRecoverable READ previousStyleRecoverable NOTIFY stateChanged)
    Q_PROPERTY(bool immutable READ immutable NOTIFY stateChanged)
    Q_PROPERTY(QString effectiveStyle READ effectiveStyle NOTIFY stateChanged)
    Q_PROPERTY(QString effectiveStyleName READ effectiveStyleName NOTIFY stateChanged)
    Q_PROPERTY(QString effectiveStyleProvenance READ effectiveStyleProvenance NOTIFY stateChanged)
    Q_PROPERTY(bool effectiveStyleVerified READ effectiveStyleVerified NOTIFY stateChanged)
    Q_PROPERTY(QString alternativeStyle READ alternativeStyle NOTIFY stateChanged)
    Q_PROPERTY(bool alternativeUsesRadial READ alternativeUsesRadial NOTIFY stateChanged)
    Q_PROPERTY(bool visualizationEnabled READ visualizationEnabled NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap tabBoxBehavior READ tabBoxBehavior NOTIFY stateChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY feedbackChanged)
    Q_PROPERTY(QString lastNoticeCode READ lastNoticeCode NOTIFY feedbackChanged)
public:
    explicit KWinRadialSwitcherController(QObject *parent = nullptr);
    ~KWinRadialSwitcherController() override = default;

    bool available() const { return m_available; }
    bool packageInstalled() const { return m_packageInstalled; }
    bool active() const { return m_active; }
    bool ownedByPunchi() const { return m_ownedByPunchi; }
    bool previousStyleRecoverable() const { return m_previousStyleRecoverable; }
    bool immutable() const { return m_immutable; }
    QString effectiveStyle() const { return m_effectiveStyle; }
    QString effectiveStyleName() const { return m_effectiveStyleName; }
    QString effectiveStyleProvenance() const { return m_effectiveStyleProvenance; }
    bool effectiveStyleVerified() const { return m_effectiveStyleVerified; }
    QString alternativeStyle() const { return m_alternativeStyle; }
    bool alternativeUsesRadial() const { return m_alternativeStyle == QStringLiteral("punchi_radial"); }
    bool visualizationEnabled() const { return m_visualizationEnabled; }
    QVariantMap tabBoxBehavior() const { return m_tabBoxBehavior; }
    QString lastError() const { return m_lastError; }
    QString lastNoticeCode() const { return m_lastNoticeCode; }

    Q_INVOKABLE bool setEnabled(bool enabled, const QString &expectedEffectiveStyle = {});
    Q_INVOKABLE bool restoreKdeDefault();
    Q_INVOKABLE bool writeVisualPreferences(const QVariantMap &preferences);
    Q_INVOKABLE void clearFeedback();
    Q_INVOKABLE void refresh();

    static QString ownershipRecordPath();
    static QString visualPreferencesPath();
    static bool restoreOwnedForUninstall(QString *noticeCode = nullptr, bool blockingReconfigure = true);

signals:
    void stateChanged();
    void feedbackChanged();

private:
    void setFeedback(const QString &noticeCode, const QString &error = {});
    void refreshAvailability();

    KSharedConfig::Ptr m_config;
    KConfigWatcher::Ptr m_watcher;
    bool m_available = false;
    bool m_packageInstalled = false;
    bool m_active = false;
    bool m_ownedByPunchi = false;
    bool m_previousStyleRecoverable = false;
    bool m_immutable = false;
    bool m_visualizationEnabled = true;
    bool m_busy = false;
    QString m_effectiveStyle;
    QString m_effectiveStyleName;
    QString m_effectiveStyleProvenance = QStringLiteral("unknown");
    bool m_effectiveStyleVerified = false;
    QString m_alternativeStyle;
    QVariantMap m_tabBoxBehavior;
    QString m_lastError;
    QString m_lastNoticeCode;
};
