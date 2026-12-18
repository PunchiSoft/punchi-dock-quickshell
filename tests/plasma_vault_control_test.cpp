// SPDX-License-Identifier: GPL-3.0-or-later
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QSignalSpy>
#include <QtTest>

#include "adapters/kde/native/desktop/plasmavaultcontrol.h"

struct MockVaultInfo {
    QString name;
    QString device;
    QString mountPoint;
    quint16 status = 2;
    QString message;
    QStringList activities;
    bool isOfflineOnly = false;
};
Q_DECLARE_METATYPE(MockVaultInfo)
Q_DECLARE_METATYPE(QList<MockVaultInfo>)

static QDBusArgument &operator<<(QDBusArgument &arg, const MockVaultInfo &info)
{
    arg.beginStructure();
    arg << info.name << info.device << info.mountPoint << info.status
        << info.message << info.activities << info.isOfflineOnly;
    arg.endStructure();
    return arg;
}

static const QDBusArgument &operator>>(const QDBusArgument &arg, MockVaultInfo &info)
{
    arg.beginStructure();
    arg >> info.name >> info.device >> info.mountPoint >> info.status
        >> info.message >> info.activities >> info.isOfflineOnly;
    arg.endStructure();
    return arg;
}

class MockPlasmaVaultService : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.plasmavault")
public:
    explicit MockPlasmaVaultService(QDBusConnection bus, QObject *parent = nullptr)
        : QObject(parent)
        , m_bus(std::move(bus))
    {
    }

    QList<MockVaultInfo> vaults;
    QStringList calls;

    void emitAdded(const MockVaultInfo &info)
    {
        QDBusMessage sig = QDBusMessage::createSignal(
            QStringLiteral("/modules/plasmavault"),
            QStringLiteral("org.kde.plasmavault"),
            QStringLiteral("vaultAdded"));
        sig << QVariant::fromValue(info);
        m_bus.send(sig);
    }

    void emitChanged(const MockVaultInfo &info)
    {
        QDBusMessage sig = QDBusMessage::createSignal(
            QStringLiteral("/modules/plasmavault"),
            QStringLiteral("org.kde.plasmavault"),
            QStringLiteral("vaultChanged"));
        sig << QVariant::fromValue(info);
        m_bus.send(sig);
    }

    void emitRemoved(const QString &device)
    {
        QDBusMessage sig = QDBusMessage::createSignal(
            QStringLiteral("/modules/plasmavault"),
            QStringLiteral("org.kde.plasmavault"),
            QStringLiteral("vaultRemoved"));
        sig << device;
        m_bus.send(sig);
    }

public slots:
    QList<MockVaultInfo> availableDevices()
    {
        calls.append(QStringLiteral("availableDevices"));
        return vaults;
    }

    bool hasOpenVaults() const
    {
        for (const auto &v : vaults) {
            if (v.status == PlasmaVaultControl::Opened)
                return true;
        }
        return false;
    }

    void openVault(const QString &device) { calls.append(QStringLiteral("open:") + device); }
    void closeVault(const QString &device) { calls.append(QStringLiteral("close:") + device); }
    void forceCloseVault(const QString &device) { calls.append(QStringLiteral("forceClose:") + device); }
    void openVaultInFileManager(const QString &device) { calls.append(QStringLiteral("browse:") + device); }
    void configureVault(const QString &device) { calls.append(QStringLiteral("configure:") + device); }
    void requestNewVault() { calls.append(QStringLiteral("new")); }
    void requestImportVault() { calls.append(QStringLiteral("import")); }
    void closeAllVaults() { calls.append(QStringLiteral("closeAll")); }

private:
    QDBusConnection m_bus;
};

class PlasmaVaultControlTest : public QObject
{
    Q_OBJECT
private slots:
    void initTestCase()
    {
        qDBusRegisterMetaType<MockVaultInfo>();
        qDBusRegisterMetaType<QList<MockVaultInfo>>();
    }

    void staysInactiveAndUnavailableWithoutService()
    {
        auto bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());

        PlasmaVaultControl control(nullptr, bus);
        QCOMPARE(control.active(), false);
        QCOMPARE(control.available(), false);
        QCOMPARE(control.vaultCount(), 0);
        QCOMPARE(control.hasOpenVaults(), false);

        // Actions reject cleanly while inactive/unavailable.
        QVERIFY(!control.requestNewVault());
        QVERIFY(!control.openVault(QStringLiteral("/home/user/.local/share/plasma-vault/work.enc")));

