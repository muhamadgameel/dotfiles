pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* OSD - the volume or brightness over a fullscreen window
*
* Everywhere else the island in the middle of the bar shows it. One Loader per screen,
* which exists only from show to the end of the hide animation.
*
* It draws the payload the caller passed to Services.OSD.show(). Every field
* is read with a default, so a caller that omits one gets a sane value.
*/
Variants {
  id: root

  model: Quickshell.screens

  delegate: Loader {
    id: osdLoader

    required property var modelData
    property var screen: modelData

    // The window in front covers the bar on this screen.
    readonly property bool covered: {
      const toplevel = Hyprland.activeToplevel;
      const window = toplevel?.wayland;
      return (window?.fullscreen ?? false) && toplevel.workspace === Hyprland.focusedWorkspace && window.screens.includes(osdLoader.modelData);
    }
    readonly property bool wanted: osdLoader.covered && Services.OSD.showing

    active: false

    onWantedChanged: {
      if (osdLoader.wanted)
        osdLoader.active = true;
      else
        osdLoader.item?.hide(); // qmllint disable missing-property
    }

    sourceComponent: PanelWindow {
      id: osdWindow

      screen: osdLoader.screen
      color: Core.Theme.transparent
      WlrLayershell.namespace: "quickshell-osd-" + (osdWindow.screen?.name ?? "unknown")
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      // An empty region: the OSD takes no input, and clicks reach what is under it.
      mask: Region {}

      // Bottom centre, clear of the notification stack and the panels at the top right.
      anchors.bottom: true
      margins.bottom: Core.Style.osdMargin

      readonly property int shadowRoom: Math.max(Core.Style.spaceXS, Core.Style.elevationRoom(2))

      implicitWidth: Core.Style.osdWidth + (shadowRoom - Core.Style.spaceXS) * 2
      implicitHeight: Core.Style.osdHeight + (shadowRoom - Core.Style.spaceXS) * 2

      Component.onCompleted: animator.show()

      function hide() {
        animator.hide();
      }

      Core.ShowHideAnimator {
        id: animator
        target: content
        slideFrom: "none"
        hiddenScale: Core.Style.popHiddenScale
        // A larger surface than a tooltip, so it settles rather than overshoots.
        showDuration: Core.Style.duration(Core.Style.animNormal)
        hideDuration: Core.Style.duration(Core.Style.animNormal)
        showEasing: Core.Style.easeStandard
        hideEasing: Core.Style.easeExit
        // Wanted again while it was going: a fresh level must not lose its window.
        onHideFinished: {
          if (osdLoader.wanted)
            animator.setVisible();
          else
            osdLoader.active = false;
        }
      }

      Item {
        id: content
        anchors.fill: parent

        Components.Elevation {
          surface: osdBody
          level: 2
          radius: osdBody.radius
        }

        Rectangle {
          id: osdBody

          anchors.fill: parent
          anchors.margins: osdWindow.shadowRoom
          radius: Core.Style.radiusL
          color: Core.Theme.panelBg
          border.color: Core.Theme.surfaceHover
          border.width: Core.Style.borderThin

          Components.ProgressRow {
            anchors.fill: parent
            anchors.margins: Core.Style.spaceM
            icon: Services.OSD.payload.icon ?? ""
            iconColor: Services.OSD.payload.iconColor ?? Core.Theme.text
            value: Services.OSD.payload.value ?? 0
            maxValue: Services.OSD.payload.maxValue ?? 1
            progressColor: Services.OSD.payload.progressColor ?? Core.Theme.accent
            valueText: Services.OSD.payload.valueText ?? ""
          }
        }
      }
    }
  }
}
