pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* LauncherCard - what the launcher knows about the picked item, and what to do with it
*
* A project tells its branch, its changes and the dev servers started in it, and a picture
* or a PDF shows itself. All of that is asked for once the pick has rested a moment, so
* holding an arrow key starts nothing.
*/
Rectangle {
  id: root

  // Of LauncherPanel's item() and actions().
  required property var item
  required property var actions

  signal chosen(string key)

  // Lines under the name: [icon, colour, text].
  property var facts: []
  readonly property var colors: root.item.theme ? Core.Themes.get(root.item.theme) : null
  readonly property bool drawable: ["png", "jpg", "jpeg", "webp"].includes(root.item.extension)

  radius: Core.Style.radiusM
  color: Core.Theme.cardBg

  Timer {
    interval: 80
    running: true
    onTriggered: {
      if (root.item.kind === "project") {
        git.running = root.item.isGit;
        servers.running = true;
      } else if (root.drawable) {
        picture.source = Core.Utils.fileUrl(root.item.path);
      } else if (root.item.picture || root.item.extension === "pdf") {
        page.running = true;
      }
    }
  }

  // fsmonitor names a program that git runs: not one that a downloaded folder brought along.
  Core.Command {
    id: git

    command: ["sh", "-c", 'cd -- "$1" && git -c core.fsmonitor=false --no-optional-locks status --porcelain=v2 --branch && git log -1 --format="# last %ct %s"', "git", root.item.path]
    onDone: (code, out) => {
      const lines = out.split("\n").filter(line => line !== "");
      const about = name => lines.find(line => line.startsWith(`# ${name} `))?.slice(name.length + 3) ?? "";
      const branch = about("branch.head");
      if (branch === "")
        return;
      const changes = lines.filter(line => !line.startsWith("#")).length;
      const [ahead = 0, behind = 0] = about("branch.ab").split(" ").map(count => Math.abs(count));
      const last = /^(\d+) (.*)$/.exec(about("last"));
      const age = last ? Services.Time.age(last[1] * 1000) : "";
      root.facts = [["git", Core.Theme.accentAlt, [branch, changes === 0 ? "no changes" : changes === 1 ? "1 file changed" : `${changes} files changed`, ...(ahead > 0 ? [`${ahead} to push`] : []), ...(behind > 0 ? [`${behind} to pull`] : [])].join(", ")], ...(last ? [["clock", Core.Theme.textDim, `${/ [mhd]$/.test(age) ? `${age} ago` : age}: ${last[2]}`]] : []), ...root.facts];
    }
  }

  Core.Command {
    id: servers

    command: ["awk", "-f", Quickshell.shellPath("services/scripts/dev-servers.awk")]
    onDone: (code, out) => root.facts = [...root.facts, ...out.split("\n").map(line => line.split("\t")).filter(([, , , folder = ""]) => `${folder}/`.startsWith(`${root.item.path}/`)).map(([, ports, , , name]) => ["rocket", Core.Theme.success, `${name} is running on ${ports.split(" ")[0]}`])]
  }

  // A picture from the clipboard's history, or a PDF's first page. From memory: neither is
  // written to a file. A PDF can come from anywhere, so the program that reads it sees that
  // file alone, and no network.
  Core.Command {
    id: page

    command: root.item.picture ? ["sh", "-c", 'cliphist decode "$1" | base64 -w0', "clip", root.item.id] : ["sh", "-c", 'timeout 5 bwrap --unshare-all --die-with-parent --dev /dev --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib /lib64 --ro-bind /etc/fonts /etc/fonts --ro-bind "$1" /page.pdf pdftoppm -png -singlefile -scale-to 600 /page.pdf | base64 -w0', "pdf", root.item.path]
    onDone: (code, out) => picture.source = out === "" ? "" : `data:image/png;base64,${out}`
  }

  ColumnLayout {
    anchors.fill: parent
    anchors.margins: Core.Style.spaceL
    spacing: Core.Style.spaceS

    Image {
      id: picture

      Layout.fillWidth: true
      Layout.preferredHeight: Core.Style.px(150)
      visible: status === Image.Ready
      horizontalAlignment: Image.AlignLeft
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      sourceSize: Qt.size(Core.Style.px(560), Core.Style.px(300))
    }

    Rectangle {
      implicitWidth: Core.Style.px(56)
      implicitHeight: Core.Style.px(56)
      visible: !picture.visible && root.item.kind !== "sum"
      radius: Core.Style.radiusM
      color: root.colors ? root.colors.bg : root.item.icon !== undefined ? Core.Theme.transparent : Core.Theme.surface

      IconImage {
        anchors.fill: parent
        visible: root.item.icon !== undefined
        source: visible ? Core.Icons.app(root.item.icon) : ""
      }

      Components.Text {
        anchors.centerIn: parent
        visible: root.item.icon === undefined
        text: root.item.kind === "emoji" ? root.item.copy : Core.Icons.get(root.item.glyph ?? "")
        size: Core.Style.px(root.item.kind === "emoji" ? 38 : 28)
        font.family: root.item.kind === "emoji" ? Core.Style.fontFamily : Core.Icons.fontFamily
        color: root.colors ? root.colors.accent : Core.Theme.accent
      }
    }

    Components.Text {
      Layout.fillWidth: true
      Layout.topMargin: Core.Style.spaceXS
      text: root.item.name
      size: root.item.kind === "sum" ? Core.Style.fontXXXL : Core.Style.fontL
      font.weight: root.item.kind === "sum" ? Core.Style.weightNormal : Core.Style.weightBold
      fontSizeMode: Text.HorizontalFit
      minimumPixelSize: Core.Style.fontL
      wrapMode: root.item.kind === "sum" ? Text.NoWrap : Text.Wrap
      maximumLineCount: root.item.kind === "clip" ? 8 : 3
    }

    Components.Text {
      Layout.fillWidth: true
      visible: text !== ""
      text: [root.item.detail, ...(root.item.size !== undefined && !root.item.isFolder ? [Core.Utils.formatBytes(root.item.size)] : [])].join(", ")
      size: Core.Style.fontS
      color: Core.Theme.textDim
      wrapMode: Text.Wrap
      maximumLineCount: 4
    }

    Repeater {
      model: root.facts

      RowLayout {
        id: fact

        required property var modelData

        Layout.fillWidth: true
        spacing: Core.Style.spaceS

        Components.Icon {
          Layout.alignment: Qt.AlignTop
          icon: fact.modelData[0]
          size: Core.Style.fontL
          color: fact.modelData[1]
        }

        Components.Text {
          Layout.fillWidth: true
          text: fact.modelData[2]
          size: Core.Style.fontS
          wrapMode: Text.Wrap
          maximumLineCount: 2
        }
      }
    }

    Item {
      Layout.fillHeight: true
    }

    Repeater {
      model: root.actions

      Rectangle {
        id: action

        required property var modelData
        required property int index

        readonly property bool first: action.index === 0

        Layout.fillWidth: true
        implicitHeight: Core.Style.controlHeightS
        radius: Core.Style.radiusS
        color: action.first ? actionHover.hovered ? Core.Theme.accentHover : Core.Theme.accent : actionHover.hovered ? Core.Theme.surfaceHover : Core.Theme.surface

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: Core.Style.spaceM
          anchors.rightMargin: Core.Style.spaceM
          spacing: Core.Style.spaceS

          Components.Icon {
            icon: action.modelData.icon
            size: Core.Style.fontL
            color: action.first ? Core.Theme.bg : Core.Theme.text
          }

          Components.Text {
            Layout.fillWidth: true
            text: action.modelData.label
            color: action.first ? Core.Theme.bg : Core.Theme.text
          }

          Components.Text {
            text: action.first ? "Enter" : `Ctrl+${action.modelData.key}`
            size: Core.Style.fontXS
            color: action.first ? Core.Theme.bg : Core.Theme.textDim
          }
        }

        HoverHandler {
          id: actionHover

          cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
          onTapped: root.chosen(action.modelData.key)
        }
      }
    }
  }
}
