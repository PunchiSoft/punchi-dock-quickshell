// SPDX-License-Identifier: GPL-3.0-or-later
// Deterministic isolation tests for the native KWin tiling-editor action.
//
// The test binary must run through scripts-dev/run-private-bus.py: that wrapper
// starts a session bus with no host service-activation directory, so the fake
// KGlobalAccel below is the only org.kde.kglobalaccel the adapter can reach and
// the developer's Plasma session is never contacted. The fake lives on a second
// connection to that private bus so calls cross the bus daemon instead of taking
// QtDBus's same-thread shortcut, which lets the error and timeout replies behave
// exactly like a remote KGlobalAccel.
#include <QtTest>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusContext>
#include <QDBusError>
#include <QDBusMessage>
#include <QDir>
#include <QFileInfo>
#include <QRegularExpression>
#include <QVariant>
#include <KGlobalShortcutInfo>

#include "adapters/kde/native/windows/kwintilingeditor.h"

namespace {
const QString kGlobalAccelService = QStringLiteral("org.kde.kglobalaccel");
const QString kComponentPath = QStringLiteral("/component/kwin");
const QString kAccelPath = QStringLiteral("/kglobalaccel");
const QString kKWinService = QStringLiteral("org.kde.KWin");
const QString kKWinPath = QStringLiteral("/KWin");
const QString kFakeConnection = QStringLiteral("punchi-kglobalaccel-test");
} // namespace

class FakeKGlobalAccel final : public QObject, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kglobalaccel.Component")
public:
    enum class ReplyMode { Normal, Error, Timeout };
    QStringList actionNames{QStringLiteral("Edit Tiles")};
    ReplyMode namesMode = ReplyMode::Normal;
    ReplyMode invokeMode = ReplyMode::Normal;
    int namesCalls = 0;
    int invokeCalls = 0;
    QString lastAction;
public slots:
    QStringList shortcutNames();
    void invokeShortcut(const QString &actionName);
};

class FakeKWin final : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.KWin")
public:
    int reconfigureCalls = 0;
public slots:
    void reconfigure() { ++reconfigureCalls; }
};

class FakeShortcutLookup final : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.KGlobalAccel")
public:
    QList<QKeySequence> keys;
    QStringList lastAction;
public slots:
    QList<QKeySequence> shortcutKeys(const QStringList &action)
    {
        lastAction = action;
        return keys;
    }
};

class KWinTilingEditorTest final : public QObject
{
    Q_OBJECT
private:
    FakeKGlobalAccel m_component;
    FakeKWin m_kwin;
    FakeShortcutLookup m_shortcuts;
    QDBusConnection m_fakeBus = QDBusConnection(QStringLiteral("invalid"));
    bool m_componentRegistered = false;
    bool m_kwinRegistered = false;

    // The wrapper deletes its temporary XDG tree after the test; these helpers
    // only read it to prove that opening the editor writes nothing.
    static QStringList directoryState(const QString &path)
    {
        QStringList state;
        const QDir directory(path);
        if (path.isEmpty() || !directory.exists()) return state;
        const auto entries = directory.entryInfoList(
            QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot);
        for (const auto &entry : entries) {
            state << entry.absoluteFilePath() + QLatin1Char(':')
                    + (entry.isFile() ? QString::number(entry.size()) : QStringLiteral("dir"));
        }
        return state;
    }
    static QStringList userStateSnapshot()
    {
        return directoryState(qEnvironmentVariable("XDG_CONFIG_HOME"))
            + directoryState(qEnvironmentVariable("XDG_STATE_HOME"));
    }
    bool registerFake()
    {
        if (!m_fakeBus.isConnected()) return false;
        if (!m_componentRegistered) {
            if (!m_fakeBus.registerService(kGlobalAccelService)
                || !m_fakeBus.registerObject(kComponentPath, &m_component,
                    QDBusConnection::ExportAllSlots)
                || !m_fakeBus.registerObject(kAccelPath, &m_shortcuts,
                    QDBusConnection::ExportAllSlots)) {
                return false;
            }
            m_componentRegistered = true;
        }
        if (!m_kwinRegistered) {
            if (!m_fakeBus.registerService(kKWinService)
                || !m_fakeBus.registerObject(kKWinPath, &m_kwin,
                    QDBusConnection::ExportAllSlots)) {
                return false;
            }
            m_kwinRegistered = true;
        }
        return true;
    }
    void unregisterFake()
    {
        if (!m_fakeBus.isConnected()) return;
        if (m_componentRegistered) {
            m_fakeBus.unregisterObject(kComponentPath);
            m_fakeBus.unregisterObject(kAccelPath);
            m_fakeBus.unregisterService(kGlobalAccelService);
            m_componentRegistered = false;
        }
        if (m_kwinRegistered) {
            m_fakeBus.unregisterObject(kKWinPath);
            m_fakeBus.unregisterService(kKWinService);
            m_kwinRegistered = false;
        }
    }
    void resetFake()
    {
        m_component.actionNames = {QStringLiteral("Edit Tiles")};
        m_component.namesMode = FakeKGlobalAccel::ReplyMode::Normal;
        m_component.invokeMode = FakeKGlobalAccel::ReplyMode::Normal;
        m_component.namesCalls = 0;
        m_component.invokeCalls = 0;
        m_component.lastAction.clear();
        m_kwin.reconfigureCalls = 0;
        m_shortcuts.keys.clear();
        m_shortcuts.lastAction.clear();
    }

private slots:
    void initTestCase()
    {
        QVERIFY(QDBusConnection::sessionBus().isConnected());
        // The wrapper's private bus path proves this cannot be the host session.
        QVERIFY2(qEnvironmentVariable("DBUS_SESSION_BUS_ADDRESS").contains(
                     QStringLiteral("punchi-model-bus-")),
            "run this test through scripts-dev/run-private-bus.py");
        m_fakeBus = QDBusConnection::connectToBus(QDBusConnection::SessionBus, kFakeConnection);
        QVERIFY(m_fakeBus.isConnected());
        QVERIFY(registerFake());
    }
    void init()
    {
        resetFake();
        QVERIFY(registerFake());
    }
    void cleanupTestCase()
    {
        unregisterFake();
        QDBusConnection::disconnectFromBus(kFakeConnection);
        // The named connection no longer exists, so the private bus has no
        // leftover test endpoint and no owned service name.
        QVERIFY(!QDBusConnection(kFakeConnection).isConnected());
        QVERIFY(!QDBusConnection::sessionBus().interface()->isServiceRegistered(
            kGlobalAccelService));
    }

