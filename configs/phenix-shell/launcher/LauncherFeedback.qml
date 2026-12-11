import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import qs.components
import qs.services

Item {
    id: root

    property string query: ""
    property bool loading: false
    property bool settled: false
    property int resultCount: 0
    property var discoveryProgress: []
    readonly property var discovery: (discoveryProgress || []).find(function(p) { return p.pending && p.phase; })
        || (discoveryProgress || []).find(function(p) { return p.status === "failed" || p.status === "limited"; }) || null
    readonly property bool showStatus: !!discovery && !loading && (discovery.status === "failed" || discovery.status === "limited")
    readonly property string progressText: {
        if (!discovery) return qsTr("Searching…");
        if (discovery.status === "failed") return qsTr("Search incomplete");
        if (discovery.status === "limited") return qsTr("Search limited · %1 found").arg(discovery.found || 0);
        return discovery.found !== undefined ? qsTr("Searching… · %1 found").arg(discovery.found) : qsTr("Searching…");
    }
    readonly property string progressDetails: discovery ? [discovery.activeScope || "",
        discovery.visitedDirectories === undefined ? "" : qsTr("Directories scanned: %1").arg(discovery.visitedDirectories),
        discovery.visitedEntries === undefined ? "" : qsTr("Entries inspected: %1").arg(discovery.visitedEntries),
        discovery.errors ? qsTr("Inaccessible entries: %1").arg(discovery.errors) : "",
        discovery.message || ""].filter(Boolean).join("\n") : ""

    readonly property bool hasQuery: query.trim().length > 0
    readonly property bool showLoading: hasQuery && loading
    readonly property bool showEmpty: hasQuery && settled && !loading && resultCount === 0

    visible: showLoading || showStatus || showEmpty
    implicitWidth: content.implicitWidth
    implicitHeight: visible ? content.implicitHeight + Config.spacing.sm * 2 : 0

    Accessible.role: Accessible.StaticText
    Accessible.name: showLoading || showStatus ? progressText : qsTr("No results")

    ColumnLayout {
        id: content

        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        spacing: Config.spacing.xs

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: root.showLoading || root.showStatus
            spacing: Config.spacing.xs

            BusyIndicator {
                visible: root.showLoading
                running: root.showLoading
                implicitWidth: 22
                implicitHeight: 22
            }

            Text {
                text: root.progressText
                color: Config.styling.text1
                font.pixelSize: 13
                HoverHandler { id: progressHover }
                ToolTip.visible: progressHover.hovered && root.progressDetails.length > 0
                ToolTip.text: root.progressDetails
            }
        }

        EmptyState {
            Layout.fillWidth: true
            visible: root.showEmpty
            iconName: "system-search-symbolic"
            title: qsTr("No results")
            description: qsTr("Try a shorter query, or type ? to choose a search source.")
        }
    }
}
