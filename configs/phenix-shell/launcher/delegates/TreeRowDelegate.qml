import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "RowText.js" as RowText
import qs.animations as Animations
import qs.components
import qs.services

Rectangle {
    id: root

    required property TreeView treeView
    required property bool isTreeNode
    required property bool expanded
    required property bool hasChildren
    required property int depth
    required property int row
    required property int column
    required property bool current

    property var controller: null
    property int rowHeight: 40
    readonly property string title: cell(0) || ""
    readonly property string subtitle: cell(1) || ""
    readonly property string iconName: cell(2) || ""
    readonly property var iconColor: cell(3) || undefined
    readonly property var liveRow: {
        if (!root.controller || !root.key) return null;
        var rows = root.controller.results; // subscribe to snapshot changes
        return rows && root.controller.findTreeRowData(root.key);
    }
    readonly property var switchState: liveRow ? liveRow.switchState : cell(4)
    readonly property bool hasActions: !!cell(5)
    readonly property bool hasSwitchActions: !!cell(6)
    readonly property string defaultActionLabel: cell(7) || ""
    readonly property string key: cell(9) || ""
    readonly property bool lazy: !!cell(11)
    readonly property var control: liveRow ? liveRow.control : cell(12) || null
    readonly property bool alwaysExpanded: !!cell(13)
    readonly property var labelMatches: cell(15) || []
    readonly property var subtitleMatches: cell(16) || []
    LauncherControlObservation {
        id: observation
        control: root.control
        fixtureEnvironment: root.controller ? root.controller.fixtureEnvironment : null
        fallbackSwitchState: root.switchState === true
        fallbackIconName: root.iconName
        fallbackIconColor: root.iconColor
        liveAudioIcon: true
    }

    readonly property bool hasSlider: observation.hasSlider
    readonly property real sliderValue: observation.sliderValue
    readonly property bool liveSwitchState: observation.switchState
    readonly property string effectiveIconName: observation.iconName
    readonly property var effectiveIconColor: observation.iconColor

    readonly property bool active: root.controller && root.controller.activeNodeKey === root.key
    readonly property real revealProgress: root.treeView && typeof root.treeView.rowRevealProgress === "function" ? root.treeView.rowRevealProgress(root.row) : 1
    readonly property real revealSlideOffset: -Config.spacing.sm * (1 - revealProgress)
    readonly property int depthInset: root.depth * Config.spacing.xs
    readonly property real rowPanelHeight: Math.max(0, root.height - Math.max(Config.spacing.xxs, root.depthGap(root.depth) - Config.spacing.xxs))
    readonly property real rowPanelY: root.height <= 0 ? 0 : (root.height - root.rowPanelHeight) / 2
    readonly property real contentInsetY: Config.spacing.xxs
    property bool animateEntry: false
    property bool entryAnimationActive: false
    property bool entryReady: false

    function cell(column) {
        if (!root.treeView || !root.treeView.model)
            return null;
        if (root.row < 0 || root.row >= root.treeView.rows)
            return null;
        var idx = root.treeView.index(root.row, column);
        if (!idx.valid)
            return null;
        return root.treeView.model.data(idx, "display");
    }

    function depthGap(depth) {
        return Math.max(Config.spacing.xxs, Config.spacing.xs - depth * 2);
    }

    implicitHeight: root.control && root.control.target === "power-profile" ? Math.max(64, root.rowHeight) : root.rowHeight
    opacity: !entryAnimationActive || entryReady ? 1 : 0
    clip: true
    z: root.depth

    Component.onCompleted: {
        if (root.animateEntry && Config.behaviour.animation.enabled) {
            root.entryAnimationActive = true;
            Qt.callLater(function() { root.entryReady = true; });
        }
    }

    Animations.RevealBehavior on opacity {
    }

    // TreeView.current is the projection of controller selection, not a
    // second source of navigation state during layout or delegate reuse.
    color: "transparent"
    border.width: 0

    Rectangle {
        id: depthPanel
        x: root.depthInset
        y: root.rowPanelY + root.revealSlideOffset
        width: root.width - root.depthInset * 2
        height: root.rowPanelHeight
        color: root.active ? Config.styling.selectionBackground : (root.depth % 2 === 0 ? Config.styling.bg3 : Config.styling.bg4)
        border.color: root.active ? Config.styling.primaryAccent : Config.styling.bg5
        border.width: 1
        radius: Config.styling.radius

        Animations.StateColorBehavior on color {
        }

        Animations.StateColorBehavior on border.color {
        }
    }

    Item {
        id: contentFrame
        x: depthPanel.x + Config.spacing.xs
        y: root.rowPanelY + root.revealSlideOffset
        width: Math.max(0, depthPanel.width - Config.spacing.xs * 2)
        height: root.rowPanelHeight

        RowLayout {
            anchors.fill: parent
            anchors.topMargin: root.contentInsetY
            anchors.bottomMargin: root.contentInsetY
            spacing: Config.spacing.sm

            Item {
                implicitWidth: 12
                implicitHeight: 12
                Layout.alignment: Qt.AlignVCenter

                Icon {
                    anchors.fill: parent
                    visible: root.hasChildren
                    iconName: root.expanded ? "pan-down-symbolic" : "pan-end-symbolic"
                    color: Config.styling.text1

                    Animations.StateColorBehavior on color {
                    }
                }

                TapHandler {
                    onSingleTapped: {
                        if (!root.hasChildren)
                            return;
                        root.selectThisRow();
                        if (root.lazy && !root.expanded) {
                            if (root.controller)
                                root.controller.loadLazyChildren(root.key);
                        } else {
                            if (root.treeView && typeof root.treeView.toggleExpandedAnimated === "function")
                                root.treeView.toggleExpandedAnimated(root.row);
                            else
                                root.treeView.toggleExpanded(root.row);
                        }
                    }
                }
            }

            Icon {
                visible: !!root.effectiveIconName && root.effectiveIconName !== "system-search"
                iconName: root.effectiveIconName
                fallbackIconName: "application-x-executable"
                color: root.effectiveIconColor
                implicitSize: 20
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                Layout.alignment: Qt.AlignVCenter

                Animations.StateColorBehavior on color {
                }
            }

            ColumnLayout {
                spacing: Config.spacing.xxs
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter

                Text {
                    text: RowText.highlighted(root.title, root.labelMatches, Config.colors.blue)
                    color: Config.styling.text0
                    font.pixelSize: 13
                    font.bold: false
                    textFormat: root.labelMatches.length > 0 ? Text.StyledText : Text.PlainText
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    Layout.fillWidth: true
                }

                Text {
                    text: RowText.highlighted(root.subtitle, root.subtitleMatches, Config.colors.blue)
                    visible: !!root.subtitle
                    color: Config.styling.text2
                    font.pixelSize: 11
                    textFormat: root.subtitleMatches.length > 0 ? Text.StyledText : Text.PlainText
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    Layout.fillWidth: true
                }
            }

            Text {
                text: root.defaultActionLabel
                readonly property bool hintVisible: root.hasActions && text.length > 0 && !switchColumn.visible && !sliderColumn.visible
                visible: hintVisible || opacity > 0
                opacity: hintVisible ? 1 : 0
                color: Config.styling.text1
                font.pixelSize: 12
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: 92
                Layout.alignment: Qt.AlignVCenter

                Animations.RevealBehavior on opacity {
                }
            }

            ColumnLayout {
                id: switchColumn
                visible: root.hasSwitchActions && !sliderColumn.visible
                spacing: Config.spacing.xxs
                Layout.alignment: Qt.AlignVCenter
                Layout.minimumWidth: 132
                Layout.preferredWidth: 132
                Layout.maximumWidth: 132

                Item {
                    Layout.alignment: Qt.AlignRight
                    Layout.preferredWidth: switchControl.implicitWidth
                    Layout.preferredHeight: switchControl.implicitHeight

                    DashboardToggleSwitch {
                        id: switchControl
                        focusPolicy: Qt.NoFocus
                        checked: root.liveSwitchState
                        anchors.fill: parent
                        onToggled: {
                            if (root.controller) {
                                root.selectThisRow();
                                root.controller.activateTreeRowByKey(root.key, "toggle");
                            }
                        }
                    }
                }
            }

            RowLayout {
                id: sliderColumn
                visible: root.hasSlider
                spacing: Config.spacing.xs
                Layout.alignment: Qt.AlignVCenter
                Layout.minimumWidth: 160
                Layout.preferredWidth: 160
                Layout.maximumWidth: 160

                LauncherSliderControl {
                    id: sliderControl
                    presentation: root.control && root.control.target === "power-profile"
                        ? LauncherSliderControl.PowerProfile
                        : root.hasSwitchActions ? LauncherSliderControl.Audio : LauncherSliderControl.Level
                    from: root.control ? root.control.from || 0 : 0
                    to: root.control ? root.control.to || 100 : 100
                    stepSize: root.control ? root.control.step || 1 : 1
                    value: root.sliderValue
                    valueText: Math.round(root.sliderValue) + "%"
                    iconName: observation.volumeIcon
                    iconColor: observation.sliderIconColor
                    accentColor: observation.sliderAccentColor
                    enabled: observation.sliderEnabled
                    Layout.fillWidth: true
                    onIconClicked: {
                        if (root.controller) {
                            root.selectThisRow();
                            root.controller.activateTreeRowByKey(root.key, "toggle");
                        }
                    }
                    onValueModified: root.applySliderValue(value)
                }
            }

        }
    }

    function controlMetrics() {
        var metrics = [];
        var key = root.key;
        var rowPoint = root.mapToItem(null, 0, 0);
        var bounds = { x: rowPoint.x, y: rowPoint.y, width: root.width, height: root.height };
        if (sliderColumn.visible) {
            var control = sliderControl;
            var item = control.controlGeometry();
            metrics.push(Object.assign(item, { key: key, kind: "slider", row: bounds }));
        } else if (switchColumn.visible && root.hasSwitchActions) {
            var point = switchControl.mapToItem(null, 0, 0);
            metrics.push({ key: key, kind: "switch", x: point.x, y: point.y, width: switchControl.width,
                height: switchControl.height, value: switchControl.checked, enabled: switchControl.enabled, row: bounds });
        }

        return metrics;
    }

    function applySliderValue(value) {
        if (!root.controller || !root.selectThisRow())
            return;
        root.controller.actions.setControlValue(root.key, value);
    }

    function selectThisRow() {
        if (!root.controller || !root.key) return false;
        var target = root.controller.navigationTargets().find(function(t) {
            return t.isTreeChild && t.key === root.key;
        });
        if (!target) return false;
        root.controller.applyNavigationTarget(target);
        root.controller.inputFocusRequested();
        return true;
    }

    TapHandler {
        onSingleTapped: {
            root.selectThisRow();
        }
        onDoubleTapped: {
            var position = point.position;
            if ((switchColumn.visible && switchColumn.contains(root.mapToItem(switchColumn, position)))
                    || (sliderColumn.visible && sliderColumn.contains(root.mapToItem(sliderColumn, position))))
                return;
            if (root.controller && root.selectThisRow())
                root.controller.activateTreeRowByKey(root.key, null);
        }
    }
}
