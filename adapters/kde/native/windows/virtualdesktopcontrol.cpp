// SPDX-License-Identifier: GPL-3.0-or-later
#include "virtualdesktopcontrol.h"
#include <QDBusArgument>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QVariantMap>
#include <algorithm>

namespace {
constexpr auto kKWinService = "org.kde.KWin";
constexpr auto kManagerPath = "/VirtualDesktopManager";
constexpr auto kManagerIface = "org.kde.KWin.VirtualDesktopManager";
constexpr auto kPropsIface = "org.freedesktop.DBus.Properties";
constexpr int kMaxVirtualDesktops = 20;

struct KWinDesktopStruct {
    int position = 0;
    QString id;
    QString name;
};

QDBusArgument &operator<<(QDBusArgument &arg, const KWinDesktopStruct &item)
{
    arg.beginStructure();
    arg << item.position << item.id << item.name;
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, KWinDesktopStruct &item)
{
    arg.beginStructure();
    arg >> item.position >> item.id >> item.name;
    arg.endStructure();
    return arg;
}

void registerDesktopTypes()
{
    static const bool registered = []() {
        qDBusRegisterMetaType<KWinDesktopStruct>();
        qDBusRegisterMetaType<QList<KWinDesktopStruct>>();
        return true;
    }();
    Q_UNUSED(registered);
}

QVariantList decodeDesktops(const QVariant &raw, const QString &currentId)
{
    QList<KWinDesktopStruct> items;
    if (raw.canConvert<QDBusArgument>()) {
        const QDBusArgument arg = raw.value<QDBusArgument>();
        if (arg.currentType() == QDBusArgument::ArrayType) {
            arg.beginArray();
            while (!arg.atEnd()) {
                KWinDesktopStruct entry;
                arg >> entry;
                items.append(entry);
            }
            arg.endArray();
        }
    } else if (raw.canConvert<QList<KWinDesktopStruct>>()) {
        items = raw.value<QList<KWinDesktopStruct>>();
    } else if (raw.typeId() == QMetaType::QVariantList) {
        for (const QVariant &v : raw.toList()) {
            const QVariantMap map = v.toMap();
            KWinDesktopStruct entry;
            entry.position = map.value(QStringLiteral("position")).toInt();
            entry.id = map.value(QStringLiteral("id")).toString();
            entry.name = map.value(QStringLiteral("name")).toString();
            if (!entry.id.isEmpty())
                items.append(entry);
        }
    }

    std::sort(items.begin(), items.end(), [](const KWinDesktopStruct &a, const KWinDesktopStruct &b) {
        return a.position < b.position;
    });

    QVariantList result;
    const int limit = std::min(static_cast<int>(items.size()), kMaxVirtualDesktops);
    for (int i = 0; i < limit; ++i) {
        const auto &entry = items.at(i);
        if (entry.id.isEmpty())
            continue;
        QVariantMap map;
        map.insert(QStringLiteral("position"), entry.position);
        map.insert(QStringLiteral("id"), entry.id);
        map.insert(QStringLiteral("name"),
                   entry.name.isEmpty() ? QStringLiteral("Desktop %1").arg(entry.position + 1) : entry.name);
        map.insert(QStringLiteral("current"), entry.id == currentId);
        result.append(map);
    }
    return result;
}
}

VirtualDesktopControl::VirtualDesktopControl(QObject *parent, const QDBusConnection &bus)
    : QObject(parent)
    , m_bus(bus)
{
    registerDesktopTypes();
}

void VirtualDesktopControl::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    if (!m_active)
        return;
    connectWatcher();
    refresh();
}

void VirtualDesktopControl::connectWatcher()
{
    if (!m_watcher) {
        m_watcher = new QDBusServiceWatcher(
            QString::fromLatin1(kKWinService), m_bus,
            QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration,
            this);
        connect(m_watcher, &QDBusServiceWatcher::serviceRegistered, this, [this]() { refresh(); });
        connect(m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, [this]() {
            m_available = false;
            m_desktops.clear();
            m_currentDesktopId.clear();
            emit stateChanged();
        });
    }
    if (m_signalsConnected)
        return;
    m_signalsConnected = true;
    m_bus.connect(QString::fromLatin1(kKWinService), QString::fromLatin1(kManagerPath),
                  QString::fromLatin1(kManagerIface), QStringLiteral("currentChanged"),
                  this, SLOT(onCurrentChanged(QString)));
    m_bus.connect(QString::fromLatin1(kKWinService), QString::fromLatin1(kManagerPath),
                  QString::fromLatin1(kManagerIface), QStringLiteral("desktopCreated"),
                  this, SLOT(onDesktopCreated(QString,QVariant)));
    m_bus.connect(QString::fromLatin1(kKWinService), QString::fromLatin1(kManagerPath),
                  QString::fromLatin1(kManagerIface), QStringLiteral("desktopRemoved"),
                  this, SLOT(onDesktopRemoved(QString)));
    m_bus.connect(QString::fromLatin1(kKWinService), QString::fromLatin1(kManagerPath),
                  QString::fromLatin1(kManagerIface), QStringLiteral("desktopDataChanged"),
                  this, SLOT(onDesktopDataChanged(QString,QVariant)));
    m_bus.connect(QString::fromLatin1(kKWinService), QString::fromLatin1(kManagerPath),
                  QString::fromLatin1(kManagerIface), QStringLiteral("rowsChanged"),
                  this, SLOT(onRowsChanged(uint)));
}