    // Available path: the button enables only after KWin's exact action name is
    // advertised, and one click invokes that native action once. No KWin
    // reconfigure call and no file write may happen.
    void opensTheNativeActionWhenAvailable()
    {
        const auto before = userStateSnapshot();
        KWinTilingEditor editor;
        QTRY_VERIFY_WITH_TIMEOUT(editor.availabilityKnown(), 5000);
        QVERIFY(editor.available());
        QCOMPARE(m_component.namesCalls, 1);
        QVERIFY(editor.open());
        QTRY_COMPARE(m_component.invokeCalls, 1);
        QCOMPARE(m_component.lastAction, QStringLiteral("Edit Tiles"));
        QCOMPARE(m_kwin.reconfigureCalls, 0);
        // Give a late reply or stray write a chance to appear before asserting.
        QTest::qWait(100);
        QCOMPARE(userStateSnapshot(), before);
        QVERIFY(editor.available());
    }

    // Unavailable path: KGlobalAccel exists but does not advertise the KWin
    // "Edit Tiles" action. The button must stay disabled and dispatch nothing.
    void missingActionDisablesTheEditor()
    {
        m_component.actionNames = {QStringLiteral("Toggle Tiling")};
        KWinTilingEditor editor;
        QTRY_VERIFY_WITH_TIMEOUT(editor.availabilityKnown(), 5000);
        QVERIFY(!editor.available());
        QVERIFY(!editor.open());
        QCOMPARE(m_component.invokeCalls, 0);
    }

    // Unavailable path: no KGlobalAccel service at all.
    void missingServiceDisablesTheEditor()
    {
        unregisterFake();
        KWinTilingEditor editor;
        QTRY_VERIFY_WITH_TIMEOUT(editor.availabilityKnown(), 5000);
        QVERIFY(!editor.available());
        QVERIFY(!editor.open());
        QCOMPARE(m_component.invokeCalls, 0);
    }

    // Unavailable path: the action query fails instead of returning a list.
    void shortcutQueryErrorDisablesTheEditor()
    {
        m_component.namesMode = FakeKGlobalAccel::ReplyMode::Error;
        KWinTilingEditor editor;
        QTRY_VERIFY_WITH_TIMEOUT(editor.availabilityKnown(), 5000);
        QVERIFY(!editor.available());
        QVERIFY(!editor.open());
        QCOMPARE(m_component.invokeCalls, 0);
    }

    // Unavailable path: the action query times out. The GUI thread stays free
    // because the probe has a bounded deadline.
    void shortcutQueryTimeoutDisablesTheEditor()
    {
        m_component.namesMode = FakeKGlobalAccel::ReplyMode::Timeout;
        KWinTilingEditor editor;
        QTRY_VERIFY_WITH_TIMEOUT(editor.availabilityKnown(), 8000);
        QVERIFY(!editor.available());
        QVERIFY(!editor.open());
        QCOMPARE(m_component.invokeCalls, 0);
    }

