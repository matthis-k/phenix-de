import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.services
import qs.components

DashboardPage {
    id: root

    title: qsTr("Quick Settings")
    // Keep the shared dashboard width. Small displays can still scroll.
    scrollable: true
    sectionSpacing: Config.spacing.xs

    property var screenState: null
    readonly property var players: Mpris.players.values
    readonly property int mediaPlayerCount: players.length
    readonly property var activePlayer: players.find(player => player.isPlaying) || players[0] || null

    function navigate(tab) {
        if (screenState)
            screenState.openDashboard(tab);
    }

    readonly property string connectionSummary: NetworkService.hasWiredConnection
        ? NetworkService.wiredDeviceName
        : (NetworkService.connectedSsid || (NetworkService.wifiEnabled ? qsTr("Disconnected") : qsTr("Off")))

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        uniformCellWidths: true
        columnSpacing: Config.spacing.xs
        rowSpacing: Config.spacing.xs

        OverviewTile {
            label: qsTr("Network")
            symbol: NetworkService.wifiEnabled ? "network-wireless-symbolic" : "network-wireless-offline-symbolic"
            status: root.connectionSummary
            statusColor: NetworkService.connected ? Config.colors.green : Config.styling.text1
            onClicked: root.navigate("wifi")
        }

        OverviewTile {
            label: qsTr("Bluetooth")
            symbol: BluetoothService.enabled ? "bluetooth-symbolic" : "bluetooth-disabled-symbolic"
            status: !BluetoothService.available ? qsTr("Unavailable") : (!BluetoothService.enabled ? qsTr("Off")
                : qsTr("%1 connected").arg(BluetoothService.connectedCount))
            statusColor: BluetoothService.enabled ? Config.styling.bluetooth : Config.styling.text1
            onClicked: root.navigate("bluetooth")
        }

        OverviewTile {
            label: qsTr("VPN")
            symbol: VpnService.iconName
            status: !VpnService.available ? qsTr("Unavailable") : (VpnService.connecting ? qsTr("Connecting")
                : (VpnService.connected ? (VpnService.location || qsTr("Connected")) : qsTr("Disconnected")))
            statusColor: VpnService.iconColor
            onClicked: root.navigate("wifi")
        }

        OverviewTile {
            label: qsTr("Notifications")
            symbol: NotificationCenter.iconName
            status: NotificationCenter.doNotDisturbEnabled ? qsTr("DND") : qsTr("%1 unread").arg(NotificationCenter.count)
            statusColor: NotificationCenter.iconColor
            onClicked: root.navigate("notifications")
        }

        OverviewTile {
            label: qsTr("Energy")
            symbol: PowerService.iconName
            status: PowerService.hasBattery ? qsTr("%1% battery").arg(PowerService.batteryPercent) : PowerService.statusText
            statusColor: PowerService.iconColor
            onClicked: root.navigate("energy")
        }

        OverviewTile {
            label: qsTr("System health")
            symbol: "utilities-system-monitor-symbolic"
            status: qsTr("CPU %1% · RAM %2%").arg(Math.round(Stats.cpuPercent)).arg(Math.round(Stats.memoryPercent))
            statusColor: Math.max(Stats.cpuPercent, Stats.memoryPercent, Stats.rootDiskPercent) >= 90
                ? Config.styling.critical : Config.colors.blue
            onClicked: root.navigate("stats")
        }
    }

    NavigableSectionHeader {
        Layout.fillWidth: true
        title: qsTr("Audio")
        subtitle: AudioService.outputDeviceName
        iconName: AudioService.outputIconName
        iconColor: AudioService.outputIconColor
        screenState: root.screenState
        targetTab: "audio"

        AudioDeviceCard {
            Layout.fillWidth: true
            title: qsTr("Output")
            iconName: AudioService.outputIconName
            iconColor: AudioService.outputIconColor
            valueText: AudioService.defaultSink ? AudioService.outputVolume + "%" : ""
            value: AudioService.outputVolume
            iconEnabled: !!AudioService.defaultSink
            sliderEnabled: !!AudioService.defaultSink && !AudioService.outputMuted
            accentColor: AudioService.outputMuted ? Config.styling.critical : Config.colors.blue
            onIconClicked: AudioService.toggleOutputMute()
            onValueModified: value => AudioService.setOutputVolume(value)
        }

        MediaPlayerCard {
            Layout.fillWidth: true
            compact: true
            player: root.activePlayer
            playerCount: root.players.length
            onOpenAudioRequested: root.navigate("audio")
        }
    }

    DashboardSection {
        Layout.fillWidth: true
        visible: Brightness.available
        title: qsTr("Display")
        iconName: Brightness.iconName
        iconColor: Config.colors.yellow

        LabeledSlider {
            Layout.fillWidth: true
            label: qsTr("Brightness")
            value: Brightness.percent
            valueText: Brightness.percent + "%"
            onValueCommitted: value => Brightness.setPercent(value)
        }
    }

    DashboardSection {
        Layout.fillWidth: true
        visible: tray.items.length > 0
        title: qsTr("Background applications")
        iconName: "applications-system-symbolic"

        TrayStrip {
            id: tray
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
        }
    }

    DashboardSection {
        Layout.fillWidth: true
        title: qsTr("Session")
        iconName: "system-shutdown-symbolic"
        iconColor: Config.colors.red

        SessionActionsGrid {
            Layout.fillWidth: true
        }
    }
}
