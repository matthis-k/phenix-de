import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQml
import qs.services

Item {
    id: root

    property string label: ""
    property string valueText: ""
    property string iconName: ""
    property color iconColor: Config.styling.text0
    property real from: 0
    property real to: 100
    property real value: 0
    property real stepSize: 1
    readonly property real previewValue: slider.pressed ? slider.value : root.value
    property real _pendingValue: 0
    property bool _hasPendingValue: false

    signal valueModified(real value)
    signal valueCommitted(real value)

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    ColumnLayout {
        id: layout
        anchors.fill: parent
        spacing: Config.spacing.xxs

        RowLayout {
            Layout.fillWidth: true
            spacing: Config.spacing.xs

            Icon {
                visible: root.iconName !== ""
                iconName: root.iconName
                color: root.iconColor
                implicitSize: 16
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.label
                color: Config.styling.text1
                font.pixelSize: 13
            }

            Text {
                text: root.valueText
                color: Config.styling.text0
                font.pixelSize: 13
                font.bold: true
            }
        }

        StyledSlider {
            id: slider
            objectName: "slider"
            Accessible.name: root.label
            Layout.fillWidth: true
            enabled: root.enabled
            from: root.from
            to: root.to
            stepSize: root.stepSize

            Binding {
                target: slider
                property: "value"
                value: root.value
                when: !slider.pressed
                restoreMode: Binding.RestoreNone
            }

            onMoved: {
                const requested = value;
                root.valueModified(requested);
                if (pressed) {
                    root._pendingValue = requested;
                    root._hasPendingValue = true;
                } else {
                    // Keyboard adjustments have no pointer-release event.
                    root.valueCommitted(requested);
                }
            }
            onPressedChanged: {
                if (pressed) {
                    root._pendingValue = value;
                    root._hasPendingValue = false;
                } else if (root._hasPendingValue) {
                    // Capture the drag value, not the rebound service value.
                    const requested = root._pendingValue;
                    root._hasPendingValue = false;
                    root.valueCommitted(requested);
                }
            }
        }
    }
}
