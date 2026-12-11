import QtQuick
import ".." as Components
import qs.services

// Real legend and real graph visibility API, isolated deterministic series.
Components.LegendButton {
    id: root
    property bool initiallyVisible: true
    color: Config.colors.blue
    graphView: graph
    accessibleLabel: seriesName
    Components.GraphView {
        id: graph
        visible: false
        active: false
        graphs: [cpu, ram]
        Components.Graph { id: cpu; name:"CPU"; visible:root.initiallyVisible }
        Components.Graph { id: ram; name:"RAM"; visible:root.initiallyVisible }
    }
    Text {
        text: root.seriesName
        color: root.contentColor
        font.pixelSize: 13
        font.bold: true
    }
}
