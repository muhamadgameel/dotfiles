pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* QuickSettingsPanel - the everyday toggles and sliders in one place
*
* Tap a tile to toggle its setting. The chevron on a tile hands off to the full
* panel for that setting - opening a panel replaces this one, so there is no
* back-stack to manage.
*
* The sliders here would otherwise raise the OSD on every step of a drag, on
* top of the panel that is already showing the value; Audio and Brightness skip
* the OSD while this panel is open.
*/
Components.SlidingPanel {
  id: root

  panelId: "quicksettings"

  function _openPanel(id) {
    Services.Panels.open(id, root.screen);
  }

  function _batteryText(b, onBattery) {
    if (b?.type !== UPowerDeviceType.Battery || !b.ready)
      return "";
    const charge = `Battery ${Math.round(b.percentage * 100)}%`;
    if (!onBattery)
      return `${charge}, ${b.state === UPowerDeviceState.Charging ? "charging" : "plugged in"}`;
    return b.timeToEmpty > 0 ? `${charge}, ${Core.Utils.formatDuration(b.timeToEmpty)} left` : charge;
  }

  onOpened: Services.ChargeLimit.refresh()

  // === Header, with the panels that have no bar widget of their own ===
  pinned: RowLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 0

      Components.Text {
        Layout.fillWidth: true
        text: Services.Time.dateShort
        size: Core.Style.fontL
      }

      Components.Text {
        Layout.fillWidth: true
        visible: text !== ""
        text: root._batteryText(UPower.displayDevice, UPower.onBattery)
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }
    }

    PanelButton {
      panel: "settings"
      icon: "settings"
      tooltipText: "Settings"
    }

    PanelButton {
      panel: "wallpaper"
      icon: "image"
      tooltipText: "Change the wallpaper"
    }

    PanelButton {
      panel: "screenshot"
      icon: "camera"
      tooltipText: "Take a screenshot"
    }

    PanelButton {
      panel: "power"
      icon: "power"
      iconColor: Core.Theme.error
      tooltipText: "Power menu"
    }

    Components.Button {
      icon: "close"
      iconColor: Core.Theme.textDim
      tooltipText: "Close"
      tooltipDirection: "left"
      onClicked: root.close()
    }
  }

  // === Toggles ===
  GridLayout {
    Layout.fillWidth: true
    columns: 2
    uniformCellWidths: true
    columnSpacing: Core.Style.spaceS
    rowSpacing: Core.Style.spaceS

    Components.QuickToggle {
      Layout.fillWidth: true

      readonly property bool wifiOn: Services.Network.wifiEnabled

      icon: !wifiOn ? "wifi-off" : Services.Network.wifiConnected ? Services.Network.getSignalIcon(Services.Network.wifiSignal) : "wifi"
      label: "Wi-Fi"
      subtitle: !wifiOn ? "Off" : Services.Network.wifiConnected ? Services.Network.wifiSSID : Services.Network.searching ? "Searching..." : "Not connected"
      active: wifiOn
      hasDetails: true

      onToggled: Services.Network.setWifiEnabled(!wifiOn)
      onDetailsRequested: root._openPanel("network")
    }

    Components.QuickToggle {
      Layout.fillWidth: true

      enabled: Services.Bluetooth.available
      icon: Services.Bluetooth.statusIcon
      label: "Bluetooth"
      subtitle: Services.Bluetooth.statusText
      active: Services.Bluetooth.enabled
      hasDetails: true

      onToggled: Services.Bluetooth.setEnabled(!Services.Bluetooth.enabled)
      onDetailsRequested: root._openPanel("bluetooth")
    }

    Components.QuickToggle {
      Layout.fillWidth: true

      icon: Services.Audio.muted ? "volume-mute" : Services.Audio.getVolumeIcon()
      label: "Sound"
      subtitle: Services.Audio.muted ? "Muted" : Services.Audio.deviceName(Services.Audio.sink)
      active: !Services.Audio.muted
      hasDetails: true

      onToggled: Services.Audio.toggleMute()
      onDetailsRequested: root._openPanel("audio")
    }

    Components.QuickToggle {
      Layout.fillWidth: true

      icon: Services.Audio.micMuted ? "microphone-off" : "microphone"
      label: "Microphone"
      subtitle: Services.Audio.micMuted ? "Muted" : Services.Audio.deviceName(Services.Audio.source)
      active: !Services.Audio.micMuted
      hasDetails: true

      onToggled: Services.Audio.toggleMicMute()
      onDetailsRequested: root._openPanel("audio")
    }

    Components.QuickToggle {
      Layout.fillWidth: true

      icon: Services.Notification.doNotDisturb ? "bell-off" : "bell"
      label: "Do Not Disturb"
      // Says so when game mode, not the setting, is what is holding popups.
      subtitle: !Services.Notification.doNotDisturb ? "Off" : !Config.Config.doNotDisturb ? "Game mode" : Services.Notification.quietUntil > 0 ? `Until ${Services.Notification.quietUntilText}` : "Critical only"
      active: Services.Notification.doNotDisturb

      // No chevron: the label needs the room, and the bar's bell already opens
      // the notification centre.
      onToggled: Config.Config.toggleDoNotDisturb()
    }

    Components.QuickToggle {
      Layout.fillWidth: true

      icon: Services.Idle.statusIcon
      label: "Stay Awake"
      subtitle: Services.Idle.inhibited ? "Idle lock paused" : "Off"
      active: Services.Idle.inhibited

      onToggled: Services.Idle.toggle()
    }

    // Full width without Battery Protect beside it: a seventh toggle in a
    // two-column grid would sit alone.
    Components.QuickToggle {
      Layout.fillWidth: true
      Layout.columnSpan: Services.ChargeLimit.supported ? 1 : 2

      icon: "gamepad"
      label: "Game Mode"
      subtitle: Services.GameMode.reason
      active: Services.GameMode.active

      onToggled: Services.GameMode.toggle()
    }

    Components.QuickToggle {
      Layout.fillWidth: true
      visible: Services.ChargeLimit.supported

      icon: "shield"
      label: "Battery Protect"
      subtitle: Services.ChargeLimit.active ? "Stops before full" : "Charges to full"
      active: Services.ChargeLimit.active
      busy: Services.ChargeLimit.busy

      onToggled: Services.ChargeLimit.toggle()
    }
  }

  // === Sliders and power mode ===
  ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceM

    SliderRow {
      Layout.fillWidth: true

      icon: Services.Audio.muted ? "volume-mute" : Services.Audio.getVolumeIcon()
      iconColor: Services.Audio.muted ? Core.Theme.error : Core.Theme.text
      iconTooltip: Services.Audio.muted ? "Unmute" : "Mute"
      value: Services.Audio.volume
      maxValue: Services.Audio.maxVolume
      tint: Services.Audio.muted ? Core.Theme.error : Services.Audio.isBoosted(Services.Audio.volume) ? Core.Theme.warning : Core.Theme.accent

      onIconClicked: Services.Audio.toggleMute()
      onValueUpdated: value => Services.Audio.setVolume(value)
    }

    SliderRow {
      Layout.fillWidth: true
      visible: Services.Brightness.ready

      icon: Services.Brightness.getIcon()
      value: Services.Brightness.brightness

      onValueUpdated: value => Services.Brightness.set(value)
    }

    // Night light. The bar runs warmest-to-the-right, so it reads as how much
    // filter rather than as a colour temperature going down; the icon turns it
    // on and off, the way the volume icon mutes.
    SliderRow {
      id: nightLight

      readonly property int span: Services.NightLight.temperatureMin + Services.NightLight.temperatureMax

      Layout.fillWidth: true
      visible: Services.NightLight.available

      icon: "moon"
      iconColor: Services.NightLight.active ? Core.Theme.warning : Core.Theme.text
      iconTooltip: Services.NightLight.enabled ? "Turn night light off" : "Turn night light on"
      minValue: Services.NightLight.temperatureMin
      maxValue: Services.NightLight.temperatureMax
      value: Services.NightLight.enabled ? nightLight.span - Services.NightLight.temperature : nightLight.minValue
      tint: Services.NightLight.active ? Core.Theme.warning : Core.Theme.textMuted
      valueText: Services.NightLight.enabled ? `${Services.NightLight.temperature}K` : "Night light off"

      onIconClicked: Services.NightLight.toggle()
      onValueUpdated: value => {
        Services.NightLight.setTemperature(nightLight.span - value);
        Services.NightLight.setEnabled(true);
      }
    }

    // Talks to power-profiles-daemon through Quickshell's UPower module, so there
    // is no powerprofilesctl process to spawn. Performance only appears when the
    // hardware offers it.
    Rectangle {
      Layout.fillWidth: true
      implicitHeight: Core.Style.px(34)
      radius: Core.Style.radiusM
      color: Core.Theme.cardBg

      RowLayout {
        anchors.fill: parent
        anchors.margins: Core.Style.px(3)
        spacing: 0
        uniformCellSizes: true

        Repeater {
          model: [
            {
              profile: PowerProfile.PowerSaver,
              label: "Saver"
            },
            {
              profile: PowerProfile.Balanced,
              label: "Balanced"
            },
            {
              profile: PowerProfile.Performance,
              label: "Performance"
            },
          ]

          delegate: Components.Button {
            id: modeButton

            required property var modelData

            readonly property bool current: PowerProfiles.profile === modeButton.modelData.profile

            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: modeButton.modelData.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile
            backgroundColor: modeButton.current ? Core.Theme.surfaceHover : Core.Theme.transparent
            text: modeButton.modelData.label
            textSize: Core.Style.fontS
            textColor: modeButton.current ? Core.Theme.text : Core.Theme.textDim
            tooltipText: `${modeButton.modelData.label} power mode`
            onClicked: PowerProfiles.profile = modeButton.modelData.profile
          }
        }
      }
    }
  }

  // === Now playing ===
  // Only while a player exists. Tapping the card opens the full media panel.
  Components.Card {
    Layout.fillWidth: true
    visible: Services.Media.hasPlayer
    implicitHeight: Core.Style.controlHeightL + Core.Style.spaceS * 2
    radius: Core.Style.radiusM
    interactive: true
    onClicked: root._openPanel("media")

    RowLayout {
      anchors.fill: parent
      anchors.margins: Core.Style.spaceS
      spacing: Core.Style.spaceS

      Item {
        Layout.preferredWidth: Core.Style.controlHeightL
        Layout.preferredHeight: Core.Style.controlHeightL

        Rectangle {
          anchors.fill: parent
          radius: Core.Style.radiusS
          color: Core.Theme.surface
        }

        Components.Icon {
          anchors.centerIn: parent
          visible: thumb.status !== Image.Ready
          icon: "music"
          size: Core.Style.fontL
          color: Core.Theme.textDim
        }

        Components.RoundedImage {
          id: thumb

          anchors.fill: parent
          radius: Core.Style.radiusS
          source: Services.Media.trackArtUrl
          sourceSize: Qt.size(Core.Style.px(96), Core.Style.px(96))
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        Components.Text {
          Layout.fillWidth: true
          text: Services.Media.trackTitle || Services.Media.identity
          weight: Core.Style.weightBold
        }

        Components.Text {
          Layout.fillWidth: true
          visible: Services.Media.trackArtist !== ""
          text: Services.Media.trackArtist
          size: Core.Style.fontXS
          color: Core.Theme.textDim
        }
      }

      Components.Button {
        icon: "skip-previous"
        iconSize: Core.Style.fontM
        enabled: Services.Media.canGoPrevious
        tooltipText: "Previous"
        onClicked: Services.Media.previous()
      }

      Components.Button {
        variant: "primary"
        icon: Services.Media.statusIcon
        iconSize: Core.Style.fontM
        enabled: Services.Media.isPlaying ? Services.Media.canPause : Services.Media.canPlay
        tooltipText: Services.Media.isPlaying ? "Pause" : "Play"
        onClicked: Services.Media.playPause()
      }

      Components.Button {
        icon: "skip-next"
        iconSize: Core.Style.fontM
        enabled: Services.Media.canGoNext
        tooltipText: "Next"
        onClicked: Services.Media.next()
      }
    }
  }

  component PanelButton: Components.Button {
    required property string panel

    onClicked: root._openPanel(panel)
  }

  // --- Slider Row ---
  component SliderRow: Components.Slider {
    id: sliderRow

    property string icon: ""
    property color iconColor: Core.Theme.text
    property string iconTooltip: ""
    property color tint: Core.Theme.accent
    property string valueText: Math.round(sliderRow.value * 100) + "%"

    signal iconClicked

    trackHeight: Core.Style.px(34)
    handleSize: 0
    trackRadius: Core.Style.radiusM
    trackColor: Core.Theme.cardBg
    progressColor: Core.Theme.alpha(sliderRow.tint, 0.3)

    Components.Button {
      anchors.left: parent.left
      anchors.leftMargin: Core.Style.px(2)
      anchors.verticalCenter: parent.verticalCenter
      icon: sliderRow.icon
      iconColor: sliderRow.iconColor
      tooltipText: sliderRow.iconTooltip
      enabled: sliderRow.iconTooltip !== ""
      // Keep the icon at full strength when it is not a button here.
      opacity: 1
      onClicked: sliderRow.iconClicked()
    }

    Components.Text {
      anchors.right: parent.right
      anchors.rightMargin: Core.Style.spaceM
      anchors.verticalCenter: parent.verticalCenter
      text: sliderRow.valueText
      size: Core.Style.fontS
      color: Core.Theme.textDim
    }
  }
}
