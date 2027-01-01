// SPDX-License-Identifier: GPL-3.0-or-later
#include "kwinradialswitcher.h"

#include <QCryptographicHash>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusServiceWatcher>
#include <QDebug>
#include <QDir>
#include <QDirListing>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QSaveFile>
#include <QStandardPaths>
#include <QStringDecoder>
#include <QUrl>
#include <KConfigGroup>

namespace {
constexpr int kRecordVersion = 1;
constexpr qint64 kMaxRecordBytes = 64 * 1024;
constexpr qint64 kMaxMetadataBytes = 256 * 1024;
constexpr const char *kRadialId = "punchi_radial";
constexpr const char *kDefaultKdeStyle = "thumbnail_grid";

struct StoredKey {
    bool present = false;
    QString value;
    bool operator==(const StoredKey &other) const
    {
        return present == other.present && value == other.value;
    }
};

struct OwnershipRecord {
    bool hasOriginal = false;
    StoredKey original;
    bool hasWritten = false;
    StoredKey written;
    bool hasPending = false;
    StoredKey pending;
};

struct PackageInfo {
    bool valid = false;
    QString id;
    QString displayName;
    QString provenance = QStringLiteral("unknown");
};

bool isSafePackageId(const QString &id)
{
    if (id.isEmpty() || id.size() > 128)
        return false;
    for (const QChar ch : id) {
        if (!ch.isLetterOrNumber() && ch != QLatin1Char('_') && ch != QLatin1Char('-')
            && ch != QLatin1Char('.')) {
            return false;
        }
    }
    return !id.contains(QStringLiteral(".."));
}

QString stateRoot()
{
    const QString envRoot = qEnvironmentVariable("XDG_STATE_HOME");
    if (!envRoot.isEmpty() && QDir::isAbsolutePath(envRoot))
        return envRoot;
    const QString standard = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation);
    if (!standard.isEmpty())
        return standard;
    return QDir::home().filePath(QStringLiteral(".local/state"));
}

QString configRoot()
{
    const QString envRoot = qEnvironmentVariable("XDG_CONFIG_HOME");
    if (!envRoot.isEmpty() && QDir::isAbsolutePath(envRoot))
        return envRoot;
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
}

QString userTabBoxRoot()
{
    const QString xdgHome = qEnvironmentVariable("XDG_DATA_HOME");
    const QString base = (!xdgHome.isEmpty() && QDir::isAbsolutePath(xdgHome))
        ? xdgHome
        : QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    return base.isEmpty() ? QString() : QDir::cleanPath(QDir(base).filePath(QStringLiteral("kwin/tabbox")));
}

QStringList tabBoxSearchRoots()
{
    QStringList roots;
    const auto addRoot = [&roots](const QString &base) {
        if (base.isEmpty() || !QDir::isAbsolutePath(base))
            return;
        const QString dir = QDir::cleanPath(QDir(base).filePath(QStringLiteral("kwin/tabbox")));
        if (!roots.contains(dir))
            roots.append(dir);
    };

    const QString userRoot = userTabBoxRoot();
    if (!userRoot.isEmpty())
        roots.append(userRoot);

    const QString xdgDirs = qEnvironmentVariable("XDG_DATA_DIRS");
    if (!xdgDirs.isEmpty()) {
        const QStringList parts = xdgDirs.split(QLatin1Char(':'), Qt::SkipEmptyParts);
        for (const QString &part : parts)
            addRoot(part);
    } else {
        for (const QString &loc : QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation))
            addRoot(loc);
    }
    return roots;
}

bool isSystemTabBoxRoot(const QString &rootDir)
{
    const QString cleaned = QDir::cleanPath(rootDir);
    if (cleaned.isEmpty())
        return false;
    const QString userRoot = userTabBoxRoot();
    if (!userRoot.isEmpty() && cleaned == userRoot)
        return false;
    const QString xdgDirs = qEnvironmentVariable("XDG_DATA_DIRS");
    if (!xdgDirs.isEmpty()) {
        const QStringList parts = xdgDirs.split(QLatin1Char(':'), Qt::SkipEmptyParts);
        for (const QString &part : parts) {
            if (!QDir::isAbsolutePath(part))
                continue;
            const QString sysRoot = QDir::cleanPath(QDir(part).filePath(QStringLiteral("kwin/tabbox")));
            if (cleaned == sysRoot && sysRoot != userRoot)
                return true;
        }
        return false;
    }
    return cleaned.startsWith(QStringLiteral("/usr/share/"))
        || cleaned.startsWith(QStringLiteral("/usr/local/share/"));
}

bool isIpLiteral(const QString &host)
{
    if (host.contains(QLatin1Char(':')) || host.startsWith(QLatin1Char('[')))
        return true;
    const QStringList parts = host.split(QLatin1Char('.'));
    if (parts.size() != 4)
        return false;
    for (const QString &part : parts) {
        bool ok = false;
        const int octet = part.toInt(&ok);
        if (!ok || octet < 0 || octet > 255)
            return false;
    }
    return true;
}

bool extractSafeHttpHost(const QString &rawUrl, QString *hostOut, QUrl *urlOut = nullptr)
{
    if (rawUrl.isEmpty())
        return false;
    const QUrl url(rawUrl.trimmed(), QUrl::StrictMode);
    if (!url.isValid())
        return false;
    const QString scheme = url.scheme().toLower();
    if (scheme != QStringLiteral("http") && scheme != QStringLiteral("https"))
        return false;
    const QString host = url.host().trimmed().toLower();
    if (host.isEmpty() || !host.contains(QLatin1Char('.'))
        || host == QStringLiteral("localhost") || host.endsWith(QStringLiteral(".localhost"))) {
        return false;
    }
    if (isIpLiteral(host))
        return false;
    if (hostOut)
        *hostOut = host;
    if (urlOut)
        *urlOut = url;
    return true;
}

