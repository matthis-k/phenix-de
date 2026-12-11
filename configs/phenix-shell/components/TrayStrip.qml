import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import qs.services

Flickable {
    id: root

    readonly property var items: SystemTray.items.values
    visible: items.length > 0
    implicitHeight: visible ? 32 : 0
    contentWidth: icons.implicitWidth
    contentHeight: height
    flickableDirection: Flickable.HorizontalFlick
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    RowLayout {
        id: icons
        height: root.height
        spacing: Config.spacing.xs

        Repeater {
            model: root.items
            delegate: ActionButton {
                id: button
                required property var modelData

                implicitWidth: 32
                implicitHeight: 32
                accessibleName: modelData.title || modelData.id
                toolTipText: modelData.tooltipTitle || accessibleName
                backgroundColor: Config.styling.bg1

                function showMenu() {
                    if (modelData.hasMenu)
                        menuAnchor.open();
                }

                onClicked: {
                    if (modelData.onlyMenu)
                        showMenu();
                    else
                        modelData.activate();
                }

                contentItem: Image {
                    source: button.modelData.icon
                    fillMode: Image.PreserveAspectFit
                    sourceSize.width: 24
                    sourceSize.height: 24
                }

                QsMenuAnchor {
                    id: menuAnchor
                    menu: button.modelData.menu
                    anchor.item: button
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: button.showMenu()
                }

                TapHandler {
                    acceptedButtons: Qt.MiddleButton
                    onTapped: button.modelData.secondaryActivate()
                }

                WheelHandler {
                    onWheel: event => {
                        const horizontal = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y);
                        button.modelData.scroll(horizontal ? event.angleDelta.x : event.angleDelta.y, horizontal);
                        event.accepted = true;
                    }
                }
            }
        }
    }
}
