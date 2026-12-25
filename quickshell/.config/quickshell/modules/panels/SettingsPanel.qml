pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* SettingsPanel - the shell's settings in a window of their own, wallpaper and themes too
*
* `entries` holds every setting. A section shows its own; what is typed in the box shows the
* ones it fits from all sections. Only what shows is built.
*
* Every control writes through Config, which owns the defaults.
*/
PanelWindow {
  id: root

  // The one of its two ids that opened it: "wallpaper" starts on that section.
  property string panelId: ""
  readonly property bool isOpen: Services.Panels.isOpen(root.panelId, Services.Panels.targetScreen)

  property string section: "look"
  readonly property string query: search.text.trim().toLowerCase()

  readonly property var sections: ({
      look: ["Look", "palette"],
      wallpaper: ["Wallpaper", "image"],
      bar: ["Bar", "layers"],
      display: ["Display", "monitor"],
      notifications: ["Notifications", "bell"],
      calendar: ["Weather and calendar", "cloud-sun"],
      network: ["Network", "network"]
    })

  // Each setting: its section, its name, more words to find it by, and its control. A list
  // is the choices of the setting with that key in Config, as value, label and tooltip; no
  // control is a switch for it. One without a name brings its own heading and takes the
  // whole width.
  readonly property var entries: ({
      theme: ["look", "", "theme colours colors palette dark light", themes],
      uiScale: ["look", "Size", "text font scale zoom bigger smaller", [0.9, 1.0, 1.1, 1.25, 1.5].map(scale => [scale, `${Math.round(scale * 100)}%`])],
      corners: ["look", "Corners", "round square windows", [["square", "Square"], ["soft", "Soft"], ["rounded", "Rounded"]]],
      motion: ["look", "Motion", "animations effects move speed", [["none", "None"], ["less", "Less"], ["full", "Full"]]],
      shadowsEnabled: ["look", "Shadows", ""],
      wallpaperMode: ["wallpaper", "Change it", "picture background keep hour shuffle theme", wallpaperMode],
      wallpaperTransition: ["wallpaper", "How it changes", "picture background transition animation", ["none", "fade", "wipe", "wave", "grow", "random"].map(type => [type, type.charAt(0).toUpperCase() + type.slice(1)])],
      pictures: ["wallpaper", "", "pictures background photo folder", pictures],
      barPosition: ["bar", "Position", "top bottom", [["top", "Top"], ["bottom", "Bottom"]]],
      widgets: ["bar", "", "widgets icons hide show clock tray battery volume", widgets],
      barClockShowSeconds: ["bar", "Seconds on the clock", "time"],
      workspaceShowEmpty: ["bar", "Empty workspaces", "show"],
      osdEnabled: ["bar", "Volume and brightness as they change", "level pop-up osd"],
      nightLight: ["display", "Night light", "warm orange blue screen"],
      nightLightTemperature: ["display", "Warmth", "night light temperature orange", warmth],
      nightLightAuto: ["display", "Night light on a schedule", "time hours evening"],
      nightLightHours: ["display", "From and until", "night light schedule time hours", hours],
      lowRefreshOnBattery: ["display", `${Config.Config.batteryRefreshRate} Hz on battery`, "refresh rate power screen"],
      doNotDisturb: ["notifications", "Do not disturb", "quiet pop-ups messages", quiet],
      gameHoldPopups: ["notifications", "Hold pop-ups while playing", "games quiet messages"],
      weatherCity: ["calendar", "City", "weather place temperature", city],
      calendarWeekStart: ["calendar", "Week starts", "first day calendar", [[6, "Saturday"], [0, "Sunday"], [1, "Monday"]]],
      networkBackend: ["network", "Network backend", "wi-fi wifi nmcli native", [["native", "Native", "Quickshell's own NetworkManager client"], ["nmcli", "nmcli", "The nmcli program"]]]
    })

  readonly property var shownEntries: Object.keys(root.entries).filter(id => {
    const [section, name, words] = root.entries[id];
    if (id === "nightLightHours" && !Services.NightLight.scheduled)
      return false;
    if (root.query === "")
      return section === root.section;
    const text = `${root.sections[section][0]} ${name} ${words}`.toLowerCase();
    return root.query.split(/\s+/).every(word => text.includes(word));
  })

  // How a setting stands, beside its name.
  function standing(id) {
    const light = Services.NightLight, weather = Services.Weather;
    switch (id) {
    case "nightLight":
      if (!light.available)
        return "hyprsunset is not running";
      if (light.enabled && light.suspended)
        return "held off by game mode";
      return !light.enabled && light.scheduled ? `on from ${root.clock(Config.Config.nightLightStart)}` : "";
    case "wallpaperMode":
      if (Services.Wallpaper.byTheme && Services.Wallpaper.ofTheme(Core.Theme.name) === "")
        return `pick one for ${Core.Themes.label(Core.Theme.name)}`;
      if (!Services.Wallpaper.shuffling)
        return "";
      // The clock ticks once a minute, so right after a change this would read 61.
      const minutes = Math.min(60, Math.ceil((Services.Wallpaper.nextAt - Services.Time.now) / 60000));
      return minutes > 1 ? `a new one in ${minutes} min` : "a new one in a minute";
    case "weatherCity":
      if (weather.city === "")
        return "off";
      return weather.problem || (weather.ready ? `${Math.round(weather.temperature)}° and ${weather.describe(weather.code).toLowerCase()}` : "asking");
    }
    return "";
  }

  // "20:00" as the clock writes it: "8:00 PM".
  function clock(time) {
    const parts = time.split(":");
    return Qt.formatTime(new Date(2000, 0, 1, parts[0], parts[1]), "h:mm AP");
  }

  function step(by) {
    const names = Object.keys(root.sections);
    root.section = names[(names.indexOf(root.section) + by + names.length) % names.length];
  }

  // === Window ===
  // Transparent room around the surface for its shadow.
  readonly property int inset: Math.max(Core.Style.spaceS, Core.Style.elevationRoom(3))

  // From 0, clear and a little smaller, to 1.
  property real shown: 0

  Behavior on shown {
    Components.AnimNormal {}
  }

  Component.onCompleted: {
    root.panelId = Services.Panels.rootPanel;
    if (root.panelId === "wallpaper")
      root.section = "wallpaper";
    Qt.callLater(root._show);
    search.forceActiveFocus();
  }

  // A tick later: the window is made open, and would have nothing to grow from.
  function _show() {
    root.shown = root.isOpen ? 1 : 0;
  }

  onIsOpenChanged: Qt.callLater(root._show)

  screen: Services.Panels.targetScreen
  visible: root.isOpen || root.shown > 0
  color: Core.Theme.transparent

  onVisibleChanged: {
    if (visible)
      return;
    const id = root.panelId;
    Qt.callLater(() => Services.Panels.release(id));
  }

  implicitWidth: Math.min(Core.Style.px(1040), (root.screen?.width ?? 1920) - Core.Style.spaceXL * 2) + root.inset * 2
  implicitHeight: Math.min(Core.Style.px(700), (root.screen?.height ?? 1200) - Core.Style.barHeight * 2 - Core.Style.spaceXL) + root.inset * 2

  mask: Region {
    item: frame
  }

  WlrLayershell.namespace: "quickshell-settings-panel"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.exclusionMode: ExclusionMode.Ignore
  WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  Components.Elevation {
    surface: frame
    level: 3
    radius: frame.radius
    opacity: frame.opacity
  }

  Rectangle {
    id: frame

    anchors.fill: parent
    anchors.margins: root.inset
    opacity: Math.min(1, root.shown * 1.8)
    scale: 0.94 + 0.06 * root.shown
    radius: Core.Style.radiusL
    color: Core.Theme.panelBg
    border.color: Core.Theme.surfaceHover
    border.width: Core.Style.borderThin

    // For Panels.dismiss(): a click on the window is not a click away from it.
    HoverHandler {
      onHoveredChanged: Services.Panels.pointerOverPanel = hovered
    }

    Keys.onEscapePressed: Services.Panels.close()

    MouseArea {
      anchors.fill: parent
      onClicked: search.forceActiveFocus()
    }

    // === Sections ===
    Rectangle {
      id: side

      x: Core.Style.borderThin
      y: Core.Style.borderThin
      width: Core.Style.px(230)
      height: parent.height - Core.Style.borderThin * 2
      topLeftRadius: frame.radius - Core.Style.borderThin
      bottomLeftRadius: topLeftRadius
      color: Core.Theme.alpha(Core.Theme.bgDark, 0.75)

      ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Core.Style.spaceL
        spacing: Core.Style.spaceXS

        Item {
          Layout.fillWidth: true
          Layout.bottomMargin: Core.Style.spaceM
          implicitHeight: Core.Style.controlHeightS

          // The keys the box leaves alone.
          Keys.onPressed: event => {
            const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
            if (event.key === Qt.Key_Up && root.query === "")
              root.step(-1);
            else if (event.key === Qt.Key_Down && root.query === "")
              root.step(1);
            else if (event.key === Qt.Key_Down || enter)
              root.enterList();
            else
              return;
            event.accepted = true;
          }

          Components.TextField {
            id: search

            anchors.fill: parent
            placeholder: "Find a setting"
            onAccepted: root.enterList()
            onCancelled: search.text !== "" ? search.clear() : Services.Panels.close()
          }
        }

        Repeater {
          model: Object.keys(root.sections)

          delegate: Components.Card {
            id: tab

            required property string modelData

            readonly property bool current: root.query === "" && root.section === tab.modelData

            Layout.fillWidth: true
            implicitHeight: Core.Style.controlHeightM
            radius: Core.Style.radiusM
            interactive: true
            backgroundColor: tab.current ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint) : Core.Theme.transparent
            hoverColor: tab.current ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : Core.Theme.surface
            onClicked: {
              search.clear();
              root.section = tab.modelData;
            }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Core.Style.spaceM
              anchors.rightMargin: Core.Style.spaceS
              spacing: Core.Style.spaceM

              Components.Icon {
                icon: root.sections[tab.modelData][1]
                size: Core.Style.iconSize
                color: tab.current ? Core.Theme.accent : Core.Theme.textDim
              }

              Components.Text {
                Layout.fillWidth: true
                text: root.sections[tab.modelData][0]
                weight: tab.current ? Core.Style.weightBold : Core.Style.weightMedium
                color: tab.current ? Core.Theme.text : Core.Theme.textDim
              }
            }
          }
        }
      }
    }

    // === The settings ===
    RowLayout {
      id: heading

      anchors.left: side.right
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.leftMargin: Core.Style.spaceXL
      anchors.rightMargin: Core.Style.spaceL
      anchors.topMargin: Core.Style.spaceL

      Components.Text {
        Layout.fillWidth: true
        text: root.query === "" ? root.sections[root.section][0] : root.shownEntries.length > 0 ? "Found" : "Nothing found"
        size: Core.Style.fontXL
        weight: Core.Style.weightBold
      }

      Components.Button {
        icon: "close"
        iconColor: Core.Theme.textDim
        tooltipText: "Close"
        onClicked: Services.Panels.close()
      }
    }

    Components.ScrollArea {
      id: scroll

      readonly property int room: frame.width - side.width - Core.Style.spaceXL * 2

      anchors.left: side.right
      anchors.right: parent.right
      anchors.top: heading.bottom
      anchors.bottom: parent.bottom
      anchors.topMargin: Core.Style.spaceS
      anchors.bottomMargin: Core.Style.borderThin
      contentWidth: width
      contentHeight: list.implicitHeight + Core.Style.spaceXL + Core.Style.spaceXS

      ColumnLayout {
        id: list

        x: Core.Style.spaceXL
        // Room for a focus ring.
        y: Core.Style.spaceXS
        width: scroll.room
        spacing: Core.Style.spaceS

        Repeater {
          model: ScriptModel {
            values: root.shownEntries
          }

          delegate: Entry {}
        }
      }
    }
  }

  // Into the first control that shows.
  function enterList() {
    list.children[0]?.nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason);
  }

  onSectionChanged: scroll.contentY = 0
  onQueryChanged: scroll.contentY = 0

  component Entry: ColumnLayout {
    id: entry

    required property string modelData

    readonly property var about: root.entries[entry.modelData]
    readonly property string name: entry.about[1]
    readonly property var control: entry.about[3]
    readonly property bool isSwitch: entry.control === undefined
    readonly property string standing: root.standing(entry.modelData)

    Layout.fillWidth: true
    enabled: !entry.modelData.startsWith("nightLight") || Services.NightLight.available
    spacing: Core.Style.spaceXS

    Loader {
      Layout.fillWidth: true
      Layout.bottomMargin: Core.Style.spaceS
      visible: entry.name === ""
      active: visible
      sourceComponent: entry.name === "" ? entry.control : null
    }

    Components.Card {
      Layout.fillWidth: true
      visible: entry.name !== ""
      implicitHeight: Core.Style.px(50)
      radius: Core.Style.radiusM
      interactive: entry.isSwitch
      hoverColor: entry.isSwitch ? Core.Theme.surface : backgroundColor
      onClicked: Config.Settings.set(entry.modelData, !Config.Config[entry.modelData])

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Core.Style.spaceL
        anchors.rightMargin: entry.isSwitch ? Core.Style.spaceL : Core.Style.px(4)
        spacing: Core.Style.spaceM

        Components.Text {
          text: entry.name
        }

        Components.Text {
          Layout.fillWidth: true
          text: entry.standing || (root.query !== "" ? root.sections[entry.about[0]][0] : "")
          size: Core.Style.fontS
          color: Core.Theme.textDim
        }

        Loader {
          active: entry.name !== ""
          sourceComponent: entry.isSwitch ? toggle : Array.isArray(entry.control) ? choice : entry.control
        }
      }
    }

    Components.Text {
      Layout.fillWidth: true
      Layout.leftMargin: Core.Style.spaceL
      visible: entry.modelData === "weatherCity"
      text: "Enter sends the name to open-meteo.com once, to find the place. Empty turns the weather off."
      size: Core.Style.fontXS
      color: Core.Theme.textMuted
      wrapMode: Text.Wrap
    }

    Component {
      id: toggle

      Components.Toggle {
        // The row is the Tab stop.
        activeFocusOnTab: false
        checked: Config.Config[entry.modelData]
        onToggled: on => Config.Settings.set(entry.modelData, on)
      }
    }

    Component {
      id: choice

      Components.Segmented {
        // As wide as its longest label needs, since all parts are equal.
        implicitWidth: entry.control.length * Core.Style.px(28 + 8 * Math.max(...entry.control.map(option => option[1].length)))
        color: Core.Theme.transparent
        choices: entry.control.map(option => ({
              value: option[0],
              label: option[1],
              tip: option[2]
            }))
        current: Config.Config[entry.modelData]
        onChosen: value => Config.Settings.set(entry.modelData, value)
      }
    }
  }

  // === Controls of one setting ===
  Component {
    id: themes

    ThemeGrid {}
  }

  Component {
    id: widgets

    BarWidgetGrid {}
  }

  Component {
    id: pictures

    WallpaperGrid {
      room: scroll.room
      screen: root.screen
      Component.onCompleted: {
        if (root.panelId === "wallpaper" && root.query === "")
          Qt.callLater(focusGrid);
      }
    }
  }

  Component {
    id: wallpaperMode

    Components.Segmented {
      implicitWidth: Core.Style.px(400)
      color: Core.Theme.transparent
      choices: [
        {
          value: "keep",
          label: "Keep this one"
        },
        {
          value: "hour",
          label: "Every hour"
        },
        {
          value: "theme",
          label: "With the theme",
          tip: "The picture last chosen under each theme comes back with it"
        }
      ]
      current: Services.Wallpaper.shuffling ? "hour" : Services.Wallpaper.byTheme ? "theme" : "keep"
      onChosen: value => ({
            keep: Services.Wallpaper.keep,
            hour: Services.Wallpaper.shuffle,
            theme: Services.Wallpaper.followTheme
          })[value]()
    }
  }

  // Warmer to the right, so the bar fills as the screen goes orange.
  Component {
    id: warmth

    Components.BarSlider {
      implicitWidth: Core.Style.px(320)
      icon: "thermometer"
      tint: Core.Theme.warning
      minValue: Services.NightLight.temperatureMin
      maxValue: Services.NightLight.temperatureMax
      step: 200
      value: Services.NightLight.temperatureMin + Services.NightLight.temperatureMax - Services.NightLight.temperature
      valueText: `${Services.NightLight.temperature} K`
      onValueUpdated: newValue => Services.NightLight.setTemperature(Math.round((Services.NightLight.temperatureMin + Services.NightLight.temperatureMax - newValue) / 100) * 100)
    }
  }

  Component {
    id: hours

    RowLayout {
      spacing: Core.Style.spaceS

      TimeStepper {
        time: Config.Config.nightLightStart
        onStepped: time => Config.Settings.set("nightLightStart", time)
      }

      TimeStepper {
        time: Config.Config.nightLightEnd
        onStepped: time => Config.Settings.set("nightLightEnd", time)
      }
    }
  }

  Component {
    id: quiet

    Components.Toggle {
      Layout.rightMargin: Core.Style.spaceM
      checked: Config.Config.doNotDisturb
      onToggled: on => Config.Config.setDoNotDisturb(on)
    }
  }

  Component {
    id: city

    Components.TextField {
      id: cityField

      implicitWidth: Core.Style.px(320)
      implicitHeight: Core.Style.controlHeightS
      placeholder: "City name"
      text: Config.Config.weatherCity
      onAccepted: Services.Weather.setCity(cityField.text)
      onCancelled: cityField.text = Config.Config.weatherCity
    }
  }

  // A time of day as "HH:mm", moved half an hour at a click.
  component TimeStepper: Rectangle {
    id: stepper

    property string time: "00:00"

    signal stepped(string time)

    function shift(minutes) {
      const parts = stepper.time.split(":");
      const minute = ((Number(parts[0]) * 60 + Number(parts[1]) + minutes) % 1440 + 1440) % 1440;
      stepper.stepped(`${String(Math.floor(minute / 60)).padStart(2, "0")}:${String(minute % 60).padStart(2, "0")}`);
    }

    implicitWidth: Core.Style.px(156)
    implicitHeight: Core.Style.controlHeightS
    radius: Core.Style.radiusS
    color: Core.Theme.alpha(Core.Theme.bg, 0.5)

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
        text: root.clock(stepper.time)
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
