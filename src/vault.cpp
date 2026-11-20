#include "vault.h"

#include <QCryptographicHash>
#include <QDate>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QLockFile>
#include <QProcess>
#include <QProcessEnvironment>
#include <QRegularExpression>
#include <QSettings>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QUuid>
#include <QtConcurrent>

namespace {
const QString marker = QStringLiteral(".nimble-vault");
bool validDate(const QString &s) {
    return QDate::fromString(s, Qt::ISODate).isValid()
        && QDate::fromString(s, Qt::ISODate).toString(Qt::ISODate) == s;
}
QString vaultLockPath(const QString &canonicalPath) {
    const QString cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    QDir().mkpath(cache);
    const auto hash = QCryptographicHash::hash(canonicalPath.toUtf8(), QCryptographicHash::Sha256);
    return QDir(cache).filePath(QString::fromLatin1(hash.toHex()) + ".sync.lock");
}

bool validRemote(const QString &s) {
    return !s.contains(QRegularExpression(QStringLiteral("[\\r\\n\\x00]")))
        && (s.startsWith("https://") || s.startsWith("ssh://")
            || s.startsWith("git@") || QDir::isAbsolutePath(s));
}
struct GitResult { int code; QString output; };
GitResult git(const QString &path, const QStringList &args) {
    QProcess process;
    process.setWorkingDirectory(path);
    auto env = QProcessEnvironment::systemEnvironment();
    env.insert("GIT_TERMINAL_PROMPT", "0");
    env.insert("GIT_SSH_COMMAND", "ssh -o BatchMode=yes -o ConnectTimeout=15");
    process.setProcessEnvironment(env);
    process.setProcessChannelMode(QProcess::MergedChannels);
    process.start("git", QStringList{"-c", "user.name=Notes", "-c",
                  "user.email=notes@nimble.local"} + args);
    if (!process.waitForStarted(5000)) return {-1, "Git could not start. Install git and try again."};
    if (!process.waitForFinished(45000)) {
        process.kill();
        process.waitForFinished();
        return {-1, "Git timed out. Your local notes are still on disk. Retry when connected."};
    }
    return {process.exitStatus() == QProcess::NormalExit ? process.exitCode() : -1,
            QString::fromUtf8(process.readAll()).trimmed()};
}
}

Vault::Vault(QObject *parent) : QObject(parent) {
    connect(&m_syncWatcher, &QFutureWatcher<QString>::finished, this, [this] {
        const QString error = m_syncWatcher.result();
        m_syncing = false;
        refresh();
        report(error);
        emit syncFinished(error.isEmpty());
    });
}

Vault::~Vault() {
    m_syncWatcher.waitForFinished();
    if (m_db.isValid()) m_db.close();
    m_db = QSqlDatabase();
    if (!m_connection.isEmpty()) QSqlDatabase::removeDatabase(m_connection);
}

void Vault::report(const QString &s) { m_message = s; emit changed(); }
QString Vault::today() const { return QDate::currentDate().toString(Qt::ISODate); }
QString Vault::settingsKey() const {
    return "vaults/" + QString::fromLatin1(QCryptographicHash::hash(m_path.toUtf8(), QCryptographicHash::Sha256).toHex()) + "/remote";
}
QString Vault::remote() const { return QSettings().value(settingsKey()).toString(); }

bool Vault::useFolder(const QUrl &url) {
    if (m_syncing) return false;
    if (!url.isLocalFile()) { report("Choose a local folder."); return false; }
    QDir dir(url.toLocalFile());
    if (!dir.exists() && !QDir().mkpath(dir.absolutePath())) {
        report("Could not create the notes folder."); return false;
    }
    const bool managed = QFileInfo::exists(dir.filePath(marker));
    if (!managed && !dir.entryList(QDir::AllEntries | QDir::Hidden | QDir::NoDotAndDotDot).isEmpty()) {
        report("Choose an empty folder or an existing Nimble vault."); return false;
    }
    if (!managed) {
        QFile file(dir.filePath(marker));
        if (!file.open(QIODevice::WriteOnly | QIODevice::NewOnly) || file.write("Nimble vault v1\n") < 0) {
            report("Could not initialize the notes folder."); return false;
        }
    }
    if (QFileInfo(dir.filePath("notes")).isSymLink() || !dir.mkpath("notes")) {
        report("The notes directory must be a writable folder inside the vault."); return false;
    }
    m_path = dir.canonicalPath();
    QSettings().setValue("vaultPath", m_path);
    if (m_db.isValid()) m_db.close();
    m_db = QSqlDatabase();
    if (!m_connection.isEmpty()) QSqlDatabase::removeDatabase(m_connection);
    m_connection = QUuid::createUuid().toString(QUuid::WithoutBraces);
    m_db = QSqlDatabase::addDatabase("QSQLITE", m_connection);
    const QString cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    QDir().mkpath(cache);
    const QString hash = QString::fromLatin1(QCryptographicHash::hash(m_path.toUtf8(), QCryptographicHash::Sha256).toHex());
    m_db.setDatabaseName(QDir(cache).filePath(hash + ".sqlite"));
    if (!m_db.open()) { report("Notes opened, but the search database could not be opened: " + m_db.lastError().text()); return true; }
    QSqlQuery q(m_db);
    q.exec("PRAGMA busy_timeout=3000");
    if (!q.exec("CREATE VIRTUAL TABLE IF NOT EXISTS notes USING fts5(path UNINDEXED, title, body, date UNINDEXED, modified UNINDEXED)")) {
        report("Search requires SQLite FTS5: " + q.lastError().text()); return true;
    }
    report({});
    refresh();
    return true;
}

