pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* LauncherPanel - one box that finds and starts things
*
* Text finds apps, open windows, commands and themes, and works out sums. ">"
* lists the commands of Hyprland's palette alone, ":" emoji and ";" the clipboard
* history, which shows up nowhere else: it can hold passwords. "remind 10 call
* Ahmed" sets a reminder. Panels.argument is what the box starts with.
*/
PanelWindow {
  id: root

  readonly property bool isOpen: Services.Panels.isOpen("launcher", Services.Panels.targetScreen)
  readonly property int rowHeight: Core.Style.px(46)
  readonly property int rows: 8

  // Follows isOpen from the window's first frame on: before that nobody would see it fade in.
  property bool revealed: false
  // A pick that needs the keyboard or the screen without the launcher: it runs once that is gone.
  property var after: null
  property int fadeDuration: 0

  readonly property string mode: [">", ":", ";"].includes(input.text.charAt(0)) ? input.text.charAt(0) : ""
  readonly property alias inputText: input.text
  readonly property string query: input.text.slice(root.mode.length).trim().toLowerCase()

  // === What there is to find ===

  // desktop id → launches
  readonly property var counts: {
    const counts = {};
    for (const line of launches.text().split("\n")) {
      const at = line.lastIndexOf("|");
      if (at > 0)
        counts[line.slice(0, at)] = Number(line.slice(at + 1));
    }
    return counts;
  }

  readonly property var apps: DesktopEntries.applications.values.map(entry => root.item("app", entry.name, [entry.genericName, entry.comment].find(text => text && text !== entry.name) ?? "", [entry.genericName, entry.comment, entry.id, ...entry.keywords].join(" "), {
      icon: entry.icon,
      entry: entry,
      count: root.counts[entry.id] ?? 0
    })).sort((a, b) => b.count - a.count || a.lower.localeCompare(b.lower))

  // The windows, commands and themes. Read when something is typed, which keeps opening
  // quick, and once: a title that changes later would rebuild the list under the selection.
  property var others: []

  onInputTextChanged: {
    if (["", ">"].includes(root.mode) && input.text !== "" && root.others.length === 0)
      root.others = [...root.windows(), ...root.commands(), ...root.themes()];
  }

  property var emoji: []
  property var clips: []

  function windows() {
    return Hyprland.toplevels.values.filter(window => window.title !== "" && window.workspace?.id > 0).map(window => {
      const id = window.wayland?.appId ?? "";
      const app = DesktopEntries.heuristicLookup(id);
      return root.item("window", window.title, `${app?.name ?? id}, open on workspace ${window.workspace.id}`, `${app?.name ?? ""} ${id}`, {
        icon: app?.icon || id,
        address: window.address
      });
    });
  }

  // One line per bind and keyless command, "name<tab>keys", in the order the config's run() counts them.
  function commands() {
    return paletteFile.text().split("\n").map((line, index) => {
      const [name, keys = ""] = line.split("\t");
      const last = keys.split(" + ").pop();
      // Ten binds are "Go to workspace" and four "Move focus": the key tells them apart.
      const which = /^(\d|left|right|up|down)$/.test(last) ? ` ${last === "0" ? 10 : last}` : "";
      return root.item("command", name + which, "Command", "", {
        glyph: root.glyphs.find(([pattern]) => pattern.test(name))?.[1] ?? "chevron-right",
        keys: keys.split(" + ").map(key => key.replace(/^XF86/, "").replace(/^[A-Z]{2,}$/, word => word.charAt(0) + word.slice(1).toLowerCase())).join("+"),
        index: index
      });
    }).filter(command => command.name !== "");
  }

  // The first pattern a command's name matches gives its icon.
  readonly property var glyphs: Object.entries({
    camera: /screenshot|text in a region/i,
    video: /record|picture-in/i,
    bell: /notif|disturb|reminder/i,
    copy: /clipboard/i,
    volume: /volume|audio|mute/i,
    music: /play|track|seek|media/i,
    "brightness-high": /brightness|night/i,
    image: /wallpaper/i,
    window: /window|group|focus|floating|split|layout|fullscreen|maximize/i,
    grid: /workspace|scratchpad/i,
    lock: /lock/i,
    power: /power|restart/i,
    keyboard: /keyboard|emoji/i,
    settings: /settings/i
  }).map(([glyph, pattern]) => [pattern, glyph])

  function themes() {
    return Core.Themes.names.map(name => root.item("theme", Core.Themes.label(name), name === Core.Theme.name ? "Theme, in use now" : Core.Themes.get(name).dark ? "Theme" : "Theme, light", "theme", {
        glyph: "palette",
        theme: name
      }));
  }

  function item(kind, name, detail, more, rest) {
    return Object.assign({
      kind: kind,
      name: name,
      detail: detail,
      lower: name.toLowerCase(),
      words: root.words(name),
      more: root.words(more)
    }, rest);
  }

  function words(text) {
    return text.toLowerCase().split(/[^\p{L}\p{N}+]+/u);
  }

  // === Finding ===

  readonly property var results: {
    const parts = root.query.split(/\s+/);
    if (root.mode === ";")
      return root.clips.filter(clip => parts.every(part => clip.lower.includes(part)));
    if (root.mode === ":")
      return root.query === "" ? root.emoji : root.find(root.emoji, parts);
    if (root.mode === ">") {
      const commands = root.others.filter(item => ["command", "theme"].includes(item.kind));
      return root.query === "" ? commands : root.find(commands, parts);
    }
    if (/^remind\s/i.test(input.text))
      return [root.reminder(input.text)];
    if (root.query === "")
      return root.apps;
    return root.sum(root.query).concat(root.find(root.apps.concat(root.others), parts));
  }

  // What matches equally well keeps its order, apps by their launches first. The place
  // decides it by hand: this engine's sort shuffles equals.
  function find(items, parts) {
    return items.map((item, place) => ({
          item: item,
          place: place,
          rank: Math.max(...parts.map(part => root.rank(item, part)))
        })).filter(hit => hit.rank < 6).sort((a, b) => a.rank - b.rank || a.place - b.place).map(hit => hit.item);
  }

  // How well an item matches, best first: its name is the text, starts with it, has a
  // word that does, holds it, a word of its description starts with it, or an app's
  // name holds the letters in order. 6 is no match.
  function rank(item, text) {
    if (item.lower === text)
      return 0;
    if (item.lower.startsWith(text))
      return 1;
    if (item.words.some(word => word.startsWith(text)))
      return 2;
    if (item.lower.includes(text))
      return 3;
    if (item.more.some(word => word.startsWith(text)))
      return 4;
    if (item.kind !== "app")
      return 6;
    let at = -1;
    for (const letter of text) {
      at = item.lower.indexOf(letter, at + 1);
      if (at < 0)
        return 6;
    }
    return 5;
  }

  // "249*1.15", "2^10" or "sqrt(2)/3" as a list of its one result, else an empty one.
  // Nothing but numbers, operators and these names reaches eval.
  function sum(text) {
    const names = "sqrt|sin|cos|tan|log10|log2|log|exp|abs|round|floor|ceil|pi";
    if (!/\d/.test(text) || !/[-+*\/%^(]/.test(text.slice(1)) || !new RegExp(`^(?:[\\d.,+\\-*/%^()\\s]|\\b(?:${names})(?![a-z]))+$`).test(text))
      return [];
    try {
      const value = eval(text.replace(/,/g, "").replace(/\^/g, "**").replace(new RegExp(`\\b(${names})(?![a-z0-9])`, "g"), name => name === "pi" ? "Math.PI" : `Math.${name}`));
      // Twelve digits hide what binary fractions leave behind: 249 * 1.15 is 286.34999999999997.
      const shown = String(Number(value.toPrecision(12)));
      return Number.isFinite(value) ? [root.item("sum", shown, "Enter copies the result", "", {
          glyph: "chart",
          copy: shown
        })] : [];
    } catch (error) {
      return [];
    }
  }

  // "remind 10 call Ahmed", "remind 90s tea" or "remind 1h30m". A bare number is minutes.
  function reminder(text) {
    const asked = /^remind\s+(?:me\s+)?(?:in\s+)?((?:\d+(?:s|min|m|h|d))+|\d+)(?:\s+(.*))?$/i.exec(text.trim());
    if (!asked)
      return root.item("hint", "Remind me in…", "The time comes first: 10 call Ahmed, 90s tea, or 2h", "", {
        glyph: "clock"
      });
    const when = /\D/.test(asked[1]) ? asked[1].toLowerCase() : `${asked[1]}min`;
    return root.item("reminder", asked[2] ?? "Time is up", `Enter sets a reminder in ${when.replace(/\d+/g, " $& ").trim()}`, "", {
      glyph: "clock",
      when: when
    });
  }

  // === Doing ===

  function act(item) {
    if (!item || item.kind === "hint")
      return;
    if (item.kind === "app") {
      const counts = Object.assign({}, root.counts, {
        [item.entry.id]: item.count + 1
      });
      launches.setText(Object.entries(counts).map(([id, count]) => `${id}|${count}\n`).join(""));
    }
    if (item.kind === "theme")
      Config.Config.setTheme(item.theme);
    const task = root.task(item);
    if (["window", "command"].includes(item.kind))
      root.after = task;
    else if (task)
      Quickshell.execDetached(task);
    Services.Panels.close();
  }

  // The program that does what an item stands for.
  function task(item) {
    switch (item.kind) {
    case "app":
      // A scope of its own for each app, so none lives in the shell's unit.
      return {
        command: ["uwsm-app", "--", ...(item.entry.runInTerminal ? ["alacritty", "-T", item.name, "-e"] : []), ...item.entry.command],
        workingDirectory: item.entry.workingDirectory
      };
    // Through hyprctl and not the shell's own socket: Hyprland refuses to focus a window while the
    // launcher still holds the keyboard, and starting a program takes longer than letting go of it.
    case "window":
      return ["hyprctl", "eval", `hl.dispatch(hl.dsp.focus({ window = "address:0x${item.address}" }))`];
    case "command":
      return ["hyprctl", "eval", `package.loaded['settings.keybinds'].run(${item.index})`];
    case "reminder":
      // The timer is the user manager's, so it outlives the shell but not the session. Left to itself systemd
      // fires it up to a minute late, and takes a text that starts with $ for a variable and drops it.
      return ["sh", "-c", 'systemd-run --user --quiet --unit="reminder-$(date +%s)" --on-active="$1" --timer-property=AccuracySec=1s --expand-environment=no notify-send -u critical -t 0 -a Reminder -- "$2" && notify-send -t 3000 -a Reminder -- "Reminder in $1" "$2"', "reminder", item.when, item.name];
    case "clip":
      return ["sh", "-c", 'cliphist decode "$1" | wl-copy', "clip", item.id];
    case "sum":
    case "emoji":
      return ["wl-copy", "--", item.copy];
    }
    return null;
  }

  // The shell looks icons up in hicolor alone; Papirus names the rest.
  function iconUrl(name) {
    return Quickshell.iconPath(name, true) || `file:///usr/share/icons/Papirus/48x48/apps/${name}.svg`;
  }

  onModeChanged: {
    if (root.mode === ":" && root.emoji.length === 0)
      emojiList.running = true;
    if (root.mode === ";" && root.clips.length === 0)
      clipList.running = true;
  }

  Core.Command {
    id: emojiList

    tag: "Launcher"
    command: ["python3", Quickshell.shellPath("services/scripts/emoji.py")]
    onDone: (code, out) => root.emoji = out.trim().split("\n").map(line => {
        const [character, name = ""] = line.split("\t");
        return root.item("emoji", name, "", "", {
          copy: character
        });
      })
  }

  Core.Command {
    id: clipList

    tag: "Launcher"
    command: ["cliphist", "list"]
    onDone: (code, out) => root.clips = out.split("\n").filter(line => line !== "").map(line => {
        const at = line.indexOf("\t");
        const picture = /^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/.exec(line.slice(at + 1));
        return root.item("clip", picture ? `Picture, ${picture[3]} × ${picture[4]}` : line.slice(at + 1).trim(), picture ? `${picture[2]}, ${picture[1]}` : "", "", {
          id: line.slice(0, at),
          picture: picture !== null,
          glyph: "copy"
        });
      })
  }

  screen: Services.Panels.targetScreen
  visible: root.isOpen || frame.opacity > 0
  color: Core.Theme.transparent

  onVisibleChanged: {
    if (visible)
      return;
    // Cleared first: a window that goes reports it twice, and a command must not run twice.
    const task = root.after;
    root.after = null;
    if (task)
      Quickshell.execDetached(task);
    Qt.callLater(() => Services.Panels.release("launcher"));
  }

  function start() {
    root.after = null;
    input.text = Services.Panels.argument;
  }

  // The duration first: a binding on isOpen would still have the old one when the fade starts.
  function reveal(on, duration) {
    root.fadeDuration = Core.Style.duration(duration);
    root.revealed = on;
  }

  Component.onCompleted: root.start()

  // It can be opened again before it has faded out.
  onIsOpenChanged: {
    if (root.isOpen)
      root.start();
    else
      root.reveal(false, root.after ? Core.Style.animFaster : Core.Style.animFast);
  }

  Connections {
    target: Services.Panels

    function onArgumentChanged() {
      if (root.isOpen)
        root.start();
    }
  }

  Connections {
    target: frame.Window.window
    enabled: root.isOpen && !root.revealed

    function onFrameSwapped() {
      root.reveal(true, Core.Style.animNormal);
    }
  }

  // As tall as it gets, and hung from the top: a shorter list neither resizes the
  // window nor moves the search box.
  implicitWidth: Core.Style.windowLength(Core.Style.px(520))
  implicitHeight: Core.Style.windowLength(Core.Style.spaceM * 2 + Core.Style.spaceS * 3 + Core.Style.controlHeightM + 1 + root.rows * root.rowHeight + hints.implicitHeight)

  anchors.top: true
  margins.top: Math.round((root.screen?.height ?? 1200) * 0.2)

  mask: Region {
    item: frame
  }

  WlrLayershell.namespace: "quickshell-launcher-panel"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.exclusionMode: ExclusionMode.Ignore
  WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  // "<desktop id>|<launches>", a line per app.
  FileView {
    id: launches

    path: `${Config.Settings.directory}/launches`
    blockLoading: true
    // The panel is gone soon after a launch, and a write still under way with it.
    blockWrites: true
    printErrors: false
  }

  FileView {
    id: paletteFile

    path: `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr-palette`
    blockLoading: true
    printErrors: false
  }

  Rectangle {
    id: frame

    x: Core.Style.snap((parent.width - width) / 2, root.devicePixelRatio)
    y: Core.Style.snap(Core.Style.spaceXXS, root.devicePixelRatio)
    width: Core.Style.snap(Core.Style.px(520), root.devicePixelRatio)
    height: Core.Style.snap(column.implicitHeight + Core.Style.spaceM * 2, root.devicePixelRatio)
    opacity: root.revealed ? 1 : 0
    scale: root.revealed ? 1 : 0.94
    transformOrigin: Item.Top
    radius: Core.Style.radiusL
    color: Core.Theme.panelBg

    Behavior on opacity {
      NumberAnimation {
        duration: root.fadeDuration
        easing.type: Core.Style.easeStandard
      }
    }

    Behavior on scale {
      NumberAnimation {
        duration: root.fadeDuration
        easing.type: Core.Style.easeStandard
      }
    }

    border {
      color: Core.Theme.surfaceHover
      width: Core.Style.borderThin
    }

    // For Panels.dismiss(): a click on the launcher is not a click away from it.
    HoverHandler {
      onHoveredChanged: Services.Panels.pointerOverPanel = hovered
    }

    ColumnLayout {
      id: column

      anchors {
        left: parent.left
        right: parent.right
        top: parent.top
        margins: Core.Style.spaceM
      }

      spacing: Core.Style.spaceS

      RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Core.Style.spaceS
        Layout.rightMargin: Core.Style.spaceS
        spacing: Core.Style.spaceM

        Components.Icon {
          icon: ({
              ">": "chevron-right",
              ":": "heart",
              ";": "copy"
            })[root.mode] ?? "apps"
          size: Core.Style.fontXL
          color: Core.Theme.accent
        }

        TextInput {
          id: input

          Layout.fillWidth: true
          Layout.preferredHeight: Core.Style.controlHeightM
          verticalAlignment: TextInput.AlignVCenter
          focus: true
          clip: true
          color: Core.Theme.text
          selectionColor: Core.Theme.accent
          selectedTextColor: Core.Theme.bg
          font.family: Core.Style.fontFamily
          font.pixelSize: Core.Style.fontXL

          onTextChanged: list.currentIndex = 0

          Keys.onPressed: event => {
            const page = event.key === Qt.Key_PageDown ? root.rows : event.key === Qt.Key_PageUp ? -root.rows : 0;
            if (page !== 0)
              list.currentIndex = Core.Utils.clamp(list.currentIndex + page, 0, list.count - 1);
            else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab)
              list.incrementCurrentIndex();
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab)
              list.decrementCurrentIndex();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
              root.act(root.results[list.currentIndex]);
            else if (event.key === Qt.Key_Escape)
              Services.Panels.close();
            else
              return;
            event.accepted = true;
          }

          Components.Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: "Search apps, windows and commands"
            size: Core.Style.fontXL
            color: Core.Theme.textMuted
          }
        }

        Components.Text {
          text: list.count
          size: Core.Style.fontS
          color: Core.Theme.textMuted
        }
      }

      Components.Divider {
        Layout.fillWidth: true
      }

      ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(1, Math.min(root.rows, count)) * root.rowHeight
        clip: true
        keyNavigationWraps: true
        highlightMoveDuration: 0
        model: root.results

        delegate: Rectangle {
          id: row

          required property var modelData
          required property int index

          readonly property bool current: ListView.isCurrentItem

          width: ListView.view.width
          height: root.rowHeight
          radius: Core.Style.radiusM
          color: row.current ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : rowHover.hovered ? Core.Theme.cardBg : Core.Theme.transparent

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Core.Style.spaceS
            anchors.rightMargin: Core.Style.spaceM
            spacing: Core.Style.spaceM

            Rectangle {
              id: badge

              readonly property var colors: row.modelData.theme ? Core.Themes.get(row.modelData.theme) : null

              implicitWidth: Core.Style.px(row.modelData.picture ? 61 : 30)
              implicitHeight: Core.Style.px(row.modelData.picture ? 38 : 30)
              radius: Core.Style.radiusS
              color: badge.colors ? badge.colors.bg : row.modelData.glyph ? Core.Theme.surface : Core.Theme.transparent

              IconImage {
                anchors.fill: parent
                visible: row.modelData.icon !== undefined
                source: visible ? root.iconUrl(row.modelData.icon) : ""
              }

              Components.Text {
                anchors.centerIn: parent
                visible: row.modelData.kind !== "app" && row.modelData.kind !== "window"
                text: row.modelData.kind === "emoji" ? row.modelData.copy : Core.Icons.get(row.modelData.glyph ?? "")
                size: row.modelData.kind === "emoji" ? Core.Style.px(22) : Core.Style.fontL
                font.family: row.modelData.kind === "emoji" ? Core.Style.fontFamily : Core.Icons.fontFamily
                color: badge.colors ? badge.colors.accent : row.current ? Core.Theme.accent : Core.Theme.textDim
              }

              Loader {
                anchors.fill: parent
                active: row.modelData.picture === true

                sourceComponent: Image {
                  id: picture

                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  sourceSize: Qt.size(width * 2, height * 2)

                  // From memory: what was copied is not written to a file.
                  Core.Command {
                    running: true
                    command: ["sh", "-c", 'cliphist decode "$1" | base64 -w0', "clip", row.modelData.id]
                    onDone: (code, out) => picture.source = `data:image/png;base64,${out}`
                  }
                }
              }
            }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 0

              Components.Text {
                Layout.fillWidth: true
                text: row.modelData.name
                color: row.current ? Core.Theme.accent : Core.Theme.text
              }

              Components.Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: row.modelData.detail
                size: Core.Style.fontXS
                color: Core.Theme.textDim
              }
            }

            Rectangle {
              visible: (row.modelData.keys ?? "") !== ""
              implicitWidth: keyLabel.implicitWidth + Core.Style.spaceS * 2
              implicitHeight: keyLabel.implicitHeight + Core.Style.spaceXS
              radius: Core.Style.radiusS
              color: Core.Theme.surface

              Components.Text {
                id: keyLabel

                anchors.centerIn: parent
                text: row.modelData.keys ?? ""
                size: Core.Style.fontXS
                color: Core.Theme.textDim
              }
            }
          }

          HoverHandler {
            id: rowHover

            cursorShape: Qt.PointingHandCursor
          }

          TapHandler {
            onTapped: root.act(row.modelData)
          }
        }

        Components.Text {
          anchors.centerIn: parent
          visible: list.count === 0
          text: emojiList.running || clipList.running ? "" : "Nothing matches"
          color: Core.Theme.textMuted
        }
      }

      Components.Text {
        id: hints

        Layout.fillWidth: true
        Layout.leftMargin: Core.Style.spaceS
        text: [":", ";"].includes(root.mode) ? "Enter copies it" : "Enter opens  ·  > commands  ·  : emoji  ·  ; clipboard  ·  249*1.15  ·  remind 10 tea"
        size: Core.Style.fontXS
        color: Core.Theme.textMuted
      }
    }
  }
}
