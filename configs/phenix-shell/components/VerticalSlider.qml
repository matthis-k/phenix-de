import QtQuick
import QtQuick.Layouts
import qs.services

ColumnLayout {
    id: root

    property string iconName: "audio-volume-high-symbolic"
    property color iconColor: Config.styling.text0
    property string label: qsTr("Level")
    property alias value: slider.observedValue
    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize
    property alias accentColor: slider.accentColor

    signal valueModified(real value)
    signal valueCommitted(real value)

    spacing: Config.spacing.xs

    Icon {
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 24
        Layout.preferredHeight: 24
        iconName: root.iconName
        color: root.iconColor
        implicitSize: 22
    }

    ControlledSlider {
        id: slider
        Layout.fillHeight: true
        Layout.fillWidth: true
        Accessible.name: root.label
        orientation: Qt.Vertical
        onValueModified: requested => root.valueModified(requested)
        onValueCommitted: requested => root.valueCommitted(requested)
    }
}
