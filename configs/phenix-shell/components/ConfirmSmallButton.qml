import QtQuick

import qs.services

ConfirmActionButton {
    id: root

    property string confirmText: qsTr("Confirm")

    readonly property bool labelTruncated: label.truncated
    toolTipText: label.truncated ? label.text : ""
    implicitHeight: 32
    highlightSide: ActiveIndicator.Side.Left
    highlightAnimationMode: ActiveIndicator.AnimationMode.GrowAlong
    highlightThickness: Config.spacing.xxs
    accentColor: root.confirming ? Config.styling.critical : Config.styling.warning
    accessibleName: root.confirming ? root.confirmText : root.text

    contentItem: ButtonLabel {
        id: label
        text: root.confirming ? root.confirmText : root.text
        color: root.confirming ? Config.styling.critical : Config.styling.text0
    }
}
