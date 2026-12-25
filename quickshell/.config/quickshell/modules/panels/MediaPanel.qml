pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* MediaPanel - what plays, and every volume as one bar: the output, the microphone, each app
*
* Devices sit under their bar, and only when there is a choice. A line along the bottom of
* an app's bar follows how loud it is.
*/
Components.Page {
  id: root

  panelId: "media"
  contentSpacing: Core.Style.spaceM

  // Apps recording from a microphone, by name.
  readonly property var _listeners: Services.Privacy.micUsers

  headerIcon: "music"
  headerIconColor: Services.Media.isPlaying ? Core.Theme.accent : Core.Theme.textDim
  headerTitle: "Media"
  headerSubtitle: {
    if (root._listeners.length > 0)
      return `${root._listeners.join(", ")} ${root._listeners.length === 1 ? "is" : "are"} listening`;
    return Services.Audio.hasSink ? Services.Audio.shortName(Services.Audio.sink) : "No sound output";
  }
  headerSubtitleColor: root._listeners.length > 0 ? Core.Theme.error : Core.Theme.textDim

  headerTools: [
    Components.Button {
      visible: Services.Audio.hasSink
      icon: "speaker"
      iconColor: Core.Theme.textDim
      tooltipText: "Test sound"
      onClicked: Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/audio-test-signal.oga"])
    },
    Components.Button {
      icon: "settings"
      iconColor: Core.Theme.textDim
      tooltipText: "More settings"
      onClicked: {
        Quickshell.execDetached(Core.Utils.app(["pavucontrol"]));
        root.close();
      }
    }
  ]

  onKeyPressed: event => {
    switch (event.key) {
    case Qt.Key_Up:
      Services.Audio.setVolume(Services.Audio.volume + 0.05);
      break;
    case Qt.Key_Down:
      Services.Audio.setVolume(Services.Audio.volume - 0.05);
      break;
    case Qt.Key_M:
      Services.Audio.toggleMute();
      break;
    case Qt.Key_Space:
      Services.Media.playPause();
      break;
    case Qt.Key_Left:
      Services.Media.seekBy(-5);
      break;
    case Qt.Key_Right:
      Services.Media.seekBy(5);
      break;
    default:
      return;
    }
    event.accepted = true;
  }

  // === What plays ===
  PlayerCard {
    Layout.fillWidth: true
    full: true
  }

  // The other players. A click moves one into the card.
  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Media.others.length > 0
    spacing: Core.Style.spaceXXS

    Repeater {
      model: ScriptModel {
        values: Services.Media.others
      }

      delegate: Components.HoverRow {
        id: other

        required property var modelData

        endMargin: Core.Style.spaceS
        onClicked: Services.Media.selectPlayer(other.modelData.dbusName)

        Components.Button {
          variant: "secondary"
          icon: other.modelData.isPlaying ? "pause" : "play"
          iconSize: Core.Style.fontM
          padding: Core.Style.spaceXS
          tooltipText: other.modelData.isPlaying ? "Pause" : "Play"
          onClicked: other.modelData.togglePlaying()
        }

        Components.Text {
          Layout.fillWidth: true
          text: other.modelData.trackTitle || other.modelData.identity
        }

        Components.Text {
          visible: other.modelData.trackTitle !== ""
          text: other.modelData.identity
          size: Core.Style.fontS
          color: Core.Theme.textMuted
        }
      }
    }
  }

  // === The output and the microphone ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Audio.hasSink
    spacing: Core.Style.spaceXS

    Components.BarSlider {
      Layout.fillWidth: true
      trackHeight: Core.Style.px(48)
      icon: Services.Audio.volumeIcon
      iconColor: Services.Audio.muted ? Core.Theme.error : Core.Theme.text
      iconTooltip: Services.Audio.muted ? "Unmute" : "Mute"
      label: "Volume"
      value: Services.Audio.volume
      maxValue: Services.Audio.maxVolume
      tint: Services.Audio.levelColor(Services.Audio.volume, Services.Audio.muted)
      valueText: Services.Audio.muted ? "Muted" : `${Math.round(Services.Audio.volume * 100)}%`
      onIconClicked: Services.Audio.toggleMute()
      onValueUpdated: value => Services.Audio.setVolume(value)
    }

    Devices {
      devices: Services.Audio.sinkDevices
      current: Services.Audio.sink
      onPicked: node => Services.Audio.setDefaultSink(node)
    }
  }

  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Audio.hasSource
    spacing: Core.Style.spaceXS

    Components.BarSlider {
      Layout.fillWidth: true
      icon: Services.Audio.micIcon
      iconColor: Services.Audio.micMuted ? Core.Theme.error : Core.Theme.text
      iconTooltip: Services.Audio.micMuted ? "Unmute the microphone" : "Mute the microphone"
      label: "Microphone"
      value: Services.Audio.micVolume
      tint: Services.Audio.levelColor(Services.Audio.micVolume, Services.Audio.micMuted)
      valueText: Services.Audio.micMuted ? "Muted" : `${Math.round(Services.Audio.micVolume * 100)}%`
      onIconClicked: Services.Audio.toggleMicMute()
      onValueUpdated: value => Services.Audio.setMicVolume(value)
    }

    Devices {
      devices: Services.Audio.sourceDevices
      current: Services.Audio.source
      onPicked: node => Services.Audio.setDefaultSource(node)
    }
  }

  // === Apps ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: fallback.visible || Services.Audio.sinkStreams.length + Services.Audio.sourceStreams.length > 0
    spacing: Core.Style.spaceXS

    Components.SectionLabel {
      text: "Apps"
      inset: Core.Style.spaceXS
    }

    // The player's own volume, when it has no stream here to set.
    Components.BarSlider {
      id: fallback

      Layout.fillWidth: true
      visible: Services.Media.hasPlayer && Services.Media.volumeSupported && Services.Media.stream === null
      trackHeight: Core.Style.controlHeightS
      value: Services.Media.volume
      maxValue: 1.0
      icon: "volume-high"
      label: Services.Media.identity
      onValueUpdated: newValue => Services.Media.setVolume(newValue)
    }

    Repeater {
      model: ScriptModel {
        values: Services.Audio.sinkStreams
      }

      delegate: AppBar {}
    }

    Repeater {
      model: ScriptModel {
        values: Services.Audio.sourceStreams
      }

      delegate: AppBar {
        recording: true
      }
    }
  }

  // The devices to choose from, under their bar. With one device there is no choice to show.
  component Devices: GridLayout {
    id: list

    property var devices: []
    property var current: null

    signal picked(var node)

    Layout.fillWidth: true
    visible: list.devices.length > 1
    columns: 2
    columnSpacing: Core.Style.spaceXS
    rowSpacing: Core.Style.spaceXS
    uniformCellWidths: true

    Repeater {
      model: ScriptModel {
        values: list.devices
      }

      delegate: Components.HoverRow {
        id: device

        required property var modelData
        required property int index

        readonly property bool active: list.current?.id === device.modelData.id
        readonly property string kind: Services.Audio.deviceKind(device.modelData)

        // The odd one left over gets the full width.
        Layout.columnSpan: list.devices.length % 2 === 1 && device.index === list.devices.length - 1 ? 2 : 1
        implicitHeight: Core.Style.controlHeightS
        endMargin: Core.Style.spaceM
        interactive: !device.active
        backgroundColor: device.active ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : Core.Theme.cardBg
        hoverColor: device.active ? device.backgroundColor : Core.Theme.surface
        onClicked: list.picked(device.modelData)

        Components.Icon {
          Layout.leftMargin: Core.Style.spaceS
          icon: Services.Audio.deviceIcon(device.modelData)
          color: device.active ? Core.Theme.accent : Core.Theme.textDim
        }

        Components.Text {
          Layout.fillWidth: true
          text: Services.Audio.shortName(device.modelData)
          size: Core.Style.fontS
          weight: Core.Style.weightMedium
        }

        Components.Text {
          // The battery is news; the icon says the rest.
          visible: text !== ""
          text: device.kind.split(", ")[1] ?? ""
          size: Core.Style.fontXS
          color: Core.Theme.textDim
        }
      }
    }
  }

  // One app's stream: its icon mutes it, the bar sets its volume.
  component AppBar: Components.BarSlider {
    id: app

    required property var modelData
    property bool recording: false

    readonly property var node: app.modelData
    readonly property real volume: app.node?.audio?.volume ?? 0
    readonly property bool muted: app.node?.audio?.muted ?? false
    readonly property string name: Services.Audio.streamName(app.node)
    readonly property bool listening: app.recording && root._listeners.includes(app.name)

    Layout.fillWidth: true
    trackHeight: Core.Style.controlHeightS
    icon: app.recording ? (app.muted ? "microphone-off" : "microphone") : app.muted ? "volume-mute" : Services.Audio.streamIcon(app.node)
    iconColor: app.muted || app.listening ? Core.Theme.error : Core.Theme.text
    iconTooltip: app.muted ? "Unmute" : "Mute"
    label: app.listening ? `${app.name} is listening` : app.recording ? `${app.name} is recording` : app.name
    labelColor: app.listening ? Core.Theme.error : Core.Theme.text
    value: app.volume
    maxValue: 1.5
    tint: app.listening && !app.muted ? Core.Theme.error : Services.Audio.levelColor(app.volume, app.muted)
    valueText: app.muted ? "Muted" : `${Math.round(app.volume * 100)}%`
    onIconClicked: {
      if (app.node?.audio)
        app.node.audio.muted = !app.node.audio.muted;
    }
    onValueUpdated: value => {
      if (app.node?.audio)
        app.node.audio.volume = Core.Utils.clamp(value, 0, 1.5);
    }

    // Twenty times a second and no animation, which would draw 240 on this screen.
    property real level: 0

    PwNodePeakMonitor {
      id: meter

      node: app.node
      enabled: root.revealed && !app.recording && !app.muted
    }

    Timer {
      interval: 50
      repeat: true
      running: meter.enabled
      onRunningChanged: app.level = 0
      onTriggered: app.level = Math.cbrt(Math.min(1, meter.peak))
    }

    Rectangle {
      // Inside the round corners.
      x: Core.Style.radiusM
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Core.Style.px(3)
      width: Math.max(0, parent.width * Math.min(1, app.volume / app.maxValue) - x * 2) * app.level
      height: Core.Style.px(3)
      radius: height / 2
      visible: app.level > 0
      color: app.tint
    }
  }
}
