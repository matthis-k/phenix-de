import QtQuick
import qs.services

ActionButton {
    id: root

    readonly property bool labelTruncated: label.truncated
    toolTipText: label.truncated ? label.text : ""
    implicitHeight: 28
    highlightSide: ActiveIndicator.Side.Left
    highlightAnimationMode: ActiveIndicator.AnimationMode.GrowAlong
    highlightThickness: Config.spacing.xxs

    contentItem: ButtonLabel {
        id: label
        text: root.text
        color: Config.styling.text0
    }
}
