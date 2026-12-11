import QtQuick
import qs.components

Loader {
    id: root

    enum Presentation { Level, Audio, PowerProfile }

    property int presentation: LauncherSliderControl.Level
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property real value: 0
    property string valueText: ""
    property string iconName: ""
    property color iconColor: "white"
    property color accentColor: "white"

    signal valueModified(real value)
    signal iconClicked

    active: visible
    sourceComponent: presentation === LauncherSliderControl.PowerProfile ? profile
        : presentation === LauncherSliderControl.Audio ? audio : level

    function controlGeometry() {
        return item ? item.controlGeometry() : null;
    }

    Component {
        id: level
        InlineValueSlider {
            from: root.from
            to: root.to
            stepSize: root.stepSize
            value: root.value
            valueText: root.valueText
            sliderFocusPolicy: Qt.NoFocus
            accentColor: root.accentColor
            valueTextWidth: 34
            onValueModified: requested => root.valueModified(requested)
        }
    }

    Component {
        id: audio
        AudioLevelSlider {
            from: root.from
            to: root.to
            stepSize: root.stepSize
            value: root.value
            valueText: root.valueText
            sliderFocusPolicy: Qt.NoFocus
            iconName: root.iconName
            iconColor: root.iconColor
            accentColor: root.accentColor
            valueTextWidth: 34
            iconSize: 18
            onIconClicked: root.iconClicked()
            onValueModified: requested => root.valueModified(requested)
        }
    }

    Component {
        id: profile
        PowerProfileSlider {
            value: root.value
            onValueModified: requested => root.valueModified(requested)
        }
    }
}
