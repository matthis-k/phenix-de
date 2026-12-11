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
    property Components.GraphView graphFixture: Components.GraphView {
        id: graph
        visible: false
        active: false
        graphs: [cpu, ram]
        property Components.Graph cpuGraph: Components.Graph { id: cpu; name:"CPU"; visible:root.initiallyVisible }
        property Components.Graph ramGraph: Components.Graph { id: ram; name:"RAM"; visible:root.initiallyVisible }
    }
    Text {
        text: root.seriesName
        color: root.contentColor
        font.pixelSize: 13
        font.bold: true
    }
}
