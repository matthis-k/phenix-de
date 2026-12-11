import QtQuick
import QtQuick.Layouts
import qs.services

RowLayout {
    id: root

    property string label: ""
    property string valueText: ""
    property string iconName: ""
    property color iconColor: Config.styling.text0
    property real from: 0
    property real to: 100
    property real value: 0
    property real stepSize: 1
    property color accentColor: Config.colors.blue
    readonly property real previewValue: slider.pressed ? slider.value : root.value

    signal valueModified(real value)
    signal valueCommitted(real value)

    spacing: Config.spacing.xs

    Item {
        id: iconCell
        objectName: "iconCell"
        visible: root.iconName !== ""
        Layout.preferredWidth: content.implicitHeight
        Layout.preferredHeight: content.implicitHeight
        Layout.alignment: Qt.AlignVCenter

        Icon {
            anchors.centerIn: parent
            iconName: root.iconName
            color: root.iconColor
            implicitSize: Math.min(iconCell.width, iconCell.height) * 0.65
        }
    }

    ColumnLayout {
        id: content
        Layout.fillWidth: true
        spacing: Config.spacing.xxs

        RowLayout {
            Layout.fillWidth: true
            spacing: Config.spacing.xs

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

        ControlledSlider {
            id: slider
            Accessible.name: root.label
            Layout.fillWidth: true
            from: root.from
            to: root.to
            stepSize: root.stepSize
            observedValue: root.value
            accentColor: root.accentColor
            onValueModified: requested => root.valueModified(requested)
            onValueCommitted: requested => root.valueCommitted(requested)
        }
    }
}
