import QtQuick
import QtQuick.Controls.Basic
import qs.services

Slider {
    id: root

    property color accentColor: Config.colors.blue
    property color grooveColor: Config.styling.bg5
    property color indicatorColor: Config.styling.text0
    property real indicatorThickness: 5
    readonly property real trackThickness: Math.max(0, horizontal ? availableHeight : availableWidth)
    readonly property real indicatorLength: Math.max(0, trackThickness - 2)
    readonly property real trackRadius: Math.min(7, trackThickness / 2)
    readonly property real axisPosition: horizontal ? visualPosition : 1 - position

    implicitWidth: horizontal ? 160 : 28
    implicitHeight: horizontal ? 28 : 160
    padding: 2
    hoverEnabled: true
    focusPolicy: Qt.TabFocus | Qt.ClickFocus

    background: Rectangle {
        id: track
        x: root.leftPadding
        y: root.topPadding
        width: root.availableWidth
        height: root.availableHeight
        radius: root.trackRadius
        color: root.grooveColor

        readonly property real extent: root.horizontal ? width : height
        readonly property real center: root.axisPosition * Math.max(0, extent - root.indicatorThickness)
            + Math.min(extent, root.indicatorThickness) / 2
        readonly property bool reverse: root.vertical || root.mirrored
        readonly property real filled: root.position <= 0 ? 0 : root.position >= 1 ? extent
            : reverse ? extent - center : center

        Rectangle {
            visible: track.filled > 0
            x: root.horizontal && track.reverse ? track.width - width : 0
            y: root.vertical ? track.height - height : 0
            width: root.horizontal ? track.filled : track.width
            height: root.horizontal ? track.height : track.filled
            radius: Math.min(root.trackRadius, track.filled / 2)
            topLeftRadius: (root.vertical || root.horizontal && track.reverse) && root.position < 1 ? 0 : radius
            topRightRadius: (root.vertical || root.horizontal && !track.reverse) && root.position < 1 ? 0 : radius
            bottomLeftRadius: root.horizontal && track.reverse && root.position < 1 ? 0 : radius
            bottomRightRadius: root.horizontal && !track.reverse && root.position < 1 ? 0 : radius
            color: root.enabled ? root.accentColor : Config.colorWithOpacity(root.accentColor, 0.35)
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            radius: parent.radius
            border.width: root.visualFocus ? 2 : root.hovered && root.enabled ? 1 : 0
            border.color: root.visualFocus ? Config.styling.primaryAccent : Config.styling.bg7
        }
    }

    handle: Rectangle {
        width: root.horizontal ? Math.min(root.indicatorThickness, root.availableWidth) : root.indicatorLength
        height: root.horizontal ? root.indicatorLength : Math.min(root.indicatorThickness, root.availableHeight)
        x: root.leftPadding + (root.horizontal ? root.axisPosition * Math.max(0, root.availableWidth - width)
            : (root.availableWidth - width) / 2)
        y: root.topPadding + (root.horizontal ? (root.availableHeight - height) / 2
            : root.axisPosition * Math.max(0, root.availableHeight - height))
        radius: Math.min(2, width / 2, height / 2)
        color: root.enabled ? root.indicatorColor : Config.styling.text2
        border.color: Config.styling.bg0
        border.width: 1
    }
}