        control.setActive(true);
        QTest::qWait(60);
        QCOMPARE(control.available(), false);
        QCOMPARE(control.vaultCount(), 0);
    }

    void discoversVaultsTracksSignalsAndDispatchesActions()
    {
        auto bus = QDBusConnection::sessionBus();
        QVERIFY(bus.isConnected());

        MockPlasmaVaultService mock(bus);
        const QString workDev = QStringLiteral("/home/user/.local/share/plasma-vault/work.enc");
        const QString taxDev = QStringLiteral("/home/user/.local/share/plasma-vault/taxes.enc");
        mock.vaults = {
            {QStringLiteral("Work"), workDev, QStringLiteral("/home/user/Vaults/Work"),
             PlasmaVaultControl::Opened, QString(), {QStringLiteral("default")}, false},
            {QStringLiteral("Taxes"), taxDev, QStringLiteral("/home/user/Vaults/Taxes"),
             PlasmaVaultControl::Closed, QString(), {}, true},
        };

        QVERIFY(bus.registerService(QStringLiteral("org.kde.kded6")));
        QVERIFY(bus.registerObject(QStringLiteral("/modules/plasmavault"), &mock,
            QDBusConnection::ExportAllSlots));
        auto cleanup = qScopeGuard([&bus]() {
            bus.unregisterObject(QStringLiteral("/modules/plasmavault"));
            bus.unregisterService(QStringLiteral("org.kde.kded6"));
        });

        PlasmaVaultControl control(nullptr, bus);
        control.setActive(true);

        QTRY_COMPARE(control.available(), true);
        QTRY_COMPARE(control.vaultCount(), 2);
        QCOMPARE(control.openCount(), 1);
        QCOMPARE(control.hasOpenVaults(), true);
        QCOMPARE(control.statusText(), QStringLiteral("1 vault unlocked"));

        const QVariantMap first = control.vaults().at(0).toMap();
        QCOMPARE(first.value(QStringLiteral("name")).toString(), QStringLiteral("Work"));
        QCOMPARE(first.value(QStringLiteral("device")).toString(), workDev);
        QCOMPARE(first.value(QStringLiteral("isOpened")).toBool(), true);
        QCOMPARE(first.value(QStringLiteral("statusKey")).toString(), QStringLiteral("opened"));

        const QVariantMap second = control.vaults().at(1).toMap();
        QCOMPARE(second.value(QStringLiteral("name")).toString(), QStringLiteral("Taxes"));
        QCOMPARE(second.value(QStringLiteral("isClosed")).toBool(), true);
        QCOMPARE(second.value(QStringLiteral("isOfflineOnly")).toBool(), true);

        // Live actions dispatch over D-Bus; unknown or malformed devices are rejected.
        QVERIFY(!control.openVault(QStringLiteral("/unknown/vault.enc")));
        QVERIFY(!control.openVault(QStringLiteral("bad\npath")));
        QVERIFY(control.openVault(taxDev));
        QVERIFY(control.closeVault(workDev));
        QVERIFY(control.forceCloseVault(workDev));
        QVERIFY(control.openVaultInFileManager(workDev));
        QVERIFY(control.configureVault(taxDev));
        QVERIFY(control.requestNewVault());
        QVERIFY(control.requestImportVault());
        QVERIFY(control.closeAllVaults());

        QTRY_VERIFY(mock.calls.contains(QStringLiteral("open:") + taxDev));
        QTRY_VERIFY(mock.calls.contains(QStringLiteral("close:") + workDev));
        QTRY_VERIFY(mock.calls.contains(QStringLiteral("forceClose:") + workDev));
        QTRY_VERIFY(mock.calls.contains(QStringLiteral("browse:") + workDev));
        QTRY_VERIFY(mock.calls.contains(QStringLiteral("configure:") + taxDev));
        QTRY_VERIFY(mock.calls.contains(QStringLiteral("new")));
        QTRY_VERIFY(mock.calls.contains(QStringLiteral("import")));
        QTRY_VERIFY(mock.calls.contains(QStringLiteral("closeAll")));

        // Live vaultChanged signal transitions Taxes to Opened.
        mock.emitChanged({QStringLiteral("Taxes"), taxDev, QStringLiteral("/home/user/Vaults/Taxes"),
            PlasmaVaultControl::Opened, QString(), {}, true});
        QTRY_COMPARE(control.openCount(), 2);
        QCOMPARE(control.statusText(), QStringLiteral("2 vaults unlocked"));

        // Live vaultAdded signal adds a third vault in Error state.
        const QString backupDev = QStringLiteral("/home/user/.local/share/plasma-vault/backup.enc");
        mock.emitAdded({QStringLiteral("Backup"), backupDev, QStringLiteral("/home/user/Vaults/Backup"),
            PlasmaVaultControl::Error, QStringLiteral("Backend missing"), {}, false});
        QTRY_COMPARE(control.vaultCount(), 3);
        const QVariantMap third = control.vaults().at(2).toMap();
        QCOMPARE(third.value(QStringLiteral("isError")).toBool(), true);
        QCOMPARE(third.value(QStringLiteral("message")).toString(), QStringLiteral("Backend missing"));

        // Live vaultRemoved signal drops Work and updates openCount.
        mock.emitRemoved(workDev);
        QTRY_COMPARE(control.vaultCount(), 2);
        QCOMPARE(control.openCount(), 1);

        // Deactivating clears state and ignores subsequent signals.
        control.setActive(false);
        QCOMPARE(control.available(), false);
        QCOMPARE(control.vaultCount(), 0);
        QCOMPARE(control.openCount(), 0);
        mock.emitRemoved(taxDev);
        QTest::qWait(40);
        QCOMPARE(control.available(), false);
    }
};

QTEST_MAIN(PlasmaVaultControlTest)
#include "plasma_vault_control_test.moc"
