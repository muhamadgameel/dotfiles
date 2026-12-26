pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* OverviewPanel - every workspace at once, each with its windows in their places
*
* It opens as the workspace in front stepping back into the row, and closes into the one
* that was chosen. A window is dragged to another workspace, or to the empty one at the
* end. It covers the room the windows have, below the bar, so that a picture of a window
* at full size lies exactly over the window.
*/
PanelWindow {
  id: root

  readonly property bool isOpen: Services.Panels.isOpen("overview", Services.Panels.targetScreen)
  readonly property int focusedId: Hyprland.focusedWorkspace?.id ?? 1

  // The workspaces by number, and the first number that is free: an empty one to go to.
  readonly property var ids: Hyprland.workspaces.values.map(workspace => workspace.id).filter(id => id > 0).sort((a, b) => a - b)
  readonly property int newId: {
    let id = 1;
    while (root.ids.includes(id))
      id++;
    return id;
  }
  readonly property var cards: [...root.ids, root.newId]

  // The windows in them. One tab of a group stands for it.
  readonly property var windows: Hyprland.toplevels.values.filter(window => window.workspace?.id > 0 && window.lastIpcObject.at && !window.lastIpcObject.hidden)

  // The workspace and the window that the keys act on. The one used last, until Tab.
  property int picked: root.focusedId
  property string pickedAddress: ""
  readonly property var pickedWindow: {
    const here = root.windowsOf(root.picked);
    return here.find(window => window.address === root.pickedAddress) ?? here[0] ?? null;
  }

  // Last used first.
  function windowsOf(id) {
    return root.windows.filter(window => window.workspace.id === id).sort((a, b) => a.lastIpcObject.focusHistoryID - b.lastIpcObject.focusHistoryID);
  }

  // === Places ===
  readonly property int gap: Core.Style.px(28)
  readonly property int labelHeight: Core.Style.px(44)
  // As many in a row as makes them largest.
  readonly property int columns: root.cards.reduce((best, _, i) => root.widthIn(i + 1) > root.widthIn(best) ? i + 1 : best, 1)
  readonly property int rows: Math.ceil(root.cards.length / root.columns)
  readonly property real cardWidth: root.widthIn(root.columns)
  readonly property real shrink: root.cardWidth / Math.max(1, root.width)
  readonly property real cardHeight: root.height * root.shrink

  function widthIn(columns) {
    const rows = Math.ceil(root.cards.length / columns);
    return Math.min(root.width * 0.42, (root.width - root.gap * (columns + 3)) / columns, ((root.height - root.gap * (rows + 3)) / rows - root.labelHeight) * root.width / Math.max(1, root.height));
  }

  // Each row in the middle, the last one too.
  function cardAt(index) {
    const row = Math.floor(index / root.columns);
    const inRow = Math.min(root.columns, root.cards.length - row * root.columns);
    return Qt.point((root.width - inRow * (root.cardWidth + root.gap) + root.gap) / 2 + (index % root.columns) * (root.cardWidth + root.gap), (root.height - root.rows * (root.cardHeight + root.labelHeight + root.gap) + root.gap) / 2 + row * (root.cardHeight + root.labelHeight + root.gap));
  }

  // The workspace whose card a point is on, or 0.
  function idAt(x, y) {
    const index = root.cards.findIndex((id, i) => {
      const at = root.cardAt(i);
      return x >= at.x - root.gap / 2 && x < at.x + root.cardWidth + root.gap / 2 && y >= at.y - root.gap / 2 && y < at.y + root.cardHeight + root.labelHeight;
    });
    return root.cards[index] ?? 0;
  }

  // === Doing ===
  // Where the window under the pointer would go.
  property int dropId: 0

  function move(window, id) {
    if (window && id > 0 && id !== window.workspace?.id)
      Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${id}, follow = false, window = "address:0x${window.address}" })`);
  }

  // The card to close into, and what to tell Hyprland once it is on the way.
  property int target: root.focusedId
  property string then: ""

  function go(id, window) {
    root.target = id;
    // Asking for the workspace in front would lead to the one before it.
    root.then = window ? `hl.dsp.focus({ window = "address:0x${window.address}" })` : id !== root.focusedId ? `hl.dsp.focus({ workspace = ${id} })` : "";
    Services.Panels.close();
  }

  // A number key with SUPER, or the bar, went to another workspace meanwhile.
  onFocusedIdChanged: {
    if (root.isOpen && root.grown === 1)
      root.go(root.focusedId, root.windowsOf(root.focusedId)[0] ?? null);
  }

  // Hyprland focuses no window while the overview still holds the keyboard.
  Timer {
    id: letGo

    interval: 40
    onTriggered: {
      if (root.then !== "")
        Hyprland.dispatch(root.then);
      root.then = "";
    }
  }

  // Sizes and places aren't in Hyprland's events: they are asked for after each that can
  // have changed them.
  Connections {
    target: Hyprland
    enabled: root.isOpen

    function onRawEvent(event) {
      if (["movewindowv2", "openwindow", "closewindow", "changefloatingmode", "fullscreen", "togglegroup"].includes(event.name))
        refresh.restart();
    }
  }

  Timer {
    id: refresh

    interval: 30
    onTriggered: Hyprland.refreshToplevels()
  }

  // === Opening and closing ===
  // From 0, the card of `target` over the whole window, to 1, all of them.
  property real grown: 0

  Behavior on grown {
    Components.AnimNormal {}
  }

  // Not before the windows in front have their pictures, or it would open with a flash.
  readonly property bool ready: root.width > 0 && root.windows.length > 0 && root.pending === 0
  property int pending: 0

  function open() {
    root.target = root.focusedId;
    root.picked = root.focusedId;
    root.pickedAddress = "";
    root.then = "";
    letGo.stop();
    Hyprland.refreshToplevels();
    patience.restart();
  }

  function reveal() {
    patience.stop();
    if (root.isOpen)
      root.grown = 1;
  }

  onReadyChanged: {
    // Once more a tick later: the windows are known before their pictures are waited for.
    if (root.ready)
      Qt.callLater(() => root.ready && root.reveal());
  }

  Timer {
    id: patience

    interval: 200
    onTriggered: root.reveal()
  }

  Component.onCompleted: root.open()
  onIsOpenChanged: {
    if (root.isOpen) {
      root.open();
    } else {
      root.grown = 0;
      letGo.restart();
    }
  }

  screen: Services.Panels.targetScreen
  visible: root.isOpen || root.grown > 0
  color: Core.Theme.transparent

  onVisibleChanged: {
    if (!visible)
      Qt.callLater(() => Services.Panels.release("overview"));
  }

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  WlrLayershell.namespace: "quickshell-overview-panel"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  Rectangle {
    anchors.fill: parent
    opacity: root.grown > 0 ? 1 : 0
    color: Core.Theme.bgDark

    // Small, and drawn large: soft, and decoded in no time.
    Image {
      anchors.fill: parent
      source: Services.Wallpaper.current === "" ? "" : Core.Utils.fileUrl(Services.Wallpaper.current)
      sourceSize.width: 320
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      opacity: status === Image.Ready ? 0.4 : 0

      Behavior on opacity {
        Components.AnimNormal {}
      }
    }

    // For Panels.dismiss(): a click here is not a click away from it.
    HoverHandler {
      onHoveredChanged: Services.Panels.pointerOverPanel = hovered
    }

    TapHandler {
      onTapped: Services.Panels.close()
    }

    Item {
      id: stage

      anchors.fill: parent
      focus: true

      readonly property point at: root.cardAt(Math.max(0, root.cards.indexOf(root.target)))
      readonly property real zoom: (root.width + (root.cardWidth - root.width) * root.grown) / Math.max(1, root.cardWidth)

      transform: [
        Scale {
          xScale: stage.zoom
          yScale: stage.zoom
        },
        Translate {
          x: stage.at.x * (root.grown - stage.zoom)
          y: stage.at.y * (root.grown - stage.zoom)
        }
      ]

      Keys.onPressed: event => {
        const index = root.cards.indexOf(root.picked);
        const step = ({
            [Qt.Key_Left]: -1,
            [Qt.Key_Right]: 1,
            [Qt.Key_Up]: -root.columns,
            [Qt.Key_Down]: root.columns
          })[event.key];
        // The keys 1 to 0 by their place: with Shift they are signs, in every layout others.
        const number = event.nativeScanCode - 9;
        if (step !== undefined) {
          root.picked = root.cards[index + step] ?? (Math.abs(step) === 1 ? root.cards[(index + step + root.cards.length) % root.cards.length] : step > 0 ? root.cards[root.cards.length - 1] : root.picked);
          root.pickedAddress = "";
        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
          const here = root.windowsOf(root.picked);
          const place = here.indexOf(root.pickedWindow) + (event.key === Qt.Key_Tab ? 1 : -1);
          root.pickedAddress = here[(place + here.length) % Math.max(1, here.length)]?.address ?? "";
        } else if (number >= 1 && number <= 10 && event.modifiers & Qt.ShiftModifier) {
          root.move(root.pickedWindow, number);
        } else if (number >= 1 && number <= 10 && event.modifiers === Qt.NoModifier) {
          root.go(number, null);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          root.go(root.picked, root.pickedWindow);
        } else if (event.key === Qt.Key_Escape) {
          Services.Panels.close();
        } else {
          return;
        }
        event.accepted = true;
      }

      // === Workspaces ===
      Repeater {
        model: ScriptModel {
          values: root.cards
        }

        delegate: Item {
          id: card

          required property int modelData
          required property int index

          readonly property point at: root.cardAt(card.index)
          readonly property var windows: root.windowsOf(card.modelData)
          readonly property bool isNew: card.modelData === root.newId
          readonly property bool inFront: card.modelData === root.focusedId

          x: card.at.x
          y: card.at.y
          width: root.cardWidth
          height: root.cardHeight

          Behavior on x {
            enabled: root.grown === 1

            Components.AnimFast {}
          }

          Behavior on y {
            enabled: root.grown === 1

            Components.AnimFast {}
          }

          Rectangle {
            anchors.fill: parent
            anchors.margins: -Core.Style.spaceS
            radius: Core.Style.radiusM
            color: Core.Theme.alpha(Core.Theme.bg, card.isNew ? 0.35 : 0.7)

            border {
              color: root.dropId === card.modelData ? Core.Theme.success : root.picked === card.modelData ? Core.Theme.accent : Core.Theme.surfaceHover
              width: root.dropId === card.modelData || root.picked === card.modelData ? Core.Style.px(2) : Core.Style.borderThin
            }

            HoverHandler {
              cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
              onTapped: root.go(card.modelData, null)
            }
          }

          Components.Icon {
            anchors.centerIn: parent
            visible: card.isNew
            icon: "plus"
            size: Core.Style.fontXXXL
            color: Core.Theme.textMuted
          }

          Row {
            y: card.height + Core.Style.spaceS + Core.Style.spaceS
            width: card.width
            spacing: Core.Style.spaceS

            Rectangle {
              id: number

              implicitWidth: Core.Style.px(26)
              implicitHeight: Core.Style.px(26)
              radius: Core.Style.pill(height)
              color: card.inFront ? Core.Theme.accent : Core.Theme.alpha(Core.Theme.bg, 0.9)

              Components.Text {
                anchors.centerIn: parent
                text: card.modelData
                weight: Core.Style.weightBold
                color: card.inFront ? Core.Theme.bg : Core.Theme.text
              }
            }

            IconImage {
              anchors.verticalCenter: parent.verticalCenter
              implicitSize: Core.Style.px(18)
              visible: card.windows.length === 1
              source: visible ? Core.Icons.app(root.iconOf(card.windows[0])) : ""
            }

            // One window by its title, several by their apps: each has its own title then.
            Components.Text {
              anchors.verticalCenter: parent.verticalCenter
              width: Math.min(implicitWidth, card.width - x)
              text: card.isNew ? "New workspace" : card.windows.length === 1 ? card.windows[0].title : [...new Set(card.windows.map(window => root.nameOf(window)))].join(", ") || "Empty"
              color: card.isNew ? Core.Theme.textMuted : Core.Theme.text
            }
          }
        }
      }

      // === Windows ===
      // Beside the cards and not in them, so that one can be dragged across.
      Repeater {
        model: ScriptModel {
          values: root.windows
        }

        delegate: Rectangle {
          id: thumb

          required property var modelData

          readonly property var about: thumb.modelData.lastIpcObject
          readonly property int workspaceId: thumb.modelData.workspace?.id ?? 0
          readonly property point at: root.cardAt(Math.max(0, root.cards.indexOf(thumb.workspaceId)))
          readonly property bool alone: root.windowsOf(thumb.workspaceId).length === 1
          readonly property bool current: !thumb.alone && root.picked === thumb.workspaceId && root.pickedWindow === thumb.modelData
          readonly property bool waiting: thumb.workspaceId === root.focusedId && !picture.hasContent

          property bool counted: false

          function count(waits) {
            if (waits === thumb.counted)
              return;
            thumb.counted = waits;
            root.pending += waits ? 1 : -1;
          }

          onWaitingChanged: thumb.count(thumb.waiting)
          Component.onCompleted: thumb.count(thumb.waiting)
          Component.onDestruction: thumb.count(false)

          x: thumb.at.x + (thumb.about.at[0] - (thumb.modelData.monitor?.x ?? 0)) * root.shrink + (drag.active ? drag.activeTranslation.x : 0)
          // One in full screen covers the bar too: it is drawn as if it did not.
          y: thumb.at.y + (thumb.about.size[1] > root.height ? 0 : thumb.about.at[1] - (thumb.modelData.monitor?.y ?? 0) - (Config.Config.barPosition === "top" ? Core.Style.barHeight : 0)) * root.shrink + (drag.active ? drag.activeTranslation.y : 0)
          z: drag.active ? 3 : thumb.about.floating ? 2 : 1
          width: thumb.about.size[0] * root.shrink
          height: Math.min(root.height, thumb.about.size[1]) * root.shrink
          color: Core.Theme.surface
          visible: root.cards.includes(thumb.workspaceId)

          Behavior on x {
            enabled: root.grown === 1 && !drag.active

            Components.AnimFast {}
          }

          Behavior on y {
            enabled: root.grown === 1 && !drag.active

            Components.AnimFast {}
          }

          Behavior on width {
            enabled: root.grown === 1

            Components.AnimFast {}
          }

          Behavior on height {
            enabled: root.grown === 1

            Components.AnimFast {}
          }

          IconImage {
            anchors.centerIn: parent
            implicitSize: Core.Style.px(48)
            visible: !picture.hasContent
            source: visible ? Core.Icons.app(root.iconOf(thumb.modelData)) : ""
          }

          // One picture, taken on opening and again when the window has another size.
          ScreencopyView {
            id: picture

            anchors.fill: parent
            captureSource: thumb.modelData.wayland ?? null
          }

          onAboutChanged: {
            if (picture.hasContent)
              picture.captureFrame();
          }

          Rectangle {
            anchors.fill: parent
            opacity: root.grown
            color: Core.Theme.transparent

            border {
              color: drag.active || thumb.current || over.hovered ? Core.Theme.accent : Core.Theme.surfaceHover
              width: drag.active || thumb.current || over.hovered ? Core.Style.px(2) : thumb.alone ? 0 : Core.Style.borderThin
            }
          }

          Rectangle {
            anchors {
              left: parent.left
              bottom: parent.bottom
              margins: Core.Style.spaceXS
            }

            visible: !thumb.alone
            opacity: root.grown
            width: Math.min(label.implicitWidth + Core.Style.spaceS * 2, thumb.width - Core.Style.spaceS)
            height: Core.Style.px(24)
            radius: Core.Style.radiusS
            color: Core.Theme.alpha(Core.Theme.bgDark, 0.9)

            Row {
              id: label

              x: Core.Style.spaceS
              height: parent.height
              spacing: Core.Style.spaceXS

              IconImage {
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: Core.Style.px(14)
                source: Core.Icons.app(root.iconOf(thumb.modelData))
              }

              Components.Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(0, thumb.width - Core.Style.spaceS * 3 - x))
                text: thumb.modelData.title
                size: Core.Style.fontXS
              }
            }
          }

          HoverHandler {
            id: over

            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
          }

          TapHandler {
            onTapped: root.go(thumb.workspaceId, thumb.modelData)
          }

          DragHandler {
            id: drag

            target: null
            onCentroidChanged: {
              if (drag.active)
                root.dropId = root.idAt(drag.centroid.scenePosition.x, drag.centroid.scenePosition.y);
            }
            onActiveChanged: {
              if (!drag.active)
                root.move(thumb.modelData, root.dropId);
              root.dropId = 0;
            }
          }
        }
      }
    }

    Components.Text {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Core.Style.spaceM
      opacity: root.grown
      text: "Enter or a number goes there  ·  Shift and a number moves the window  ·  Tab picks another window  ·  or drag it"
      size: Core.Style.fontS
      color: Core.Theme.textMuted
    }
  }

  function _entry(window) {
    const id = window.wayland?.appId ?? "";
    return id !== "" && DesktopEntries.applications.values.length > 0 ? DesktopEntries.heuristicLookup(id) : null;
  }

  function iconOf(window) {
    return root._entry(window)?.icon || (window.wayland?.appId ?? "");
  }

  function nameOf(window) {
    return root._entry(window)?.name || (window.wayland?.appId ?? "");
  }
}
