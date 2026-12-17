// SPDX-License-Identifier: GPL-3.0-or-later
#include "keyboardlayoutcontrol.h"

#include <QDBusArgument>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QVariantMap>

namespace {
constexpr auto kService = "org.kde.keyboard";
constexpr auto kPath = "/Layouts";
constexpr auto kIface = "org.kde.KeyboardLayouts";

struct KWinLayoutTuple {
    QString shortName;
    QString displayName;
    QString longName;
};

QDBusArgument &operator<<(QDBusArgument &arg, const KWinLayoutTuple &item)
{
    arg.beginStructure();
    arg << item.shortName << item.displayName << item.longName;
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, KWinLayoutTuple &item)
{
    arg.beginStructure();
    arg >> item.shortName >> item.displayName >> item.longName;
    arg.endStructure();
    return arg;
}

void registerLayoutTypes()
{
    static const bool registered = []() {
        qDBusRegisterMetaType<KWinLayoutTuple>();
        qDBusRegisterMetaType<QList<KWinLayoutTuple>>();
        return true;
    }();
    Q_UNUSED(registered);
}

QString cleanText(const QString &raw, int maxLen)
{
    QString out;
    out.reserve(qMin(raw.size(), maxLen));
    for (const QChar ch : raw) {
        if (ch.unicode() < 0x20 || ch.unicode() == 0x7f)
            continue;
        out.append(ch);
        if (out.size() >= maxLen)
            break;
    }
    return out.trimmed();
}

QString badgeForLayout(const QString &shortName, const QString &displayName)
{
    if (!displayName.isEmpty())
        return displayName.left(6);
    if (!shortName.isEmpty())
        return shortName.left(6).toUpper();
    return QString();
}
}

Q_DECLARE_METATYPE(KWinLayoutTuple)
Q_DECLARE_METATYPE(QList<KWinLayoutTuple>)

KeyboardLayoutControl::KeyboardLayoutControl(QObject *parent, const QDBusConnection &bus)
    : QObject(parent)
    , m_bus(bus)
{
    registerLayoutTypes();
}

KeyboardLayoutControl::~KeyboardLayoutControl()
{
    disconnectBus();
}

void KeyboardLayoutControl::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
    if (m_active) {
        connectBus();
        refresh();
    } else {
        disconnectBus();
        clearState();
    }
}

void KeyboardLayoutControl::connectBus()
{
    if (!m_bus.isConnected())
        return;
    if (!m_watcher) {
        m_watcher = new QDBusServiceWatcher(
            QString::fromLatin1(kService), m_bus, QDBusServiceWatcher::WatchForOwnerChange, this);
        connect(m_watcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
                [this](const QString &, const QString &, const QString &newOwner) {
                    if (!m_active)
                        return;
                    if (newOwner.isEmpty())
                        clearState();
                    else
                        refresh();
                });
    }
    if (!m_signalsConnected) {
        m_bus.connect(QString::fromLatin1(kService), QString::fromLatin1(kPath),
                      QString::fromLatin1(kIface), QStringLiteral("layoutChanged"),
                      this, SLOT(onLayoutChanged(uint)));
        m_bus.connect(QString::fromLatin1(kService), QString::fromLatin1(kPath),
                      QString::fromLatin1(kIface), QStringLiteral("layoutListChanged"),
                      this, SLOT(onLayoutListChanged()));
        m_signalsConnected = true;
    }
}

void KeyboardLayoutControl::disconnectBus()
{
    if (m_signalsConnected && m_bus.isConnected()) {
        m_bus.disconnect(QString::fromLatin1(kService), QString::fromLatin1(kPath),
                         QString::fromLatin1(kIface), QStringLiteral("layoutChanged"),
                         this, SLOT(onLayoutChanged(uint)));
        m_bus.disconnect(QString::fromLatin1(kService), QString::fromLatin1(kPath),
                         QString::fromLatin1(kIface), QStringLiteral("layoutListChanged"),
                         this, SLOT(onLayoutListChanged()));
    }
    m_signalsConnected = false;
    if (m_watcher) {
        m_watcher->deleteLater();
        m_watcher = nullptr;
    }
}

void KeyboardLayoutControl::clearState()
{
    ++m_refreshGeneration;
    const bool changed = m_available || !m_layouts.isEmpty() || m_currentIndex != -1
        || !m_currentShortName.isEmpty() || !m_currentDisplayName.isEmpty()
        || !m_currentLongName.isEmpty();
    m_available = false;
    m_entries.clear();
    m_layouts.clear();
    m_currentIndex = -1;
    m_currentShortName.clear();
    m_currentDisplayName.clear();
    m_currentLongName.clear();
    if (changed)
        emit stateChanged();
}

void KeyboardLayoutControl::rebuildView()
{
    const int count = static_cast<int>(m_entries.size());
    if (count == 0) {
        m_available = false;
        m_layouts.clear();
        m_currentIndex = -1;
        m_currentShortName.clear();
        m_currentDisplayName.clear();
        m_currentLongName.clear();
        emit stateChanged();
        return;
    }
    if (m_currentIndex < 0 || m_currentIndex >= count)
        m_currentIndex = 0;

    QVariantList next;
    next.reserve(count);
    for (int i = 0; i < count; ++i) {
        const LayoutEntry &entry = m_entries.at(i);
        QVariantMap row;
        row.insert(QStringLiteral("index"), i);
        row.insert(QStringLiteral("shortName"), entry.shortName);
        row.insert(QStringLiteral("displayName"), entry.displayName);
        row.insert(QStringLiteral("longName"), entry.longName);
        row.insert(QStringLiteral("badge"), entry.badge);
        row.insert(QStringLiteral("current"), i == m_currentIndex);
        next.append(row);
    }
    const LayoutEntry &active = m_entries.at(m_currentIndex);
    m_available = true;
    m_layouts = std::move(next);
    m_currentShortName = active.shortName;
    m_currentDisplayName = active.badge;
    m_currentLongName = active.longName.isEmpty() ? active.shortName : active.longName;
    emit stateChanged();
}

