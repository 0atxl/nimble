import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    property color ink: "#dedbd5"
    property color muted: "#8c8a85"
    property real scaleFactor: 1
    property date selectedDate: new Date()
    property date visibleMonth: new Date(selectedDate.getFullYear(), selectedDate.getMonth(), 1)
    property var markedDates: []
    property date focusedDate: selectedDate
    signal dateChosen(string isoDate)
    spacing: 8 * scaleFactor
    function iso(date) { return Qt.formatDate(date, "yyyy-MM-dd"); }
    function choose(date) {
        selectedDate = date;
        focusedDate = date;
        visibleMonth = new Date(date.getFullYear(), date.getMonth(), 1);
        dateChosen(iso(date));
    }
    function shiftMonth(offset) { visibleMonth = new Date(visibleMonth.getFullYear(), visibleMonth.getMonth() + offset, 1); }
    function moveFocus(days) {
        let next = new Date(focusedDate.getFullYear(), focusedDate.getMonth(), focusedDate.getDate() + days);
        focusedDate = next;
        visibleMonth = new Date(next.getFullYear(), next.getMonth(), 1);
        Qt.callLater(function() {
            for (let i = 0; i < cells.count; ++i) {
                let item = cells.itemAt(i);
                if (item && item.isoDate === iso(next)) item.forceActiveFocus();
            }
        });
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 0
        QuietButton { text: "‹"; ink: root.ink; scaleFactor: root.scaleFactor; Accessible.name: "Previous month"; onClicked: root.shiftMonth(-1) }
        QuietButton {
            Layout.fillWidth: true
            objectName: "monthYearButton"
            text: Qt.formatDate(root.visibleMonth, "MMMM yyyy")
            ink: root.ink; scaleFactor: root.scaleFactor
            onClicked: { yearChoice.text = root.visibleMonth.getFullYear().toString(); monthPicker.open(); }
        }
        QuietButton { text: "›"; ink: root.ink; scaleFactor: root.scaleFactor; Accessible.name: "Next month"; onClicked: root.shiftMonth(1) }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 7
        rowSpacing: 3 * root.scaleFactor
        columnSpacing: 3 * root.scaleFactor
        Repeater {
            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
            Label {
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 24 * root.scaleFactor
                horizontalAlignment: Text.AlignHCenter
                text: modelData; font.family: "Geist"; color: root.muted; font.pixelSize: 11 * root.scaleFactor
            }
        }
        Repeater {
            id: cells
            model: 42
            QuietButton {
                id: day
                required property int index
                readonly property int offset: (new Date(root.visibleMonth.getFullYear(), root.visibleMonth.getMonth(), 1).getDay() + 6) % 7
                readonly property date cellDate: new Date(root.visibleMonth.getFullYear(), root.visibleMonth.getMonth(), index - offset + 1)
                readonly property string isoDate: root.iso(cellDate)
                readonly property bool inMonth: cellDate.getMonth() === root.visibleMonth.getMonth()
                objectName: "day-" + isoDate
                Layout.fillWidth: true
                Layout.preferredWidth: 34 * root.scaleFactor
                Layout.preferredHeight: 32 * root.scaleFactor
                scaleFactor: root.scaleFactor
                ink: root.ink
                font.family: "Geist Mono"
                font.pixelSize: 12 * root.scaleFactor
                text: cellDate.getDate()
                selected: isoDate === root.iso(root.selectedDate)
                opacity: inMonth ? 1 : 0.35
                Accessible.name: Qt.formatDate(cellDate, "dddd, d MMMM yyyy") + (root.markedDates.indexOf(isoDate) >= 0 ? ", has notes" : "")
                onClicked: root.choose(cellDate)
                onActiveFocusChanged: if (activeFocus) root.focusedDate = cellDate
                Keys.onLeftPressed: root.moveFocus(-1)
                Keys.onRightPressed: root.moveFocus(1)
                Keys.onUpPressed: root.moveFocus(-7)
                Keys.onDownPressed: root.moveFocus(7)
                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_PageUp) { root.shiftMonth(-1); event.accepted = true; }
                    if (event.key === Qt.Key_PageDown) { root.shiftMonth(1); event.accepted = true; }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 3 * root.scaleFactor
                    width: 3 * root.scaleFactor; height: width; radius: width / 2
                    visible: root.markedDates.indexOf(day.isoDate) >= 0
                    color: day.selected ? (root.ink.hslLightness > 0.5 ? "#171717" : "#faf9f6") : root.ink
                }
                Rectangle {
                    anchors.fill: parent; anchors.margins: 1; radius: 3; color: "transparent"
                    border.width: day.isoDate === root.iso(new Date()) && !day.selected ? 1 : 0
                    border.color: root.muted
                }
            }
        }
    }
    QuietButton {
        Layout.alignment: Qt.AlignHCenter
        text: "Today"; ink: root.muted; scaleFactor: root.scaleFactor
        onClicked: root.choose(new Date())
    }
    Popup {
        id: monthPicker
        objectName: "monthPicker"
        width: root.width
        padding: 12 * root.scaleFactor
        modal: true; focus: true
        background: Rectangle { color: root.ink.hslLightness > 0.5 ? "#202020" : "#f8f7f4"; radius: 3; border.color: root.muted }
        ColumnLayout {
            width: parent.width
            spacing: 10 * root.scaleFactor
            RowLayout {
                Layout.fillWidth: true
                QuietButton { text: "‹"; ink: root.ink; scaleFactor: root.scaleFactor; Accessible.name: "Previous year"; enabled: Number(yearChoice.text) > 1900; onClicked: yearChoice.text = (Number(yearChoice.text) - 1).toString() }
                QuietField {
                    id: yearChoice
                    objectName: "calendarYear"
                    Layout.fillWidth: true
                    ink: root.ink; scaleFactor: root.scaleFactor
                    font.family: "Geist Mono"
                    horizontalAlignment: Text.AlignHCenter
                    validator: IntValidator { bottom: 1900; top: 2200 }
                    maximumLength: 4
                    Accessible.name: "Year"
                }
                QuietButton { text: "›"; ink: root.ink; scaleFactor: root.scaleFactor; Accessible.name: "Next year"; enabled: Number(yearChoice.text) < 2200; onClicked: yearChoice.text = (Number(yearChoice.text) + 1).toString() }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                Repeater {
                    model: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
                    QuietButton {
                        required property int index
                        required property string modelData
                        objectName: "month-" + index
                        Layout.fillWidth: true
                        text: modelData; ink: root.ink; scaleFactor: root.scaleFactor
                        selected: index === root.visibleMonth.getMonth() && Number(yearChoice.text) === root.visibleMonth.getFullYear()
                        enabled: yearChoice.acceptableInput
                        onClicked: { root.visibleMonth = new Date(Number(yearChoice.text), index, 1); monthPicker.close(); }
                    }
                }
            }
        }
    }
}
