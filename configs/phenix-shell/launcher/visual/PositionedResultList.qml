pragma ComponentBehavior: Bound

import QtQuick
import qs.animations
import qs.services

Flickable {
    id: root

    property var coordinator: null
    property Component resultDelegate: null
    property var controller: null
    property int iconSize: 32
    property int visibleResultRows: 12
    property bool showSubtitles: true
    property bool showActionHint: true
    property bool showEvidence: false
    property int rowSpacing: Config.spacing.xxs
    property int estimatedRowHeight: 56

    readonly property int activeAnimationMode: coordinator ? coordinator.animationMode : TransitionPolicy.Mode.Full

    signal closeRequested()

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    contentHeight: coordinator ? coordinator.contentHeight : 0

    function itemForKey(key, includeLeaving) {
        for (let i = 0; i < repeater.count; i += 1) {
            const item = repeater.itemAt(i);
            if (item && item.key === key && (includeLeaving || item.phase !== "leaving"))
                return item;
        }
        return null;
    }

    function itemAtIndex(index) {
        const row = root.controller && root.controller.results[index];
        return row ? itemForKey(root.controller.rowKey(row), false) : null;
    }

    function settleLayout() {
        pinContentToTopIfNeeded();
    }

    function pinContentToTopIfNeeded() {
        contentY = Math.max(0, Math.min(contentY, Math.max(0, contentHeight - height)));
    }

    onContentHeightChanged: Qt.callLater(settleLayout)
    onHeightChanged: Qt.callLater(settleLayout)

    Repeater {
        id: repeater

        model: root.coordinator ? root.coordinator.model : null

        delegate: PositionedResultDelegate {
            coordinator: root.coordinator
            sourceComponent: root.resultDelegate
            controller: root.controller
            animationMode: root.activeAnimationMode
            spacing: root.rowSpacing
            estimatedRowHeight: root.estimatedRowHeight
            iconSize: root.iconSize
            showSubtitle: root.showSubtitles
            showActionHint: root.showActionHint
            showEvidence: root.showEvidence

            width: root.width

            onActivated: function(key) {
                if (!root.controller)
                    return;
                const index = root.controller.results.findIndex(row => root.controller.rowKey(row) === key);
                if (index < 0)
                    return;
                root.controller.applyNavigationTarget({ key: key, parentIndex: index, depth: 0 });
                var result = root.controller._handleActivationWithConfirm();
                if (result && result.closeRequested)
                    root.closeRequested();
            }
        }
    }
}