bool isOfficialKdeHost(const QString &host)
{
    return host == QStringLiteral("kde.org")
        || (host.endsWith(QStringLiteral(".kde.org")) && host != QStringLiteral("store.kde.org"));
}

bool isCommunityStoreHost(const QString &host)
{
    return host == QStringLiteral("store.kde.org")
        || host == QStringLiteral("pling.com") || host.endsWith(QStringLiteral(".pling.com"))
        || host == QStringLiteral("opendesktop.org") || host.endsWith(QStringLiteral(".opendesktop.org"));
}

bool isPunchiUrl(const QUrl &url, const QString &host)
{
    return host == QStringLiteral("github.com")
        && url.path().toLower().contains(QStringLiteral("/punchi-dock-quickshell"));
}

bool isExternalReverseDnsId(const QString &declaredId)
{
    const QString lower = declaredId.trimmed().toLower();
    if (lower.startsWith(QStringLiteral("org.kde.")) || lower.startsWith(QStringLiteral("org.punchi.")))
        return false;
    if (lower.count(QLatin1Char('.')) < 2)
        return false;
    static const QStringList kPrefixes = {
        QStringLiteral("com."), QStringLiteral("io."), QStringLiteral("net."),
        QStringLiteral("dev."), QStringLiteral("org."), QStringLiteral("me."),
        QStringLiteral("eu."), QStringLiteral("de."), QStringLiteral("es."),
        QStringLiteral("fr."), QStringLiteral("br."), QStringLiteral("co."),
        QStringLiteral("uk."),
    };
    for (const QString &prefix : kPrefixes) {
        if (lower.startsWith(prefix))
            return true;
    }
    return false;
}

int countLocalizedNames(const QJsonObject &plugin)
{
    int count = 0;
    for (auto it = plugin.constBegin(); it != plugin.constEnd(); ++it) {
        const QString key = it.key();
        if (key.startsWith(QStringLiteral("Name[")) && key.endsWith(QLatin1Char(']'))
            && !it.value().toString().trimmed().isEmpty()) {
            ++count;
        }
    }
    return count;
}

QString localizedPluginString(const QJsonObject &plugin, const QString &baseKey)
{
    const QString localeName = QLocale::system().name();
    const QString langOnly = localeName.section(QLatin1Char('_'), 0, 0);
    for (const QString &candidate : {
             baseKey + QLatin1Char('[') + localeName + QLatin1Char(']'),
             baseKey + QLatin1Char('[') + langOnly + QLatin1Char(']'),
             baseKey
         }) {
        const QString value = plugin.value(candidate).toString().trimmed();
        if (!value.isEmpty())
            return value;
    }
    return {};
}

QString classifyProvenance(const QString &id, const QJsonObject &plugin, const QString &rootDir)
{
    const QString declaredId = plugin.value(QStringLiteral("Id")).toString().trimmed();
    const QString pluginName = plugin.value(QStringLiteral("Name")).toString().trimmed();
    QString websiteHost;
    QUrl websiteUrl;
    const bool hasValidWebsite = extractSafeHttpHost(
        plugin.value(QStringLiteral("Website")).toString(), &websiteHost, &websiteUrl);
    QString bugHost;
    const bool hasValidBugUrl = extractSafeHttpHost(
        plugin.value(QStringLiteral("BugReportUrl")).toString(), &bugHost);

    const QJsonArray authors = plugin.value(QStringLiteral("Authors")).toArray();
    bool hasNonKdeAuthor = false;
    bool authorPunchi = false;
    bool authorKde = false;

    for (const QJsonValue &entry : authors) {
        if (!entry.isObject())
            continue;
        const QJsonObject obj = entry.toObject();
        const QString name = obj.value(QStringLiteral("Name")).toString().trimmed().toLower();
        const QString email = obj.value(QStringLiteral("Email")).toString().trimmed().toLower();
        const bool isKdeAuthor = email.endsWith(QStringLiteral("@kde.org"));
        if (isKdeAuthor)
            authorKde = true;
        if (!isKdeAuthor && (!name.isEmpty() || !email.isEmpty()))
            hasNonKdeAuthor = true;
        if (name.contains(QStringLiteral("punchisoft")) || name.contains(QStringLiteral("punchi")))
            authorPunchi = true;
    }

    const bool websitePunchi = hasValidWebsite && isPunchiUrl(websiteUrl, websiteHost);

    // Rule 1: Reliable Punchi Radial identification requires matching ID and Punchi metadata.
    if (id == QLatin1String(kRadialId) && declaredId == QLatin1String(kRadialId)
        && (authorPunchi || websitePunchi)) {
        return QStringLiteral("punchi");
    }

    const bool websiteOfficialKde = hasValidWebsite && isOfficialKdeHost(websiteHost);
    const bool bugOfficialKde = hasValidBugUrl && bugHost == QStringLiteral("bugs.kde.org");
    const bool externalWebsite = hasValidWebsite && !websiteOfficialKde && !websitePunchi;
    const bool externalBugUrl = hasValidBugUrl && !bugOfficialKde;
    const bool communityStore = hasValidWebsite && isCommunityStoreHost(websiteHost);

    // Rule 2: Reliable official KDE switcher identification.
    if (authorKde || websiteOfficialKde || bugOfficialKde
        || declaredId.startsWith(QStringLiteral("org.kde."))) {
        return QStringLiteral("kde");
    }

    static const QStringList kOfficialKdeIds = {
        QStringLiteral("thumbnail_grid"),
        QStringLiteral("big_icons"),
        QStringLiteral("compact"),
        QStringLiteral("coverswitch"),
        QStringLiteral("flipswitch"),
        QStringLiteral("sidebar"),
        QStringLiteral("informative"),
        QStringLiteral("small_icons"),
        QStringLiteral("text"),
        QStringLiteral("thumbnails"),
        QStringLiteral("present_windows")
    };
    const bool systemRoot = isSystemTabBoxRoot(rootDir);
    if (systemRoot && !externalWebsite && !communityStore && !externalBugUrl
        && (kOfficialKdeIds.contains(id) || countLocalizedNames(plugin) >= 5)) {
        return QStringLiteral("kde");
    }

    // Rule 3: Third-party requires corroborated external evidence.
    // Author metadata alone or website metadata alone stays "unknown".
    if (((externalWebsite || externalBugUrl) && hasNonKdeAuthor)
        || (communityStore && (hasNonKdeAuthor || !pluginName.isEmpty()))
        || (isExternalReverseDnsId(declaredId) && (hasNonKdeAuthor || externalWebsite || externalBugUrl))) {
        return QStringLiteral("third-party");
    }

    // Rule 4: Neutral unknown classification when provenance is insufficient.
    return QStringLiteral("unknown");
}

