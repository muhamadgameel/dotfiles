import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services
import "widgets" as Widgets

/**
* Bar - the bar contents, on three islands
*
* The middle one is always at the centre of the screen, and the two side ones stop short
* of it: a RowLayout of three cells cannot do that, because the side cells push the middle
* one wherever their contents leave it.
*
* In the right one, what comes and goes is on the left, so that nothing to the right of
* it moves.
*/
Item {
  id: root

  // The screen this bar is on, so per-monitor widgets can filter.
  property var screen: null

  // The islands, for the window's input region.
  readonly property var islands: [leftIsland, centreIsland, rightIsland]

  // A widget asked for its panel. The id is one of Services.Panels.ids; the bar
  // only names it, and BarWindow does the routing.
  signal panelRequested(string panelId)

  // The widget a panel belongs to, as { x, width }: its frame grows out of that. The
  // quick settings button stands in for one that has none, or whose widget is hidden.
  function place(id) {
    const own = ({
        media: volume,
        network: network,
        bluetooth: bluetooth,
        systemstats: stats,
        notifications: bell,
        calendar: centreIsland.clock,
        launcher: centreIsland.clock
      })[id];
    const widget = own?.visible ? own : quick;
    return {
      x: widget.mapToItem(root, 0, 0).x,
      width: widget.width
    };
  }

  readonly property int islandY: Config.Config.barPosition === "top" ? Core.Style.islandGap : root.height - Core.Style.islandGap - Core.Style.islandHeight

  Island {
    id: leftIsland

    x: Core.Style.spaceM
    y: root.islandY
    room: centreIsland.x - Core.Style.spaceM * 2

    Widgets.Launcher {
      visible: Config.Config.barShowLauncher
      onPanelRequested: root.panelRequested("launcher")
    }

    Widgets.Workspaces {
      screen: root.screen
    }

    Widgets.WindowTitle {
      // Shrinks to elide when the island is out of room, but never grows past its text.
      Layout.fillWidth: true
      Layout.maximumWidth: implicitWidth
      visible: Config.Config.barShowWindowTitle && implicitWidth > 0
    }
  }

  CentreIsland {
    id: centreIsland

    screenWidth: root.width
    y: root.islandY
    onPanelRequested: panelId => root.panelRequested(panelId)
    // The launcher takes its place, and would let it shine through.
    opacity: Services.Panels.isOpen("launcher", root.screen) ? 0 : 1
    onReminderRequested: Services.Panels.toggle("launcher", root.screen, "remind ")

    Behavior on opacity {
      Components.AnimFast {}
    }
  }

  Island {
    id: rightIsland

    anchors.right: parent.right
    anchors.rightMargin: Core.Style.spaceM
    y: root.islandY
    room: root.width - centreIsland.x - centreIsland.width - Core.Style.spaceM * 2

    // === Only while there is something to say ===

    Widgets.Tray {
      visible: Config.Config.barShowTray && shownItems.length > 0
    }

    Widgets.KeyboardLayout {
      shown: Config.Config.barShowKeyboardLayout && Services.KeyboardLayout.hasChoice && !Services.KeyboardLayout.isDefault
    }

    Widgets.BarButton {
      shown: Services.Privacy.screenShared
      icon: "monitor"
      iconColor: Core.Theme.warning
      tooltipText: "An app is sharing the screen or a window"
    }

    Widgets.Updates {
      shown: Config.Config.barShowUpdates && Services.Updates.count > 0
    }

    // Only while it is on: left on by accident, it keeps the machine awake and
    // drains the battery. Quick Settings has the switch.
    Widgets.IdleInhibitor {
      shown: Config.Config.barShowIdleInhibitor && Services.Idle.inhibited
    }

    // Only while an app records.
    Widgets.Microphone {
      shown: Config.Config.barShowMicrophone && Services.Privacy.micInUse
      onPanelRequested: root.panelRequested("media")
    }

    // === Always there ===

    Widgets.SystemStats {
      id: stats

      shown: Config.Config.barShowSystemStats
      onPanelRequested: root.panelRequested("systemstats")
    }

    Widgets.Network {
      id: network

      shown: Config.Config.barShowNetwork
      onPanelRequested: root.panelRequested("network")
    }

    Widgets.Bluetooth {
      id: bluetooth

      shown: Config.Config.barShowBluetooth
      onPanelRequested: root.panelRequested("bluetooth")
    }

    Widgets.Volume {
      id: volume

      shown: Config.Config.barShowVolume
      onPanelRequested: root.panelRequested("media")
    }

    // Not while it sits on mains with nothing to report.
    Widgets.Battery {
      shown: Config.Config.barShowBattery && (isOnBattery || isCharging)
      onPanelRequested: root.panelRequested("systemstats")
    }

    Widgets.NotificationBell {
      id: bell

      shown: Config.Config.barShowNotification
      onPanelRequested: root.panelRequested("notifications")
    }

    Widgets.BarButton {
      id: quick

      icon: "dashboard"
      tooltipText: "Quick settings"
      onClicked: root.panelRequested("quicksettings")
    }
  }
}