bool Vault::contains(const QUrl &url) const {
    const QString canonical = QFileInfo(url.toLocalFile()).canonicalFilePath();
    return !m_path.isEmpty() && url.isLocalFile() && canonical.startsWith(m_path + "/notes/");
}

QUrl Vault::createNote(const QString &date, const QString &title) {
    if (m_path.isEmpty()) { report("Choose a notes folder first."); return {}; }
    if (!validDate(date)) { report("Use a valid date in YYYY-MM-DD format."); return {}; }
    QLockFile lock(writeLockPath());
    lock.setStaleLockTime(0);
    if (m_syncing || !lock.tryLock()) { report("The vault is busy. Try again shortly."); return {}; }
    QDir dir(m_path + "/notes/" + date);
    if (QFileInfo(m_path + "/notes").isSymLink() || QFileInfo(dir.path()).isSymLink()
        || !QDir().mkpath(dir.path())) { report("Could not create the date folder."); return {}; }
    const QString cleanTitle = title.simplified().left(160);
    const QString heading = cleanTitle.isEmpty() ? "Untitled" : cleanTitle;
    const QString filePath = dir.filePath(QUuid::createUuid().toString(QUuid::WithoutBraces) + ".md");
    QFile file(filePath);
    const QByteArray content = ("# " + heading + "\n\n").toUtf8();
    if (!file.open(QIODevice::WriteOnly | QIODevice::NewOnly) || file.write(content) != content.size() || !file.flush()) {
        report("Could not create the note."); return {};
    }
    file.close();
    report({});
    refresh();
    return QUrl::fromLocalFile(filePath);
}

void Vault::refresh() {
    if (m_path.isEmpty() || !m_db.isOpen() || m_syncing) return;
    if (!m_db.transaction()) { report("Search is busy. Try again shortly."); return; }
    QSqlQuery q(m_db);
    if (!q.exec("DELETE FROM notes")) { m_db.rollback(); report(q.lastError().text()); return; }
    QDirIterator files(m_path + "/notes", {"*.md", "*.markdown"}, QDir::Files | QDir::NoSymLinks, QDirIterator::Subdirectories);
    int skipped = 0;
    while (files.hasNext()) {
        const QString path = files.next();
        const QString relative = QDir(m_path).relativeFilePath(path);
        QFile file(path);
        if (QFileInfo(path).canonicalFilePath() != path || file.size() > 2 * 1024 * 1024
            || !file.open(QIODevice::ReadOnly)) { ++skipped; continue; }
        const QString body = QString::fromUtf8(file.readAll());
        QString title = body.section('\n', 0, 0).trimmed();
        title.remove(QRegularExpression("^#+\\s*"));
        if (title.isEmpty()) title = QFileInfo(path).completeBaseName();
        const QString date = relative.section('/', 1, 1);
        q.prepare("INSERT INTO notes(path,title,body,date,modified) VALUES(?,?,?,?,?)");
        q.addBindValue(relative); q.addBindValue(title.left(200)); q.addBindValue(body);
        q.addBindValue(validDate(date) ? date : QString());
        q.addBindValue(QFileInfo(file).lastModified().toMSecsSinceEpoch());
        if (!q.exec()) { m_db.rollback(); report("Index failed: " + q.lastError().text()); return; }
    }
    if (!m_db.commit()) { report("Could not finish updating search."); return; }
    search(m_query, m_date);
    if (skipped) report(QString("%1 unreadable or large notes omitted from search; files are unchanged.").arg(skipped));
}