bool hasBalancedQmlSyntax(const QString &source)
{
    QList<QChar> stack;
    bool inLineComment = false;
    bool inBlockComment = false;
    QChar stringQuote;
    bool sawBrace = false;

    const qsizetype n = source.size();
    for (qsizetype i = 0; i < n; ++i) {
        const QChar ch = source.at(i);
        const QChar next = (i + 1 < n) ? source.at(i + 1) : QChar();

        if (inLineComment) {
            if (ch == QLatin1Char('\n'))
                inLineComment = false;
            continue;
        }
        if (inBlockComment) {
            if (ch == QLatin1Char('*') && next == QLatin1Char('/')) {
                inBlockComment = false;
                ++i;
            }
            continue;
        }
        if (!stringQuote.isNull()) {
            if (ch == QLatin1Char('\\')) {
                ++i;
                continue;
            }
            if (ch == stringQuote)
                stringQuote = QChar();
            continue;
        }

        if (ch == QLatin1Char('/') && next == QLatin1Char('/')) {
            inLineComment = true;
            ++i;
            continue;
        }
        if (ch == QLatin1Char('/') && next == QLatin1Char('*')) {
            inBlockComment = true;
            ++i;
            continue;
        }
        if (ch == QLatin1Char('"') || ch == QLatin1Char('\'') || ch == QLatin1Char('`')) {
            stringQuote = ch;
            continue;
        }
        if (ch == QLatin1Char('{') || ch == QLatin1Char('(') || ch == QLatin1Char('[')) {
            if (ch == QLatin1Char('{'))
                sawBrace = true;
            stack.append(ch);
        } else if (ch == QLatin1Char('}') || ch == QLatin1Char(')') || ch == QLatin1Char(']')) {
            if (stack.isEmpty())
                return false;
            const QChar expected = (ch == QLatin1Char('}')) ? QLatin1Char('{')
                : ((ch == QLatin1Char(')')) ? QLatin1Char('(') : QLatin1Char('['));
            if (stack.last() != expected)
                return false;
            stack.removeLast();
        }
    }
    return stack.isEmpty() && stringQuote.isNull() && !inBlockComment && sawBrace;
}

bool validateMainQmlFile(const QFileInfo &mainInfo)
{
    if (!mainInfo.isFile() || mainInfo.isSymLink() || mainInfo.size() <= 0
        || mainInfo.size() > kMaxMetadataBytes) {
        return false;
    }
    QFile file(mainInfo.filePath());
    if (!file.open(QIODevice::ReadOnly))
        return false;
    const QByteArray raw = file.read(kMaxMetadataBytes + 1);
    if (raw.isEmpty() || raw.size() > kMaxMetadataBytes)
        return false;
    QStringDecoder decoder(QStringDecoder::Utf8, QStringDecoder::Flag::Stateless);
    const QString text = decoder.decode(raw);
    if (decoder.hasError())
        return false;
    return hasBalancedQmlSyntax(text);
}

// Only the bundled switcher is pinned. Never run an external linter or load
// installed code into the settings process to decide whether it can be enabled.
bool matchesRadialUi(const QDir &pkg)
{
    const QDir ui(pkg.filePath(QStringLiteral("contents/ui")));
    if (QFileInfo(pkg.absolutePath()).isSymLink()
        || QFileInfo(pkg.filePath(QStringLiteral("contents"))).isSymLink()
        || QFileInfo(ui.absolutePath()).isSymLink())
        return false;

    QFile manifest(QStringLiteral(":/punchi/radial-ui.sha256"));
    if (!manifest.open(QIODevice::ReadOnly) || manifest.size() == 0)
        return false;
    QHash<QString, QByteArray> expected;
    while (!manifest.atEnd()) {
        const QByteArray line = manifest.readLine().trimmed();
        if (line.size() <= 66 || line.mid(64, 2) != "  ")
            return false;
        expected.insert(QString::fromLatin1(line.mid(66)), line.left(64));
    }
    for (const auto &entry : QDirListing(ui.absolutePath(), QDirListing::IteratorFlag::IncludeHidden)) {
        const auto digest = expected.take(entry.fileName());
        if (digest.isEmpty())
            return false;
        const QFileInfo info = entry.fileInfo();
        if (info.isSymLink() || !info.isFile() || info.size() <= 0 || info.size() > kMaxMetadataBytes)
            return false;
        QFile file(info.filePath());
        if (!file.open(QIODevice::ReadOnly))
            return false;
        const auto data = file.read(kMaxMetadataBytes + 1);
        if (data.size() != info.size()
            || QCryptographicHash::hash(data, QCryptographicHash::Sha256).toHex() != digest)
            return false;
    }
    return expected.isEmpty();
}

