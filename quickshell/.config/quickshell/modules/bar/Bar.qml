import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services
import "widgets" as Widgets

/**
* Bar - the bar contents
*
* The clock is positioned absolutely at the centre of the bar, and the two side
* sections are anchored *to it* rather than sharing a row with it.
*
* A three-cell RowLayout cannot actually centre the middle cell: the side
* sections are sized by their content's minimums, so the centre lands wherever
* those happen to leave it.
*
* Anchoring the sections to the clock's edges gives both properties at once:
* the clock is always exactly centred, and neither section can reach it.
*/
Rectangle {
  id: root

  // The screen this bar is on, so per-monitor widgets can filter.
  property var screen: null

  // A widget asked for its panel. The id is one of Services.Panels.ids; the bar
  // only names it, and BarWindow does the routing.
  signal panelRequested(string panelId)

  // The widget a panel belongs to, as { x, width }: its frame grows out of that. The
  // quick settings button stands in for one that has none, or whose widget is hidden.
  function place(id) {
    const own = ({
        audio: volume,
        media: media,
        network: network,
        bluetooth: bluetooth,
        systemstats: stats,
        notifications: bell,
        calendar: clock
      })[id];
    const widget = own?.visible ? own : quick;
    return {
      x: widget.mapToItem(root, 0, 0).x,
      width: widget.width
    };
  }

  color: Core.Theme.barBg

  Behavior on color {
    Components.AnimFast {}
  }

  // ===================================================================
  // CENTRE - absolutely centred, never overlapped
  // ===================================================================
  Widgets.Clock {
    id: clock

    anchors.centerIn: parent
    visible: Config.Config.barShowClock

    onCalendarRequested: root.panelRequested("calendar")
  }

  // ===================================================================
  // LEFT
  // ===================================================================
  RowLayout {
    anchors.left: parent.left
    anchors.leftMargin: Core.Style.spaceM
    // Bounded by the clock, so the window title elides instead of running underneath it.
    anchors.right: clock.visible ? clock.left : parent.horizontalCenter
    anchors.rightMargin: Core.Style.spaceM
    anchors.verticalCenter: parent.verticalCenter

    spacing: Core.Style.spaceS

    Widgets.Launcher {
      visible: Config.Config.barShowLauncher
      onPanelRequested: root.panelRequested("launcher")
    }

    Widgets.Workspaces {
      screen: root.screen
    }

    Widgets.WindowTitle {
      // Shrinks to elide when the row is tight, but never grows past its own text.
      Layout.fillWidth: true
      Layout.maximumWidth: implicitWidth
      visible: Config.Config.barShowWindowTitle
    }

    // Takes up whatever the title does not, keeping the widgets left-packed.
    Components.Spacer {}
  }

  // ===================================================================
  // RIGHT
  // ===================================================================
  RowLayout {
    anchors.left: clock.visible ? clock.right : parent.horizontalCenter
    anchors.leftMargin: Core.Style.spaceM
    anchors.right: parent.right
    anchors.rightMargin: Core.Style.spaceM
    anchors.verticalCenter: parent.verticalCenter

    spacing: Core.Style.spaceS

    // Pushes everything to the right edge.
    Components.Spacer {}

    Widgets.Tray {
      id: tray

      visible: Config.Config.barShowTray && tray.shownItems.length > 0
    }

    Components.Divider {
      visible: tray.visible
      Layout.fillHeight: false
      Layout.preferredHeight: Core.Style.iconSize
      vertical: true
    }

    BarGroup {
      Widgets.KeyboardLayout {
        readonly property bool wanted: Config.Config.barShowKeyboardLayout && Services.KeyboardLayout.hasChoice && !Services.KeyboardLayout.isDefault
        visible: wanted
      }

      Widgets.Indicators {
        readonly property bool wanted: Services.Recorder.recording || Services.Privacy.screenShared
        visible: wanted
      }

      Widgets.Updates {
        readonly property bool wanted: Config.Config.barShowUpdates && Services.Updates.count > 0
        visible: wanted
      }

      // Only while it is on: left on by accident, it keeps the machine awake and
      // drains the battery. Quick Settings has the switch.
      Widgets.IdleInhibitor {
        readonly property bool wanted: Config.Config.barShowIdleInhibitor && Services.Idle.inhibited
        visible: wanted
      }
    }

    BarGroup {
      Widgets.Volume {
        id: volume

        visible: Config.Config.barShowVolume
        onPanelRequested: root.panelRequested("audio")
      }

      // Only while an app records.
      Widgets.Microphone {
        visible: Config.Config.barShowMicrophone && Services.Privacy.micInUse
        onPanelRequested: root.panelRequested("audio")
      }

      Widgets.Media {
        id: media

        visible: Config.Config.barShowMedia && Services.Media.hasPlayer
        onPanelRequested: root.panelRequested("media")
      }

      Widgets.Network {
        id: network

        visible: Config.Config.barShowNetwork
        onPanelRequested: root.panelRequested("network")
      }

      Widgets.Bluetooth {
        id: bluetooth

        visible: Config.Config.barShowBluetooth
        onPanelRequested: root.panelRequested("bluetooth")
      }
    }

    BarGroup {
      Widgets.SystemStats {
        id: stats

        visible: Config.Config.barShowSystemStats
        onPanelRequested: root.panelRequested("systemstats")
      }

      // Not while it sits on mains with nothing to report.
      Widgets.Battery {
        visible: Config.Config.barShowBattery && (isOnBattery || isCharging)
        onPanelRequested: root.panelRequested("systemstats")
      }
    }

    BarGroup {
      Widgets.NotificationBell {
        id: bell

        visible: Config.Config.barShowNotification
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
}
