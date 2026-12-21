pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* LauncherPanel - find an app by typing, and start it
*
* A prototype beside fuzzel: apps only, in the order of fuzzel's own launch counts.
*/
PanelWindow {
  id: root

  readonly property bool isOpen: Services.Panels.isOpen("launcher", Services.Panels.targetScreen)
  readonly property int rowHeight: Core.Style.px(46)
  readonly property int rows: 8

  // desktop id → launches
  readonly property var counts: {
    const counts = {};
    for (const line of fuzzelCache.text().split("\n")) {
      const at = line.lastIndexOf("|");
      if (at > 0)
        counts[line.slice(0, at).replace(/\.desktop$/, "")] = Number(line.slice(at + 1));
    }
    return counts;
  }

  readonly property var apps: DesktopEntries.applications.values.map(entry => ({
        entry: entry,
        name: entry.name.toLowerCase(),
        words: root.words(entry.name),
        more: root.words([entry.genericName, entry.comment, entry.id, ...entry.keywords].join(" ")),
        count: root.counts[entry.id] ?? 0
      })).sort((a, b) => b.count - a.count || a.name.localeCompare(b.name))

  readonly property var results: {
    const typed = input.text.trim().toLowerCase();
    if (typed === "")
      return root.apps.map(app => app.entry);
    const parts = typed.split(/\s+/);
    // A stable sort: apps that match equally well stay in the order of their launches.
    return root.apps.map(app => ({
          entry: app.entry,
          rank: Math.max(...parts.map(part => root.rank(app, part)))
        })).filter(hit => hit.rank < 5).sort((a, b) => a.rank - b.rank).map(hit => hit.entry);
  }

  function words(text) {
    return text.toLowerCase().split(/[^\p{L}\p{N}+]+/u);
  }

  // How well an app matches, best first: its name starts with the text, a word of
  // the name does, the name holds it, a word of its description starts with it,
  // the name holds its letters in order. 5 is no match.
  function rank(app, text) {
    if (app.name.startsWith(text))
      return 0;
    if (app.words.some(word => word.startsWith(text)))
      return 1;
    if (app.name.includes(text))
      return 2;
    if (app.more.some(word => word.startsWith(text)))
      return 3;
    let at = -1;
    for (const letter of text) {
      at = app.name.indexOf(letter, at + 1);
      if (at < 0)
        return 5;
    }
    return 4;
  }

  function launch(entry) {
    if (!entry)
      return;
    Services.Panels.close();
    // As fuzzel.ini starts them: a scope of its own for each app, so none lives in the shell's unit.
    const command = entry.runInTerminal ? ["alacritty", "-T", entry.name, "-e", ...entry.command] : entry.command;
    Quickshell.execDetached({
      command: ["uwsm-app", "--", ...command],
      workingDirectory: entry.workingDirectory
    });
  }

  screen: Services.Panels.targetScreen
  visible: root.isOpen
  color: Core.Theme.transparent

  onVisibleChanged: {
    if (!visible)
      Qt.callLater(() => Services.Panels.release("launcher"));
  }

  // As tall as it gets, and hung from the top: a shorter list neither resizes the
  // window nor moves the search box.
  implicitWidth: Core.Style.px(520)
  implicitHeight: Core.Style.spaceM * 2 + Core.Style.spaceS * 2 + Core.Style.controlHeightM + 1 + root.rows * root.rowHeight

  anchors.top: true
  margins.top: Math.round((root.screen?.height ?? 1200) * 0.2)

  mask: Region {
    item: frame
  }

  WlrLayershell.namespace: "quickshell-launcher-panel"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.exclusionMode: ExclusionMode.Ignore
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

  FileView {
    id: fuzzelCache

    path: `${Quickshell.env("HOME")}/.cache/fuzzel`
    blockLoading: true
    printErrors: false
  }

  Rectangle {
    id: frame

    width: parent.width
    height: column.implicitHeight + Core.Style.spaceM * 2
    radius: Core.Style.radiusL
    color: Core.Theme.panelBg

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
          icon: "apps"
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
              root.launch(root.results[list.currentIndex]);
            else if (event.key === Qt.Key_Escape)
              Services.Panels.close();
            else
              return;
            event.accepted = true;
          }

          Components.Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: "Search apps"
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

            IconImage {
              implicitSize: Core.Style.px(30)
              // The shell looks icons up in hicolor alone; Papirus names the rest.
              source: Quickshell.iconPath(row.modelData.icon, true) || `file:///usr/share/icons/Papirus/48x48/apps/${row.modelData.icon}.svg`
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
                text: [row.modelData.genericName, row.modelData.comment].find(text => text && text !== row.modelData.name) ?? ""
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
            onTapped: root.launch(row.modelData)
          }
        }

        Components.Text {
          anchors.centerIn: parent
          visible: list.count === 0
          text: "No app matches"
          color: Core.Theme.textMuted
        }
      }
    }
  }
}
