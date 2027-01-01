// SPDX-License-Identifier: GPL-3.0-or-later
#include "runningapplications.h"
#include "desktopentry.h"
#include "../../window-state/taskidentity.h"
#include "../windows/thumbnailimageprovider.h"
#include <QBuffer>
#include <QFileInfo>
#include <QGuiApplication>
#include <QScreen>
#include <QJsonObject>
#include <QTimer>
#include <QImage>
#include <QImageReader>
#include <QQmlEngine>
#include <climits>
#include <cmath>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QMap>

namespace {
QString normalized(QString id)
{
    // Keep the published running ids in step with normalizedApplicationId:
    // packages that install "<id>.desktop.desktop" still match their catalogue
    // row through the window class.
    while (id.endsWith(QLatin1String(".desktop"))) id.chop(8);
    return isValidDesktopId(id) ? id : QString();
}
}

RunningApplications::RunningApplications(QObject *parent)
    : QObject(parent), m_visibility(this), m_activation(&m_process, this)
{
    m_restartTimer.setSingleShot(true);
    connect(&m_restartTimer, &QTimer::timeout, this, &RunningApplications::launch);
    if (auto *app = qobject_cast<QGuiApplication *>(QCoreApplication::instance())) {
        connect(app, &QGuiApplication::screenRemoved, this, [this](QScreen *screen) {
            // A destroyed dock does not necessarily publish a final empty layout.
            setMinimizeGeometry(screen->name(), {});
        });
    }
    connect(&m_process, &QProcess::started, this, [this]() {
        m_uptime.start();
        if (m_desktopPreviewsRequested)
            requestDesktopPreviews();
    });
    connect(&m_process, &QProcess::readyReadStandardOutput, this, &RunningApplications::consume);
    connect(&m_process, &QProcess::readyReadStandardError, this, [this]() {
        const QByteArray diagnostic = m_process.readAllStandardError();
        if (!diagnostic.isEmpty()) qWarning().noquote() << "Punchi window backend:" << QString::fromUtf8(diagnostic.left(4096)).trimmed();
    });
    connect(&m_process, &QProcess::finished, this, [this](int code) {
        update(false);
        m_buffer.clear();
        if (m_stopping) return;
        qWarning() << "Punchi window backend: exited unexpectedly with code" << code;
        scheduleRestart();
    });
    connect(&m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        update(false);
        if (error != QProcess::FailedToStart || m_stopping) return;
        qWarning() << "Punchi window backend: could not start";
        scheduleRestart();
    });
}
RunningApplications::~RunningApplications() { stop(); }

