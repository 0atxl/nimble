import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs

Popup {
    id: root
    objectName: "noteLibrary"
    required property var editorBackend
    readonly property var vault: editorBackend.vault
    property color ink: "#dedbd5"
    property color muted: "#8c8a85"
    property color paper: "#181818"
    property real scaleFactor: 1
    property int containerWidth: 1280
    property int containerHeight: 820
    property bool dayOnly: false
    property bool inTrash: false
    property bool focusTitleOnOpen: false
    property string selectedDay: Qt.formatDate(new Date(), "yyyy-MM-dd")
    property var markedDates: []
    signal noteRequested(url noteUrl)
    signal createRequested(string date, string title)
    signal syncRequested()
    signal folderRequested(url folder)
    width: Math.min(760 * scaleFactor, containerWidth - 32)
    height: Math.min(468 * scaleFactor, containerHeight - 40)
    x: (containerWidth - width) / 2
    y: (containerHeight - height) / 2
    padding: 20 * scaleFactor
    font.family: "Geist"
    modal: true; focus: true
    enter: Transition {}
    exit: Transition {}
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle { color: root.paper; radius: 4; border.color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.16) }
    Overlay.modal: Rectangle { color: "#88000000" }
    function filter() { vault.search(query.text, !inTrash && dayOnly ? selectedDay : "", inTrash); }
    function openForNewNote() {
        inTrash = false;
        if (opened) titleField.forceActiveFocus();
        else { focusTitleOnOpen = true; open(); }
    }
    onInTrashChanged: filter()
    onOpened: {
        vault.refresh();
        markedDates = vault.noteDates();
        filter();
        if (focusTitleOnOpen) titleField.forceActiveFocus();
        else query.forceActiveFocus();
        focusTitleOnOpen = false;
    }
    onAboutToHide: { noteMenu.close(); dateDialog.close(); }
    Connections {
        target: root.vault
        function onNotesChanged() { root.markedDates = root.vault.noteDates(); }
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: 12 * root.scaleFactor
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 20 * root.scaleFactor
            ScrollView {
                id: calendarScroll
                visible: !root.inTrash
                Layout.preferredWidth: 248 * root.scaleFactor
                Layout.maximumWidth: Math.max(220, root.availableWidth * 0.43)
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ColumnLayout {
                    width: calendarScroll.availableWidth
                    spacing: 20 * root.scaleFactor
                    NoteCalendar {
                        id: calendar
                        Layout.fillWidth: true
                        ink: root.ink; muted: root.muted; scaleFactor: root.scaleFactor
                        markedDates: root.markedDates
                        onDateChosen: function(isoDate) { root.selectedDay = isoDate; root.dayOnly = true; root.filter(); }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6 * root.scaleFactor
                        QuietField {
                            id: titleField
                            objectName: "newNoteTitle"
                            Layout.fillWidth: true
                            placeholderText: "Title"
                            Accessible.name: "New note title"
                            ink: root.ink; scaleFactor: root.scaleFactor
                            maximumLength: 160
                            enabled: !root.vault.syncing && root.vault.path.length > 0
                            onAccepted: createButton.clicked()
                        }
                        QuietButton {
                            id: createButton
                            objectName: "createNoteButton"
                            text: "+"
                            font.pixelSize: 18 * root.scaleFactor
                            Accessible.name: "New note on " + root.selectedDay
                            ink: root.ink; scaleFactor: root.scaleFactor
                            surface: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.07)
                            enabled: !root.vault.syncing && root.vault.path.length > 0
                            onClicked: { root.createRequested(root.selectedDay, titleField.text); titleField.clear(); }
                        }
                    }
                }
            }
            Rectangle { visible: !root.inTrash; Layout.fillHeight: true; width: 1; color: root.muted; opacity: 0.15 }
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 12 * root.scaleFactor
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6 * root.scaleFactor
                    QuietField {
                        id: query
                        objectName: "librarySearch"
                        Layout.fillWidth: true
                        placeholderText: "Search"
                        Accessible.name: "Search notes"
                        ink: root.ink; scaleFactor: root.scaleFactor
                        onTextChanged: searchTimer.restart()
                    }
                    QuietButton { text: "×"; ink: root.muted; scaleFactor: root.scaleFactor; Accessible.name: "Close notes"; onClicked: root.close() }
                }
                Timer { id: searchTimer; interval: 150; onTriggered: root.filter() }
                ListView {
                    id: noteList
                    objectName: "notesList"
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 2
                    model: root.vault.notes
                    ScrollBar.vertical: ScrollBar {}
                    delegate: ItemDelegate {
                        id: noteRow
                        required property var modelData
                        width: noteList.width
                        height: 38 * root.scaleFactor
                        enabled: !root.vault.syncing
                        leftPadding: 10 * root.scaleFactor
                        rightPadding: actions.visible ? actions.width + 12 * root.scaleFactor : leftPadding
                        focusPolicy: root.inTrash ? Qt.NoFocus : Qt.StrongFocus
                        hoverEnabled: !root.inTrash
                        Accessible.name: modelData.title
                        background: Rectangle {
                            radius: 3
                            color: parent.hovered || parent.visualFocus ? Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.06) : "transparent"
                            border.width: parent.visualFocus ? 1 : 0
                            border.color: root.muted
                        }
                        contentItem: Label {
                            text: modelData.title; textFormat: Text.PlainText
                            color: root.ink; font.family: "Geist"; font.pixelSize: 14 * root.scaleFactor
                            verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                        }
                        onClicked: if (!root.inTrash) root.noteRequested(modelData.url)
                        QuietButton {
                            id: actions
                            objectName: "noteActions"
                            anchors.right: parent.right
                            anchors.rightMargin: 4 * root.scaleFactor
                            anchors.verticalCenter: parent.verticalCenter
                            visible: noteRow.modelData.managed
                            text: root.inTrash ? "Restore" : "⋯"
                            ink: root.muted; scaleFactor: root.scaleFactor
                            Accessible.name: (root.inTrash ? "Restore " : "Actions for ") + noteRow.modelData.title
                            onClicked: {
                                if (root.inTrash) {
                                    root.vault.restoreNote(noteRow.modelData.url);
                                    return;
                                }
                                noteMenu.noteUrl = noteRow.modelData.url;
                                noteMenu.noteDate = noteRow.modelData.date;
                                const point = mapToItem(root.contentItem, width, 0);
                                noteMenu.x = Math.max(0, point.x - noteMenu.width);
                                noteMenu.y = Math.min(point.y + height, root.availableHeight - noteMenu.height);
                                noteMenu.open();
                            }
                        }
                    }
                }
                QuietButton {
                    Layout.alignment: Qt.AlignRight
                    text: "All notes"; ink: root.muted; scaleFactor: root.scaleFactor
                    visible: !root.inTrash && root.dayOnly
                    onClicked: { root.dayOnly = false; root.filter(); }
                }
            }
        }
        Label {
            Layout.fillWidth: true
            visible: text.length > 0 && !dateDialog.visible && !syncDialog.visible
            text: root.vault.message
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: root.ink; font.pixelSize: 12 * root.scaleFactor
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4 * root.scaleFactor
            QuietButton { text: "Folder"; ink: root.muted; scaleFactor: root.scaleFactor; enabled: !root.vault.syncing; onClicked: folderDialog.open() }
            QuietButton { text: root.vault.syncing ? "Syncing…" : "Sync"; ink: root.muted; scaleFactor: root.scaleFactor; onClicked: syncDialog.open() }
            Item { Layout.fillWidth: true }
            QuietButton {
                objectName: "trashToggle"
                text: root.inTrash ? "Notes" : "Trash"
                ink: root.muted; scaleFactor: root.scaleFactor
                onClicked: {
                    query.clear();
                    root.inTrash = !root.inTrash;
                    query.forceActiveFocus();
                }
            }
        }
    }
    Menu {
        id: noteMenu
        parent: root.contentItem
        width: 162 * root.scaleFactor
        font.family: "Geist"
        font.pixelSize: 13 * root.scaleFactor
        property url noteUrl
        property string noteDate
        MenuItem {
            objectName: "changeNoteDate"
            text: "Change date"
            onTriggered: {
                dateDialog.noteUrl = noteMenu.noteUrl;
                dateField.text = noteMenu.noteDate;
                dateDialog.error = "";
                dateDialog.open();
            }
        }
        MenuItem {
            objectName: "moveNoteToTrash"
            text: "Move to trash"
            onTriggered: root.editorBackend.trashVaultNote(noteMenu.noteUrl)
        }
    }
    Popup {
        id: dateDialog
        property url noteUrl
        property string error
        width: Math.min(300 * root.scaleFactor, root.width - 24)
        x: (root.availableWidth - width) / 2
        y: (root.availableHeight - height) / 2
        padding: 16 * root.scaleFactor
        modal: true; focus: true
        background: Rectangle { color: root.paper; radius: 4; border.color: root.muted }
        onOpened: { dateField.forceActiveFocus(); dateField.selectAll(); }
        contentItem: ColumnLayout {
            spacing: 8 * root.scaleFactor
            Label { text: "Date"; color: root.ink; font.pixelSize: 13 * root.scaleFactor }
            QuietField {
                id: dateField
                objectName: "assignedDate"
                Layout.fillWidth: true
                Accessible.name: "Assigned date (YYYY-MM-DD)"
                font.family: "Geist Mono"
                maximumLength: 10
                ink: root.ink; scaleFactor: root.scaleFactor
                onAccepted: applyDate.clicked()
                onTextEdited: dateDialog.error = ""
            }
            Label {
                Layout.fillWidth: true
                text: dateDialog.error; visible: text.length > 0
                textFormat: Text.PlainText; wrapMode: Text.Wrap
                color: root.ink; font.pixelSize: 12 * root.scaleFactor
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                QuietButton { text: "Cancel"; ink: root.muted; scaleFactor: root.scaleFactor; onClicked: dateDialog.close() }
                QuietButton {
                    id: applyDate
                    objectName: "applyNoteDate"
                    text: "Save"; ink: root.ink; scaleFactor: root.scaleFactor
                    onClicked: {
                        if (root.editorBackend.moveVaultNote(dateDialog.noteUrl, dateField.text))
                            dateDialog.close();
                        else dateDialog.error = root.vault.message;
                    }
                }
            }
        }
    }
    Dialogs.FolderDialog {
        id: folderDialog
        title: "Notes folder"
        onAccepted: root.folderRequested(selectedFolder)
    }
    Popup {
        id: syncDialog
        objectName: "syncDialog"
        width: Math.min(500 * root.scaleFactor, root.width - 24)
        height: Math.min(280 * root.scaleFactor, root.height - 24)
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        padding: 20 * root.scaleFactor
        modal: true; focus: true
        background: Rectangle { color: root.paper; radius: 4; border.color: root.muted }
        onOpened: remoteField.text = root.vault.remote
        contentItem: ColumnLayout {
            spacing: 12 * root.scaleFactor
            RowLayout {
                Layout.fillWidth: true
                Label { text: "Sync"; color: root.ink; font.pixelSize: 14 * root.scaleFactor }
                Item { Layout.fillWidth: true }
                QuietButton { text: "×"; ink: root.muted; scaleFactor: root.scaleFactor; Accessible.name: "Close sync"; onClicked: syncDialog.close() }
            }
            QuietField {
                id: remoteField
                Layout.fillWidth: true
                placeholderText: "Git remote"
                ink: root.ink; scaleFactor: root.scaleFactor
                enabled: !root.vault.syncing
                Accessible.name: "Private Git remote"
            }
            ScrollView {
                Layout.fillWidth: true; Layout.fillHeight: true
                TextArea {
                    text: root.vault.message; readOnly: true; selectByMouse: true
                    wrapMode: Text.Wrap; color: root.ink; font.pixelSize: 12 * root.scaleFactor
                    background: null
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                QuietButton {
                    text: "Save"; ink: root.ink; scaleFactor: root.scaleFactor
                    enabled: !root.vault.syncing
                    onClicked: root.vault.setRemote(remoteField.text)
                }
                QuietButton {
                    text: root.vault.syncing ? "Syncing…" : "Sync"; ink: root.ink; scaleFactor: root.scaleFactor
                    surface: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.07)
                    enabled: !root.vault.syncing && remoteField.text.trim().length > 0
                    onClicked: if (root.vault.setRemote(remoteField.text)) root.syncRequested()
                }
            }
        }
    }
}
