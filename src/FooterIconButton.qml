import QtQuick
import QtQuick.Controls
import QtQuick.Window

Item {
    id: control

    property string iconName
    property color iconColor: "#666666"
    property real textScale: 1
    property color tooltipBackground: tip.palette.toolTipBase
    property color tooltipForeground: tip.palette.toolTipText
    property string tooltip

    signal clicked()

    width: Math.max(28, Math.round(28 * textScale))
    height: width

    ToolTip {
        id: tip
        objectName: "footerTooltip"
        visible: control.visible && hitArea.containsMouse && control.tooltip.length > 0
        text: control.tooltip
        exit: Transition {}
        contentItem: Label {
            text: tip.text
            color: control.tooltipForeground
            font.family: "Geist"
            font.pixelSize: Math.round(12 * control.textScale)
        }
        background: Rectangle {
            color: control.tooltipBackground
            border.color: Qt.rgba(control.tooltipForeground.r, control.tooltipForeground.g,
                                  control.tooltipForeground.b, 0.24)
            radius: 3
        }
    }

    Canvas {
        id: iconCanvas

        // Canvas rasterizes one surface pixel per logical pixel and gets
        // upscaled blurry on hidpi screens. Draw at the physical size and
        // scale the item back down so surface pixels match screen pixels.
        readonly property real dpr: Screen.devicePixelRatio
        anchors.centerIn: parent
        width: Math.max(1, Math.round(16 * control.textScale * dpr))
        height: width
        scale: 1 / dpr
        onDprChanged: requestPaint()

        onPaint: {
            var context = getContext("2d");
            context.setTransform(1, 0, 0, 1, 0, 0);
            context.clearRect(0, 0, width, height);
            context.setTransform(width / 16, 0, 0, height / 16, 0, 0);
            context.strokeStyle = control.iconColor;
            context.lineWidth = 1.4;
            context.lineCap = "round";
            context.lineJoin = "round";
            context.beginPath();
            if (control.iconName === "save") {
                context.moveTo(2.5, 2.5);
                context.lineTo(10.5, 2.5);
                context.lineTo(13.5, 5.5);
                context.lineTo(13.5, 13.5);
                context.lineTo(2.5, 13.5);
                context.closePath();
                context.moveTo(5.5, 2.5);
                context.lineTo(5.5, 6);
                context.lineTo(10, 6);
                context.lineTo(10, 2.5);
                context.moveTo(4.5, 13.5);
                context.lineTo(4.5, 9.5);
                context.lineTo(11.5, 9.5);
                context.lineTo(11.5, 13.5);
            } else if (control.iconName === "font") {
                context.moveTo(3, 13.5);
                context.lineTo(8, 2.5);
                context.lineTo(13, 13.5);
                context.moveTo(5, 9.5);
                context.lineTo(11, 9.5);
            } else {
                context.moveTo(2.5, 13);
                context.lineTo(2.5, 3.5);
                context.lineTo(6.5, 3.5);
                context.lineTo(8.5, 5.5);
                context.lineTo(13.5, 5.5);
                context.lineTo(13.5, 13);
                context.closePath();
            }
            context.stroke();
        }

        Connections {
            target: control
            function onIconColorChanged() { iconCanvas.requestPaint(); }
            function onIconNameChanged() { iconCanvas.requestPaint(); }
        }
    }

    MouseArea {
        id: hitArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: control.clicked()
    }
}
