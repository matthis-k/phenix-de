import QtQuick
import QtQuick.Layouts
import qs.services

GridLayout {
    id: root

    // A structural preset is a small placement table. The actual input,
    // feedback and result view stay mounted, so focus and scroll survive.
    property string preset: "top"
    readonly property bool split: preset === "split"
    readonly property int sidebarWidth: Math.round(width * 0.34)
    readonly property var placements: ({
        top:    { input:0, feedback:1, results:2, column:0 },
        bottom: { input:2, feedback:1, results:0, column:0 },
        split:  { input:0, feedback:1, results:0, column:1 }
    })
    readonly property var selected: placements[preset] || placements.top
    readonly property int inputRow: selected.input
    readonly property int feedbackRow: selected.feedback
    readonly property int resultsRow: selected.results
    readonly property int resultsColumn: selected.column

    columns: split ? 2 : 1
    rows: split ? 2 : 3
    columnSpacing: Config.spacing.sm
    rowSpacing: Config.spacing.sm
}
