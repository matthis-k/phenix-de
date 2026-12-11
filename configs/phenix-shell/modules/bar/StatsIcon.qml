import qs.services
import "../../components/MetricPresentation.js" as Metrics

StatusIcon {
    id: root
    label: qsTr("System Monitor")
    iconName: "utilities-system-monitor-symbolic"
    iconColor: Metrics.color(Math.max(Metrics.severity(Stats.cpuPercent,70,90),
        Metrics.severity(Stats.memoryPercent,75,90)),Config.styling.text0,Config.styling)
    tabName: "stats"
}