PackageInfo inspectSwitcherPackage(const QString &id)
{
    PackageInfo info;
    info.id = id;
    if (!isSafePackageId(id))
        return info;

    const bool isRadial = (id == QLatin1String(kRadialId));
    bool foundRadial = false;
    for (const QString &searchRoot : tabBoxSearchRoots()) {
        // A damaged user copy can shadow a valid system copy.
        if (foundRadial)
            break;
        const QDir pkgDir(QDir(searchRoot).filePath(id));
        if (!pkgDir.exists() && !QFileInfo(pkgDir.path()).isSymLink())
            continue;
        foundRadial = isRadial;
        if (isRadial && !matchesRadialUi(pkgDir))
            return info;
        const QFileInfo metaInfo(pkgDir.filePath(QStringLiteral("metadata.json")));
        const QFileInfo mainInfo(pkgDir.filePath(QStringLiteral("contents/ui/main.qml")));
        if (!metaInfo.isFile() || metaInfo.isSymLink() || metaInfo.size() <= 0
            || metaInfo.size() > kMaxMetadataBytes) {
            continue;
        }
        if (!isRadial && !validateMainQmlFile(mainInfo))
            continue;

        QFile metaFile(metaInfo.filePath());
        if (!metaFile.open(QIODevice::ReadOnly))
            continue;
        const QByteArray raw = metaFile.read(kMaxMetadataBytes + 1);
        if (raw.size() > kMaxMetadataBytes)
            continue;

        QJsonParseError err{};
        const QJsonDocument doc = QJsonDocument::fromJson(raw, &err);
        if (err.error != QJsonParseError::NoError || !doc.isObject())
            continue;

        const QJsonObject rootObj = doc.object();
        const QString structure = rootObj.value(QStringLiteral("KPackageStructure")).toString();
        const QJsonObject plugin = rootObj.value(QStringLiteral("KPlugin")).toObject();
        const QString declaredId = plugin.value(QStringLiteral("Id")).toString();
        if (isRadial && (structure != QStringLiteral("KWin/WindowSwitcher") || declaredId != id))
            return info;
        if (!structure.isEmpty() && structure != QStringLiteral("KWin/WindowSwitcher"))
            continue;
        if (!declaredId.isEmpty() && declaredId != id)
            continue;

        info.valid = true;
        info.displayName = localizedPluginString(plugin, QStringLiteral("Name"));
        if (info.displayName.isEmpty())
            info.displayName = id;
        info.provenance = classifyProvenance(id, plugin, searchRoot);
        return info;
    }
    return info;
}

QString resolveUsableKdeDefault()
{
    for (const QString &candidate : {
             QStringLiteral("thumbnail_grid"),
             QStringLiteral("big_icons"),
             QStringLiteral("compact"),
             QStringLiteral("sidebar")
         }) {
        if (inspectSwitcherPackage(candidate).valid)
            return candidate;
    }
    return {};
}

StoredKey readLayoutKey(const KConfigGroup &group)
{
    const QString key = QStringLiteral("LayoutName");
    const bool present = group.hasKey(key);
    return {present, present ? group.readEntry(key, QString()).trimmed() : QString()};
}

bool readStoredKeyObject(const QJsonValue &val, StoredKey &out)
{
    if (!val.isObject())
        return false;
    const QJsonObject obj = val.toObject();
    if (!obj.value(QStringLiteral("present")).isBool())
        return false;
    out.present = obj.value(QStringLiteral("present")).toBool();
    if (out.present) {
        if (!obj.value(QStringLiteral("value")).isString())
            return false;
        out.value = obj.value(QStringLiteral("value")).toString();
    } else {
        out.value.clear();
    }
    return true;
}

QJsonObject writeStoredKeyObject(const StoredKey &key)
{
    QJsonObject obj;
    obj.insert(QStringLiteral("present"), key.present);
    if (key.present)
        obj.insert(QStringLiteral("value"), key.value);
    return obj;
}

bool readOwnershipRecord(OwnershipRecord &record, bool &exists)
{
    exists = false;
    record = {};
    const QString path = KWinRadialSwitcherController::ownershipRecordPath();
    const QFileInfo info(path);
    if (info.isSymLink())
        return false;
    if (!info.exists())
        return true;
    if (!info.isFile() || info.size() > kMaxRecordBytes)
        return false;

    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return false;
    const QByteArray bytes = file.read(kMaxRecordBytes + 1);
    if (bytes.size() > kMaxRecordBytes)
        return false;

    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(bytes, &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject())
        return false;

    const QJsonObject root = doc.object();
    if (root.value(QStringLiteral("version")).toInt() != kRecordVersion)
        return false;
    if (root.value(QStringLiteral("scope")).toString() != QStringLiteral("kwin-tabbox-main"))
        return false;

    if (root.contains(QStringLiteral("original"))) {
        if (!readStoredKeyObject(root.value(QStringLiteral("original")), record.original))
            return false;
        record.hasOriginal = true;
    }
    if (root.contains(QStringLiteral("written"))) {
        if (!readStoredKeyObject(root.value(QStringLiteral("written")), record.written))
            return false;
        record.hasWritten = true;
    }
    if (root.contains(QStringLiteral("pending"))) {
        if (!readStoredKeyObject(root.value(QStringLiteral("pending")), record.pending))
            return false;
        record.hasPending = true;
    }

    exists = true;
    return record.hasOriginal;
}