void KeyboardLayoutControl::refresh()
{
    if (!m_active || !m_bus.isConnected()) {
        clearState();
        return;
    }
    if (!m_bus.interface() || !m_bus.interface()->isServiceRegistered(QString::fromLatin1(kService))) {
        clearState();
        return;
    }

    const quint64 generation = ++m_refreshGeneration;
    QDBusMessage listCall = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), QString::fromLatin1(kPath),
        QString::fromLatin1(kIface), QStringLiteral("getLayoutsList"));
    auto *listWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(listCall, kCallTimeoutMs), this);
    connect(listWatcher, &QDBusPendingCallWatcher::finished, this, [this, listWatcher, generation]() {
        listWatcher->deleteLater();
        if (!m_active || generation != m_refreshGeneration)
            return;
        const QDBusMessage reply = listWatcher->reply();
        if (reply.type() == QDBusMessage::ErrorMessage || reply.arguments().isEmpty()) {
            clearState();
            return;
        }
        QList<LayoutEntry> parsed;
        const QVariant raw = reply.arguments().first();
        if (raw.canConvert<QDBusArgument>()) {
            const QDBusArgument arg = raw.value<QDBusArgument>();
            if (arg.currentType() == QDBusArgument::ArrayType) {
                arg.beginArray();
                while (!arg.atEnd() && parsed.size() < kMaxLayouts) {
                    KWinLayoutTuple tuple;
                    arg >> tuple;
                    LayoutEntry entry;
                    entry.shortName = cleanText(tuple.shortName, 32);
                    entry.displayName = cleanText(tuple.displayName, 16);
                    entry.longName = cleanText(tuple.longName, 128);
                    entry.badge = badgeForLayout(entry.shortName, entry.displayName);
                    if (!entry.shortName.isEmpty() || !entry.longName.isEmpty())
                        parsed.append(std::move(entry));
                }
                arg.endArray();
            }
        } else if (raw.canConvert<QList<KWinLayoutTuple>>()) {
            const auto tuples = raw.value<QList<KWinLayoutTuple>>();
            for (const auto &tuple : tuples) {
                if (parsed.size() >= kMaxLayouts)
                    break;
                LayoutEntry entry;
                entry.shortName = cleanText(tuple.shortName, 32);
                entry.displayName = cleanText(tuple.displayName, 16);
                entry.longName = cleanText(tuple.longName, 128);
                entry.badge = badgeForLayout(entry.shortName, entry.displayName);
                if (!entry.shortName.isEmpty() || !entry.longName.isEmpty())
                    parsed.append(std::move(entry));
            }
        }
        m_entries = std::move(parsed);
        if (m_entries.isEmpty()) {
            clearState();
            return;
        }

        QDBusMessage idxCall = QDBusMessage::createMethodCall(
            QString::fromLatin1(kService), QString::fromLatin1(kPath),
            QString::fromLatin1(kIface), QStringLiteral("getLayout"));
        auto *idxWatcher = new QDBusPendingCallWatcher(m_bus.asyncCall(idxCall, kCallTimeoutMs), this);
        connect(idxWatcher, &QDBusPendingCallWatcher::finished, this, [this, idxWatcher, generation]() {
            idxWatcher->deleteLater();
            if (!m_active || generation != m_refreshGeneration)
                return;
            QDBusPendingReply<uint> idxReply = *idxWatcher;
            if (!idxReply.isError())
                m_currentIndex = static_cast<int>(idxReply.value());
            rebuildView();
        });
    });
}

bool KeyboardLayoutControl::setLayout(int index)
{
    if (!m_active || !m_available || index < 0 || index >= static_cast<int>(m_entries.size()))
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), QString::fromLatin1(kPath),
        QString::fromLatin1(kIface), QStringLiteral("setLayout"));
    msg << static_cast<uint>(index);
    m_bus.asyncCall(msg, kCallTimeoutMs);
    return true;
}

bool KeyboardLayoutControl::switchToNextLayout()
{
    if (!m_active || !m_available || m_entries.size() <= 1)
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), QString::fromLatin1(kPath),
        QString::fromLatin1(kIface), QStringLiteral("switchToNextLayout"));
    m_bus.asyncCall(msg, kCallTimeoutMs);
    return true;
}

bool KeyboardLayoutControl::switchToPreviousLayout()
{
    if (!m_active || !m_available || m_entries.size() <= 1)
        return false;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kService), QString::fromLatin1(kPath),
        QString::fromLatin1(kIface), QStringLiteral("switchToPreviousLayout"));
    m_bus.asyncCall(msg, kCallTimeoutMs);
    return true;
}

void KeyboardLayoutControl::onLayoutChanged(uint index)
{
    if (!m_active || m_entries.isEmpty())
        return;
    const int nextIndex = static_cast<int>(index);
    if (nextIndex < 0 || nextIndex >= static_cast<int>(m_entries.size())) {
        refresh();
        return;
    }
    if (m_currentIndex == nextIndex && m_available)
        return;
    m_currentIndex = nextIndex;
    rebuildView();
}

void KeyboardLayoutControl::onLayoutListChanged()
{
    if (m_active)
        refresh();
}