void RunningApplications::componentComplete()
{
    m_complete = true;
    if (auto *engine = qmlEngine(this)) {
        if (auto *existing = engine->imageProvider(QStringLiteral("punchi-thumbnail")))
            m_thumbnailProvider = qobject_cast<ThumbnailImageProvider *>(existing);
        if (!m_thumbnailProvider) {
            m_thumbnailProvider = new ThumbnailImageProvider;
            engine->addImageProvider(QStringLiteral("punchi-thumbnail"), m_thumbnailProvider);
        }
        if (auto *existingIcons = engine->imageProvider(QStringLiteral("punchi-app-icon")))
            m_appIconProvider = qobject_cast<ThumbnailImageProvider *>(existingIcons);
        if (!m_appIconProvider) {
            m_appIconProvider = new ThumbnailImageProvider;
            engine->addImageProvider(QStringLiteral("punchi-app-icon"), m_appIconProvider);
        }
    }
    restart();
}
void RunningApplications::setExecutable(const QString &value)
{
    if (value == m_executable) return;
    m_executable = value;
    emit executableChanged();
    if (m_complete) restart();
}
void RunningApplications::setEnabled(bool value)
{
    if (value == m_enabled) return;
    m_enabled = value;
    emit enabledChanged();
    if (m_complete) restart();
}
bool RunningApplications::isRunning(const QString &desktopId) const
{
    return m_available && m_ids.contains(normalized(desktopId));
}
int RunningApplications::windowCount(const QString &desktopId) const
{
    if (!m_available) return -1;
    const QString id = normalized(desktopId);
    if (id.isEmpty()) return 0;
    for (const auto &value : m_applicationEntries) {
        const auto entry = value.toMap();
        if (entry.value(QStringLiteral("desktopId")).toString() != id) continue;
        const int count = entry.value(QStringLiteral("windowCount"), -1).toInt();
        return count >= 0 && count <= 4096 ? count : -1;
    }
    return 0;
}
QString RunningApplications::iconSource(const QString &desktopId) const
{
    if (!m_available) return {};
    const QString id = normalized(desktopId);
    if (id.isEmpty()) return {};
    for (const auto &value : m_applicationEntries) {
        const auto entry = value.toMap();
        if (entry.value(QStringLiteral("desktopId")).toString() != id) continue;
        return entry.value(QStringLiteral("iconSource")).toString();
    }
    return {};
}
bool RunningApplications::acceptAppIcon(const QJsonObject &object)
{
    static const QRegularExpression tokenPattern(QStringLiteral("^icon-[0-9a-f]{16}$"));
    const QString token = object.value(QStringLiteral("token")).toString();
    const QString mime = object.value(QStringLiteral("mime")).toString();
    const QString data = object.value(QStringLiteral("data")).toString();
    if (!tokenPattern.match(token).hasMatch() || mime != QLatin1String("image/png")
        || data.isEmpty() || data.size() > 90000) return false;
    QByteArray png = QByteArray::fromBase64(data.toLatin1());
    if (png.isEmpty() || png.size() > 65536) return false;
    QBuffer buffer(&png);
    if (!buffer.open(QIODevice::ReadOnly)) return false;
    QImageReader reader(&buffer, "PNG");
    const QSize declaredSize = reader.size();
    if (!declaredSize.isValid() || declaredSize.width() <= 0 || declaredSize.height() <= 0
        || declaredSize.width() > 128 || declaredSize.height() > 128) return false;
    const QImage image = reader.read();
    if (image.isNull() || image.width() <= 0 || image.height() <= 0
        || image.width() > 128 || image.height() > 128) return false;
    if (!m_appIconTokens.contains(token) && m_appIconTokens.size() >= 128) return false;
    if (m_appIconProvider) m_appIconProvider->insert(token, image);
    m_appIconTokens.insert(token);
    if (m_referencedIconTokens.contains(token))
        scheduleIconRefresh();
    return true;
}
void RunningApplications::scheduleIconRefresh()
{
    if (m_iconRefreshScheduled || !m_available) return;
    m_iconRefreshScheduled = true;
    QTimer::singleShot(0, this, &RunningApplications::flushIconRefresh);
}
void RunningApplications::flushIconRefresh()
{
    m_iconRefreshScheduled = false;
    if (!m_available) return;
    bool updated = false;
    for (int i = 0; i < m_applicationEntries.size(); ++i) {
        auto entry = m_applicationEntries[i].toMap();
        const QString id = entry.value(QStringLiteral("desktopId")).toString();
        const QString token = m_iconTokenByDesktopId.value(id);
        const QString nextSource = (!token.isEmpty() && m_appIconTokens.contains(token))
            ? QStringLiteral("image://punchi-app-icon/") + token : QString();
        if (entry.value(QStringLiteral("iconSource")).toString() == nextSource) continue;
        entry.insert(QStringLiteral("iconSource"), nextSource);
        m_applicationEntries[i] = entry;
        updated = true;
    }
    if (!updated) return;
    m_revision = m_revision == INT_MAX ? 0 : m_revision + 1;
    emit changed();
}

QVariantMap RunningApplications::windowActions(const QString &desktopId) const
{
    return m_available ? m_windowActions.value(normalized(desktopId)).toMap() : QVariantMap();
}

int RunningApplications::requestThumbnail(const QString &desktopId, int maxWidth, int maxHeight)
{
    return requestWindowThumbnail(desktopId, {}, maxWidth, maxHeight);
}

int RunningApplications::requestWindowThumbnail(const QString &desktopId, const QString &winId,
    int maxWidth, int maxHeight)
{
    const QString id = normalized(desktopId);
    const QString handle = winId.trimmed();
    if (!m_available || id.isEmpty() || maxWidth < 64 || maxWidth > 1024
        || maxHeight < 64 || maxHeight > 1024 || m_process.state() != QProcess::Running
        || m_pendingThumbnails.size() >= 4 || m_process.bytesToWrite() > 16384) return 0;
    if (!handle.isEmpty() && !isValidWindowHandle(handle)) return 0;
    do { m_nextThumbnailId = m_nextThumbnailId == INT_MAX ? 1 : m_nextThumbnailId + 1; }
    while (m_pendingThumbnails.contains(m_nextThumbnailId));
    QJsonObject request{{QStringLiteral("version"), 1},
        {QStringLiteral("type"), QStringLiteral("thumbnail")},
        {QStringLiteral("requestId"), m_nextThumbnailId},
        {QStringLiteral("desktopId"), id},
        {QStringLiteral("maxWidth"), maxWidth},
        {QStringLiteral("maxHeight"), maxHeight}};
    if (!handle.isEmpty()) request.insert(QStringLiteral("winId"), handle);
    const QByteArray bytes = QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n';
    if (m_process.write(bytes) != bytes.size()) return 0;
    auto *timer = new QTimer(this);
    timer->setSingleShot(true);
    timer->setInterval(5000);
    const int requestId = m_nextThumbnailId;
    connect(timer, &QTimer::timeout, this, [this, requestId]() {
        completeThumbnail(requestId, QStringLiteral("unavailable"));
    });
    m_pendingThumbnails.insert(requestId, {id, handle, timer});
    timer->start();
    return requestId;
}