void Vault::search(const QString &query, const QString &date) {
    m_query = query; m_date = date;
    m_notes.clear();
    if (!m_db.isOpen()) { emit notesChanged(); return; }
    QString sql = "SELECT path,title,date,modified FROM notes WHERE 1=1";
    QStringList terms;
    for (QString term : query.simplified().split(' ', Qt::SkipEmptyParts)) {
        term.replace('"', "\"\""); terms << "\"" + term + "\"*";
    }
    if (!terms.isEmpty()) sql += " AND notes MATCH ?";
    if (!date.isEmpty()) sql += " AND date=?";
    sql += " ORDER BY CAST(modified AS INTEGER) DESC, path LIMIT 300";
    QSqlQuery q(m_db); q.prepare(sql);
    if (!terms.isEmpty()) q.addBindValue(terms.join(" AND "));
    if (!date.isEmpty()) q.addBindValue(date);
    if (!q.exec()) report("Search failed: " + q.lastError().text());
    while (q.next()) {
        const QString path = q.value(0).toString();
        m_notes << QVariantMap{{"url", QUrl::fromLocalFile(m_path + "/" + path)},
            {"title", q.value(1)}, {"date", q.value(2)}, {"modified", q.value(3)}};
    }
    emit notesChanged();
}

QStringList Vault::noteDates() const {
    QStringList dates;
    if (!m_db.isOpen()) return dates;
    QSqlQuery q(m_db); q.exec("SELECT DISTINCT date FROM notes WHERE date<>'' ORDER BY date");
    while (q.next()) dates << q.value(0).toString();
    return dates;
}

bool Vault::setRemote(const QString &value) {
    if (m_syncing || m_path.isEmpty()) return false;
    const QString remote = value.trimmed();
    if (!remote.isEmpty() && !validRemote(remote)) { report("Use an HTTPS or SSH Git URL, or an absolute local repository path."); return false; }
    QSettings().setValue(settingsKey(), remote);
    report({});
    return true;
}

void Vault::sync() {
    if (m_syncing) return;
    if (m_path.isEmpty() || remote().isEmpty()) { report("Choose a notes folder and a Git remote first."); return; }
    m_syncing = true; report({});
    const QString path = m_path, destination = remote();
    m_syncWatcher.setFuture(QtConcurrent::run([path, destination] { return syncFolder(path, destination); }));
}

QString Vault::writeLockPath() const {
    return vaultLockPath(m_path);
}

QString Vault::syncFolder(const QString &path, const QString &remote) {
    if (!validRemote(remote) || !QFileInfo::exists(path + "/" + marker)) return "Invalid vault or sync destination.";
    QLockFile lock(vaultLockPath(QFileInfo(path).canonicalFilePath()));
    lock.setStaleLockTime(0);
    if (!lock.tryLock()) return "Another window is changing this vault. Try again shortly.";
    if (!QFileInfo::exists(path + "/.git")) {
        auto r = git(path, {"init", "-b", "main"}); if (r.code) return r.output;
    }
    auto root = git(path, {"rev-parse", "--show-toplevel"});
    if (root.code || QFileInfo(root.output).canonicalFilePath() != QFileInfo(path).canonicalFilePath())
        return "Sync needs a Git repository rooted in this notes folder.";
    auto branch = git(path, {"symbolic-ref", "--short", "HEAD"});
    if (branch.code || branch.output != "main") return "Sync uses the main branch. Switch this vault to main first.";
    auto unresolved = git(path, {"ls-files", "-u"});
    if (unresolved.code || !unresolved.output.isEmpty() || git(path, {"rev-parse", "--verify", "MERGE_HEAD"}).code == 0)
        return "Finish the existing Git merge before syncing.";
    auto r = git(path, {"remote", "get-url", "origin"});
    if (r.code) r = git(path, {"remote", "add", "origin", remote});
    else if (r.output != remote) return "This vault already has a different origin. Change it explicitly in Git before using another destination.";
    if (r.code) return r.output;
    r = git(path, {"add", "--all", "--", "."}); if (r.code) return r.output;
    r = git(path, {"diff", "--cached", "--quiet"});
    if (r.code == 1) {
        r = git(path, {"commit", "-m", "Save notes"}); if (r.code) return r.output;
    } else if (r.code) return r.output;
    r = git(path, {"ls-remote", "--heads", "origin", "refs/heads/main"});
    if (r.code) return "Could not connect. Local changes are saved.\n" + r.output;
    if (!r.output.isEmpty()) {
        r = git(path, {"fetch", "--no-tags", "origin", "main"}); if (r.code) return r.output;
        r = git(path, {"merge", "--no-edit", "--allow-unrelated-histories", "FETCH_HEAD"});
        if (r.code) {
            if (git(path, {"rev-parse", "--verify", "MERGE_HEAD"}).code == 0) {
                const auto abort = git(path, {"merge", "--abort"});
                if (abort.code) return "Sync stopped. Git needs attention before editing further.\n" + abort.output;
            }
            return "Sync stopped. Both histories are kept locally. Resolve with git merge FETCH_HEAD, then retry.\n" + r.output;
        }
    }
    r = git(path, {"push", "--set-upstream", "origin", "HEAD:refs/heads/main"});
    if (r.code) return "Notes are saved locally; upload failed. Retry sync.\n" + r.output;
    return {};
}