bool saveOwnershipRecord(const OwnershipRecord &record)
{
    const QString path = KWinRadialSwitcherController::ownershipRecordPath();
    const QFileInfo info(path);
    if (info.isSymLink() || (info.exists() && !info.isFile()))
        return false;

    QDir dir = info.dir();
    if (!dir.exists() && !dir.mkpath(QStringLiteral(".")))
        return false;
    QFile::setPermissions(dir.absolutePath(),
        QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);

    QJsonObject root;
    root.insert(QStringLiteral("version"), kRecordVersion);
    root.insert(QStringLiteral("scope"), QStringLiteral("kwin-tabbox-main"));
    if (record.hasOriginal)
        root.insert(QStringLiteral("original"), writeStoredKeyObject(record.original));
    if (record.hasWritten)
        root.insert(QStringLiteral("written"), writeStoredKeyObject(record.written));
    if (record.hasPending)
        root.insert(QStringLiteral("pending"), writeStoredKeyObject(record.pending));

    QSaveFile file(path);
    file.setDirectWriteFallback(false);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return false;
    const QByteArray payload = QJsonDocument(root).toJson(QJsonDocument::Indented);
    if (file.write(payload) != payload.size())
        return false;
    file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
    return file.commit();
}

bool removeOwnershipRecord()
{
    const QString path = KWinRadialSwitcherController::ownershipRecordPath();
    const QFileInfo info(path);
    if (info.isSymLink())
        return false;
    if (!info.exists())
        return true;
    return QFile::remove(path);
}

// Reconcile any interrupted write left in `pending` against actual kwinrc state.
bool reconcilePending(OwnershipRecord &record, const KConfigGroup &tabBox)
{
    if (!record.hasPending)
        return false;
    const StoredKey current = readLayoutKey(tabBox);
    if (current == record.pending) {
        record.written = record.pending;
        record.hasWritten = true;
    }
    record.pending = {};
    record.hasPending = false;
    return true;
}

bool kwinServiceAvailable()
{
    const auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || !bus.interface())
        return false;
    return bus.interface()->isServiceRegistered(QStringLiteral("org.kde.KWin"));
}

enum class ReconfigureResult {
    Succeeded,
    Offline,
    Failed
};

ReconfigureResult requestKWinReconfigure(QObject *owner, bool blocking)
{
    auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || !kwinServiceAvailable())
        return ReconfigureResult::Offline;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.KWin"),
        QStringLiteral("/KWin"),
        QStringLiteral("org.kde.KWin"),
        QStringLiteral("reconfigure"));
    msg.setAutoStartService(false);
    if (blocking) {
        const QDBusMessage reply = bus.call(msg, QDBus::Block, 2000);
        if (reply.type() == QDBusMessage::ErrorMessage) {
            qWarning() << "Punchi Radial: KWin reconfigure failed:" << reply.errorMessage();
            return ReconfigureResult::Failed;
        }
        return ReconfigureResult::Succeeded;
    }
    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(msg), owner);
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, watcher,
        [watcher](QDBusPendingCallWatcher *call) {
            if (call->isError())
                qWarning() << "Punchi Radial: KWin reconfigure failed:" << call->error().message();
            call->deleteLater();
        });
    return ReconfigureResult::Succeeded;
}

bool finishLayoutRestore(QObject *reconfigureOwner, bool blocking, QString *noticeCode)
{
    const ReconfigureResult reconf = requestKWinReconfigure(reconfigureOwner, blocking);
    if (blocking && reconf == ReconfigureResult::Failed) {
        // Keep ownership record and fail restore so uninstall preserves the
        // package until KWin reloads cleanly or the user retries.
        if (noticeCode)
            *noticeCode = QStringLiteral("reconfigure-failed");
        return false;
    }

    if (!removeOwnershipRecord()) {
        // Keep returning false so caller knows durable cleanup needs retry.
        if (noticeCode)
            *noticeCode = QStringLiteral("sync-failed");
        return false;
    }

    return true;
}

bool applyLayoutRestore(KSharedConfig::Ptr config, OwnershipRecord &record, QString *noticeCode,
    QObject *reconfigureOwner, bool blocking)
{
    KConfigGroup tabBox(config, QStringLiteral("TabBox"));
    const StoredKey current = readLayoutKey(tabBox);
    const bool matchesWritten = record.hasWritten && current == record.written;
    const bool matchesPending = record.hasPending && current == record.pending;
    if (!matchesWritten && !matchesPending) {
        // External change won: drop stale ownership and preserve user's current choice.
        removeOwnershipRecord();
        return true;
    }

    if (tabBox.isImmutable() || tabBox.isEntryImmutable(QStringLiteral("LayoutName"))) {
        if (noticeCode)
            *noticeCode = QStringLiteral("immutable");
        return false;
    }

    StoredKey target = record.original;
    bool usedFallback = false;
    if (target.present) {
        if (!inspectSwitcherPackage(target.value).valid) {
            const QString fallback = resolveUsableKdeDefault();
            if (fallback.isEmpty()) {
                // Deleting LayoutName recovers KWin's built-in default when no package was discovered.
                target = {false, {}};
            } else {
                target = {true, fallback};
            }
            usedFallback = true;
        }
    }

    // Journal the exact restore target (including deletion or fallback) before
    // syncing. A retry can then distinguish our write from an external edit.
    record.pending = target;
    record.hasPending = true;
    if (!saveOwnershipRecord(record)) {
        if (noticeCode)
            *noticeCode = QStringLiteral("sync-failed");
        return false;
    }

    if (target.present)
        tabBox.writeEntry(QStringLiteral("LayoutName"), target.value, KConfigBase::Notify);
    else
        tabBox.deleteEntry(QStringLiteral("LayoutName"), KConfigBase::Notify);

    if (!config->sync()) {
        config->markAsClean();
        if (noticeCode)
            *noticeCode = QStringLiteral("sync-failed");
        return false;
    }

    if (!finishLayoutRestore(reconfigureOwner, blocking, noticeCode))
        return false;
    if (usedFallback && noticeCode)
        *noticeCode = QStringLiteral("fallback-default");
    return true;
}
}

QString KWinRadialSwitcherController::ownershipRecordPath()
{
    return QDir(stateRoot()).filePath(QStringLiteral("punchi-dock-quickshell/radial-switcher-ownership.json"));
}