    // A failed invocation is a real editor failure, not an unavailability: the
    // action stays enabled and a later click can succeed.
    void invocationFailureKeepsTheActionAvailable()
    {
        m_component.invokeMode = FakeKGlobalAccel::ReplyMode::Error;
        KWinTilingEditor editor;
        QTRY_VERIFY_WITH_TIMEOUT(editor.availabilityKnown(), 5000);
        QVERIFY(editor.available());
        QTest::ignoreMessage(QtWarningMsg,
            QRegularExpression(QStringLiteral("could not open the native KWin tiling editor")));
        QVERIFY(editor.open());
        QTRY_COMPARE(m_component.invokeCalls, 1);
        QVERIFY(editor.available());
        m_component.invokeMode = FakeKGlobalAccel::ReplyMode::Normal;
        QVERIFY(editor.open());
        QTRY_COMPARE(m_component.invokeCalls, 2);
        QCOMPARE(m_component.lastAction, QStringLiteral("Edit Tiles"));
    }

    // The settings page refreshes the probe when it opens; a transient failure
    // must then enable the button without a shell restart.
    void refreshReprobesTheAction()
    {
        m_component.namesMode = FakeKGlobalAccel::ReplyMode::Error;
        KWinTilingEditor editor;
        QTRY_VERIFY_WITH_TIMEOUT(editor.availabilityKnown(), 5000);
        QVERIFY(!editor.available());
        m_component.namesMode = FakeKGlobalAccel::ReplyMode::Normal;
        editor.refresh();
        QTRY_VERIFY_WITH_TIMEOUT(editor.available(), 5000);
        QVERIFY(editor.open());
        QTRY_COMPARE(m_component.invokeCalls, 1);
    }

    // A late KGlobalAccel or KWin start enables the button; losing the service
    // disables it again, so the enabled state never outlives the native action.
    void serviceOwnerChangesUpdateAvailability()
    {
        unregisterFake();
        KWinTilingEditor editor;
        QTRY_VERIFY_WITH_TIMEOUT(editor.availabilityKnown(), 5000);
        QVERIFY(!editor.available());
        QVERIFY(registerFake());
        QTRY_VERIFY_WITH_TIMEOUT(editor.available(), 5000);
        unregisterFake();
        QTRY_VERIFY_WITH_TIMEOUT(!editor.available(), 8000);
        QVERIFY(!editor.open());
        QCOMPARE(m_component.invokeCalls, 0);
    }

    void reportsConfiguredShortcutWithoutRequiringOneToOpen()
    {
        const QKeySequence defaultShortcut(Qt::META | Qt::Key_T);
        m_shortcuts.keys = {defaultShortcut};
        KWinTilingEditor editor;
        QTRY_COMPARE(editor.shortcutText(), defaultShortcut.toString(QKeySequence::NativeText));
        QCOMPARE(m_shortcuts.lastAction,
            (QStringList{QStringLiteral("kwin"), QStringLiteral("Edit Tiles"), QString(), QString()}));

        const QKeySequence remappedShortcut(Qt::CTRL | Qt::ALT | Qt::Key_Y);
        m_shortcuts.keys = {remappedShortcut};
        editor.refresh();
        QTRY_COMPARE(editor.shortcutText(), remappedShortcut.toString(QKeySequence::NativeText));

        m_shortcuts.keys.clear();
        editor.refresh();
        QTRY_VERIFY(editor.shortcutText().isEmpty());
        QVERIFY(editor.available());
        QVERIFY(editor.open());
        QTRY_COMPARE(m_component.invokeCalls, 1);
    }
};

QStringList FakeKGlobalAccel::shortcutNames()
{
    ++namesCalls;
    switch (namesMode) {
    case ReplyMode::Error:
        sendErrorReply(QDBusError::Failed, QStringLiteral("fake shortcutNames failure"));
        return {};
    case ReplyMode::Timeout:
        // Never answer: the adapter's bounded probe deadline must decide.
        setDelayedReply(true);
        return {};
    case ReplyMode::Normal:
        break;
    }
    return actionNames;
}

void FakeKGlobalAccel::invokeShortcut(const QString &actionName)
{
    ++invokeCalls;
    lastAction = actionName;
    switch (invokeMode) {
    case ReplyMode::Error:
        sendErrorReply(QDBusError::Failed, QStringLiteral("fake invokeShortcut failure"));
        return;
    case ReplyMode::Timeout:
        setDelayedReply(true);
        return;
    case ReplyMode::Normal:
        return;
    }
}

QTEST_GUILESS_MAIN(KWinTilingEditorTest)
#include "kwin_tiling_editor_test.moc"
