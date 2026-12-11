import QtQml
import "MetricPresentation.js" as Metrics

QtObject {
    id: root

    enum Severity {
        Normal,
        Notice,
        Warning,
        Critical
    }

    enum Exposure {
        Hidden,
        Summary,
        Promoted,
        Detailed
    }

    required property string key
    property string presentationMode: "overview"
    property int severity: DashboardObservation.Normal
    property int overviewExposure: DashboardObservation.Summary
    property string promotionReason: ""
    property int priority: 0

    readonly property bool requestedDetailed: String(root.presentationMode || "").toLowerCase() === "detailed"
    readonly property int exposure: root.overviewExposure === DashboardObservation.Hidden
        ? DashboardObservation.Hidden
        : (root.requestedDetailed ? DashboardObservation.Detailed : root.overviewExposure)
    readonly property bool shown: root.exposure !== DashboardObservation.Hidden
    readonly property bool detailed: root.exposure === DashboardObservation.Detailed
    readonly property bool promoted: root.exposure === DashboardObservation.Promoted
    readonly property bool exceptional: root.severity >= DashboardObservation.Warning

    function severityForPercent(value, warningThreshold, criticalThreshold) {
        return Metrics.severity(value,warningThreshold,criticalThreshold);
    }
}
