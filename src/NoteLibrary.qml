import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs

Popup {
    id: root
    objectName: "noteLibrary"
    required property var vault
    property color ink: "#dedbd5"
    property color muted: "#8c8a85"
    property color paper: "#181818"
    property real scaleFactor: 1
    property int containerWidth: 1280
    property int containerHeight: 820
    property bool dayOnly: false
    property bool focusTitleOnOpen: false
    property string selectedDay: Qt.formatDate(new Date(), "yyyy-MM-dd")
    property var markedDates: []
    signal noteRequested(url noteUrl)
    signal createRequested(string date, string title)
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
    function filter() { vault.search(query.text, dayOnly ? selectedDay : ""); }
    function openForNewNote() {
        if (opened) titleField.forceActiveFocus();
        else { focusTitleOnOpen = true; open(); }
    }
    onOpened: {
        vault.refresh();
        markedDates = vault.noteDates();
        filter();
        if (focusTitleOnOpen) titleField.forceActiveFocus();
        else query.forceActiveFocus();
        focusTitleOnOpen = false;
    }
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
                            enabled: root.vault.path.length > 0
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
                            enabled: root.vault.path.length > 0
                            onClicked: { root.createRequested(root.selectedDay, titleField.text); titleField.clear(); }
                        }
                    }
                }
            }
            Rectangle { Layout.fillHeight: true; width: 1; color: root.muted; opacity: 0.15 }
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
                        required property var modelData
                        width: noteList.width
                        height: 38 * root.scaleFactor
                        leftPadding: 10 * root.scaleFactor
                        rightPadding: 10 * root.scaleFactor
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
                        onClicked: root.noteRequested(modelData.url)
                    }
                }
                QuietButton {
                    Layout.alignment: Qt.AlignRight
                    text: "All notes"; ink: root.muted; scaleFactor: root.scaleFactor
                    visible: root.dayOnly
                    onClicked: { root.dayOnly = false; root.filter(); }
                }
            }
        }
        Label {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.vault.message
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: root.ink; font.pixelSize: 12 * root.scaleFactor
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4 * root.scaleFactor
            QuietButton { text: "Folder"; ink: root.muted; scaleFactor: root.scaleFactor; onClicked: folderDialog.open() }
            Item { Layout.fillWidth: true }
        }
    }
    Dialogs.FolderDialog {
        id: folderDialog
        title: "Notes folder"
        onAccepted: root.folderRequested(selectedFolder)
    }
}
