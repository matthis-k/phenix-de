import QtQuick
import QtQml

StyledSlider {
    id: root

    // observedValue belongs to the service; native value is the interaction
    // preview. All compositions share this one request/commit protocol.
    property real observedValue: from
    property real _pendingValue: 0
    property bool _hasPendingValue: false
    signal valueModified(real requested)
    signal valueCommitted(real requested)

    objectName: "slider"

    Binding {
        target: root
        property: "value"
        value: root.observedValue
        when: !root.pressed
        restoreMode: Binding.RestoreNone
    }

    onMoved: {
        const requested = root.value;
        root.valueModified(requested);
        if (root.pressed) {
            root._pendingValue = requested;
            root._hasPendingValue = true;
        } else {
            root.valueCommitted(requested);
        }
    }

    onPressedChanged: {
        if (root.pressed) {
            root._pendingValue = root.value;
            root._hasPendingValue = false;
        } else if (root._hasPendingValue) {
            const requested = root._pendingValue;
            root._hasPendingValue = false;
            root.valueCommitted(requested);
        }
    }

    function controlGeometry() {
        const point = root.mapToItem(null, 0, 0);
        return {x:point.x,y:point.y,width:root.width,height:root.height,
            value:root.value,enabled:root.enabled};
    }
}
