pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* ScreenshotPanel - what to capture, then where: pictures, text and recordings
*
* The panel closes before the capture runs, so it never ends up in the shot.
*/
Components.SlidingPanel {
  id: root

  panelId: "screenshot"

  readonly property bool recording: Services.Recorder.recording

  headerIcon: root.recording ? "video" : "camera"
  headerIconColor: root.recording ? Core.Theme.error : Core.Theme.accent
  headerTitle: root.recording ? "Recording" : "Screenshot"
  headerSubtitleColor: root.recording ? Core.Theme.error : Core.Theme.textDim
  headerSubtitle: {
    if (root.recording) {
      const minutes = Math.floor((Services.Time.now - Services.Recorder.startedAt) / 60000);
      return Services.Recorder.startedAt === 0 || minutes < 1 ? "Just started" : `Running for ${minutes} min`;
    }
    return Services.Screenshot.capturing ? "Capturing…" : root.kinds[root.kind][1];
  }

  // The last capture may have been moved or deleted since it was taken, so its
  // buttons are re-validated each time the panel comes up.
  onOpened: {
    Services.Screenshot.verifyLastPath();
    Services.Binds.refresh();
  }

  // What a click on an area gives: its name, and what the header says it does.
  readonly property var kinds: ({
      save: ["Save", "Saves to ~/Pictures/Screenshots"],
      copy: ["Copy", "Copies the picture to the clipboard"],
      text: ["Text", "Copies the words in the area"],
      record: ["Record", "Records to ~/Pictures/Recordings"]
    })
  property string kind: "save"
  property int delaySeconds: 0

  // An area's name, its icon, and what it says when no key is bound to it.
  readonly property var areas: ({
      region: ["Region", "crop", "Drag an area"],
      window: ["Window", "window", "Click a window"],
      output: ["This display", "monitor", "The whole monitor"],
      screen: ["Everything", "layers", "All displays"]
    })

  // Each kind's areas: the mode its service takes, and the description of its
  // bind in hypr/settings/keybinds.lua, by which Services.Binds finds the key.
  readonly property var offers: ({
      "save region": ["region", "Screenshot region to file"],
      "save window": ["window", "Screenshot a window to file"],
      "save output": ["output", ""],
      "save screen": ["screen", "Screenshot to file"],
      "copy region": ["region", "Screenshot region to clipboard"],
      "copy window": ["window", ""],
      "copy output": ["output", ""],
      "copy screen": ["screen", "Screenshot to clipboard"],
      "text region": ["text", "Copy the text in a region"],
      "record region": ["region", "Record a region, or stop recording"],
      "record output": ["screen", "Record the screen, or stop recording"]
    })

  function act(mode) {
    if (root.kind === "record") {
      // At once, with no slide: the recorder starts within a few frames.
      Services.Panels.closeNow();
      Services.Recorder.toggle(mode);
      return;
    }
    // Close first: a visible panel would be captured along with everything else.
    // The service does the waiting - it holds the request until this window is
    // actually gone, rather than firing a frame later while it is still sliding
    // out. See services/Screenshot.qml.
    root.close();
    Services.Screenshot.capture(mode, root.kind === "copy", root.delaySeconds);
  }

  // When the file's name says it was taken, or "".
  function taken(path) {
    const at = /(\d{4})-(\d\d)-(\d\d)_(\d\d)-(\d\d)-(\d\d)\.[a-z0-9]+$/.exec(path);
    return at ? Services.Time.formatRelativeTime(new Date(at[1], at[2] - 1, at[3], at[4], at[5], at[6])) : "";
  }

  onKeyPressed: event => {
    const step = event.key === Qt.Key_Right ? 1 : event.key === Qt.Key_Left ? -1 : 0;
    if (step === 0)
      return;
    const names = Object.keys(root.kinds);
    root.kind = names[(names.indexOf(root.kind) + step + names.length) % names.length];
    event.accepted = true;
  }

  pinned: ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceS

    Components.Card {
      Layout.fillWidth: true
      visible: root.recording
      implicitHeight: Core.Style.controlHeightM
      radius: Core.Style.radiusM
      interactive: true
      backgroundColor: Core.Theme.alpha(Core.Theme.error, Core.Style.opacityTint)
      hoverColor: Core.Theme.alpha(Core.Theme.error, Core.Style.opacityTintStrong)
      activeColor: Core.Theme.alpha(Core.Theme.error, Core.Style.opacityTintStrong + Core.Style.opacityHover)

      onClicked: {
        Services.Panels.closeNow();
        Services.Recorder.stop();
      }

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Core.Style.spaceM
        anchors.rightMargin: Core.Style.spaceM
        spacing: Core.Style.spaceS

        Components.Icon {
          icon: "video"
          size: Core.Style.fontXL
          color: Core.Theme.error
        }

        Components.Text {
          Layout.fillWidth: true
          text: "Stop and save"
          weight: Core.Style.weightBold
          color: Core.Theme.error
        }

        Components.Text {
          text: Services.Binds.key("Record a region, or stop recording")
          size: Core.Style.fontS
          color: Core.Theme.error
        }
      }
    }

    Components.Segmented {
      Layout.fillWidth: true
      choices: Object.keys(root.kinds).map(kind => ({
            value: kind,
            label: root.kinds[kind][0]
          }))
      current: root.kind
      onChosen: value => root.kind = value
    }
  }

  // === The areas: a click captures ===
  GridLayout {
    Layout.fillWidth: true
    columns: 2
    uniformCellWidths: true
    columnSpacing: Core.Style.spaceS
    rowSpacing: Core.Style.spaceS

    Repeater {
      model: Object.keys(root.offers).filter(offer => offer.startsWith(`${root.kind} `))

      delegate: Components.Card {
        id: tile

        required property string modelData

        readonly property var area: root.areas[tile.modelData.split(" ")[1]]
        readonly property var offer: root.offers[tile.modelData]
        readonly property string keys: Services.Binds.key(tile.offer[1])
        readonly property color tint: root.kind === "record" ? Core.Theme.error : Core.Theme.accent

        Layout.fillWidth: true
        // A kind with one area gives it the whole row.
        Layout.columnSpan: root.kind === "text" ? 2 : 1
        implicitHeight: Core.Style.controlHeightL
        radius: Core.Style.radiusM
        interactive: true
        // A second recording cannot start while one runs.
        enabled: !(root.kind === "record" && root.recording)
        opacity: tile.enabled ? 1 : Core.Style.opacityDisabled

        onClicked: root.act(tile.offer[0])

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: Core.Style.spaceM
          anchors.rightMargin: Core.Style.spaceS
          spacing: Core.Style.spaceM

          Components.Icon {
            icon: tile.area[1]
            size: Core.Style.fontXL
            color: tile.tint
          }

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Components.Text {
              Layout.fillWidth: true
              text: tile.area[0]
            }

            Components.Text {
              Layout.fillWidth: true
              text: tile.keys !== "" ? tile.keys : tile.area[2]
              size: Core.Style.fontXS
              color: Core.Theme.textDim
            }
          }
        }
      }
    }

    Components.QuickToggle {
      Layout.fillWidth: true
      visible: root.kind === "record"
      icon: "microphone"
      label: "Microphone"
      subtitle: active ? "Recorded too" : "Not recorded"
      active: Config.Config.recordMicrophone
      onToggled: Config.Config.setFlag("recordMicrophone", !active)
    }
  }

  ColumnLayout {
    Layout.fillWidth: true
    visible: root.kind !== "record"
    spacing: Core.Style.spaceXS

    Components.Text {
      text: "Wait first"
      size: Core.Style.fontS
      color: Core.Theme.textDim
    }

    Components.Segmented {
      Layout.fillWidth: true
      choices: [0, 3, 5, 10].map(seconds => ({
            value: seconds,
            label: seconds === 0 ? "No" : `${seconds} s`
          }))
      current: root.delaySeconds
      onChosen: value => root.delaySeconds = value
    }
  }

  // === Last capture ===
  Components.Divider {
    visible: Services.Screenshot.lastPath !== ""
  }

  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Screenshot.lastPath !== ""
    spacing: Core.Style.spaceS

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceS

      Components.Text {
        Layout.fillWidth: true
        text: "Last capture"
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }

      Components.Text {
        text: root.taken(Services.Screenshot.lastPath)
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceM

      Rectangle {
        implicitWidth: Core.Style.px(104)
        implicitHeight: Core.Style.px(65)
        radius: Core.Style.radiusS
        color: Core.Theme.cardBg

        Image {
          anchors.fill: parent
          anchors.margins: Math.ceil(Core.Style.radiusS / 2)
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          // A space or a # in the folder's name makes a bare "file://" + path load nothing.
          source: `file://${Services.Screenshot.lastPath.split("/").map(encodeURIComponent).join("/")}`
          sourceSize: Qt.size(Core.Style.px(208), Core.Style.px(130))
        }
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Core.Style.spaceXS

        Components.Button {
          variant: "secondary"
          text: "Open"
          textSize: Core.Style.fontS
          tooltipText: "Open in the default image viewer"
          onClicked: {
            Services.Screenshot.openLast();
            root.close();
          }
        }

        Components.Button {
          variant: "secondary"
          text: "Edit"
          textSize: Core.Style.fontS
          tooltipText: "Draw on it in swappy"
          onClicked: {
            Services.Screenshot.editLast();
            root.close();
          }
        }

        Components.Button {
          variant: "secondary"
          text: "Copy"
          textSize: Core.Style.fontS
          tooltipText: "Put the picture on the clipboard"
          onClicked: {
            Services.Screenshot.copyLast();
            root.close();
          }
        }
      }
    }
  }
}
