import QtQuick
import QtQuick.Layouts

import qs.animations as Animations
import qs.services
import qs.components

DashboardSection {
    id: root

    property var devices: []
    property QtObject interactionState: null
    property string emptyText: qsTr("No Bluetooth devices")
    property int contentWidth: 320
    property int itemSpacing: Config.spacing.itemStack
    property int rowHeight: 36
    property int iconSlotWidth: 28
    property int itemIconSize: 22
    property int itemTextSize: 16
    property int itemSubtextSize: 12
    property int iconTextGap: Config.spacing.rowContentGap
    property int horizontalPadding: Config.spacing.rowInset
    property int verticalPadding: Config.spacing.itemStack

    BluetoothDeviceListContent {
        Layout.fillWidth: true
    }

    component BluetoothDeviceListContent: ColumnLayout {
        spacing: root.itemSpacing

        Animations.SnapshotTransitionModel {
            id: deviceSnapshot
            items: root.devices
            keyOf: function(device) { return BluetoothService.deviceKey(device); }
            equals: function(previous, next) { return previous === next; }
            estimatedRowHeight: root.rowHeight + root.itemSpacing
            context: ({
                contextKey: "bluetooth:" + root.title,
                reason: "service-update"
            })
        }

        Item {
            id: rows

            Layout.fillWidth: true
            implicitHeight: deviceSnapshot.contentHeight
            height: implicitHeight

            Behavior on implicitHeight {
                enabled: Config.behaviour.animation.enabled
                NumberAnimation {
                    duration: Config.motion.short
                    easing.type: Easing.OutCubic
                }
            }

            Repeater {
                model: deviceSnapshot.model

                delegate: Animations.TransitionListRow {
                    id: animatedRow

                    coordinator: deviceSnapshot.coordinator
                    animationMode: deviceSnapshot.animationMode
                    spacing: root.itemSpacing
                    estimatedRowHeight: root.rowHeight
                    width: rows.width

                    BluetoothDeviceRow {
                        width: parent.width
                        device: animatedRow.payload
                        interactionState: root.interactionState
                        contentWidth: root.contentWidth
                        itemSpacing: root.itemSpacing
                        rowHeight: root.rowHeight
                        iconSlotWidth: root.iconSlotWidth
                        itemIconSize: root.itemIconSize
                        itemTextSize: root.itemTextSize
                        itemSubtextSize: root.itemSubtextSize
                        iconTextGap: root.iconTextGap
                        horizontalPadding: root.horizontalPadding
                        verticalPadding: root.verticalPadding
                    }
                }
            }
        }

        Text {
            visible: !deviceSnapshot.hasActiveItems && root.emptyText !== ""
            text: root.emptyText
            color: Config.styling.text2
            font.pixelSize: 12
        }
    }
}
