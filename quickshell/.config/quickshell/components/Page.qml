import QtQuick
import QtQuick.Layouts

import "../core" as Core
import "../services" as Services
import "." as Components

/**
* Page - what a panel is made of
*
* - An optional header with icon, title, subtitle, close button and, on a page opened
*   over another one, a way back
* - A content area that scrolls once it outgrows the screen
*
* PanelFrame is the window around it. Open and closed live in Services.Panels: set
* `panelId` to one of its ids.
*
* Usage:
*   Page {
*       panelId: "audio"
*       headerIcon: "settings"
*       headerTitle: "Settings"
*
*       FormRow { label: "Option 1"; hasToggle: true }
*   }
*/
Item {
  id: root

  // === Required Properties ===
  // Panel identity in Services.Panels.
  property string panelId: ""

  // === Header Properties (shown when headerTitle is set) ===
  property string headerIcon: ""
  property string headerTitle: ""
  property string headerSubtitle: ""
  property color headerIconColor: Core.Theme.text
  property color headerSubtitleColor: Core.Theme.textDim
  // Controls at its end, such as the switch for what the page is about.
  property alias headerTools: header.tools

  // === Content Configuration ===
  property int contentSpacing: Core.Style.spaceL

  // === Content ===
  default property alias content: contentColumn.data

  // Content that stays put above the scrolling body - a toggle, a toolbar, a
  // list's own heading. Assign as a list:
  //
  //   pinned: [
  //     Components.FormRow { ... },
  //     RowLayout { ... }
  //   ]
  //
  // The body scrolls under it, with the panel's scrollbar, and a hairline shows
  // under the pinned part while it does.
  property alias pinned: pinnedColumn.data
  readonly property bool hasPinned: pinnedColumn.children.length > 0

  // The same under the body: it stays at the panel's bottom edge.
  property alias footer: footerColumn.data
  readonly property bool hasFooter: footerColumn.children.length > 0

  // Gap above the body: the usual padding, or - under a pinned area - half the
  // content spacing, with the other half above the scroll hairline. Together
  // they make the same gap as between any two rows.
  readonly property int _pinnedGap: Math.round(root.contentSpacing / 2)
  readonly property int _bodyTopPadding: root.hasPinned ? root._pinnedGap : Core.Style.panelPadding

  // === Signals ===
  signal opened
  signal closed
  // A key nothing inside the panel took. Set event.accepted to keep it.
  signal keyPressed(var event)

  // === State ===
  readonly property var screen: Services.Panels.targetScreen
  readonly property bool isOpen: Services.Panels.isOpen(root.panelId, root.screen)

  // PanelFrame sets these: the frame has finished opening, the page lies over another
  // one, and the most height there is.
  property bool revealed: false
  property bool nested: false
  property int maxHeight: 0

  readonly property bool hasHeader: headerTitle !== ""

  // === Sizing ===
  property int panelWidth: Core.Style.panelWidth
  // The content's share of it, from tokens so it is known before layout has run.
  readonly property int bodyWidth: root.width - Core.Style.panelPadding * 2

  width: root.panelWidth - Core.Style.spaceS * 2
  height: Core.Utils.clamp(root.wantedHeight, Core.Style.controlHeightL, Math.max(Core.Style.controlHeightL, root.maxHeight))

  property int wantedHeight: 0

  // Whether the content's height is already being animated by the content
  // itself - a section unfolding, say - judged by changes arriving on
  // back-to-back frames. The frame then follows it frame for frame: easing the edge on
  // top would restart that animation every frame to chase a moving target. A change that
  // arrives on its own still eases.
  property bool unfolding: false
  property real _lastChange: 0

  onWantedHeightChanged: {
    const now = Date.now();
    root.unfolding = now - root._lastChange < Core.Style.animFaster;
    root._lastChange = now;
  }

  // === Public API ===
  function close() {
    Services.Panels.close();
  }

  onIsOpenChanged: {
    if (root.isOpen)
      root.opened();
    else
      root.closed();
  }

  ColumnLayout {
    id: frameColumn

    anchors.fill: parent
    spacing: 0

    onImplicitHeightChanged: root.wantedHeight = implicitHeight
    Component.onCompleted: root.wantedHeight = implicitHeight

    // === Optional Header ===
    Components.PanelHeader {
      id: header

      Layout.fillWidth: true
      visible: root.hasHeader
      icon: root.headerIcon
      iconColor: root.headerIconColor
      title: root.headerTitle
      subtitle: root.headerSubtitle
      subtitleColor: root.headerSubtitleColor
      nested: root.nested
      onBackClicked: Services.Panels.back()
      onCloseClicked: root.close()
    }

    Components.Divider {
      visible: root.hasHeader
    }

    // === Optional Pinned Area ===
    ColumnLayout {
      id: pinnedColumn

      Layout.fillWidth: true
      Layout.leftMargin: Core.Style.panelPadding
      Layout.rightMargin: Core.Style.panelPadding
      Layout.topMargin: Core.Style.panelPadding
      visible: root.hasPinned
      spacing: root.contentSpacing
    }

    // Only while the body is scrolled beneath the pinned area, so it reads as
    // "more above" rather than as a divider that is always there.
    Rectangle {
      Layout.fillWidth: true
      Layout.topMargin: root._pinnedGap
      Layout.preferredHeight: Core.Style.borderThin
      visible: root.hasPinned
      color: Core.Theme.surfaceHover
      opacity: scrollArea.contentY > 0 ? 1 : 0

      Behavior on opacity {
        Components.AnimFast {}
      }
    }

    // === Content Area ===
    Components.ScrollArea {
      id: scrollArea

      Layout.fillWidth: true
      Layout.fillHeight: true

      // What the content would like to be: the number that ends up driving
      // the whole window's height.
      Layout.preferredHeight: contentColumn.implicitHeight + root._bodyTopPadding + Core.Style.panelPadding

      // So it can still be squeezed once the content exceeds the cap.
      Layout.minimumHeight: 0

      contentWidth: width
      contentHeight: contentColumn.implicitHeight + root._bodyTopPadding + Core.Style.panelPadding

      ColumnLayout {
        id: contentColumn

        x: Core.Style.panelPadding
        y: root._bodyTopPadding
        width: scrollArea.width - Core.Style.panelPadding * 2
        spacing: root.contentSpacing
      }
    }

    // === Optional Footer ===
    ColumnLayout {
      id: footerColumn

      Layout.fillWidth: true
      Layout.leftMargin: Core.Style.panelPadding
      Layout.rightMargin: Core.Style.panelPadding
      Layout.bottomMargin: Core.Style.panelPadding
      visible: root.hasFooter
      spacing: root.contentSpacing
    }
  }
}
