import QtQuick
import ".." as Components

Components.InlineValueSlider {
    id: root
    property real modelValue: 50
    from: 0
    to: 100
    value: modelValue
    valueText: Math.round(modelValue)+"%"
    onValueCommitted: requested => root.modelValue = requested
}
