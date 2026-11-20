import QtQuick
import QtQuick.Templates as T

T.Button {
    id: control
    property color ink: "#dedbd5"
    property color surface: "transparent"
    property bool selected: false
    property real scaleFactor: 1
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    implicitHeight: 32 * scaleFactor
    implicitWidth: Math.max(32 * scaleFactor, label.implicitWidth + 24 * scaleFactor)
    padding: 6 * scaleFactor
    font.pixelSize: 13 * scaleFactor
    font.family: "Geist"
    background: Rectangle {
        radius: 3 * control.scaleFactor
        color: control.selected ? control.ink : control.hovered || control.visualFocus ? Qt.rgba(control.ink.r, control.ink.g, control.ink.b, 0.1) : control.surface
        border.width: control.visualFocus ? 1 : 0
        border.color: control.ink
        opacity: control.enabled ? 1 : 0.4
    }
    contentItem: Text {
        id: label
        text: control.text
        font: control.font
        color: control.selected ? (control.ink.hslLightness > 0.5 ? "#171717" : "#faf9f6") : control.ink
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        opacity: control.enabled ? 1 : 0.4
    }
}
