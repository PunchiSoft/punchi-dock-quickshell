// SPDX-License-Identifier: GPL-3.0-or-later
#include <QtTest>
#include <QDBusAbstractAdaptor>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMetaType>
#include <QDBusVariant>
#include <QSignalSpy>
#include <QScopeGuard>
#include "adapters/kde/native/windows/desktoppeekcontrol.h"
#include "adapters/kde/native/windows/virtualdesktopcontrol.h"

struct MockDesktopEntry {
    int position = 0;
    QString id;
    QString name;
};
Q_DECLARE_METATYPE(MockDesktopEntry)

QDBusArgument &operator<<(QDBusArgument &arg, const MockDesktopEntry &item)
{
    arg.beginStructure();
    arg << item.position << item.id << item.name;
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, MockDesktopEntry &item)
{
    arg.beginStructure();
    arg >> item.position >> item.id >> item.name;
    arg.endStructure();
    return arg;
}

class MockVirtualDesktopManager : public QObject
{
    Q_OBJECT
public:
    explicit MockVirtualDesktopManager(QObject *parent = nullptr) : QObject(parent)
    {
        desktops.append({0, QStringLiteral("d1"), QStringLiteral("Main")});
        desktops.append({1, QStringLiteral("d2"), QStringLiteral("Code")});
        currentId = QStringLiteral("d1");
    }

    QList<MockDesktopEntry> desktops;
    QString currentId;
    uint rows = 1;
    QStringList calls;
};

class MockVirtualDesktopPropsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.DBus.Properties")
public:
    explicit MockVirtualDesktopPropsAdaptor(MockVirtualDesktopManager *parent)
        : QDBusAbstractAdaptor(parent), m_mgr(parent) {}

public slots:
    QVariantMap GetAll(const QString &iface)
    {
        if (iface != QLatin1String("org.kde.KWin.VirtualDesktopManager"))
            return {};
        QVariantMap map;
        map.insert(QStringLiteral("current"), m_mgr->currentId);
        map.insert(QStringLiteral("rows"), m_mgr->rows);
        map.insert(QStringLiteral("desktops"), QVariant::fromValue(m_mgr->desktops));
        return map;
    }

    void Set(const QString &iface, const QString &prop, const QDBusVariant &value)
    {
        if (iface == QLatin1String("org.kde.KWin.VirtualDesktopManager") && prop == QLatin1String("current")) {
            m_mgr->currentId = value.variant().toString();
            m_mgr->calls.append(QStringLiteral("setCurrent:") + m_mgr->currentId);
        }
    }

private:
    MockVirtualDesktopManager *m_mgr;
};

class MockVirtualDesktopIfaceAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.KWin.VirtualDesktopManager")
public:
    explicit MockVirtualDesktopIfaceAdaptor(MockVirtualDesktopManager *parent)
        : QDBusAbstractAdaptor(parent), m_mgr(parent) {}

public slots:
    void createDesktop(uint pos, const QString &name)
    {
        m_mgr->calls.append(QStringLiteral("create:%1:%2").arg(pos).arg(name));
        m_mgr->desktops.append({static_cast<int>(m_mgr->desktops.size()),
                                QStringLiteral("d%1").arg(m_mgr->desktops.size() + 1),
                                name});
    }

    void removeDesktop(const QString &id)
    {
        m_mgr->calls.append(QStringLiteral("remove:") + id);
        m_mgr->desktops.erase(
            std::remove_if(m_mgr->desktops.begin(), m_mgr->desktops.end(),
                           [&id](const MockDesktopEntry &e) { return e.id == id; }),
            m_mgr->desktops.end());
    }

    void setDesktopName(const QString &id, const QString &name)
    {
        m_mgr->calls.append(QStringLiteral("rename:%1:%2").arg(id, name));
        for (auto &d : m_mgr->desktops) {
            if (d.id == id)
                d.name = name;
        }
    }

private:
    MockVirtualDesktopManager *m_mgr;
};

class MockDesktopPeek : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.KWin")
    Q_PROPERTY(bool showingDesktop READ showingDesktop NOTIFY showingDesktopChanged)

public:
    bool showingDesktop() const { return showing; }

public slots:
    void showDesktop(bool enabled)
    {
        showing = enabled;
        emit showingDesktopChanged(enabled);
    }

signals:
    void showingDesktopChanged(bool showing);

private:
    bool showing = false;
};

class VirtualDesktopControlTest : public QObject
{
    Q_OBJECT
private slots:
    void desktopPeekFollowsKWin()
    {
        auto bus = QDBusConnection::sessionBus();
        const QString service = QStringLiteral("org.kde.KWin");
        const QString path = QStringLiteral("/KWin");
        MockDesktopPeek kwin;
        QVERIFY(bus.registerService(service));
        auto cleanup = qScopeGuard([&] {
            bus.unregisterObject(path);
            bus.unregisterService(service);
        });
        QVERIFY(bus.registerObject(path, &kwin, QDBusConnection::ExportAllContents));
        DesktopPeekControl peek(nullptr, bus);
        QTRY_VERIFY(peek.available());
        QVERIFY(!peek.showingDesktop());
        QVERIFY(peek.toggle());
        QTRY_VERIFY(peek.showingDesktop() && !peek.pending());
        QVERIFY(kwin.showingDesktop());
        kwin.showDesktop(false);
        QTRY_VERIFY(!peek.showingDesktop());
        QVERIFY(bus.unregisterService(service));
        QTRY_VERIFY(!peek.available());
        QVERIFY(!peek.toggle());
    }

    void managesKWinDesktopsSafely()
    {
        qDBusRegisterMetaType<MockDesktopEntry>();
        qDBusRegisterMetaType<QList<MockDesktopEntry>>();

        QDBusConnection bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());

        MockVirtualDesktopManager mgr;
        new MockVirtualDesktopPropsAdaptor(&mgr);
        new MockVirtualDesktopIfaceAdaptor(&mgr);
        QVERIFY(bus.registerService(QStringLiteral("org.kde.KWin")));
        QVERIFY(bus.registerObject(QStringLiteral("/VirtualDesktopManager"), &mgr));

        VirtualDesktopControl ctrl(nullptr, bus);
        ctrl.setActive(true);
        QTRY_VERIFY(ctrl.available());
        QCOMPARE(ctrl.desktops().size(), 2);
        QCOMPARE(ctrl.currentDesktopId(), QStringLiteral("d1"));

        QVERIFY(!ctrl.switchDesktop(QStringLiteral("missing")));
        QVERIFY(ctrl.switchDesktop(QStringLiteral("d2")));
        QTRY_COMPARE(ctrl.currentDesktopId(), QStringLiteral("d2"));

        QVERIFY(ctrl.createDesktop(QStringLiteral("Work")));
        QTRY_COMPARE(ctrl.desktops().size(), 3);

        QVERIFY(ctrl.renameDesktop(QStringLiteral("d3"), QStringLiteral("Play")));
        QTRY_COMPARE(ctrl.desktops().at(2).toMap().value(QStringLiteral("name")).toString(),
                     QStringLiteral("Play"));

        QVERIFY(ctrl.removeDesktop(QStringLiteral("d3")));
        QTRY_COMPARE(ctrl.desktops().size(), 2);
        QVERIFY(ctrl.removeDesktop(QStringLiteral("d2")));
        QTRY_COMPARE(ctrl.desktops().size(), 1);
        // Must refuse to remove the last remaining desktop.
        QVERIFY(!ctrl.removeDesktop(QStringLiteral("d1")));
    }
};

QTEST_MAIN(VirtualDesktopControlTest)
#include "virtual_desktop_control_test.moc"
