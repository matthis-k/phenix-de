import QtQuick
import ".." as Components

Components.VerticalSlider {
    id: root
    property real modelValue: 50
    from: 0
    to: 100
    value: modelValue
    onValueCommitted: requested => root.modelValue = requested
}