bool RunningApplications::requestWindowGroup(const QString &desktopId)
{
    const QString id = normalized(desktopId);
    if (!m_available || id.isEmpty() || m_process.state() != QProcess::Running) return false;
    m_groupGeneration = m_groupGeneration == INT_MAX ? 1 : m_groupGeneration + 1;
    // Do not emit an empty previewGroupChanged() synchronously before the helper
    // replies, or the dock mistakes the reset for an empty group and cancels hover.
    m_previewGroupDesktopId = id;
    m_previewGroupWindows.clear();
    m_previewGroupResolved = false;
    const QJsonObject request{
        {QStringLiteral("type"), QStringLiteral("window-group")},
        {QStringLiteral("generation"), m_groupGeneration},
        {QStringLiteral("desktopId"), id}
    };
    return m_process.write(QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n') > 0;
}

void RunningApplications::clearWindowGroup()
{
    const bool hadGroup = !m_previewGroupDesktopId.isEmpty()
        || !m_previewGroupWindows.isEmpty() || m_previewGroupResolved;
    m_groupGeneration = m_groupGeneration == INT_MAX ? 1 : m_groupGeneration + 1;
    m_previewGroupDesktopId.clear();
    m_previewGroupWindows.clear();
    m_previewGroupResolved = false;
    if (m_process.state() == QProcess::Running) {
        const QJsonObject request{
            {QStringLiteral("type"), QStringLiteral("window-group")},
            {QStringLiteral("generation"), 0}
        };
        m_process.write(QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n');
    }
    if (hadGroup) emit previewGroupChanged();
}

int RunningApplications::activateExactWindow(const QString &desktopId, const QString &winId)
{
    return m_activation.requestActivateExact(desktopId, winId);
}

int RunningApplications::closeExactWindow(const QString &desktopId, const QString &winId)
{
    return m_activation.requestCloseWindow(desktopId, winId);
}

void RunningApplications::releaseThumbnail(int requestId)
{
    if (requestId <= 0) return;
    if (m_pendingThumbnails.contains(requestId))
        completeThumbnail(requestId, QStringLiteral("unavailable"));
    if (m_thumbnailProvider)
        m_thumbnailProvider->remove(QStringLiteral("thumbnail-") + QString::number(requestId));
}

void RunningApplications::completeThumbnail(int requestId, const QString &status,
    const QString &source, int width, int height)
{
    if (!m_pendingThumbnails.contains(requestId)) return;
    const auto pending = m_pendingThumbnails.take(requestId);
    pending.timer->stop();
    pending.timer->deleteLater();
    QTimer::singleShot(0, this, [this, requestId, desktopId = pending.desktopId,
            status, source, width, height]() {
        emit thumbnailReady(requestId, desktopId, status, source, width, height);
    });
}

bool RunningApplications::acceptThumbnailResult(const QJsonObject &object)
{
    const auto numberValue = object.value(QStringLiteral("requestId"));
    const double number = numberValue.toDouble();
    const QString desktopId = normalized(object.value(QStringLiteral("desktopId")).toString());
    const QString status = object.value(QStringLiteral("status")).toString();
    if (object.value(QStringLiteral("version")).toInt() != 1
        || object.value(QStringLiteral("type")).toString() != QLatin1String("thumbnail-result")
        || !numberValue.isDouble() || !std::isfinite(number) || number < 1 || number > INT_MAX
        || std::floor(number) != number || desktopId.isEmpty()
        || (status != QLatin1String("ok") && status != QLatin1String("unavailable")
            && status != QLatin1String("not-found") && status != QLatin1String("minimized")
            && status != QLatin1String("protected") && status != QLatin1String("capture-failed")
            && status != QLatin1String("timeout") && status != QLatin1String("too-large")))
        return false;
    const int requestId = int(number);
    if (!m_pendingThumbnails.contains(requestId)) return true;
    const auto &pending = m_pendingThumbnails.value(requestId);
    const QString replyWinId = object.value(QStringLiteral("winId")).toString().trimmed();
    if (pending.desktopId != desktopId || pending.winId != replyWinId) return false;
    if (status != QLatin1String("ok")) {
        completeThumbnail(requestId, status);
        return true;
    }
    const int width = object.value(QStringLiteral("width")).toInt();
    const int height = object.value(QStringLiteral("height")).toInt();
    const QString data = object.value(QStringLiteral("data")).toString();
    if (width <= 0 || height <= 0 || width > 1024 || height > 1024
        || data.isEmpty() || data.size() > 1000000) return false;
    const QByteArray body = QByteArray::fromBase64(data.toLatin1(),
        QByteArray::AbortOnBase64DecodingErrors);
    if (body.isEmpty()) return false;
    // A bounded transport still needs a decoder limit: a small PNG can declare
    // very large dimensions before the explicit width/height check below.
    const int previousAllocationLimit = QImageReader::allocationLimit();
    QImageReader::setAllocationLimit(32);
    QImage image = QImage::fromData(body);
    QImageReader::setAllocationLimit(previousAllocationLimit);
    if (image.isNull() || image.width() > 1024 || image.height() > 1024) return false;
    const QString token = QStringLiteral("thumbnail-") + QString::number(requestId);
    if (!m_thumbnailProvider) return false;
    m_thumbnailProvider->insert(token, image);
    completeThumbnail(requestId, QStringLiteral("ok"),
        QStringLiteral("image://punchi-thumbnail/") + token,
        image.width(), image.height());
    return true;
}

void RunningApplications::setMinimizeGeometry(const QString &screen, const QVariantList &entries,
    bool vertical)
{
    if (screen.isEmpty() || screen.size() > 128) return;
    IconRects rects;
    for (const auto &value : entries) {
        const auto entry = value.toMap();
        const QString id = normalized(entry.value(QStringLiteral("desktopId")).toString());
        const int x = entry.value(QStringLiteral("x")).toInt();
        const int y = entry.value(QStringLiteral("y")).toInt();
        const int width = entry.value(QStringLiteral("width")).toInt();
        const int height = entry.value(QStringLiteral("height")).toInt();
        if (id.isEmpty() || width <= 0 || height <= 0 || width > 4096 || height > 4096
            || x < 0 || y < 0 || x > 100000 || y > 100000) continue;
        rects.insert(id, QRect(x, y, width, height));
    }
    const bool rotated = m_verticalScreens.contains(screen) != vertical;
    m_iconRects.insert(screen, rects);
    if (vertical) m_verticalScreens.insert(screen);
    else m_verticalScreens.remove(screen);
    syncMinimizeGeometry(rotated ? screen : QString());
    if (rects.isEmpty()) {
        m_iconRects.remove(screen);
        m_sentIconRects.remove(screen);
        m_verticalScreens.remove(screen);
    }
}
void RunningApplications::syncMinimizeGeometry(const QString &rotatedScreen)
{
    if (m_process.state() != QProcess::Running) return;
    // The backend reads lines of at most 2048 bytes; leave room for the envelope.
    constexpr qsizetype MaximumPayload = 1024;
    for (auto screen = m_iconRects.cbegin(); screen != m_iconRects.cend(); ++screen) {
        IconRects &sent = m_sentIconRects[screen.key()];
        QJsonArray entries;
        QJsonArray removed;
        qsizetype payload = 0;
        const auto flush = [&]() {
            if (payload == 0) return;
            const QJsonObject request{{QStringLiteral("type"), QStringLiteral("minimize-geometry")},
                {QStringLiteral("screen"), screen.key()}, {QStringLiteral("entries"), entries},
                {QStringLiteral("removed"), removed},
                {QStringLiteral("vertical"), m_verticalScreens.contains(screen.key())}};
            m_process.write(QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n');
            entries = {};
            removed = {};
            payload = 0;
        };
        for (auto it = sent.begin(); it != sent.end();) {
            if (screen->contains(it.key()) && m_ids.contains(it.key())) { ++it; continue; }
            removed.append(it.key());
            payload += it.key().size() + 3;
            it = sent.erase(it);
            if (payload > MaximumPayload) flush();
        }
        for (auto it = screen->cbegin(); it != screen->cend(); ++it) {
            if (!m_ids.contains(it.key())) continue;
            // A new axis needs an offset even if the icon has not moved.
            if (screen.key() != rotatedScreen && sent.value(it.key()) == it.value()) continue;
            sent.insert(it.key(), it.value());
            const QJsonObject entry{{QStringLiteral("desktopId"), it.key()},
                {QStringLiteral("x"), it->x()}, {QStringLiteral("y"), it->y()},
                {QStringLiteral("width"), it->width()}, {QStringLiteral("height"), it->height()}};
            entries.append(entry);
            payload += QJsonDocument(entry).toJson(QJsonDocument::Compact).size() + 1;
            if (payload > MaximumPayload) flush();
        }
        flush();
    }
}
void RunningApplications::update(bool available, const QSet<QString> &ids, const QVariantList &applicationEntries,
    const QVariantMap &windowActions, const QVariantList &virtualDesktops,
    const QStringList &currentDesktopIds, const QVariantList &activities)
{
    if (!available) {
        m_visibility.clear();
        m_activation.setAvailable(false);
        updateDesktopPreviews({});
        if (!m_previewGroupDesktopId.isEmpty() || !m_previewGroupWindows.isEmpty() || m_previewGroupResolved) {
            m_previewGroupDesktopId.clear();
            m_previewGroupWindows.clear();
            m_previewGroupResolved = false;
            emit previewGroupChanged();
        }
    }
    const QSet<QString> next = available ? ids : QSet<QString>();
    const QVariantList nextEntries = available ? applicationEntries : QVariantList();
    const QVariantMap nextWindowActions = available ? windowActions : QVariantMap();
    const QVariantList nextDesktops = available ? virtualDesktops : QVariantList();
    const QStringList nextCurrentDesktopIds = available ? currentDesktopIds : QStringList();
    const QVariantList nextActivities = available ? activities : QVariantList();
    if (available == m_available && next == m_ids && nextEntries == m_applicationEntries
        && nextWindowActions == m_windowActions && nextDesktops == m_virtualDesktops
        && nextCurrentDesktopIds == m_currentDesktopIds && nextActivities == m_activities) return;
    m_available = available;
    const bool idsChanged = next != m_ids;
    m_ids = next;
    m_applicationEntries = nextEntries;
    m_windowActions = nextWindowActions;
    m_virtualDesktops = nextDesktops;
    m_currentDesktopIds = nextCurrentDesktopIds;
    m_activities = nextActivities;
    m_revision = m_revision == INT_MAX ? 0 : m_revision + 1;
    if (idsChanged) syncMinimizeGeometry();
    emit changed();
}
void RunningApplications::stop()
{
    if (m_stopping) return;
    m_stopping = true;
    m_restartTimer.stop();
    m_sentIconRects.clear();
    const auto thumbnailRequests = m_pendingThumbnails.keys();
    for (int requestId : thumbnailRequests)
        completeThumbnail(requestId, QStringLiteral("unavailable"));
    if (m_thumbnailProvider) m_thumbnailProvider->clear();
    if (m_appIconProvider) m_appIconProvider->clear();
    m_appIconTokens.clear();
    m_referencedIconTokens.clear();
    m_iconTokenByDesktopId.clear();
    m_iconRefreshScheduled = false;
    if (m_process.state() != QProcess::NotRunning) {
        m_process.closeWriteChannel();
        if (!m_process.waitForFinished(500)) {
            m_process.terminate();
            if (!m_process.waitForFinished(500)) { m_process.kill(); m_process.waitForFinished(500); }
        }
    }
    m_buffer.clear();
    update(false);
    m_stopping = false;
}
void RunningApplications::restart()
{
    m_restartAttempts = 0;
    launch();
}
// One bad message or an early exit must not leave the dock without windows for
// the rest of the session, nor keep relaunching a backend that cannot run.
void RunningApplications::scheduleRestart()
{
    constexpr int MaximumAttempts = 5;
    if (m_uptime.isValid() && m_uptime.elapsed() > 60000) m_restartAttempts = 0;
    // Consume this run once. Missing executables and failed starts have no uptime.
    m_uptime.invalidate();
    if (m_restartAttempts >= MaximumAttempts) {
        qWarning() << "Punchi window backend: not restarted again after" << MaximumAttempts << "attempts";
        return;
    }
    m_restartTimer.start(1000 << m_restartAttempts++);
}
void RunningApplications::reject(const char *reason)
{
    qWarning() << "Punchi window backend: restarting after an invalid" << reason;
    stop();
    scheduleRestart();
}
void RunningApplications::launch()
{
    stop();
    const QFileInfo file(m_executable);
    if (!m_enabled) return;
    if (!file.isAbsolute() || !file.isFile() || !file.isExecutable()) {
        // An update can remove the file for a moment while a restart is pending.
        if (m_restartAttempts > 0) scheduleRestart();
        return;
    }
    m_process.setProgram(file.canonicalFilePath());
    m_process.setArguments({});
    m_process.start();
}
void RunningApplications::setDesktopPreviewsRequested(bool requested)
{
    if (m_desktopPreviewsRequested == requested)
        return;
    m_desktopPreviewsRequested = requested;
    if (!requested)
        m_desktopPreviewWindows.clear();
    requestDesktopPreviews();
    emit desktopPreviewChanged();
}

bool RunningApplications::activatePreviewWindow(const QString &winId, const QString &desktopId)
{
    if (!m_available || m_process.state() != QProcess::Running)
        return false;
    if (winId.isEmpty() && desktopId.isEmpty())
        return false;
    const QJsonObject request{
        {QStringLiteral("version"), 1},
        {QStringLiteral("type"), QStringLiteral("activate-window")},
        {QStringLiteral("requestId"), 1},
        {QStringLiteral("winId"), winId},
        {QStringLiteral("desktopId"), desktopId},
    };
    return m_process.write(QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n') > 0;
}

void RunningApplications::requestDesktopPreviews()
{
    m_previewGeneration = m_previewGeneration == INT_MAX ? 1 : m_previewGeneration + 1;
    if (m_process.state() != QProcess::Running)
        return;
    const QJsonObject request{
        {QStringLiteral("type"), QStringLiteral("desktop-preview")},
        {QStringLiteral("generation"), m_desktopPreviewsRequested ? m_previewGeneration : 0},
    };
    m_process.write(QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n');
}

void RunningApplications::updateDesktopPreviews(QVariantList windows)
{
    if (windows == m_desktopPreviewWindows)
        return;
    m_desktopPreviewWindows = std::move(windows);
    emit desktopPreviewChanged();
}

void RunningApplications::consume()
{
    if (m_stopping) { m_process.readAllStandardOutput(); return; }
    m_buffer += m_process.readAllStandardOutput();
    if (m_buffer.size() > 2097152) { reject("message size"); return; }
    while (m_buffer.contains('\n')) {
        const int newline = m_buffer.indexOf('\n');
        const QByteArray line = m_buffer.left(newline);
        m_buffer.remove(0, newline + 1);
        QJsonParseError error;
        const auto document = QJsonDocument::fromJson(line, &error);
        const auto object = document.object();
        if (error.error == QJsonParseError::NoError
            && object.value(QStringLiteral("type")).toString() == QLatin1String("desktop-preview")) {
            const auto windows = object.value(QStringLiteral("windows"));
            if (m_desktopPreviewsRequested && object.value(QStringLiteral("generation")).toInt() == m_previewGeneration
                && windows.isArray() && windows.toArray().size() <= 128)
                updateDesktopPreviews(windows.toArray().toVariantList());
            continue;
        }
        if (error.error == QJsonParseError::NoError && document.isObject()
            && object.value(QStringLiteral("type")).toString() == QLatin1String("thumbnail-result")) {
            if (!acceptThumbnailResult(object)) { reject("thumbnail result"); return; }
            continue;
        }
        if (error.error == QJsonParseError::NoError && document.isObject()
            && object.value(QStringLiteral("type")).toString() == QLatin1String("app-icon")) {
            // Skip invalid icon payloads instead of dropping running-window state.
            acceptAppIcon(object);
            continue;
        }
        if (error.error == QJsonParseError::NoError
            && object.value(QStringLiteral("type")).toString() == QLatin1String("window-group")) {
            const int gen = object.value(QStringLiteral("generation")).toInt(-1);
            const QString id = normalized(object.value(QStringLiteral("desktopId")).toString());
            const auto windowsValue = object.value(QStringLiteral("windows"));
            if (gen == m_groupGeneration && !m_previewGroupDesktopId.isEmpty()
                && id == m_previewGroupDesktopId && windowsValue.isArray()
                && windowsValue.toArray().size() <= 32) {
                QVariantList validated;
                for (const auto &item : windowsValue.toArray()) {
                    if (!item.isObject()) continue;
                    const auto obj = item.toObject();
                    const QString handle = obj.value(QStringLiteral("winId")).toString().trimmed();
                    if (!isValidWindowHandle(handle)) continue;
                    validated.append(QVariantMap{
                        {QStringLiteral("winId"), handle},
                        {QStringLiteral("title"), obj.value(QStringLiteral("title")).toString().trimmed().left(160)},
                        {QStringLiteral("active"), obj.value(QStringLiteral("active")).toBool()},
                        {QStringLiteral("minimized"), obj.value(QStringLiteral("minimized")).toBool()},
                        {QStringLiteral("active"), obj.value(QStringLiteral("active")).toBool()},
                        {QStringLiteral("closable"), obj.value(QStringLiteral("closable")).toBool()},
                        {QStringLiteral("onAllDesktops"), obj.value(QStringLiteral("onAllDesktops")).toBool()},
                        {QStringLiteral("virtualDesktops"), obj.value(QStringLiteral("virtualDesktops")).toArray().toVariantList()},
                        {QStringLiteral("lastActivatedMs"), obj.value(QStringLiteral("lastActivatedMs")).toDouble()}
                    });
                }
                const bool changed = !m_previewGroupResolved || validated != m_previewGroupWindows;
                m_previewGroupResolved = true;
                if (changed) {
                    m_previewGroupWindows = std::move(validated);
                    emit previewGroupChanged();
                }
            }
            continue;
        }
        if (error.error == QJsonParseError::NoError && document.isObject()
            && object.value(QStringLiteral("type")).toString() == QLatin1String("preview-activation-result")) {
            if (object.value(QStringLiteral("strict")).toBool()) {
                if (!m_activation.acceptResult(object)) { reject("activation result"); return; }
            }
            continue;
        }
        if (error.error == QJsonParseError::NoError && document.isObject()
            && (object.value(QStringLiteral("type")).toString() == QLatin1String("activation-result")
                || object.value(QStringLiteral("type")).toString() == QLatin1String("window-action-result"))) {
            if (!m_activation.acceptResult(object)) { reject("activation result"); return; }
            continue;
        }
        if (error.error != QJsonParseError::NoError || !document.isObject()
            || object.value(QStringLiteral("version")).toInt() != 1
            || !object.value(QStringLiteral("available")).isBool()
            || !object.value(QStringLiteral("desktopIds")).isArray()
            || (object.contains(QStringLiteral("applications"))
                && !object.value(QStringLiteral("applications")).isArray())
            || (object.contains(QStringLiteral("activationAvailable"))
                && !object.value(QStringLiteral("activationAvailable")).isBool())
            || (object.contains(QStringLiteral("windowActions")) && !object.value(QStringLiteral("windowActions")).isObject())
            || (object.contains(QStringLiteral("virtualDesktops")) && !object.value(QStringLiteral("virtualDesktops")).isArray())
            || (object.contains(QStringLiteral("currentDesktopIds")) && !object.value(QStringLiteral("currentDesktopIds")).isArray())
            || (object.contains(QStringLiteral("activities")) && !object.value(QStringLiteral("activities")).isArray())) { reject("snapshot"); return; }
        const auto array = object.value(QStringLiteral("desktopIds")).toArray();
        if (array.size() > 1024) { reject("running application list"); return; }
        QSet<QString> ids;
        for (const auto value : array) {
            if (!value.isString() || normalized(value.toString()).isEmpty()) { reject("running application list"); return; }
            ids.insert(normalized(value.toString()));
        }
        QVariantList applications;
        const auto applicationArray = object.value(QStringLiteral("applications")).toArray();
        if (applicationArray.size() > 256) { reject("application entry"); return; }
        QMap<QString, QVariantMap> uniqueApplications;
        QSet<QString> nextIconTokens;
        QHash<QString, QString> nextTokenByDesktopId;
        static const QRegularExpression iconNamePattern(QStringLiteral("^[A-Za-z0-9_.-]{1,128}$"));
        static const QRegularExpression iconTokenPattern(QStringLiteral("^icon-[0-9a-f]{16}$"));
        for (const auto value : applicationArray) {
            if (!value.isObject()) { reject("application entry"); return; }
            const auto entry = value.toObject();
            const QString id = normalized(entry.value(QStringLiteral("desktopId")).toString());
            const QString name = entry.value(QStringLiteral("name")).toString().trimmed();
            QString iconName = entry.value(QStringLiteral("iconName")).toString();
            const QString iconToken = entry.value(QStringLiteral("iconToken")).toString();
            const auto minimizedValue = entry.value(QStringLiteral("minimizedCount"));
            const int minimizedCount = minimizedValue.isUndefined() ? 0 : minimizedValue.toInt(-1);
            const auto windowCountValue = entry.value(QStringLiteral("windowCount"));
            const int windowCount = windowCountValue.isUndefined() ? 0 : windowCountValue.toInt(-1);
            if (id.isEmpty() || name.isEmpty() || name.size() > 128
                || iconName.size() > 128
                || (!iconName.isEmpty() && !iconNamePattern.match(iconName).hasMatch())
                || (!iconToken.isEmpty() && !iconTokenPattern.match(iconToken).hasMatch())
                || minimizedCount < 0 || minimizedCount > 4096
                || windowCount < 0 || windowCount > 4096) { reject("application entry"); return; }
            if (!ids.contains(id)) { reject("application entry"); return; }
            iconName = iconName.isEmpty() ? QStringLiteral("application-x-executable") : iconName;
            QString iconSource;
            if (!iconToken.isEmpty()) {
                nextIconTokens.insert(iconToken);
                nextTokenByDesktopId.insert(id, iconToken);
                if (m_appIconTokens.contains(iconToken))
                    iconSource = QStringLiteral("image://punchi-app-icon/") + iconToken;
            }
            uniqueApplications.insert(id, {{QStringLiteral("desktopId"), id},
                {QStringLiteral("name"), name}, {QStringLiteral("iconName"), iconName},
                {QStringLiteral("iconSource"), iconSource},
                {QStringLiteral("minimizedCount"), minimizedCount},
                {QStringLiteral("windowCount"), windowCount}});
        }
        for (auto it = m_appIconTokens.begin(); it != m_appIconTokens.end();) {
            if (!nextIconTokens.contains(*it)) {
                if (m_appIconProvider) m_appIconProvider->remove(*it);
                it = m_appIconTokens.erase(it);
            } else {
                ++it;
            }
        }
        m_referencedIconTokens = nextIconTokens;
        m_iconTokenByDesktopId = nextTokenByDesktopId;
        for (auto it = uniqueApplications.cbegin(); it != uniqueApplications.cend(); ++it)
            applications.append(it.value());
        QVariantMap windowActions;
        const auto windowActionObject = object.value(QStringLiteral("windowActions")).toObject();
        if (windowActionObject.size() > 1024) { reject("window action list"); return; }
        for (auto it = windowActionObject.begin(); it != windowActionObject.end(); ++it) {
            const QString id = normalized(it.key());
            if (id.isEmpty() || !ids.contains(id) || !it.value().isObject()) { reject("window action list"); return; }
            const auto state = it.value().toObject();
            static const QStringList boolKeys{"available", "movable", "resizable", "maximizable", "maximized",
                "minimizable", "minimized", "keepAbove", "keepBelow", "fullscreenable", "fullscreen",
                "canSetNoBorder", "noBorder", "canHideFromCapture", "excludedFromCapture", "closable", "desktopChangeable",
                "onAllDesktops", "groupable"};
            QVariantMap values;
            for (const auto &key : boolKeys) {
                if (!state.value(key).isBool()) { reject("window action list"); return; }
                values.insert(key, state.value(key).toBool());
            }
            const auto assigned = state.value(QStringLiteral("virtualDesktops"));
            if (!assigned.isArray() || assigned.toArray().size() > 128) { reject("window action list"); return; }
            QVariantList assignedIds;
            for (const auto desktop : assigned.toArray()) {
                if (!(desktop.isString() || desktop.isDouble())) { reject("window action list"); return; }
                assignedIds.append(desktop.toVariant());
            }
            values.insert(QStringLiteral("virtualDesktops"), assignedIds);
            windowActions.insert(id, values);
        }
        QVariantList virtualDesktops;
        const auto desktopArray = object.value(QStringLiteral("virtualDesktops")).toArray();
        if (desktopArray.size() > 128) { reject("virtual desktop list"); return; }
        for (const auto desktop : desktopArray) {
            if (!desktop.isObject()) { reject("virtual desktop list"); return; }
            const auto value = desktop.toObject();
            const auto desktopId = value.value(QStringLiteral("id"));
            const auto name = value.value(QStringLiteral("name")).toString().trimmed();
            // KDE publishes desktop names after the first snapshot; an empty name is valid.
            if (!(desktopId.isString() || desktopId.isDouble()) || name.size() > 128
                || !value.value(QStringLiteral("current")).isBool()) { reject("virtual desktop list"); return; }
            virtualDesktops.append(QVariantMap{{QStringLiteral("id"), desktopId.toVariant()},
                {QStringLiteral("name"), name}, {QStringLiteral("current"), value.value(QStringLiteral("current")).toBool()}});
        }
        QVariantList activities;
        const auto activityArray = object.value(QStringLiteral("activities")).toArray();
        if (activityArray.size() > 64) { reject("activity list"); return; }
        for (const auto activity : activityArray) {
            if (!activity.isObject()) { reject("activity list"); return; }
            const auto value = activity.toObject();
            const QString id = value.value(QStringLiteral("id")).toString();
            const QString name = value.value(QStringLiteral("name")).toString().trimmed();
            if (id.isEmpty() || id.size() > 128 || name.size() > 128
                || !value.value(QStringLiteral("current")).isBool()) { reject("activity list"); return; }
            activities.append(QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("name"), name},
                {QStringLiteral("current"), value.value(QStringLiteral("current")).toBool()}});
        }
        QStringList currentDesktopIds;
        const auto currentArray = object.value(QStringLiteral("currentDesktopIds")).toArray();
        if (currentArray.size() > 1024) { reject("current desktop list"); return; }
        for (const auto value : currentArray) {
            if (!value.isString() || normalized(value.toString()).isEmpty()) { reject("current desktop list"); return; }
            const QString id = normalized(value.toString());
            if (!ids.contains(id)) { reject("current desktop list"); return; }
            currentDesktopIds.append(id);
        }
        update(object.value(QStringLiteral("available")).toBool(), ids, applications, windowActions,
            virtualDesktops, currentDesktopIds, activities);
        if (m_available) m_visibility.accept(object.value(QStringLiteral("visibility")).toObject());
        m_activation.setAvailable(m_available && object.value(QStringLiteral("activationAvailable")).toBool());
    }
}