QString KWinRadialSwitcherController::visualPreferencesPath()
{
    return QDir(configRoot()).filePath(QStringLiteral("punchi-dock-quickshell/radial-switcher.conf"));
}

KWinRadialSwitcherController::KWinRadialSwitcherController(QObject *parent)
    : QObject(parent)
    , m_config(KSharedConfig::openConfig(QStringLiteral("kwinrc")))
    , m_watcher(KConfigWatcher::create(m_config))
{
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this,
        [this](const KConfigGroup &group, const QByteArrayList &) {
            if (group.name() == QStringLiteral("TabBox")
                || group.name() == QStringLiteral("TabBoxAlternative")) {
                refresh();
            }
        });
    auto *serviceWatcher = new QDBusServiceWatcher(QStringLiteral("org.kde.KWin"),
        QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(serviceWatcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
        [this](const QString &, const QString &, const QString &) {
            refreshAvailability();
            refresh();
        });
    refreshAvailability();
    refresh();
}

void KWinRadialSwitcherController::setFeedback(const QString &noticeCode, const QString &error)
{
    if (m_lastNoticeCode == noticeCode && m_lastError == error)
        return;
    m_lastNoticeCode = noticeCode;
    m_lastError = error;
    emit feedbackChanged();
}

void KWinRadialSwitcherController::clearFeedback()
{
    setFeedback({}, {});
}

void KWinRadialSwitcherController::refreshAvailability()
{
    const bool avail = kwinServiceAvailable();
    if (avail == m_available)
        return;
    m_available = avail;
    emit stateChanged();
}

void KWinRadialSwitcherController::refresh()
{
    m_config->reparseConfiguration();
    const KConfigGroup tabBox(m_config, QStringLiteral("TabBox"));
    const KConfigGroup tabBoxAlt(m_config, QStringLiteral("TabBoxAlternative"));

    const StoredKey mainKey = readLayoutKey(tabBox);
    const QString nextEffective = mainKey.present && !mainKey.value.isEmpty()
        ? mainKey.value
        : QStringLiteral("thumbnail_grid");
    const QString nextAlt = tabBoxAlt.readEntry(QStringLiteral("LayoutName"), QString()).trimmed();
    const bool nextImmutable = tabBox.isImmutable()
        || tabBox.isEntryImmutable(QStringLiteral("LayoutName"));
    const bool nextVis = tabBox.readEntry(QStringLiteral("ShowTabBox"), true);

    const PackageInfo radialPkg = inspectSwitcherPackage(QStringLiteral("punchi_radial"));
    const PackageInfo activePkg = nextEffective == QLatin1String(kRadialId)
        ? radialPkg
        : inspectSwitcherPackage(nextEffective);

    OwnershipRecord record;
    bool hasRecord = false;
    bool nextOwned = false;
    bool nextRecoverable = false;
    if (readOwnershipRecord(record, hasRecord) && hasRecord) {
        const bool matchesWritten = record.hasWritten && mainKey == record.written;
        const bool matchesPending = record.hasPending && mainKey == record.pending;
        nextOwned = (matchesWritten || matchesPending)
            && nextEffective == QLatin1String(kRadialId);
        if (nextOwned) {
            nextRecoverable = !record.original.present
                || inspectSwitcherPackage(record.original.value).valid;
        }
    }

    QVariantMap behavior;
    behavior.insert(QStringLiteral("showTabBox"), nextVis);
    behavior.insert(QStringLiteral("highlightWindows"),
        tabBox.readEntry(QStringLiteral("HighlightWindows"), true));
    behavior.insert(QStringLiteral("switchingMode"),
        tabBox.readEntry(QStringLiteral("SwitchingMode"), 0));
    behavior.insert(QStringLiteral("applicationsMode"),
        tabBox.readEntry(QStringLiteral("ApplicationsMode"), 0));
    behavior.insert(QStringLiteral("desktopMode"),
        tabBox.readEntry(QStringLiteral("DesktopMode"), 1));
    behavior.insert(QStringLiteral("activitiesMode"),
        tabBox.readEntry(QStringLiteral("ActivitiesMode"), 1));
    behavior.insert(QStringLiteral("minimizedMode"),
        tabBox.readEntry(QStringLiteral("MinimizedMode"), 0));
    behavior.insert(QStringLiteral("multiScreenMode"),
        tabBox.readEntry(QStringLiteral("MultiScreenMode"), 0));
    behavior.insert(QStringLiteral("orderMinimizedMode"),
        tabBox.readEntry(QStringLiteral("OrderMinimizedMode"), 0));
    behavior.insert(QStringLiteral("delayTime"),
        tabBox.readEntry(QStringLiteral("DelayTime"), 90));

    const bool nextActive = (nextEffective == QLatin1String(kRadialId));
    const QString nextName = activePkg.valid ? activePkg.displayName : nextEffective;
    const QString nextProvenance = activePkg.valid ? activePkg.provenance : QStringLiteral("unknown");
    bool nextStyleVerified = (m_config != nullptr);
    const QFileInfo kwinrcInfo(QDir(configRoot()).filePath(QStringLiteral("kwinrc")));
    if (kwinrcInfo.exists() && (!kwinrcInfo.isFile() || !kwinrcInfo.isReadable()))
        nextStyleVerified = false;

    if (m_packageInstalled == radialPkg.valid
        && m_active == nextActive
        && m_ownedByPunchi == nextOwned
        && m_previousStyleRecoverable == nextRecoverable
        && m_immutable == nextImmutable
        && m_visualizationEnabled == nextVis
        && m_effectiveStyle == nextEffective
        && m_effectiveStyleName == nextName
        && m_effectiveStyleProvenance == nextProvenance
        && m_effectiveStyleVerified == nextStyleVerified
        && m_alternativeStyle == nextAlt
        && m_tabBoxBehavior == behavior) {
        return;
    }

    m_packageInstalled = radialPkg.valid;
    m_active = nextActive;
    m_ownedByPunchi = nextOwned;
    m_previousStyleRecoverable = nextRecoverable;
    m_immutable = nextImmutable;
    m_visualizationEnabled = nextVis;
    m_effectiveStyle = nextEffective;
    m_effectiveStyleName = nextName;
    m_effectiveStyleProvenance = nextProvenance;
    m_effectiveStyleVerified = nextStyleVerified;
    m_alternativeStyle = nextAlt;
    m_tabBoxBehavior = behavior;
    emit stateChanged();
}

