// SPDX-License-Identifier: GPL-3.0-or-later
#include "systemtrayitemmodel.h"

namespace {
const QStringList roles{
    QStringLiteral("itemKey"),
    QStringLiteral("itemId"),
    QStringLiteral("title"),
    QStringLiteral("toolTipTitle"),
    QStringLiteral("toolTipText"),
    QStringLiteral("status"),
    QStringLiteral("passive"),
    QStringLiteral("needsAttention"),
    QStringLiteral("iconName"),
    QStringLiteral("iconSource"),
    QStringLiteral("overlayIconSource"),
    QStringLiteral("hasMenu"),
    QStringLiteral("itemIsMenu"),
};
}

int SystemTrayItemModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_rows.size();
}

QVariant SystemTrayItemModel::data(const QModelIndex &index, int role) const
{
    const int field = role - Qt::UserRole;
    if (!checkIndex(index, CheckIndexOption::IndexIsValid) || field < 0 || field >= roles.size())
        return {};
    return m_rows.at(index.row()).values.value(roles.at(field));
}

QHash<int, QByteArray> SystemTrayItemModel::roleNames() const
{
    QHash<int, QByteArray> names;
    for (int field = 0; field < roles.size(); ++field)
        names.insert(Qt::UserRole + field, roles.at(field).toLatin1());
    return names;
}

int SystemTrayItemModel::rowForKey(const QString &key) const
{
    for (int row = 0; row < m_rows.size(); ++row) {
        if (m_rows.at(row).key == key)
            return row;
    }
    return -1;
}

void SystemTrayItemModel::upsert(const QString &key, QVariantMap values, const QStringList &order)
{
    int row = rowForKey(key);
    if (row < 0) {
        const int registrationIndex = order.indexOf(key);
        row = 0;
        while (row < m_rows.size() && order.indexOf(m_rows.at(row).key) < registrationIndex)
            ++row;
        beginInsertRows({}, row, row);
        m_rows.insert(row, Row{key, std::move(values)});
        endInsertRows();
        return;
    }

    const auto &previous = m_rows.at(row).values;
    QList<int> changed;
    for (int field = 0; field < roles.size(); ++field) {
        const auto &name = roles.at(field);
        if (previous.value(name) != values.value(name))
            changed.append(Qt::UserRole + field);
    }
    if (changed.isEmpty())
        return;
    m_rows[row].values = std::move(values);
    emit dataChanged(index(row), index(row), changed);
}

void SystemTrayItemModel::remove(const QString &key)
{
    const int row = rowForKey(key);
    if (row < 0)
        return;
    beginRemoveRows({}, row, row);
    m_rows.removeAt(row);
    endRemoveRows();
}
