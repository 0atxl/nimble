#include <QFont>
#include <QFontDatabase>
#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlError>
#include <QQuickStyle>
#include <QUrl>
#include <QWindow>
#include <QFile>
#include <QDir>
#include <QSettings>
#include <QStandardPaths>

#include "backend.h"
#include "cli.h"
#include "systemtheme.h"

#define OMAWRITE_VERSION "0.1.0"

int main(int argc, char *argv[]) {
    // Answered before the application exists, so they need no display.
    if (const std::optional<int> exitCode =
            Cli::handleArguments(argc, argv, QStringLiteral(OMAWRITE_VERSION)))
        return *exitCode;

    // Omarchy asks Qt for GTK 3 dialogs, which run inside this process, and a
    // long-standing GTK 3 file chooser assertion aborts the whole app, unsaved
    // text and all. The desktop portal shows the same chooser from a process
    // of its own.
    if (qgetenv("QT_QPA_PLATFORMTHEME") == "gtk3")
        qputenv("QT_QPA_PLATFORMTHEME", "xdgdesktopportal");

    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("nimble"));
    app.setApplicationVersion(QStringLiteral(OMAWRITE_VERSION));
    app.setDesktopFileName(QStringLiteral("nimble"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("nimble")));

    QFontDatabase::addApplicationFont(QStringLiteral(":/fonts/Geist.ttf"));
    QFontDatabase::addApplicationFont(QStringLiteral(":/fonts/GeistMono.ttf"));
    QFontDatabase::addApplicationFont(QStringLiteral(":/fonts/IBMPlexMono-Regular.ttf"));
    QFontDatabase::addApplicationFont(QStringLiteral(":/fonts/IBMPlexMono-Italic.ttf"));
    QFontDatabase::addApplicationFont(QStringLiteral(":/fonts/IBMPlexMono-Bold.ttf"));
    QFontDatabase::addApplicationFont(QStringLiteral(":/fonts/IBMPlexMono-BoldItalic.ttf"));
    app.setOrganizationName(QStringLiteral("Nimble"));
    app.setOrganizationDomain(QStringLiteral("nimble.local"));

    QQuickStyle::setStyle(QStringLiteral("Material"));

    Backend backend(&app);
    SystemTheme systemTheme(&app);
    backend.setDarkMode(systemTheme.darkMode());
    QObject::connect(&systemTheme, &SystemTheme::darkModeChanged, &backend,
                     &Backend::setDarkMode);

    // Carry the text scale into the default font, so the chrome that inherits
    // it (dialog titles, buttons) grows along with the writing area.
    const QFont interfaceFont(QStringLiteral("Geist"));
    const qreal basePointSize = interfaceFont.pointSizeF() > 0
        ? interfaceFont.pointSizeF()
        : app.font().pointSizeF();
    const auto applyInterfaceFont = [&app, interfaceFont, basePointSize](qreal textScale) {
        QFont scaled = interfaceFont;
        scaled.setPointSizeF(basePointSize * textScale);
        app.setFont(scaled);
    };

    // The desktop sets the baseline; the backend folds the user's own text
    // size into it and reports the total.
    backend.setDesktopTextScale(systemTheme.textScale());
    applyInterfaceFont(backend.textScale());
    QObject::connect(&systemTheme, &SystemTheme::textScaleChanged, &backend,
                     &Backend::setDesktopTextScale);
    QObject::connect(&backend, &Backend::textScaleChanged, &app,
                     [&backend, applyInterfaceFont]() {
        applyInterfaceFont(backend.textScale());
    });

    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlApplicationEngine::warnings, &app,
                     [](const QList<QQmlError> &warnings) {
        for (const QQmlError &warning : warnings)
            qWarning().noquote() << warning.toString();
    });
    engine.rootContext()->setContextProperty(QStringLiteral("backend"), &backend);

    engine.load(QUrl(QStringLiteral("qrc:/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        qCritical() << "Could not load the Nimble interface; resource available:"
                    << QFile::exists(QStringLiteral(":/Main.qml"));
        return -1;
    }

    backend.setParentWindow(qobject_cast<QWindow *>(engine.rootObjects().constFirst()));

    const QStringList args = app.arguments();
    const QString defaultVault = qEnvironmentVariable("NIMBLE_DEFAULT_VAULT", QDir(QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation)).filePath("Nimble"));
    const QString vaultPath = qEnvironmentVariable("NIMBLE_VAULT", QSettings().value("vaultPath", defaultVault).toString());
    backend.vault()->useFolder(QUrl::fromLocalFile(vaultPath));
    if (args.size() > 1)
        backend.openOrStartFile(QUrl::fromLocalFile(args.at(1)));
    else if (!backend.modified()) {
        const QUrl last(QSettings().value("lastNote").toUrl());
        const QUrl note = backend.vault()->contains(last) ? last : backend.vault()->relocatedNote(last);
        if (backend.vault()->contains(note)) backend.open(note);
        else if (!backend.vault()->notes().isEmpty()) backend.open(backend.vault()->notes().first().toMap().value("url").toUrl());
    }
    QObject::connect(&backend, &Backend::fileUrlChanged, &app, [&backend] {
        if (backend.vault()->contains(backend.fileUrl())) QSettings().setValue("lastNote", backend.fileUrl());
    });

    return app.exec();
}
