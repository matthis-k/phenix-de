import QtQuick
import QtQuick.Layouts
import qs.animations as Animations
import qs.services

Item {
    id: root

    property string label: ""
    property string subtitle: ""
    property string iconName: ""
    property color iconColor: Config.styling.text0
    property bool checked: false
    property bool navigationEnabled: false
    property string navigationLabel: qsTr("Open %1 details").arg(root.label)

    signal toggled(bool checked)
    signal navigationRequested

    implicitWidth: row.implicitWidth
    implicitHeight: Math.max(44, row.implicitHeight + Config.spacing.xs * 2)
    activeFocusOnTab: enabled

    Accessible.role: Accessible.CheckBox
    Accessible.name: root.label
    Accessible.description: root.subtitle
    Accessible.checked: root.checked

    function requestToggle() {
        if (!root.enabled)
            return;
        // checked is an observation supplied by the owner (e.g. NetworkService).
        // Never overwrite that binding on an input request.
        root.toggled(!root.checked);
    }

    Keys.onSpacePressed: root.requestToggle()
    Keys.onReturnPressed: root.requestToggle()
    Keys.onEnterPressed: root.requestToggle()

    Rectangle {
        anchors.fill: parent
        color: labelMouse.containsMouse && root.enabled ? Config.styling.bg4 : Config.styling.bg3
        border.color: root.activeFocus ? Config.styling.primaryAccent : "transparent"
        border.width: root.activeFocus ? 1 : 0
        radius: Config.styling.radius

        Animations.StateColorBehavior on color {
        }

        Animations.StateColorBehavior on border.color {
        }
    }

    RowLayout {
        id: row

        anchors.fill: parent
        anchors.margins: Config.spacing.xs
        spacing: Config.spacing.sm

        Item {
            id: labelArea
            objectName: "label"

            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitWidth: labelContent.implicitWidth
            implicitHeight: labelContent.implicitHeight

            RowLayout {
                id: labelContent

                anchors.fill: parent
                spacing: Config.spacing.sm

                Icon {
                    visible: root.iconName !== ""
                    iconName: root.iconName
                    color: root.iconColor
                    implicitSize: 18
                    Layout.alignment: Qt.AlignVCenter
                }

                ColumnLayout {
                    spacing: 2
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        Layout.fillWidth: true
                        text: root.label
                        color: Config.styling.text0
                        font.pixelSize: 14
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: text !== ""
                        Layout.fillWidth: true
                        text: root.subtitle
                        color: Config.styling.text2
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }
                }
            }

            MouseArea {
                id: labelMouse

                anchors.fill: parent
                enabled: root.enabled
                hoverEnabled: root.enabled
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.forceActiveFocus();
                    root.requestToggle();
                }
            }
        }

        RowLayout {
            id: trailingControls

            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: Config.spacing.xs

            DashboardToggleSwitch {
                objectName: "switch"
                checked: root.checked
                Accessible.name: root.label
                enabled: root.enabled
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                onToggled: {
                    root.toggled(checked);
                    // The owner may acknowledge immediately, later, or reject.
                    // Restore the observation rather than retaining a private
                    // optimistic switch state.
                    checked = Qt.binding(function() { return root.checked; });
                }
            }

            DashboardIconButton {
                objectName: "details"
                visible: root.navigationEnabled
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                iconName: "go-next-symbolic"
                fallbackIconName: "go-next-symbolic"
                iconColor: hovered ? Config.styling.secondaryAccent : Config.styling.text1
                backgroundColor: hovered ? Config.styling.bg4 : "transparent"
                active: hovered
                fillOnHover: true
                indicatorOnHover: false
                accessibleName: root.navigationLabel
                onClicked: root.navigationRequested()
            }
        }
    }
}
