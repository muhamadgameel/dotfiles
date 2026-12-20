pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* BluetoothPanel - the devices you own, one tap from connected
*
* Known devices are tiles, shown while the radio is off too. Pairing is its own
* section, and the radio scans only while that section is open.
*/
Components.SlidingPanel {
  id: root

  panelId: "bluetooth"
  contentSpacing: Core.Style.spaceM

  readonly property var _known: Services.Bluetooth.knownDevices
  readonly property var _connected: Services.Bluetooth.connectedDevices
  readonly property var _busy: [...root._known, ...Services.Bluetooth.nearbyNamed, ...Services.Bluetooth.nearbyUnnamed].find(device => Services.Bluetooth.isDeviceBusy(device)) ?? null

  property bool pairOpen: false
  property bool unnamedOpen: false

  // Forgetting a device takes a second click, as ending an app does.
  property var pendingForget: null
  property real _armedAt: 0

  headerIcon: Services.Bluetooth.statusIcon
  headerIconColor: !Services.Bluetooth.enabled ? Core.Theme.textMuted : root._connected.length > 0 ? Core.Theme.accent : Core.Theme.text
  headerTitle: {
    if (!Services.Bluetooth.available)
      return "No Bluetooth adapter";
    if (Services.Bluetooth.blocked)
      return "Bluetooth is blocked";
    if (Services.Bluetooth.turningOn)
      return "Turning Bluetooth on";
    if (!Services.Bluetooth.enabled)
      return "Bluetooth is off";
    if (root._busy)
      return `${Services.Bluetooth.getDeviceStatus(root._busy).replace("...", "")} ${Services.Bluetooth.deviceLabel(root._busy)}`;
    if (root._connected.length === 1)
      return `${Services.Bluetooth.deviceLabel(root._connected[0])} connected`;
    if (root._connected.length > 1)
      return `${root._connected.length} devices connected`;
    return "Bluetooth is on";
  }
  headerSubtitle: {
    if (!Services.Bluetooth.available)
      return "This computer has no Bluetooth radio";
    if (Services.Bluetooth.blocked)
      return "A switch or airplane mode holds it off";
    if (Services.Bluetooth.turningOn)
      return root._busy ? `Then connecting ${Services.Bluetooth.deviceLabel(root._busy)}` : "";
    if (!Services.Bluetooth.enabled)
      return root._known.length > 0 ? "Tap a device to turn it on and connect" : "Turn it on to pair a device";
    if (root._busy)
      return "";
    if (root._connected.length === 1) {
      const battery = Services.Bluetooth.getDeviceBatteryText(root._connected[0]);
      return battery !== "" ? `Battery ${battery}` : Services.Bluetooth.deviceKind(root._connected[0]);
    }
    if (root._connected.length > 1)
      return root._connected.map(device => Services.Bluetooth.deviceLabel(device)).join(", ");
    return root._known.length > 0 ? "Nothing connected" : "No devices yet";
  }

  onPairOpenChanged: {
    Services.Bluetooth.scanWanted = root.pairOpen;
    if (root.pairOpen && !Services.Bluetooth.enabled)
      Services.Bluetooth.setEnabled(true);
  }

  onClosed: {
    root.pairOpen = false;
    root.unnamedOpen = false;
    root.pendingForget = null;
  }

  function forget(device) {
    if (root.pendingForget !== device) {
      root.pendingForget = device;
      root._armedAt = Date.now();
      forgetTimeout.restart();
      return;
    }

    // The second click of a double-click lands here too.
    if (Date.now() - root._armedAt < Application.styleHints.mouseDoubleClickInterval)
      return;

    root.pendingForget = null;
    Services.Bluetooth.forgetDevice(device);
  }

  Timer {
    id: forgetTimeout

    interval: 5000
    onTriggered: root.pendingForget = null
  }

  // === Known devices ===
  GridLayout {
    Layout.fillWidth: true
    visible: Services.Bluetooth.available && root._known.length > 0
    columns: 2
    columnSpacing: Core.Style.spaceS
    rowSpacing: Core.Style.spaceS
    uniformCellWidths: true

    Repeater {
      model: ScriptModel {
        values: root._known
      }

      delegate: DeviceTile {}
    }
  }

  // === Pairing ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Bluetooth.available
    spacing: Core.Style.spaceXXS

    FoldRow {
      open: root.pairOpen
      text: root.pairOpen ? "Nearby" : "Pair a new device"
      onClicked: root.pairOpen = !root.pairOpen

      Components.Spinner {
        visible: root.pairOpen && Services.Bluetooth.discovering
        size: Core.Style.fontM
        color: Core.Theme.textDim
      }

      Components.Text {
        visible: root.pairOpen && Services.Bluetooth.discovering
        text: "Looking"
        size: Core.Style.fontS
        color: Core.Theme.textMuted
      }

      Components.Button {
        visible: root.pairOpen && Services.Bluetooth.enabled && !Services.Bluetooth.discovering
        text: "Look again"
        textSize: Core.Style.fontS
        textColor: Core.Theme.textDim
        padding: Core.Style.spaceXXS
        onClicked: Services.Bluetooth.startDiscovery()
      }
    }

    Repeater {
      model: ScriptModel {
        values: root.pairOpen ? Services.Bluetooth.nearbyNamed : []
      }

      delegate: NearbyRow {}
    }

    Components.Text {
      Layout.fillWidth: true
      Layout.leftMargin: Core.Style.iconSize + Core.Style.spaceS + Core.Style.spaceXS
      Layout.topMargin: Core.Style.spaceXS
      Layout.bottomMargin: Core.Style.spaceXS
      visible: root.pairOpen && Services.Bluetooth.nearbyNamed.length === 0
      text: Services.Bluetooth.discovering || Services.Bluetooth.turningOn ? "Put the device in pairing mode" : "Nothing found"
      color: Core.Theme.textMuted
    }

    FoldRow {
      visible: root.pairOpen && Services.Bluetooth.nearbyUnnamed.length > 0
      open: root.unnamedOpen
      text: Services.Bluetooth.nearbyUnnamed.length === 1 ? "1 device with no name" : `${Services.Bluetooth.nearbyUnnamed.length} devices with no name`
      onClicked: root.unnamedOpen = !root.unnamedOpen
    }

    Repeater {
      model: ScriptModel {
        values: root.pairOpen && root.unnamedOpen ? Services.Bluetooth.nearbyUnnamed : []
      }

      delegate: NearbyRow {}
    }
  }

  Components.EmptyState {
    Layout.fillWidth: true
    Layout.preferredHeight: Core.Style.controlHeightL * 2
    visible: !Services.Bluetooth.available
    icon: "bluetooth-off"
    message: "No Bluetooth adapter"
  }

  footer: Components.FormRow {
    visible: Services.Bluetooth.available
    label: "Bluetooth"
    toggleChecked: Services.Bluetooth.enabled
    onToggled: checked => Services.Bluetooth.setEnabled(checked)
  }

  // A row that opens and closes what is under it; its children sit at its right end.
  component FoldRow: Rectangle {
    id: fold

    property bool open: false
    property alias text: foldText.text
    default property alias trailing: foldCells.data

    signal clicked

    Layout.fillWidth: true
    implicitHeight: foldCells.implicitHeight + Core.Style.spaceXS * 2
    radius: Core.Style.radiusS
    color: foldHover.hovered ? Core.Theme.surface : Core.Theme.transparent

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: fold.clicked()
    }

    RowLayout {
      id: foldCells

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Core.Style.spaceXS
      anchors.rightMargin: Core.Style.spaceXS
      spacing: Core.Style.spaceS

      Components.Icon {
        Layout.preferredWidth: Core.Style.iconSize
        Layout.preferredHeight: Core.Style.iconSize
        icon: "chevron-right"
        size: Core.Style.fontM
        color: Core.Theme.textDim
        rotation: fold.open ? 90 : 0

        Behavior on rotation {
          Components.AnimFast {}
        }
      }

      Components.Text {
        id: foldText

        Layout.fillWidth: true
        color: Core.Theme.textDim
      }
    }

    HoverHandler {
      id: foldHover
    }
  }

  // A device you own: a tap connects or disconnects it.
  component DeviceTile: Components.Card {
    id: tile

    required property var modelData
    required property int index

    readonly property var device: tile.modelData
    readonly property string label: Services.Bluetooth.deviceLabel(tile.device)
    readonly property bool connected: tile.device?.connected ?? false
    readonly property bool busy: Services.Bluetooth.isDeviceBusy(tile.device)
    readonly property bool armed: root.pendingForget === tile.device
    readonly property string battery: Services.Bluetooth.getDeviceBatteryText(tile.device)

    // A connected device gets the full width, for its battery; so does the odd one left over.
    readonly property int _idle: root._known.length - root._connected.length
    readonly property bool wide: tile.connected || (tile._idle % 2 === 1 && tile.index === root._known.length - 1)

    readonly property color _tone: tile.armed ? Core.Theme.error : Core.Theme.accent
    readonly property bool _lit: tile.armed || tile.connected
    readonly property int _pad: (Core.Style.controlHeightL - Core.Style.controlHeightS) / 2

    Layout.fillWidth: true
    Layout.columnSpan: tile.wide ? 2 : 1
    implicitHeight: Core.Style.controlHeightL
    radius: Core.Style.radiusM

    interactive: !tile.busy
    backgroundColor: tile._lit ? Core.Theme.alpha(tile._tone, Core.Style.opacityTint) : Core.Theme.cardBg
    hoverColor: tile._lit ? Core.Theme.alpha(tile._tone, Core.Style.opacityTintStrong) : Core.Theme.surface
    activeColor: tile._lit ? Core.Theme.alpha(tile._tone, Core.Style.opacityTintStrong + Core.Style.opacityHover) : Core.Theme.surfaceActive

    // While a Forget waits for its second click, a click anywhere else only calls it off.
    onClicked: {
      if (tile.armed)
        root.forget(tile.device);
      else if (root.pendingForget)
        root.pendingForget = null;
      else
        Services.Bluetooth.activate(tile.device);
    }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: tile._pad
      anchors.rightMargin: Core.Style.spaceS
      spacing: Core.Style.spaceS

      Rectangle {
        Layout.preferredWidth: Core.Style.controlHeightS
        Layout.preferredHeight: Core.Style.controlHeightS
        radius: Core.Style.radiusM
        color: tile._lit ? tile._tone : Core.Theme.alpha(Core.Theme.text, Core.Style.opacityHover)

        Behavior on color {
          Components.AnimFast {}
        }

        Components.Icon {
          anchors.centerIn: parent
          visible: !tile.busy
          icon: tile.armed ? "trash" : Services.Bluetooth.getDeviceIcon(tile.device)
          size: Core.Style.fontXL
          color: tile._lit ? Core.Theme.bg : Core.Theme.textDim
        }

        Components.Spinner {
          anchors.centerIn: parent
          visible: tile.busy
          size: Core.Style.fontL
          color: tile._lit ? Core.Theme.bg : Core.Theme.accent
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        Components.Text {
          Layout.fillWidth: true
          text: tile.label
          weight: Core.Style.weightMedium
          color: tile.armed ? Core.Theme.error : Core.Theme.text
        }

        Components.Text {
          Layout.fillWidth: true
          text: tile.armed ? "Forget? Click again" : tile.busy ? Services.Bluetooth.getDeviceStatus(tile.device) : tile.connected ? "Connected, tap to disconnect" : "Tap to connect"
          size: Core.Style.fontXS
          color: tile.armed ? Core.Theme.error : Core.Theme.textDim
        }
      }

      ColumnLayout {
        visible: tile.battery !== "" && !tile.armed
        spacing: Core.Style.spaceXXS

        Components.Text {
          Layout.alignment: Qt.AlignRight
          text: tile.battery
          size: Core.Style.fontS
          color: Core.Theme.textDim
        }

        Rectangle {
          Layout.preferredWidth: Core.Style.px(44)
          Layout.preferredHeight: Core.Style.progressHeightS
          radius: height / 2
          color: Core.Theme.alpha(Core.Theme.text, Core.Style.opacityTint)

          Rectangle {
            width: parent.width * (tile.device?.battery ?? 0)
            height: parent.height
            radius: height / 2
            color: (tile.device?.battery ?? 1) <= 0.2 ? Core.Theme.warning : Core.Theme.accent
          }
        }
      }

      Components.Button {
        Layout.preferredWidth: Core.Style.px(22)
        Layout.preferredHeight: Core.Style.px(22)
        icon: "trash"
        iconSize: Core.Style.fontM
        padding: Core.Style.spaceXXS
        iconColor: Core.Theme.textDim
        tooltipText: "Forget this device"
        // Only while hovered: a half-width tile has no room to keep its place free.
        visible: tile.hovered && !tile.busy && !tile.armed
        onClicked: root.forget(tile.device)
      }
    }
  }

  // A device in range that is not paired: a tap pairs it, then connects it.
  component NearbyRow: Rectangle {
    id: nearby

    required property var modelData

    readonly property var device: nearby.modelData
    readonly property bool busy: Services.Bluetooth.isDeviceBusy(nearby.device)
    // One with no name of its own is told apart by the end of its address.
    readonly property string label: Services.Bluetooth.isNamed(nearby.device) ? Services.Bluetooth.deviceLabel(nearby.device) : `${Services.Bluetooth.deviceLabel(nearby.device)} ${(nearby.device?.address ?? "").slice(-5)}`

    Layout.fillWidth: true
    implicitHeight: nearbyCells.implicitHeight + Core.Style.spaceXS * 2
    radius: Core.Style.radiusS
    color: nearbyHover.hovered ? Core.Theme.surface : Core.Theme.transparent

    MouseArea {
      anchors.fill: parent
      enabled: !nearby.busy
      cursorShape: Qt.PointingHandCursor
      onClicked: Services.Bluetooth.activate(nearby.device)
    }

    RowLayout {
      id: nearbyCells

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Core.Style.spaceXS
      anchors.rightMargin: Core.Style.spaceXS
      spacing: Core.Style.spaceS

      Components.Icon {
        Layout.preferredWidth: Core.Style.iconSize
        Layout.preferredHeight: Core.Style.iconSize
        icon: Services.Bluetooth.getDeviceIcon(nearby.device)
        size: Core.Style.fontL
        color: Core.Theme.textDim
      }

      Components.Text {
        Layout.fillWidth: true
        text: nearby.label
        weight: Core.Style.weightBold
      }

      Components.Spinner {
        visible: nearby.busy
        size: Core.Style.fontM
        color: Core.Theme.textDim
      }

      Components.Text {
        text: nearby.busy ? Services.Bluetooth.getDeviceStatus(nearby.device).replace("...", "") : "Pair"
        size: Core.Style.fontS
        color: Core.Theme.textMuted
      }
    }

    HoverHandler {
      id: nearbyHover
    }
  }
}
