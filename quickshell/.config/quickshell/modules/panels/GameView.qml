pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* GameView - the System panel's Game page: what a game gets while it runs, and how hot the
* machine is
*
* services/GameMode.qml does what is chosen here.
*/
ColumnLayout {
  id: root

  readonly property string launchOptions: "gamemoderun mangohud %command%"

  spacing: Core.Style.spaceM

  // === Power ===
  ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    Components.SectionLabel {
      text: "Power while playing"
      inset: Core.Style.spaceXS
    }

    RowLayout {
      Layout.fillWidth: true
      uniformCellSizes: true
      spacing: Core.Style.spaceS

      Power {
        value: "quiet"
        icon: "leaf"
        label: "Quiet"
        detail: "Coolest, for light games"
      }

      Power {
        value: "balanced"
        icon: "gauge"
        label: "Balanced"
        detail: "Cooler, a little slower"
      }

      Power {
        value: "performance"
        icon: "rocket"
        label: "Full power"
        detail: "Fastest, with loud fans"
      }
    }
  }

  RowLayout {
    Layout.fillWidth: true
    uniformCellSizes: true
    spacing: Core.Style.spaceS

    // === Heat ===
    Components.Card {
      Layout.fillWidth: true
      Layout.fillHeight: true
      implicitHeight: heat.implicitHeight + Core.Style.spaceM * 2
      radius: Core.Style.radiusM
      hoverColor: backgroundColor

      ColumnLayout {
        id: heat

        anchors.fill: parent
        anchors.margins: Core.Style.spaceM
        spacing: Core.Style.spaceXS

        Components.Text {
          text: "Heat"
          size: Core.Style.fontS
          color: Core.Theme.textDim
        }

        RowLayout {
          Layout.alignment: Qt.AlignHCenter
          spacing: Core.Style.spaceXL

          Gauge {
            visible: Services.SystemStats.hasGpuTemp
            label: "GPU"
            temperature: Services.SystemStats.gpuTemp
            status: Services.SystemStats.gpuTempStatus
          }

          Gauge {
            visible: Services.SystemStats.hasCpuTemp
            label: "CPU"
            temperature: Services.SystemStats.cpuTemp
            status: Services.SystemStats.cpuTempStatus
          }
        }
      }
    }

    // === Frame cap ===
    Components.Card {
      Layout.fillWidth: true
      Layout.fillHeight: true
      radius: Core.Style.radiusM
      hoverColor: backgroundColor

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: Core.Style.spaceM
        spacing: Core.Style.spaceXS

        Components.Text {
          text: "Frame cap"
          size: Core.Style.fontS
          color: Core.Theme.textDim
        }

        RowLayout {
          spacing: Core.Style.spaceS

          Components.Text {
            text: Config.Config.gameFrameCap || "None"
            size: Core.Style.fontXXXL
            weight: Core.Style.weightBold
          }

          Components.Text {
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: Core.Style.spaceS
            visible: Config.Config.gameFrameCap > 0
            text: "frames a second"
            size: Core.Style.fontS
            color: Core.Theme.textDim
          }
        }

        Components.Spacer {
          vertical: true
        }

        Components.Segmented {
          Layout.fillWidth: true
          color: Core.Theme.alpha(Core.Theme.bg, 0.5)
          choices: Services.GameMode.caps.map(cap => ({
                value: cap,
                label: cap || "None"
              }))
          current: Config.Config.gameFrameCap
          onChosen: value => Config.Settings.set("gameFrameCap", value)
        }
      }
    }
  }

  // === Switches ===
  ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    Components.FormRow {
      icon: "gamepad"
      // The switch is only for the times when no game is seen.
      label: Services.GameMode.detected ? "Game mode" : "Keep game mode on"
      valueText: Services.GameMode.detected ? "On, a game is running" : Services.GameMode.manual ? "" : "Comes on by itself with a game"
      toggleChecked: Services.GameMode.active
      enabled: !Services.GameMode.detected
      onToggled: Services.GameMode.toggle()
    }

    Components.FormRow {
      icon: "bell-off"
      label: "Hold pop-ups while playing"
      toggleChecked: Config.Config.gameHoldPopups
      onToggled: checked => Config.Settings.set("gameHoldPopups", checked)
    }

    Components.FormRow {
      icon: "gauge"
      label: "Show frames and heat in the game"
      toggleChecked: Config.Config.gameOverlay
      onToggled: checked => Config.Settings.set("gameOverlay", checked)
    }

    Components.FormRow {
      visible: Services.SystemStats.hasGpuTemp
      icon: "fire"
      label: `Slow down at ${Services.GameMode.coolAt}°, before the driver does`
      valueText: Services.GameMode.cooling ? `Holding ${Services.GameMode.cap}` : ""
      toggleChecked: Config.Config.gameCooling
      onToggled: checked => Config.Settings.set("gameCooling", checked)
    }
  }

  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Core.Style.spaceXS
    spacing: Core.Style.spaceS

    Components.Text {
      Layout.fillWidth: true
      text: "The frame cap, the overlay and slowing down work in games started with these launch options."
      size: Core.Style.fontS
      color: Core.Theme.textDim
      wrapMode: Text.Wrap
    }

    Components.Button {
      id: copy

      variant: "secondary"
      icon: copied.running ? "check" : "copy"
      iconSize: Core.Style.fontM
      text: copied.running ? "Copied" : "Copy"
      textSize: Core.Style.fontS
      tooltipText: root.launchOptions
      onClicked: {
        Quickshell.execDetached(["wl-copy", "--", root.launchOptions]);
        copied.restart();
      }

      Timer {
        id: copied
        interval: 2000
      }
    }
  }

  component Power: Components.Card {
    id: power

    required property string value
    required property string icon
    required property string label
    required property string detail

    readonly property bool chosen: Config.Config.gamePower === power.value

    Layout.fillWidth: true
    implicitHeight: words.implicitHeight + Core.Style.spaceM * 2
    radius: Core.Style.radiusM
    interactive: true
    backgroundColor: power.chosen ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint) : Core.Theme.cardBg
    hoverColor: power.chosen ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : Core.Theme.surface
    borderColor: power.chosen ? Core.Theme.accent : Core.Theme.transparent
    borderWidth: power.chosen ? Core.Style.borderThin : 0
    onClicked: Config.Settings.set("gamePower", power.value)

    ColumnLayout {
      id: words

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Core.Style.spaceL
      anchors.rightMargin: Core.Style.spaceS
      spacing: 0

      Components.Icon {
        Layout.bottomMargin: Core.Style.spaceXS
        icon: power.icon
        size: Core.Style.px(24)
        color: power.chosen ? Core.Theme.accent : Core.Theme.textDim
      }

      Components.Text {
        text: power.label
        size: Core.Style.fontL
        weight: Core.Style.weightBold
      }

      Components.Text {
        Layout.fillWidth: true
        text: power.detail
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }
    }
  }

  // Three quarters of a ring, full at 100 degrees.
  component Gauge: Item {
    id: gauge

    required property string label
    required property real temperature
    required property string status

    readonly property color _color: Core.Theme.statusColor(gauge.status, Core.Theme.success)
    readonly property real _stroke: Core.Style.px(8)

    implicitWidth: Core.Style.px(96)
    implicitHeight: Core.Style.px(88)

    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeColor: Core.Theme.alpha(gauge._color, 0.2)
        strokeWidth: gauge._stroke
        fillColor: Core.Theme.transparent
        capStyle: ShapePath.RoundCap

        PathAngleArc {
          centerX: gauge.width / 2
          centerY: gauge.width / 2
          radiusX: (gauge.width - gauge._stroke) / 2
          radiusY: radiusX
          startAngle: 135
          sweepAngle: 270
        }
      }

      ShapePath {
        strokeColor: gauge._color
        strokeWidth: gauge._stroke
        fillColor: Core.Theme.transparent
        capStyle: ShapePath.RoundCap

        PathAngleArc {
          centerX: gauge.width / 2
          centerY: gauge.width / 2
          radiusX: (gauge.width - gauge._stroke) / 2
          radiusY: radiusX
          startAngle: 135
          sweepAngle: 270 * Core.Utils.clamp(gauge.temperature / 100, 0, 1)
        }
      }
    }

    ColumnLayout {
      anchors.horizontalCenter: parent.horizontalCenter
      y: gauge.width / 2 - height / 2
      spacing: 0

      Components.Text {
        Layout.alignment: Qt.AlignHCenter
        text: `${Math.round(gauge.temperature)}°`
        size: Core.Style.px(22)
        weight: Core.Style.weightBold
      }

      Components.Text {
        Layout.alignment: Qt.AlignHCenter
        text: gauge.label
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }
    }
  }
}
