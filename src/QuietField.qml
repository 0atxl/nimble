import QtQuick
import QtQuick.Controls.Basic as Basic

Basic.TextField {
    id: control
    property color ink: "#dedbd5"
    property real scaleFactor: 1
    implicitHeight: 32 * scaleFactor
    implicitWidth: 180 * scaleFactor
    leftPadding: 10 * scaleFactor
    rightPadding: 10 * scaleFactor
    topPadding: 6 * scaleFactor
    bottomPadding: 6 * scaleFactor
    font.family: "Geist"
    font.pixelSize: 13 * scaleFactor
    color: ink
    placeholderTextColor: Qt.rgba(ink.r, ink.g, ink.b, 0.55)
    selectionColor: Qt.rgba(ink.r, ink.g, ink.b, 0.22)
    selectedTextColor: ink
    selectByMouse: true
    clip: true
    opacity: enabled ? 1 : 0.4
    background: Rectangle {
        radius: 3 * control.scaleFactor
        color: Qt.rgba(control.ink.r, control.ink.g, control.ink.b, 0.025)
        border.color: Qt.rgba(control.ink.r, control.ink.g, control.ink.b, control.activeFocus ? 0.55 : 0.16)
    }
}
