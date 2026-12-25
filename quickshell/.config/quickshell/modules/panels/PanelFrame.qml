pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* PanelFrame - the window a panel opens in
*
* It grows out of the part of the bar the panel belongs to, and back into it. A panel
* opened over another one (Services.Panels.push) slides in beside it, and the frame takes
* the new page's size.
*
* Dismissal deliberately grabs nothing. A full-screen backdrop window doubled the window
* count, and a Hyprland focus grab swallowed the very click that dismissed the panel. The
* input region is the surface and nothing else, so every other click lands where it was
* aimed.
*/
PanelWindow {
  id: root

  // The panel it opens with.
  required property string first
  // What it grows out of, across the screen: { x, width }.
  required property var place
  // As it was on opening: a widget that changes its width must not move the open panel.
  property var from: null
  readonly property var _place: root.from ?? root.place

  readonly property bool isOpen: Services.Panels.rootPanel === root.first && (Services.Panels.targetScreen === null || Services.Panels.targetScreen === root.screen)
  readonly property bool atTop: Config.Config.barPosition === "top"

  // Transparent room around the surface for its shadow.
  readonly property int inset: Math.max(Core.Style.spaceS, Core.Style.elevationRoom(2))
  // Level with a tiled window below the bar, and with the islands at the sides.
  readonly property int barGap: Core.Style.barHeight + Core.Style.spaceS - root.inset
  readonly property int overhang: root.inset - Core.Style.spaceM

  // The window's real height once it has one; the screen's until then.
  readonly property int maxHeight: (root.height > 0 ? root.height : (root.screen?.height ?? 0) - root.barGap - Core.Style.spaceM) - root.inset * 2

  // === Pages ===
  // The panels in the frame, the first at the front. One that was left stays at the end
  // until it has slid out.
  property var pages: []
  property int current: 0
  // Which of them is in view; between two while they slide.
  property real at: 0
  // The one in view. Its slot sets it.
  property var page: null

  Behavior on at {
    enabled: root.grown > 0

    Components.AnimNormal {}
  }

  onAtChanged: {
    if (root.at === root.current && root.pages.length > root.current + 1)
      Qt.callLater(root._drop);
  }

  function _drop() {
    if (root.at === root.current)
      root.pages = root.pages.slice(0, root.current + 1);
  }

  Connections {
    target: Services.Panels

    function onPathChanged() {
      const path = Services.Panels.path;
      if (path[0] !== root.first)
        return;
      const back = path.length < root.pages.length && path.every((id, i) => id === root.pages[i]);
      if (!back)
        root.pages = path;
      root.current = path.length - 1;
      // A tick later, so that a new page has a place to slide in from.
      Qt.callLater(() => {
        root.at = root.current;
        body.forceActiveFocus();
      });
    }
  }

  // === Opening and closing ===
  // From 0, the part of the bar it belongs to, to 1, the panel.
  property real grown: 0

  Behavior on grown {
    Components.AnimNormal {
      id: growing
    }
  }

  function _grow() {
    root.grown = root.isOpen ? 1 : 0;
    if (root.isOpen)
      body.forceActiveFocus();
  }

  // A tick later: the frame is made open, and would have nothing to grow from.
  Component.onCompleted: {
    root.from = root.place;
    root.current = Services.Panels.path.length - 1;
    root.at = root.current;
    root.pages = Services.Panels.path;
    Qt.callLater(root._grow);
  }
  onIsOpenChanged: Qt.callLater(root._grow)

  visible: root.isOpen || root.grown > 0 || growing.running
  color: Core.Theme.transparent

  // Gone, so the loader may tear this down. A tick later: that destroys this object, which
  // must not happen from inside its own signal handler.
  onVisibleChanged: {
    if (!visible) {
      const id = root.first;
      Qt.callLater(() => Services.Panels.release(id));
    }
  }

  // === Window ===
  // One column of the screen that never moves or resizes: only the surface in it does.
  // Following the content with the window took a round trip to the compositor each time.
  implicitWidth: (({
        calendar: Core.Style.panelWidthDouble,
        systemstats: Core.Style.panelWidthLarge
      })[root.first] ?? Core.Style.panelWidthWide) - Core.Style.spaceS * 2 + root.inset * 2

  readonly property int windowLeft: Core.Utils.clamp(Math.round(root._place.x + root._place.width / 2 - root.implicitWidth / 2), -root.overhang, Math.max(0, (root.screen?.width ?? 0) - root.implicitWidth + root.overhang))

  anchors {
    top: true
    bottom: true
    left: true
  }

  margins {
    top: root.atTop ? root.barGap : Core.Style.spaceM
    bottom: root.atTop ? Core.Style.spaceM : root.barGap
    left: root.windowLeft
  }

  mask: Region {
    item: goal
  }

  WlrLayershell.namespace: `quickshell-${root.first}-panel`
  WlrLayershell.layer: WlrLayer.Overlay
  // Reserve nothing: a panel floats over the desktop, and anything else
  // retiles every window on the output each time one opens.
  WlrLayershell.exclusionMode: ExclusionMode.Ignore
  WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  // === Surface ===
  // Where the page belongs when the frame is open. The mask is this, so that it does not
  // have to follow the growing.
  Item {
    id: goal

    x: Core.Utils.clamp(root._place.x + root._place.width / 2 - root.windowLeft - width / 2, root.inset, root.width - root.inset - width)
    y: root.atTop ? root.inset : root.height - root.inset - height
    width: root.page?.width ?? 0
    height: root.page?.height ?? 0

    readonly property bool still: root.grown === 1 && !(root.page?.unfolding ?? false)

    Behavior on width {
      enabled: goal.still

      Components.AnimNormal {}
    }

    // The edge glides to a new height while the page is already laid out at it.
    Behavior on height {
      enabled: goal.still

      Components.AnimNormal {}
    }
  }

  Binding {
    target: Services.Panels
    property: "openPanelLeft"
    value: root.windowLeft + goal.x
    when: root.isOpen
    restoreMode: Binding.RestoreNone
  }

  Binding {
    target: Services.Panels
    property: "openPanelRight"
    value: root.windowLeft + goal.x + goal.width
    when: root.isOpen
    restoreMode: Binding.RestoreNone
  }

  Components.Elevation {
    surface: body
    level: 2
    radius: body.radius
    opacity: body.opacity
  }

  Rectangle {
    id: body

    function between(from, to) {
      return from + (to - from) * root.grown;
    }

    x: body.between(root._place.x - root.windowLeft, goal.x)
    y: root.atTop ? goal.y : goal.y + goal.height - height
    width: body.between(root._place.width, goal.width)
    height: body.between(Core.Style.widgetSize, goal.height)
    radius: body.between(Core.Style.widgetSize / 2, Core.Style.radiusL)
    opacity: Math.min(1, root.grown * 3)
    clip: true

    color: Core.Theme.panelBg
    border.color: Core.Theme.surfaceHover
    border.width: Core.Style.borderThin

    Behavior on color {
      Components.AnimFast {}
    }

    Behavior on border.color {
      Components.AnimFast {}
    }

    focus: root.isOpen

    Keys.onEscapePressed: Services.Panels.close()
    Keys.onPressed: event => {
      root.page?.keyPressed(event);
      if (!event.accepted && event.key === Qt.Key_Backspace && Services.Panels.path.length > 1) {
        event.accepted = true;
        Services.Panels.back();
      }
    }

    // Whether a click belongs to the panel, for Panels.dismiss(). On the
    // surface rather than on the input region beside it: hover events go to
    // the deepest item, and only an ancestor of the rows stays hovered
    // while the pointer is over a card or a button inside them.
    HoverHandler {
      onHoveredChanged: Services.Panels.pointerOverPanel = hovered
    }

    MouseArea {
      anchors.fill: parent
      onClicked: body.forceActiveFocus()
    }

    // The pages stay where they will be while the surface grows over them.
    Item {
      x: goal.x - body.x
      y: goal.y - body.y
      width: goal.width
      height: goal.height
      opacity: Math.max(0, root.grown * 1.6 - 0.6)

      Repeater {
        id: slots

        model: ScriptModel {
          values: root.pages
        }

        delegate: Loader {
          id: slot

          required property string modelData
          required property int index

          readonly property real offset: slot.index - root.at

          // The page underneath moves less, as if further away.
          x: slot.offset * goal.width * (slot.offset < 0 ? 0.3 : 1)
          opacity: 1 - Math.min(1, Math.abs(slot.offset))
          visible: opacity > 0
          // Tab and the pointer stay on the page in view.
          enabled: slot.index === root.current

          // A page under the one it opened on is made on the way back to it.
          property bool seen: false
          readonly property bool near: slot.enabled || Math.abs(slot.offset) < 1

          onNearChanged: slot.seen = slot.seen || slot.near
          Component.onCompleted: slot.seen = slot.seen || slot.near
          active: slot.seen

          source: Qt.resolvedUrl(`${Services.Panels.files[slot.modelData]}.qml`)

          Binding {
            target: root
            property: "page"
            value: slot.item
            when: slot.enabled && slot.item !== null
            restoreMode: Binding.RestoreNone
          }

          onLoaded: {
            item.maxHeight = Qt.binding(() => root.maxHeight); // qmllint disable missing-property
            item.revealed = Qt.binding(() => root.grown === 1); // qmllint disable missing-property
            item.nested = slot.index > 0; // qmllint disable missing-property
          }
        }
      }
    }
  }
}