bool KWinRadialSwitcherController::setEnabled(bool enabled, const QString &expectedEffectiveStyle)
{
    if (m_busy)
        return false;
    m_busy = true;
    const auto unlock = qScopeGuard([this]() { m_busy = false; });

    clearFeedback();
    // Read the style baseline after the package check, immediately before apply.
    const bool packageValid = !enabled || inspectSwitcherPackage(QStringLiteral("punchi_radial")).valid;
    m_config->reparseConfiguration();
    KConfigGroup tabBox(m_config, QStringLiteral("TabBox"));
    const StoredKey current = readLayoutKey(tabBox);
    const QString currentEffective = current.present && !current.value.isEmpty()
        ? current.value
        : QStringLiteral("thumbnail_grid");

    if (!expectedEffectiveStyle.isEmpty() && expectedEffectiveStyle != currentEffective) {
        setFeedback(QStringLiteral("conflict"),
            QStringLiteral("Window switcher style changed externally before apply"));
        refresh();
        return false;
    }

    OwnershipRecord record;
    bool hasRecord = false;
    if (!readOwnershipRecord(record, hasRecord)) {
        setFeedback(QStringLiteral("sync-failed"),
            QStringLiteral("Recovery record is invalid"));
        refresh();
        return false;
    }
    // A redundant disable must not discard an uninstall retry.
    if (!enabled && hasRecord && record.hasPending && current == record.pending
        && currentEffective != QLatin1String(kRadialId)) {
        refresh();
        return true;
    }
    const bool reconciled = hasRecord && reconcilePending(record, tabBox);

    if (enabled) {
        if (!packageValid) {
            setFeedback(QStringLiteral("invalid-package"),
                QStringLiteral("Punchi Radial package is missing or invalid"));
            refresh();
            return false;
        }
        if (tabBox.isImmutable() || tabBox.isEntryImmutable(QStringLiteral("LayoutName"))) {
            setFeedback(QStringLiteral("immutable"),
                QStringLiteral("KWin TabBox LayoutName is locked by system policy"));
            refresh();
            return false;
        }
        if (currentEffective == QLatin1String(kRadialId)) {
            // Already active: preserve existing ownership if valid; never fabricate ownership
            // when selected externally without a prior snapshot.
            if (hasRecord && reconciled)
                saveOwnershipRecord(record);
            if (!hasRecord)
                setFeedback(QStringLiteral("external-unowned"));
            refresh();
            return true;
        }

        // A new activation owns the style visible now, even after an
        // interrupted restore or an external style change.
        record = {};
        record.original = current;
        record.hasOriginal = true;
        const StoredKey target = {true, QStringLiteral("punchi_radial")};
        record.pending = target;
        record.hasPending = true;
        if (!saveOwnershipRecord(record)) {
            setFeedback(QStringLiteral("sync-failed"),
                QStringLiteral("Could not persist ownership recovery record"));
            refresh();
            return false;
        }

        tabBox.writeEntry(QStringLiteral("LayoutName"), QStringLiteral("punchi_radial"),
            KConfigBase::Notify);
        if (!m_config->sync()) {
            m_config->markAsClean();
            m_config->reparseConfiguration();
            reconcilePending(record, tabBox);
            saveOwnershipRecord(record);
            setFeedback(QStringLiteral("sync-failed"),
                QStringLiteral("Could not save kwinrc"));
            refresh();
            return false;
        }

        record.written = target;
        record.hasWritten = true;
        record.pending = {};
        record.hasPending = false;
        if (!saveOwnershipRecord(record)) {
            setFeedback(QStringLiteral("sync-failed"),
                QStringLiteral("Could not commit ownership recovery record"));
        }

        requestKWinReconfigure(this, false);
        refresh();
        return m_active;
    }

    // Disabling Punchi Radial.
    if (currentEffective != QLatin1String(kRadialId)) {
        if (hasRecord)
            removeOwnershipRecord();
        refresh();
        return true;
    }

    if (!hasRecord) {
        setFeedback(QStringLiteral("external-unowned"),
            QStringLiteral("Punchi Radial was enabled outside Punchi without a recovery snapshot"));
        refresh();
        return false;
    }

    QString notice;
    const bool restored = applyLayoutRestore(m_config, record, &notice, this, false);
    if (!notice.isEmpty())
        setFeedback(notice, restored ? QString() : QStringLiteral("Could not restore previous switcher"));
    refresh();
    return restored;
}

bool KWinRadialSwitcherController::restoreKdeDefault()
{
    if (m_busy)
        return false;
    m_busy = true;
    const auto unlock = qScopeGuard([this]() { m_busy = false; });

    clearFeedback();
    m_config->reparseConfiguration();
    KConfigGroup tabBox(m_config, QStringLiteral("TabBox"));
    if (tabBox.isImmutable() || tabBox.isEntryImmutable(QStringLiteral("LayoutName"))) {
        setFeedback(QStringLiteral("immutable"),
            QStringLiteral("KWin TabBox LayoutName is locked by system policy"));
        refresh();
        return false;
    }

    const QString fallback = resolveUsableKdeDefault();
    if (fallback.isEmpty())
        tabBox.deleteEntry(QStringLiteral("LayoutName"), KConfigBase::Notify);
    else
        tabBox.writeEntry(QStringLiteral("LayoutName"), fallback, KConfigBase::Notify);

    if (!m_config->sync()) {
        m_config->markAsClean();
        setFeedback(QStringLiteral("sync-failed"), QStringLiteral("Could not save kwinrc"));
        refresh();
        return false;
    }

    removeOwnershipRecord();
    requestKWinReconfigure(this, false);
    setFeedback(QStringLiteral("fallback-default"));
    refresh();
    return true;
}

