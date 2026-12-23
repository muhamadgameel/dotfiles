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
      visible: Services.Notification.activeList.count > 0 && Services.Panels.openPanel !== "notifications"

      screen: root.modelData
      color: Core.Theme.transparent
      WlrLayershell.namespace: "quickshell-notifications-" + (notifWindow.screen?.name ?? "unknown")
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      // Below the bar at the right edge, as a fixed full-height column rather than
      // one sized to the stack: that resized the layer surface on every arrival and
      // every dismissal, a compositor round trip each time. Same approach as
      // SlidingPanel.
      anchors {
        top: true
        right: true
        bottom: true
      }

      margins {
        top: Core.Style.barHeight + Core.Style.spaceL
        right: Core.Style.spaceL
        bottom: Core.Style.spaceL
      }

      // Input only lands on the stack; the empty column below it passes clicks
      // through to whatever is underneath.
      mask: Region {
        item: notificationStack
      }

      readonly property int notifWidth: Core.Style.panelWidthWide

      readonly property int shadowRoom: Math.max(Core.Style.spaceXS, Core.Style.elevationRoom(2))

      // While a panel is open on this screen the stack sits to its left, a
      // spaceM gap from the panel's surface (SlidingPanel's width and inset).
      // The window is sized for the widest panel and never moves; only the
      // stack slides inside it, which needs no compositor round trip. The power
      // menu is in the middle of the screen, so nothing moves for it.
      readonly property bool besidePanel: !["", "power", "launcher"].includes(Services.Panels.openPanel) && Services.Panels.isOpen(Services.Panels.openPanel, root.modelData)
      readonly property int panelShift: shiftFor(Services.Panels.openPanelWidth)

      function shiftFor(panelWidth) {
        return panelWidth + Math.max(Core.Style.spaceS, Core.Style.elevationRoom(2)) - 2 * Core.Style.spaceS + Core.Style.spaceM - Core.Style.spaceL - shadowRoom;
      }

      implicitWidth: notifWidth + (shadowRoom - Core.Style.spaceXS) * 2 + shiftFor(Core.Style.panelWidthWide)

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
          model: Services.Notification.activeList

          delegate: Item {
            id: slot

            required property var model
            required property int index

            property string notificationId: model.id
            property real timeLeft: 1

            // Only the first maxVisible have room on screen; the rest are queued
            // and named on the edge at the bottom of the stack. The column
            // skips invisible children entirely, so a queued card contributes no
            // height and no spacing.
            readonly property bool onScreen: slot.index < Services.Notification.maxVisible

            visible: slot.onScreen

            width: notificationStack.width
            height: card.implicitHeight + notifWindow.shadowRoom * 2

            Connections {
              target: Services.Notification

              function onAnimateAndRemove(notificationId) {
                if (notificationId === slot.notificationId)
                  slideAnimator.hide();
              }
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

              onHideFinished: Services.Notification.hidePopup(slot.notificationId)
            }

            // Entry is driven by having room, not just by being constructed: a
            // queued card has to animate in when one above it goes away.
            property bool _entered: false

            function _enter() {
              if (!slot.onScreen || slot._entered)
                return;
              slot._entered = true;
              slideAnimator.show();
            }

            onOnScreenChanged: {
              if (slot.onScreen) {
                slot._enter();
              } else {
                // Pushed back into the queue by newer arrivals. Park it in the
                // hidden state so a later promotion has something to animate from.
                slot._entered = false;
                slideAnimator.setHidden();
              }
            }

            onNotificationIdChanged: {
              slot._entered = false;
              slot._enter();
            }

            // Thirty steps a second look smooth; an animation would draw 240 on this screen.
            Timer {
              interval: 33
              repeat: true
              triggeredOnStart: true
              running: slot.onScreen && slot.timeLeft >= 0 && !card.hovered
              onTriggered: slot.timeLeft = Services.Notification.timeLeft(slot.notificationId)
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

              app: slot.model.appName
              icon: slot.model.image
              picture: slot.model.picture
              title: slot.model.summary
              messages: [slot.model.body]
              actions: Core.Utils.parseJson(slot.model.actionsJson)
              // Only one that stays gets old enough to say so.
              age: Services.Time.age(slot.model.timestamp.getTime()).replace("now", "")
              urgent: slot.model.urgency === Core.Enums.Urgency.Critical

              chipSize: Core.Style.controlHeightM
              timeLeft: slot.timeLeft
              backgroundColor: card.tinted(0.12)
              hoverColor: card.tinted(Core.Style.opacityTintStrong)
              activeColor: card.tinted(Core.Style.opacityTintStrong + Core.Style.opacityHover)
              borderColor: Core.Theme.alpha(card.tone, 0.35)
              borderWidth: Core.Style.borderThin

              onHoveredChanged: {
                if (hovered) {
                  Services.Notification.pauseTimeout(slot.notificationId);
                } else {
                  Services.Notification.resumeTimeout(slot.notificationId);
                }
              }

              // Out of the way, and kept in the panel.
              onRightClicked: slideAnimator.hide()

              onCloseClicked: {
                Services.Notification.removeFromHistory(slot.notificationId);
                slideAnimator.hide();
              }

              // Answered, it has nothing left to say in the panel either.
              onActed: identifier => {
                const id = slot.notificationId;
                if (Services.Notification.invokeAction(id, identifier))
                  Services.Notification.removeFromHistory(id);
              }
            }
          }
        }

        // === The ones with no room yet ===
        Item {
          id: edge

          readonly property var titles: {
            const list = Services.Notification.activeList;
            const waiting = [];
            for (let i = Services.Notification.maxVisible; i < list.count; i++)
              waiting.push(list.get(i).summary);
            return waiting;
          }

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
