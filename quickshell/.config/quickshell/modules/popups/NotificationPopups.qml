pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* NotificationPopups - what just arrived, as the panel's cards
*
* A ring around the icon runs down with the time a card has left and stands still
* under the pointer, as the time does. The ones with no room yet are named on the
* edge under the stack.
*/
Variants {
  model: Quickshell.screens

  delegate: Loader {
    id: root

    required property ShellScreen modelData

    sourceComponent: PanelWindow {
      id: notifWindow

      // Hidden when there is nothing to show, so the window never blocks input
      // to what is behind it.
      //
      // Also hidden while the notification centre is open: both occupy the same
      // top-right corner, so popups drew straight over the panel's list.
      visible: Services.Notification.popups.length > 0 && Services.Panels.openPanel !== "notifications"

      screen: root.modelData
      color: Core.Theme.transparent
      WlrLayershell.namespace: "quickshell-notifications-" + (notifWindow.screen?.name ?? "unknown")
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      // Below the bar at the right edge, as a fixed full-height column rather than
      // one sized to the stack: that resized the layer surface on every arrival and
      // every dismissal, a compositor round trip each time. Same approach as
      // PanelFrame.
      anchors {
        top: true
        right: true
        bottom: true
      }

      margins {
        top: Core.Style.barHeight + Core.Style.spaceS - notifWindow.shadowRoom
        right: Core.Style.spaceM + Core.Style.spaceXS - notifWindow.shadowRoom
        bottom: Core.Style.spaceL
      }

      // Input only lands on the stack; the empty column below it passes clicks
      // through to whatever is underneath.
      mask: Region {
        item: notificationStack
      }

      readonly property int notifWidth: Core.Style.panelWidthWide

      readonly property int shadowRoom: Math.max(Core.Style.spaceXS, Core.Style.elevationRoom(2))

      // While a panel is open where the stack would be, the stack sits to its left, a
      // spaceM gap from it. The window is sized for the widest panel and never moves; only
      // the stack slides inside it, which needs no compositor round trip. The power
      // menu is in the middle of the screen, so nothing moves for it.
      readonly property int fullWidth: notifWindow.screen?.width ?? 0
      readonly property bool besidePanel: Services.Panels.openPanel !== "" && !Services.Panels.ownWindow.includes(Services.Panels.openPanel) && Services.Panels.isOpen(Services.Panels.openPanel, root.modelData) && Services.Panels.openPanelRight > fullWidth - Core.Style.spaceM - notifWidth
      readonly property int panelShift: Math.min(notifWindow.widestShift, fullWidth - Services.Panels.openPanelLeft)
      readonly property int widestShift: Core.Style.panelWidthWide + Core.Style.elevationRoom(2) + Core.Style.spaceM

      implicitWidth: notifWidth + (shadowRoom - Core.Style.spaceXS) * 2 + widestShift

      Components.AnimatedColumn {
        id: notificationStack

        anchors {
          top: parent.top
          right: parent.right
          rightMargin: notifWindow.besidePanel ? notifWindow.panelShift : 0
        }

        Behavior on anchors.rightMargin {
          Components.AnimNormal {}
        }

        fadeIn: false
        // From card to card: the room for the shadows around them overlaps.
        spacing: Core.Style.spaceS - notifWindow.shadowRoom * 2
        width: notifWindow.notifWidth + (notifWindow.shadowRoom - Core.Style.spaceXS) * 2

        Repeater {
          model: ScriptModel {
            values: Services.Notification.popups
            objectProp: "id"
          }

          delegate: Item {
            id: slot

            required property var modelData
            required property int index

            // How long its time has run, in ms: not while it waits for room, nor under the
            // pointer.
            property real spent: 0
            readonly property real timeLeft: slot.modelData.duration < 0 ? -1 : Math.max(0, 1 - slot.spent / slot.modelData.duration)
            property bool leaving: false

            // Only the first maxVisible have room on screen; the rest are queued
            // and named on the edge at the bottom of the stack. The column
            // skips invisible children entirely, so a queued card contributes no
            // height and no spacing.
            readonly property bool onScreen: slot.index < Services.Notification.maxVisible

            visible: slot.onScreen

            width: notificationStack.width
            height: card.implicitHeight + notifWindow.shadowRoom * 2

            function leave() {
              slot.leaving = true;
              slideAnimator.hide();
            }

            // A card slides in when it gets room, not when it is made. Newer ones can push
            // it back out: it waits hidden, or goes if it was on its way out.
            function place() {
              if (slot.onScreen)
                slideAnimator.show();
              else if (slot.leaving)
                Qt.callLater(id => Services.Notification.hidePopup(id), slot.modelData.id);
              else
                slideAnimator.setHidden();
            }

            Component.onCompleted: slot.place()
            onOnScreenChanged: slot.place()

            onTimeLeftChanged: {
              if (slot.timeLeft === 0)
                slot.leave();
            }

            // === Slide Animator ===
            Core.ShowHideAnimator {
              id: slideAnimator
              target: slot

              // In from the right, and back out to the right. The window ends a
              // hair short of the screen edge, so the travel is clipped there -
              // which is the point: the card reads as arriving from off-screen
              // rather than sliding around inside the stack.
              slideFrom: "right"

              onHideFinished: Services.Notification.hidePopup(slot.modelData.id)
            }

            ElapsedTimer {
              id: clock
            }

            // Thirty steps a second look smooth; an animation would draw 240 on this screen.
            Timer {
              interval: 33
              repeat: true
              running: slot.onScreen && slot.timeLeft > 0 && !slot.leaving && Services.Notification.pointedAt !== slot.modelData.id
              onRunningChanged: clock.restart()
              onTriggered: slot.spent += clock.restartMs()
            }

            // === Notification Card ===
            // Inside the animated slot, so ShowHideAnimator carries it.
            Components.Elevation {
              surface: card
              level: 2
              radius: card.radius
            }

            Components.NotificationCard {
              id: card

              // Opaque: what is under it is somebody's window.
              function tinted(strength) {
                return Qt.tint(Core.Theme.bg, Core.Theme.alpha(card.tone, strength));
              }

              anchors.fill: parent
              anchors.margins: notifWindow.shadowRoom

              app: slot.modelData.appName
              icon: slot.modelData.image
              picture: slot.modelData.picture
              title: slot.modelData.summary
              messages: [slot.modelData.body]
              actions: slot.modelData.actions
              // Only one that stays gets old enough to say so.
              age: Services.Time.age(slot.modelData.time).replace("now", "")
              urgent: slot.modelData.urgent

              chipSize: Core.Style.controlHeightM
              timeLeft: slot.timeLeft
              backgroundColor: card.tinted(0.12)
              hoverColor: card.tinted(Core.Style.opacityTintStrong)
              activeColor: card.tinted(Core.Style.opacityTintStrong + Core.Style.opacityHover)
              borderColor: Core.Theme.alpha(card.tone, 0.35)
              borderWidth: Core.Style.borderThin

              onHoveredChanged: {
                // The next card's entry comes before this one's exit.
                if (hovered)
                  Services.Notification.pointedAt = slot.modelData.id;
                else if (Services.Notification.pointedAt === slot.modelData.id)
                  Services.Notification.pointedAt = "";
              }

              // Out of the way, and kept in the panel.
              onRightClicked: slot.leave()

              onCloseClicked: {
                Services.Notification.remove([slot.modelData.id]);
                slot.leave();
              }

              // Answered, it has nothing left to say in the panel either.
              onActed: identifier => {
                const id = slot.modelData.id;
                if (Services.Notification.invokeAction(id, identifier))
                  Services.Notification.remove([id]);
              }
            }
          }
        }

        // === The ones with no room yet ===
        Item {
          id: edge

          readonly property var titles: Services.Notification.popups.slice(Services.Notification.maxVisible).map(row => row.summary)

          // What it last said, while it fades out.
          property string label: ""
          onTitlesChanged: {
            if (edge.titles.length > 0)
              edge.label = `${edge.titles.length} more: ${edge.titles.join(", ")}`;
          }

          width: notificationStack.width
          height: strip.y + strip.height
          visible: edge.titles.length > 0 || edge.opacity > 0
          enabled: edge.titles.length > 0
          opacity: edge.titles.length > 0 ? 1 : 0

          Behavior on opacity {
            Components.AnimNormal {}
          }

          Components.FoldRow {
            id: strip

            x: notifWindow.shadowRoom + Core.Style.spaceS
            // Just under the last card.
            y: notifWindow.shadowRoom - Core.Style.spaceS + Core.Style.spaceXXS
            width: parent.width - x * 2
            height: implicitHeight
            radius: 0
            bottomLeftRadius: Core.Style.radiusM
            bottomRightRadius: Core.Style.radiusM
            color: Qt.tint(Core.Theme.bg, Core.Theme.alpha(Core.Theme.surface, stripHover.hovered ? 0.8 : 0.3))
            border.color: Core.Theme.surfaceHover
            border.width: Core.Style.borderThin
            text: edge.label
            onClicked: Services.Panels.open("notifications", notifWindow.screen)
          }

          HoverHandler {
            id: stripHover
          }
        }
      }
    }
  }
}