bool KWinRadialSwitcherController::writeVisualPreferences(const QVariantMap &preferences)
{
    const QString path = visualPreferencesPath();
    const QFileInfo info(path);
    if (info.isSymLink() || (info.exists() && !info.isFile()))
        return false;

    QDir dir = info.dir();
    if (!dir.exists() && !dir.mkpath(QStringLiteral(".")))
        return false;
    QFile::setPermissions(dir.absolutePath(),
        QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);

    auto validEnum = [](const QVariant &v, const QStringList &allowed, const QString &fallback) {
        const QString s = v.toString().trimmed();
        return allowed.contains(s) ? s : fallback;
    };
    const QString size = validEnum(preferences.value(QStringLiteral("size")),
        {QStringLiteral("small"), QStringLiteral("normal"), QStringLiteral("large")},
        QStringLiteral("normal"));
    const int capRaw = preferences.value(QStringLiteral("capacity"), 8).toInt();
    const int capacity = (capRaw == 6 || capRaw == 8 || capRaw == 10) ? capRaw : 8;
    const QString hoverAnimation = validEnum(preferences.value(QStringLiteral("hoverAnimation")),
        {QStringLiteral("none"), QStringLiteral("individual"), QStringLiteral("pulse"),
         QStringLiteral("bounce"), QStringLiteral("radialHop")},
        QStringLiteral("radialHop"));
    const bool showApp = preferences.value(QStringLiteral("showApplicationName"), true).toBool();
    const bool showTitle = preferences.value(QStringLiteral("showWindowTitle"), true).toBool();
    const bool showDots = preferences.value(QStringLiteral("showPageDots"), true).toBool();
    const bool animPage = preferences.value(QStringLiteral("animatePageTransitions"), true).toBool();
    const bool animCenter = preferences.value(QStringLiteral("animateCenterTransitions"), true).toBool();
    const QString ringMode = validEnum(preferences.value(QStringLiteral("ringMode")),
        {QStringLiteral("fixed"), QStringLiteral("rotating")},
        QStringLiteral("fixed"));

    QByteArray ini = QStringLiteral(
        "[Radial]\n"
        "version=1\n"
        "size=%1\n"
        "capacity=%2\n"
        "hoverAnimation=%3\n"
        "showApplicationName=%4\n"
        "showWindowTitle=%5\n"
        "showPageDots=%6\n"
        "animatePageTransitions=%7\n"
        "animateCenterTransitions=%8\n"
        "ringMode=%9\n")
        .arg(size)
        .arg(capacity)
        .arg(hoverAnimation)
        .arg(showApp ? QStringLiteral("true") : QStringLiteral("false"))
        .arg(showTitle ? QStringLiteral("true") : QStringLiteral("false"))
        .arg(showDots ? QStringLiteral("true") : QStringLiteral("false"))
        .arg(animPage ? QStringLiteral("true") : QStringLiteral("false"))
        .arg(animCenter ? QStringLiteral("true") : QStringLiteral("false"))
        .arg(ringMode)
        .toUtf8();
    // QSettings's process-wide QConfFile cache keys on (size, mtime); ensure a
    // rapid same-size replacement always changes file size so KWin reloads immediately.
    if (info.exists() && info.size() == ini.size())
        ini.append('\n');

    QSaveFile file(path);
    file.setDirectWriteFallback(false);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return false;
    if (file.write(ini) != ini.size())
        return false;
    file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
    return file.commit();
}

bool KWinRadialSwitcherController::restoreOwnedForUninstall(QString *noticeCode,
    bool blockingReconfigure)
{
    auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    config->reparseConfiguration();
    const KConfigGroup tabBox(config, QStringLiteral("TabBox"));
    const KConfigGroup tabBoxAlt(config, QStringLiteral("TabBoxAlternative"));

    // Never silently rewrite TabBoxAlternative: preserve assets until the user changes it in KDE.
    if (tabBoxAlt.readEntry(QStringLiteral("LayoutName"), QString()).trimmed()
            == QLatin1String(kRadialId)) {
        if (noticeCode)
            *noticeCode = QStringLiteral("alternative-in-use");
        return false;
    }

    OwnershipRecord record;
    bool hasRecord = false;
    if (!readOwnershipRecord(record, hasRecord)) {
        if (noticeCode)
            *noticeCode = QStringLiteral("sync-failed");
        return false;
    }

    const StoredKey current = readLayoutKey(tabBox);
    const QString effective = current.present && !current.value.isEmpty()
        ? current.value
        : QStringLiteral("thumbnail_grid");

    if (effective != QLatin1String(kRadialId)) {
        if (hasRecord && record.hasPending && current == record.pending)
            return finishLayoutRestore(nullptr, blockingReconfigure, noticeCode);
        if (hasRecord && !removeOwnershipRecord()) {
            if (noticeCode)
                *noticeCode = QStringLiteral("sync-failed");
            return false;
        }
        return true;
    }

    if (!hasRecord) {
        if (noticeCode)
            *noticeCode = QStringLiteral("external-unowned");
        return false;
    }

    reconcilePending(record, tabBox);
    return applyLayoutRestore(config, record, noticeCode, nullptr, blockingReconfigure);
}