void VirtualDesktopControl::setBusy(bool busy)
{
    if (m_busy == busy)
        return;
    m_busy = busy;
    emit busyChanged();
}

bool VirtualDesktopControl::hasDesktopId(const QString &id) const
{
    for (const QVariant &entry : m_desktops) {
        if (entry.toMap().value(QStringLiteral("id")).toString() == id)
            return true;
    }
    return false;
}

void VirtualDesktopControl::refresh()
{
    if (!m_active)
        return;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kKWinService),
        QString::fromLatin1(kManagerPath),
        QString::fromLatin1(kPropsIface),
        QStringLiteral("GetAll"));
    msg << QString::fromLatin1(kManagerIface);

    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher]() {
        watcher->deleteLater();
        QDBusPendingReply<QVariantMap> reply = *watcher;
        if (reply.isError()) {
            m_available = false;
            m_lastError = reply.error().message();
            emit stateChanged();
            return;
        }
        const QVariantMap props = reply.value();
        m_currentDesktopId = props.value(QStringLiteral("current")).toString();
        m_desktopRows = std::max(1, props.value(QStringLiteral("rows"), 1).toInt());
        m_desktops = decodeDesktops(props.value(QStringLiteral("desktops")), m_currentDesktopId);
        m_available = !m_desktops.isEmpty();
        m_lastError.clear();
        emit stateChanged();
    });
}

bool VirtualDesktopControl::switchDesktop(const QString &id)
{
    const QString trimmed = id.trimmed();
    if (!m_active || !m_available || trimmed.isEmpty() || !hasDesktopId(trimmed))
        return false;
    if (trimmed == m_currentDesktopId)
        return true;

    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kKWinService),
        QString::fromLatin1(kManagerPath),
        QString::fromLatin1(kPropsIface),
        QStringLiteral("Set"));
    msg << QString::fromLatin1(kManagerIface) << QStringLiteral("current") << QVariant::fromValue(QDBusVariant(trimmed));

    setBusy(true);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, trimmed]() {
        watcher->deleteLater();
        setBusy(false);
        if (watcher->isError()) {
            m_lastError = watcher->error().message();
            emit stateChanged();
            return;
        }
        onCurrentChanged(trimmed);
    });
    return true;
}

bool VirtualDesktopControl::createDesktop(const QString &name)
{
    if (!m_active || !m_available || m_desktops.size() >= kMaxVirtualDesktops)
        return false;
    const QString clean = name.trimmed().left(64);
    const QString targetName = clean.isEmpty()
        ? QStringLiteral("Desktop %1").arg(m_desktops.size() + 1)
        : clean;

    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kKWinService),
        QString::fromLatin1(kManagerPath),
        QString::fromLatin1(kManagerIface),
        QStringLiteral("createDesktop"));
    msg << static_cast<uint>(m_desktops.size()) << targetName;

    setBusy(true);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher]() {
        watcher->deleteLater();
        setBusy(false);
        if (watcher->isError()) {
            m_lastError = watcher->error().message();
            emit stateChanged();
            return;
        }
        refresh();
    });
    return true;
}

bool VirtualDesktopControl::removeDesktop(const QString &id)
{
    const QString trimmed = id.trimmed();
    if (!m_active || !m_available || m_desktops.size() <= 1 || trimmed.isEmpty() || !hasDesktopId(trimmed))
        return false;

    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kKWinService),
        QString::fromLatin1(kManagerPath),
        QString::fromLatin1(kManagerIface),
        QStringLiteral("removeDesktop"));
    msg << trimmed;

    setBusy(true);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher]() {
        watcher->deleteLater();
        setBusy(false);
        if (watcher->isError()) {
            m_lastError = watcher->error().message();
            emit stateChanged();
            return;
        }
        refresh();
    });
    return true;
}

bool VirtualDesktopControl::renameDesktop(const QString &id, const QString &name)
{
    const QString trimmedId = id.trimmed();
    const QString trimmedName = name.trimmed().left(64);
    if (!m_active || !m_available || trimmedId.isEmpty() || trimmedName.isEmpty() || !hasDesktopId(trimmedId))
        return false;

    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kKWinService),
        QString::fromLatin1(kManagerPath),
        QString::fromLatin1(kManagerIface),
        QStringLiteral("setDesktopName"));
    msg << trimmedId << trimmedName;

    setBusy(true);
    auto *watcher = new QDBusPendingCallWatcher(m_bus.asyncCall(msg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher]() {
        watcher->deleteLater();
        setBusy(false);
        if (watcher->isError()) {
            m_lastError = watcher->error().message();
            emit stateChanged();
            return;
        }
        refresh();
    });
    return true;
}

void VirtualDesktopControl::onCurrentChanged(const QString &id)
{
    if (id == m_currentDesktopId)
        return;
    m_currentDesktopId = id;
    for (int i = 0; i < m_desktops.size(); ++i) {
        QVariantMap map = m_desktops.at(i).toMap();
        map.insert(QStringLiteral("current"), map.value(QStringLiteral("id")).toString() == m_currentDesktopId);
        m_desktops[i] = map;
    }
    emit stateChanged();
}

void VirtualDesktopControl::onDesktopCreated(const QString &, const QVariant &)
{
    refresh();
}

void VirtualDesktopControl::onDesktopRemoved(const QString &)
{
    refresh();
}

void VirtualDesktopControl::onDesktopDataChanged(const QString &, const QVariant &)
{
    refresh();
}

void VirtualDesktopControl::onRowsChanged(uint rows)
{
    m_desktopRows = std::max(1, static_cast<int>(rows));
    emit stateChanged();
}
