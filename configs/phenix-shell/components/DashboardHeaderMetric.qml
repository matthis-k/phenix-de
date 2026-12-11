import QtQuick
import QtQuick.Layouts
import qs.services

RowLayout {
    id: headerMetric

    property string label: ""
    property real value: 0
    property color metricColor: Config.styling.text0

    spacing: Config.spacing.xxs
    Layout.minimumHeight: 38

    Text {
        text: headerMetric.label
        color: headerMetric.metricColor
        font.pixelSize: 11
        font.bold: true
    }

    Item {
        Layout.preferredWidth: 38
        Layout.preferredHeight: 38

        UsageArc {
            anchors.fill: parent
            percent: headerMetric.value
            accentColor: headerMetric.metricColor
            trackColor: Config.colorWithOpacity(headerMetric.metricColor, 0.2)
            strokeWidth: 5
        }

        Text {
            anchors.fill: parent
            text: `${Math.round(headerMetric.value)}%`
            color: headerMetric.metricColor
            font.pixelSize: 9
            font.bold: true
            font.family: "monospace"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
