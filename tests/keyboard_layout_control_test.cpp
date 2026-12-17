// SPDX-License-Identifier: GPL-3.0-or-later
#include <QDBusAbstractAdaptor>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QScopeGuard>
#include <QTest>
#include <QVariantList>
#include <QVariantMap>

#include "adapters/kde/native/desktop/keyboardlayoutcontrol.h"

struct MockLayoutTuple {
    QString shortName;
    QString displayName;
    QString longName;
};

Q_DECLARE_METATYPE(MockLayoutTuple)
Q_DECLARE_METATYPE(QList<MockLayoutTuple>)

QDBusArgument &operator<<(QDBusArgument &arg, const MockLayoutTuple &item)
{
    arg.beginStructure();
    arg << item.shortName << item.displayName << item.longName;
    arg.endStructure();
    return arg;
}

const QDBusArgument &operator>>(const QDBusArgument &arg, MockLayoutTuple &item)
{
    arg.beginStructure();
    arg >> item.shortName >> item.displayName >> item.longName;
    arg.endStructure();
    return arg;
}

class MockKeyboardLayouts : public QObject
{
    Q_OBJECT
public:
    QList<MockLayoutTuple> layouts;
    uint currentIndex = 0;
    int nextCalls = 0;
    int prevCalls = 0;
};

class MockKeyboardLayoutsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.KeyboardLayouts")
public:
    explicit MockKeyboardLayoutsAdaptor(MockKeyboardLayouts *owner)
        : QDBusAbstractAdaptor(owner)
        , m_owner(owner)
    {
    }

public slots:
    QList<MockLayoutTuple> getLayoutsList() const { return m_owner->layouts; }
    uint getLayout() const { return m_owner->currentIndex; }
    bool setLayout(uint index)
    {
        if (index >= static_cast<uint>(m_owner->layouts.size()))
            return false;
        m_owner->currentIndex = index;
        emit layoutChanged(index);
        return true;
    }
    void switchToNextLayout()
    {
        ++m_owner->nextCalls;
        if (m_owner->layouts.isEmpty())
            return;
        m_owner->currentIndex = (m_owner->currentIndex + 1) % static_cast<uint>(m_owner->layouts.size());
        emit layoutChanged(m_owner->currentIndex);
    }
    void switchToPreviousLayout()
    {
        ++m_owner->prevCalls;
        if (m_owner->layouts.isEmpty())
            return;
        const uint count = static_cast<uint>(m_owner->layouts.size());
        m_owner->currentIndex = (m_owner->currentIndex + count - 1) % count;
        emit layoutChanged(m_owner->currentIndex);
    }

signals:
    void layoutChanged(uint index);
    void layoutListChanged();

private:
    MockKeyboardLayouts *m_owner;
};

class KeyboardLayoutControlTest : public QObject
{
    Q_OBJECT

private slots:
    void readsSwitchesAndTracksKeyboardLayoutsOverDBus()
    {
        qDBusRegisterMetaType<MockLayoutTuple>();
        qDBusRegisterMetaType<QList<MockLayoutTuple>>();

        QDBusConnection bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());

        const QString service = QStringLiteral("org.kde.keyboard");
        const QString path = QStringLiteral("/Layouts");

        MockKeyboardLayouts mock;
        mock.layouts = {
            {QStringLiteral("latam"), QString(), QStringLiteral("Español (latinoamericano)")},
            {QStringLiteral("us"), QStringLiteral("EN"), QStringLiteral("English (US)")},
        };
        mock.currentIndex = 0;
        auto *adaptor = new MockKeyboardLayoutsAdaptor(&mock);

        QVERIFY(bus.registerService(service));
        auto cleanup = qScopeGuard([&] {
            bus.unregisterObject(path);
            bus.unregisterService(service);
        });
        QVERIFY(bus.registerObject(path, &mock));

        KeyboardLayoutControl control(nullptr, bus);
        QCOMPARE(control.available(), false);
        QCOMPARE(control.layoutCount(), 0);

        control.setActive(true);
        QTRY_COMPARE(control.available(), true);
        QCOMPARE(control.layoutCount(), 2);
        QCOMPARE(control.currentIndex(), 0);
        QCOMPARE(control.currentShortName(), QStringLiteral("latam"));
        QCOMPARE(control.currentDisplayName(), QStringLiteral("LATAM"));
        QCOMPARE(control.currentLongName(), QStringLiteral("Español (latinoamericano)"));

        // Explicit setLayout updates via layoutChanged signal and uses custom displayName badge.
        QVERIFY(!control.setLayout(-1));
        QVERIFY(!control.setLayout(2));
        QVERIFY(control.setLayout(1));
        QTRY_COMPARE(control.currentIndex(), 1);
        QCOMPARE(control.currentShortName(), QStringLiteral("us"));
        QCOMPARE(control.currentDisplayName(), QStringLiteral("EN"));
        QCOMPARE(control.currentLongName(), QStringLiteral("English (US)"));

        // Cycling forward and backward emits layoutChanged and wraps cleanly.
        QVERIFY(control.switchToNextLayout());
        QTRY_COMPARE(control.currentIndex(), 0);
        QCOMPARE(mock.nextCalls, 1);

        QVERIFY(control.switchToPreviousLayout());
        QTRY_COMPARE(control.currentIndex(), 1);
        QCOMPARE(mock.prevCalls, 1);

        // layoutListChanged reloads the updated layout list.
        mock.layouts.append({QStringLiteral("de\n"), QString(), QStringLiteral("German\t(DE)")});
        emit adaptor->layoutListChanged();
        QTRY_COMPARE(control.layoutCount(), 3);
        const QVariantMap third = control.layouts().at(2).toMap();
        QCOMPARE(third.value(QStringLiteral("shortName")).toString(), QStringLiteral("de"));
        QCOMPARE(third.value(QStringLiteral("badge")).toString(), QStringLiteral("DE"));
        QCOMPARE(third.value(QStringLiteral("longName")).toString(), QStringLiteral("German(DE)"));

        // Service disappearance clears availability without errors; reappearance restores it.
        QVERIFY(bus.unregisterService(service));
        QTRY_COMPARE(control.available(), false);
        QCOMPARE(control.layoutCount(), 0);

        QVERIFY(bus.registerService(service));
        QTRY_COMPARE(control.available(), true);
        QCOMPARE(control.layoutCount(), 3);

        control.setActive(false);
        QCOMPARE(control.available(), false);
        QCOMPARE(control.layoutCount(), 0);
    }
};

QTEST_MAIN(KeyboardLayoutControlTest)
#include "keyboard_layout_control_test.moc"
