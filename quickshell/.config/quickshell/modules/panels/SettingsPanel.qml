pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* SettingsPanel - the shell's settings, a tab at a time
*
* Every control writes through Config, which owns the defaults. Scale is a few
* fixed steps rather than a slider: it drives panelWidth, the padding and every
* font, so a drag would resize the panel under the pointer.
*/
Components.SlidingPanel {
  id: root

  panelId: "settings"

  headerIcon: "settings"
  headerIconColor: Core.Theme.accent
  headerTitle: "Settings"
  headerSubtitle: `${root.themeLabel(Core.Theme.name)} · ${Math.round(Config.Config.uiScale * 100)}%`

  readonly property var tabs: ["look", "bar", "display", "system"]
  property string tab: "look"

  readonly property var scales: [0.9, 1.0, 1.1, 1.25, 1.5]

  // The bar's widgets, left to right. For each flag: what its tile says, its
  // icon, and when a widget that is on still stays hidden, which matches a
  // condition in modules/bar/Bar.qml.
  readonly property var barWidgets: ({
      barShowLauncher: ["Launcher", "apps", ""],
      barShowWindowTitle: ["Title", "window", ""],
      barShowClock: ["Clock", "clock", ""],
      barShowTray: ["Tray", "grid", "when it holds an icon"],
      barShowKeyboardLayout: ["Layout", "keyboard", "unless the first layout is active"],
      barShowUpdates: ["Updates", "refresh", "when updates wait"],
      barShowIdleInhibitor: ["Stay awake", "eye", "while it is on"],
      barShowVolume: ["Volume", "volume", ""],
      barShowMicrophone: ["Microphone", "microphone", "while an app records"],
      barShowMedia: ["Media", "music", "while something plays"],
      barShowNetwork: ["Network", "wifi", ""],
      barShowBluetooth: ["Bluetooth", "bluetooth", ""],
      barShowSystemStats: ["System", "cpu", ""],
      barShowBattery: ["Battery", "battery", "on battery or charging"],
      barShowNotification: ["Bell", "bell", ""]
    })
  readonly property var barKeys: Object.keys(root.barWidgets)
  readonly property int hiddenCount: root.barKeys.filter(key => !Config.Config.flag(key)).length

  // What the pointer is on, for the lines that read it out: a theme's name, a widget's flag.
  property string hoverTheme: ""
  property string hoverWidget: ""

  function themeLabel(name) {
    return name.split("-").map(word => word.charAt(0).toUpperCase() + word.slice(1)).join(" ");
  }

  // "20:00" as the clock writes it: "8:00 PM".
  function clock(time) {
    const parts = time.split(":");
    return Qt.formatTime(new Date(2000, 0, 1, parts[0], parts[1]), "h:mm AP");
  }

  onKeyPressed: event => {
    const step = event.key === Qt.Key_Right ? 1 : event.key === Qt.Key_Left ? -1 : 0;
    if (step === 0)
      return;
    root.tab = root.tabs[(root.tabs.indexOf(root.tab) + step + root.tabs.length) % root.tabs.length];
    event.accepted = true;
  }

  pinned: Components.Segmented {
    Layout.fillWidth: true
    choices: root.tabs.map(tab => ({
          value: tab,
          label: tab.charAt(0).toUpperCase() + tab.slice(1)
        }))
    current: root.tab
    onChosen: value => root.tab = value
  }

  // === Look ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: root.tab === "look"
    spacing: Core.Style.spaceS

    Heading {
      text: "Theme"
      value: root.themeLabel(root.hoverTheme !== "" ? root.hoverTheme : Core.Theme.name)
    }

    GridLayout {
      Layout.fillWidth: true
      columns: 5
      uniformCellWidths: true
      columnSpacing: Core.Style.spaceXS
      rowSpacing: Core.Style.spaceXS

      Repeater {
        model: Core.Themes.names

        delegate: Rectangle {
          id: swatch

          required property string modelData

          readonly property var colors: Core.Themes.get(swatch.modelData)
          readonly property bool current: Core.Theme.name === swatch.modelData

          Layout.fillWidth: true
          implicitHeight: Core.Style.px(40)
          radius: Core.Style.radiusM
          color: swatch.colors.bg
          border.width: swatch.current ? Core.Style.borderThin * 2 : Core.Style.borderThin
          border.color: swatch.current ? swatch.colors.accent : swatchHover.hovered ? Core.Theme.textMuted : Core.Theme.surfaceHover

          Row {
            anchors.centerIn: parent
            spacing: Core.Style.spaceXS

            Components.Text {
              text: "Aa"
              weight: Core.Style.weightBold
              color: swatch.colors.text
            }

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: Core.Style.px(7)
              height: width
              radius: width / 2
              color: swatch.colors.accent
            }
          }

          // The next swatch's entry comes before this one's exit.
          HoverHandler {
            id: swatchHover

            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: {
              if (hovered)
                root.hoverTheme = swatch.modelData;
              else if (root.hoverTheme === swatch.modelData)
                root.hoverTheme = "";
            }
          }

          TapHandler {
            onTapped: Config.Config.setTheme(swatch.modelData)
          }
        }
      }
    }

    Heading {
      text: "Scale"
    }

    Components.Segmented {
      Layout.fillWidth: true
      choices: root.scales.map(scale => ({
            value: scale,
            label: `${Math.round(scale * 100)}%`
          }))
      current: Config.Config.uiScale
      onChosen: value => Config.Config.setUiScale(value)
    }

    GridLayout {
      Layout.fillWidth: true
      Layout.topMargin: Core.Style.spaceXS
      columns: 2
      uniformCellWidths: true
      columnSpacing: Core.Style.spaceS

      Components.QuickToggle {
        Layout.fillWidth: true
        icon: "play"
        label: "Animations"
        active: Config.Config.animationsEnabled
        onToggled: Config.Config.setFlag("animationsEnabled", !active)
      }

      Components.QuickToggle {
        Layout.fillWidth: true
        icon: "layers"
        label: "Shadows"
        active: Config.Config.shadowsEnabled
        onToggled: Config.Config.setFlag("shadowsEnabled", !active)
      }
    }

    Heading {
      text: "Wallpaper change"
    }

    Components.Segmented {
      Layout.fillWidth: true
      choices: ["none", "fade", "wipe", "wave", "grow", "random"].map(type => ({
            value: type,
            label: type.charAt(0).toUpperCase() + type.slice(1)
          }))
      current: Config.Config.wallpaperTransition
      onChosen: value => Config.Config.setWallpaperTransition(value)
    }
  }

  // === Bar ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: root.tab === "bar"
    spacing: Core.Style.spaceS

    Heading {
      text: "Position"
    }

    Components.Segmented {
      Layout.fillWidth: true
      choices: [
        {
          value: "top",
          label: "Top"
        },
        {
          value: "bottom",
          label: "Bottom"
        }
      ]
      current: Config.Config.barPosition
      onChosen: value => Config.Config.setBarPosition(value)
    }

    Heading {
      text: "Widgets, in bar order"
      value: root.hiddenCount > 0 ? `${root.hiddenCount} hidden` : "all on"
    }

    GridLayout {
      Layout.fillWidth: true
      columns: 3
      uniformCellWidths: true
      columnSpacing: Core.Style.spaceXS
      rowSpacing: Core.Style.spaceXS

      Repeater {
        model: root.barKeys

        delegate: Components.Card {
          id: widgetTile

          required property string modelData

          readonly property var about: root.barWidgets[widgetTile.modelData]
          readonly property bool on: Config.Config.flag(widgetTile.modelData)

          Layout.fillWidth: true
          implicitHeight: Core.Style.px(34)
          radius: Core.Style.radiusM
          interactive: true
          backgroundColor: widgetTile.on ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint) : Core.Theme.transparent
          borderColor: Core.Theme.surface
          borderWidth: widgetTile.on ? 0 : Core.Style.borderThin
          hoverColor: widgetTile.on ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : Core.Theme.surface
          activeColor: widgetTile.on ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong + Core.Style.opacityHover) : Core.Theme.surfaceActive

          onClicked: Config.Config.setFlag(widgetTile.modelData, !widgetTile.on)

          // The next tile's entry comes before this one's exit.
          onHoveredChanged: {
            if (widgetTile.hovered)
              root.hoverWidget = widgetTile.modelData;
            else if (root.hoverWidget === widgetTile.modelData)
              root.hoverWidget = "";
          }

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Core.Style.spaceS
            anchors.rightMargin: Core.Style.spaceXS
            spacing: Core.Style.spaceXS

            Components.Icon {
              icon: widgetTile.about[1]
              size: Core.Style.fontL
              color: widgetTile.on ? Core.Theme.accent : Core.Theme.textMuted
            }

            Components.Text {
              Layout.fillWidth: true
              text: widgetTile.about[0]
              size: Core.Style.fontS
              color: widgetTile.on ? Core.Theme.text : Core.Theme.textMuted
            }
          }
        }
      }
    }

    // What the tile under the pointer does to the bar.
    Heading {
      id: widgetLine

      readonly property var about: root.barWidgets[root.hoverWidget] ?? null

      text: widgetLine.about ? widgetLine.about[0] : "A click hides or shows a widget"
      value: {
        if (!widgetLine.about)
          return "";
        if (!Config.Config.flag(root.hoverWidget))
          return "hidden";
        return widgetLine.about[2] !== "" ? `shows ${widgetLine.about[2]}` : "always shows";
      }
    }

    GridLayout {
      Layout.fillWidth: true
      Layout.topMargin: Core.Style.spaceXS
      columns: 2
      uniformCellWidths: true
      columnSpacing: Core.Style.spaceS

      Components.QuickToggle {
        Layout.fillWidth: true
        icon: "clock"
        label: "Clock"
        subtitle: "Show seconds"
        active: Config.Config.barClockShowSeconds
        onToggled: Config.Config.setFlag("barClockShowSeconds", !active)
      }

      Components.QuickToggle {
        Layout.fillWidth: true
        icon: "window"
        label: "Workspaces"
        subtitle: "Show empty ones"
        active: Config.Config.workspaceShowEmpty
        onToggled: Config.Config.setFlag("workspaceShowEmpty", !active)
      }
    }
  }

  // === Display ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: root.tab === "display"
    spacing: Core.Style.spaceS

    Heading {
      text: "Night light"
      value: {
        const light = Services.NightLight;
        if (!light.available)
          return "hyprsunset is not running";
        if (light.enabled && light.suspended)
          return "held off by game mode";
        return light.enabled ? "on now" : light.scheduled ? `on from ${root.clock(Config.Config.nightLightStart)}` : "off";
      }
    }

    GridLayout {
      Layout.fillWidth: true
      enabled: Services.NightLight.available
      columns: 2
      uniformCellWidths: true
      columnSpacing: Core.Style.spaceS

      Components.QuickToggle {
        Layout.fillWidth: true
        icon: "moon"
        label: "Night light"
        active: Services.NightLight.enabled
        onToggled: Services.NightLight.setEnabled(!active)
      }

      Components.QuickToggle {
        Layout.fillWidth: true
        icon: "calendar"
        label: "On a schedule"
        active: Services.NightLight.scheduled
        onToggled: Services.NightLight.setSchedule(!active)
      }
    }

    // Warmer to the right, so the bar fills as the screen goes orange.
    Components.BarSlider {
      Layout.fillWidth: true
      enabled: Services.NightLight.available
      icon: "thermometer"
      label: "Warmth"
      tint: Core.Theme.warning
      minValue: Services.NightLight.temperatureMin
      maxValue: Services.NightLight.temperatureMax
      value: Services.NightLight.temperatureMin + Services.NightLight.temperatureMax - Services.NightLight.temperature
      valueText: `${Services.NightLight.temperature} K`
      onValueUpdated: newValue => Services.NightLight.setTemperature(Math.round((Services.NightLight.temperatureMin + Services.NightLight.temperatureMax - newValue) / 100) * 100)
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceS

      TimeStepper {
        label: "From"
        time: Config.Config.nightLightStart
        onStepped: time => Config.Config.setNightLightHours(time, Config.Config.nightLightEnd)
      }

      TimeStepper {
        label: "Until"
        time: Config.Config.nightLightEnd
        onStepped: time => Config.Config.setNightLightHours(Config.Config.nightLightStart, time)
      }
    }

    Heading {
      text: "Screen"
    }

    GridLayout {
      Layout.fillWidth: true
      columns: 2
      uniformCellWidths: true
      columnSpacing: Core.Style.spaceS

      Components.QuickToggle {
        Layout.fillWidth: true
        icon: "volume"
        label: "Volume pop-up"
        subtitle: "And brightness"
        active: Config.Config.osdEnabled
        onToggled: Config.Config.setFlag("osdEnabled", !active)
      }

      Components.QuickToggle {
        Layout.fillWidth: true
        icon: "battery"
        label: `${Config.Config.batteryRefreshRate} Hz on battery`
        subtitle: "Lower refresh rate"
        active: Config.Config.lowRefreshOnBattery
        onToggled: Config.Config.setFlag("lowRefreshOnBattery", !active)
      }
    }
  }

  // === System ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: root.tab === "system"
    spacing: Core.Style.spaceS

    Heading {
      text: "Weather"
      valueColor: Services.Weather.problem !== "" ? Core.Theme.error : Core.Theme.textDim
      value: {
        const weather = Services.Weather;
        if (weather.city === "")
          return "off";
        if (weather.problem !== "")
          return weather.problem;
        return weather.ready ? `${Math.round(weather.temperature)}° and ${weather.describe(weather.code).toLowerCase()}` : "asking";
      }
    }

    Components.TextField {
      id: cityField

      Layout.fillWidth: true
      placeholder: "City name"
      text: Config.Config.weatherCity
      onAccepted: Services.Weather.setCity(cityField.text)
      onCancelled: cityField.text = Config.Config.weatherCity
    }

    Components.Text {
      Layout.fillWidth: true
      text: "Enter sends the name to open-meteo.com once, to find the place. Empty turns the weather off."
      size: Core.Style.fontXS
      color: Core.Theme.textMuted
      wrapMode: Text.Wrap
    }

    Heading {
      text: "Week starts"
    }

    Components.Segmented {
      Layout.fillWidth: true
      choices: [
        {
          value: 6,
          label: "Saturday"
        },
        {
          value: 0,
          label: "Sunday"
        },
        {
          value: 1,
          label: "Monday"
        }
      ]
      current: Config.Config.calendarWeekStart
      onChosen: value => Config.Config.setCalendarWeekStart(value)
    }

    Heading {
      text: "Network backend"
    }

    Components.Segmented {
      Layout.fillWidth: true
      choices: [
        {
          value: "native",
          label: "Native",
          tip: "Quickshell's own NetworkManager client"
        },
        {
          value: "nmcli",
          label: "nmcli",
          tip: "The nmcli program"
        }
      ]
      current: Config.Config.networkBackend
      onChosen: value => Config.Config.setNetworkBackend(value)
    }
  }

  // A small label over a control, with what the control stands at on the right.
  component Heading: RowLayout {
    id: heading

    property string text: ""
    property string value: ""
    property color valueColor: Core.Theme.textDim

    Layout.fillWidth: true
    Layout.topMargin: Core.Style.spaceXS
    spacing: Core.Style.spaceS

    Components.Text {
      Layout.fillWidth: true
      text: heading.text
      size: Core.Style.fontS
      color: Core.Theme.textDim
    }

    Components.Text {
      text: heading.value
      size: Core.Style.fontS
      color: heading.valueColor
    }
  }

  // A time of day as "HH:mm", moved half an hour at a click.
  component TimeStepper: Rectangle {
    id: stepper

    property string label: ""
    property string time: "00:00"

    signal stepped(string time)

    function shift(minutes) {
      const parts = stepper.time.split(":");
      const minute = ((Number(parts[0]) * 60 + Number(parts[1]) + minutes) % 1440 + 1440) % 1440;
      stepper.stepped(`${String(Math.floor(minute / 60)).padStart(2, "0")}:${String(minute % 60).padStart(2, "0")}`);
    }

    Layout.fillWidth: true
    implicitHeight: Core.Style.px(34)
    radius: Core.Style.radiusM
    color: Core.Theme.cardBg

    RowLayout {
      anchors.fill: parent
      spacing: 0

      Components.Button {
        icon: "chevron-left"
        iconSize: Core.Style.fontS
        iconColor: Core.Theme.textDim
        tooltipText: "Half an hour earlier"
        onClicked: stepper.shift(-30)
      }

      Components.Text {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: `${stepper.label} ${root.clock(stepper.time)}`
        size: Core.Style.fontS
      }

      Components.Button {
        icon: "chevron-right"
        iconSize: Core.Style.fontS
        iconColor: Core.Theme.textDim
        tooltipText: "Half an hour later"
        onClicked: stepper.shift(30)
      }
    }
  }
}
