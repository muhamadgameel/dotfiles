pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* QuickSettingsPanel - Control: the everyday switches, levels and the player in one place
*
* Tap a tile to toggle its setting. A chevron opens the full panel for that setting in the
* same frame, with a way back here.
*
* The sliders here would otherwise raise the OSD on every step of a drag, on
* top of the panel that is already showing the value; Audio and Brightness skip
* the OSD while this panel is open.
*/
Components.Page {
  id: root

  panelId: "quicksettings"
  contentSpacing: Core.Style.spaceM

  function _openPanel(id) {
    Services.Panels.push(id);
  }

  onOpened: Services.ChargeLimit.refresh()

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
      subtitle: {
        const battery = Services.Bluetooth.connectedCount === 1 ? Services.Bluetooth.getDeviceBatteryText(Services.Bluetooth.connectedDevices[0]) : "";
        return battery === "" ? Services.Bluetooth.statusText : `${Services.Bluetooth.statusText}, ${battery}`;
      }
      active: Services.Bluetooth.enabled
      hasDetails: true

      onToggled: Services.Bluetooth.setEnabled(!Services.Bluetooth.enabled)
      onDetailsRequested: root._openPanel("bluetooth")
    }

    Components.QuickToggle {
      Layout.fillWidth: true
      visible: Services.NightLight.available

      icon: "moon"
      label: "Night light"
      subtitle: {
        const at = time => Qt.formatTime(new Date(`2000-01-01T${time}`), "h:mm AP");
        const light = Services.NightLight;
        if (light.enabled && light.suspended)
          return "Held by game mode";
        if (light.scheduled)
          return light.enabled ? `Until ${at(Config.Config.nightLightEnd)}` : `From ${at(Config.Config.nightLightStart)}`;
        return light.enabled ? "On" : "Off";
      }
      active: Services.NightLight.enabled

      onToggled: Services.NightLight.toggle()
    }

    Components.QuickToggle {
      Layout.fillWidth: true

      icon: Services.Notification.doNotDisturb ? "bell-off" : "bell"
      Layout.columnSpan: Services.NightLight.available ? 1 : 2
      label: "Do Not Disturb"
      // Says so when game mode, not the setting, is what is holding popups.
      subtitle: !Services.Notification.doNotDisturb ? "Off" : !Config.Config.doNotDisturb ? "Game mode" : Services.Notification.quietUntil > 0 ? `Until ${Services.Notification.quietUntilText}` : "Critical only"
      active: Services.Notification.doNotDisturb

      // No chevron: the label needs the room, and the bar's bell already opens
      // the notification centre.
      onToggled: Config.Config.toggleDoNotDisturb()
    }
  }

  RowLayout {
    Layout.fillWidth: true
    Layout.topMargin: Core.Style.spaceS - root.contentSpacing
    uniformCellSizes: true
    spacing: Core.Style.spaceS

    Components.SmallToggle {
      Layout.fillWidth: true

      icon: Services.Audio.micMuted ? "microphone-off" : "microphone"
      label: Services.Audio.micMuted ? "Muted" : "Mic"
      tooltipText: `${Services.Audio.hasSource ? `Microphone: ${Services.Audio.shortName(Services.Audio.source)}` : "No microphone"}${Services.Audio.micMuted ? ", muted" : ""}\n\nRight click: sound settings`
      active: !Services.Audio.micMuted
      hasDetails: true

      onToggled: Services.Audio.toggleMicMute()
      onDetailsRequested: root._openPanel("audio")
    }

    Components.SmallToggle {
      Layout.fillWidth: true

      icon: Services.Idle.statusIcon
      label: "Awake"
      tooltipText: Services.Idle.inhibited ? "Stay Awake: the screen stays on" : "Stay Awake is off"
      active: Services.Idle.inhibited

      onToggled: Services.Idle.toggle()
    }

    Components.SmallToggle {
      Layout.fillWidth: true

      icon: "gamepad"
      label: "Game"
      tooltipText: `Game Mode: ${Services.GameMode.reason}`
      active: Services.GameMode.active

      onToggled: Services.GameMode.toggle()
    }

    Components.SmallToggle {
      Layout.fillWidth: true
      visible: Services.ChargeLimit.supported

      icon: "shield"
      label: "Protect"
      tooltipText: Services.ChargeLimit.active ? "Battery Protect: stops before full" : "Battery Protect: charges to full"
      active: Services.ChargeLimit.active
      busy: Services.ChargeLimit.busy

      onToggled: Services.ChargeLimit.toggle()
    }
  }

  // === Levels and power mode ===
  ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceS

    Components.BarSlider {
      Layout.fillWidth: true

      icon: Services.Audio.volumeIcon
      iconColor: Services.Audio.muted ? Core.Theme.error : Core.Theme.text
      iconTooltip: Services.Audio.muted ? "Unmute" : "Mute"
      label: Services.Audio.hasSink ? Services.Audio.shortName(Services.Audio.sink) : "No sound output"
      hasDetails: true
      value: Services.Audio.volume
      maxValue: Services.Audio.maxVolume
      tint: Services.Audio.levelColor(Services.Audio.volume, Services.Audio.muted)

      onIconClicked: Services.Audio.toggleMute()
      onValueUpdated: value => Services.Audio.setVolume(value)
      onDetailsRequested: root._openPanel("audio")
    }

    Components.BarSlider {
      Layout.fillWidth: true
      visible: Services.Brightness.ready

      icon: Services.Brightness.getIcon()
      label: "Screen"
      tint: Core.Theme.warning
      value: Services.Brightness.brightness

      onValueUpdated: value => Services.Brightness.set(value)
    }

    // The bar runs warmest-to-the-right, so it reads as how much filter rather than as a
    // colour temperature going down.
    Components.BarSlider {
      id: warmth

      readonly property int span: Services.NightLight.temperatureMin + Services.NightLight.temperatureMax

      Layout.fillWidth: true
      visible: Services.NightLight.available && Services.NightLight.enabled

      icon: "moon"
      label: "Warmth"
      minValue: Services.NightLight.temperatureMin
      maxValue: Services.NightLight.temperatureMax
      step: 200
      value: warmth.span - Services.NightLight.temperature
      tint: Core.Theme.error
      valueText: `${Services.NightLight.temperature} K`

      onValueUpdated: value => Services.NightLight.setTemperature(warmth.span - value)
    }

    // Talks to power-profiles-daemon through Quickshell's UPower module, so there
    // is no powerprofilesctl process to spawn. Performance only appears when the
    // hardware offers it.
    Components.Segmented {
      Layout.fillWidth: true
      Layout.topMargin: Core.Style.spaceXS
      choices: [
        {
          value: PowerProfile.PowerSaver,
          label: "Saver",
          tip: "Saver power mode"
        },
        {
          value: PowerProfile.Balanced,
          label: "Balanced",
          tip: "Balanced power mode"
        },
        {
          value: PowerProfile.Performance,
          label: "Performance",
          tip: "Performance power mode",
          hidden: !PowerProfiles.hasPerformanceProfile
        }
      ]
      current: PowerProfiles.profile
      onChosen: value => PowerProfiles.profile = value
    }
  }

  // === Now playing ===
  // Only while a player exists. Tapping the card opens the full media panel.
  Components.Card {
    Layout.fillWidth: true
    visible: Services.Media.hasPlayer
    implicitHeight: playing.implicitHeight + Core.Style.spaceM * 2
    radius: Core.Style.radiusL
    backgroundColor: Core.Theme.alpha(Core.Theme.accentAlt, 0.13)
    hoverColor: Core.Theme.alpha(Core.Theme.accentAlt, 0.18)
    activeColor: Core.Theme.alpha(Core.Theme.accentAlt, 0.23)
    interactive: true
    onClicked: root._openPanel("media")

    ColumnLayout {
      id: playing

      anchors {
        left: parent.left
        right: parent.right
        top: parent.top
        margins: Core.Style.spaceM
      }
      spacing: Core.Style.spaceS

      RowLayout {
        Layout.fillWidth: true
        spacing: Core.Style.spaceM

        Item {
          Layout.preferredWidth: Core.Style.px(72)
          Layout.preferredHeight: Core.Style.px(72)

          Rectangle {
            anchors.fill: parent
            visible: cover.status !== Image.Ready
            radius: Core.Style.radiusS
            color: Core.Theme.surface

            Components.Icon {
              anchors.centerIn: parent
              icon: "music"
              size: Core.Style.fontXL
              color: Core.Theme.textDim
            }
          }

          Components.RoundedImage {
            id: cover

            anchors.fill: parent
            radius: Core.Style.radiusS
            source: Services.Media.trackArtUrl
            sourceSize: Qt.size(Core.Style.px(144), Core.Style.px(144))
          }
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 0

          Components.Text {
            Layout.fillWidth: true
            text: Services.Media.trackTitle || Services.Media.identity
            size: Core.Style.fontL
            weight: Core.Style.weightBold
          }

          Components.Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: [Services.Media.trackArtist, Services.Media.trackAlbum].filter(part => part !== "").join(" · ")
            size: Core.Style.fontS
            color: Core.Theme.textDim
          }

          RowLayout {
            Layout.leftMargin: -Core.Style.spaceS
            spacing: Core.Style.spaceXS

            Components.Button {
              icon: "skip-previous"
              iconSize: Core.Style.fontXL
              enabled: Services.Media.canGoPrevious
              tooltipText: "Previous"
              onClicked: Services.Media.previous()
            }

            Components.Button {
              icon: Services.Media.statusIcon
              iconSize: Core.Style.fontXL
              enabled: Services.Media.isPlaying ? Services.Media.canPause : Services.Media.canPlay
              tooltipText: Services.Media.isPlaying ? "Pause" : "Play"
              onClicked: Services.Media.playPause()
            }

            Components.Button {
              icon: "skip-next"
              iconSize: Core.Style.fontXL
              enabled: Services.Media.canGoNext
              tooltipText: "Next"
              onClicked: Services.Media.next()
            }
          }
        }
      }

      Components.SeekBar {
        Layout.fillWidth: true
        tint: Core.Theme.accentAlt
      }
    }
  }

  // === The day, the battery, and the panels that have no place in the bar ===
  footer: RowLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 0

      Components.Text {
        Layout.fillWidth: true
        text: Services.Time.dateShort
      }

      Components.Text {
        Layout.fillWidth: true
        visible: text !== ""
        text: Core.Utils.batteryText(UPower.displayDevice, UPower.onBattery).replace("Battery ", "")
        size: Core.Style.fontXS
        color: Core.Theme.textDim
      }
    }

    PanelButton {
      icon: "settings"
      tooltipText: "Settings"
      onClicked: root._openPanel("settings")
    }

    PanelButton {
      icon: "image"
      tooltipText: "Change the wallpaper"
      onClicked: root._openPanel("wallpaper")
    }

    PanelButton {
      icon: "camera"
      tooltipText: "Take a screenshot"
      onClicked: root._openPanel("screenshot")
    }

    PanelButton {
      icon: "lock"
      tooltipText: "Lock the screen"
      onClicked: Services.Power.run("lock")
    }

    PanelButton {
      icon: "power"
      iconColor: Core.Theme.error
      tooltipText: "Power menu"
      onClicked: root._openPanel("power")
    }

    PanelButton {
      icon: "close"
      iconColor: Core.Theme.textDim
      tooltipText: "Close"
      onClicked: root.close()
    }
  }

  component PanelButton: Components.Button {
    implicitWidth: Core.Style.px(32)
    implicitHeight: Core.Style.px(32)
    radius: height / 2
    variant: "secondary"
  }
}
