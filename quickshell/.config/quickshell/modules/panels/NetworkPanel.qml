pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* NetworkPanel - whether you are online, and the networks you can join
*
* The connection and the saved networks in range are tiles. Everyone else's
* networks sit in a list that opens by itself when nothing is connected.
*/
Components.SlidingPanel {
  id: root

  panelId: "network"
  contentSpacing: Core.Style.spaceM

  readonly property bool _wired: Services.Network.ethernetConnected
  readonly property string _status: Services.Network.connectivityStatus
  readonly property string _name: root._wired ? "Ethernet" : Services.Network.wifiSSID
  readonly property bool _online: Services.Network.isConnected && root._status === "full"
  readonly property bool _cutOff: Services.Network.isConnected && ["portal", "limited", "none"].includes(root._status)

  readonly property var _saved: Services.Network.savedNetworks
  readonly property var _strong: Services.Network.otherNetworks.filter(n => n.signal >= Services.Network.weakSignal)
  readonly property var _weak: Services.Network.otherNetworks.filter(n => n.signal < Services.Network.weakSignal)
  readonly property bool _looking: Services.Network.scanning || Services.Network.searching

  // Open from the start when there is nothing to stay on; a click takes over.
  property bool listOpen: !Services.Network.isConnected
  property bool weakOpen: false
  // "wifi" or "ethernet": the tile whose details are open.
  property string detailsOf: ""

  // Forgetting a network takes a second click.
  property string pendingForget: ""
  property real _armedAt: 0

  headerIcon: Services.Network.connectionIcon
  headerIconColor: root._online ? Core.Theme.success : root._cutOff ? Core.Theme.warning : Services.Network.isConnected ? Core.Theme.accent : Core.Theme.textMuted
  headerTitle: {
    if (Services.Network.connecting)
      return `Joining ${Services.Network.connectingTo}`;
    if (Services.Network.isConnected) {
      if (root._status === "portal")
        return `Sign in to ${root._name}`;
      if (root._online)
        return `Online through ${root._name}`;
      return root._cutOff ? `${root._name} has no internet` : `Connected to ${root._name}`;
    }
    if (!Services.Network.wifiEnabled)
      return "Wi-Fi is off";
    return Services.Network.searching ? "Looking for networks" : "Not connected";
  }
  headerSubtitle: {
    if (Services.Network.connecting)
      return "";
    if (Services.Network.isConnected) {
      if (root._status === "portal")
        return "This network wants you to log in";
      if (root._cutOff)
        return "Connected, but the internet does not answer";
      const speed = `${Core.Icons.get("arrow-down")} ${Core.Utils.formatSpeed(Services.SystemStats.netDownSpeed)}  ${Core.Icons.get("arrow-up")} ${Core.Utils.formatSpeed(Services.SystemStats.netUpSpeed)}`;
      return root._wired ? speed : `Signal ${Services.Network.wifiSignal}%  ${speed}`;
    }
    if (!Services.Network.wifiEnabled)
      return "Turn it on to see networks";
    const saved = root._saved.length;
    return saved === 0 ? "No saved network in range" : saved === 1 ? "1 saved network in range" : `${saved} saved networks in range`;
  }

  // One scan per open: connected, NetworkManager remembers little but the
  // network in use, and the saved ones in range would not show.
  onOpened: Services.Network.scan(true)

  onListOpenChanged: {
    Services.Network.listOpen = root.listOpen;
    if (root.listOpen && Services.Network.isConnected)
      Services.Network.scan(true);
  }

  onDetailsOfChanged: {
    if (root.detailsOf !== "")
      Services.Network.refreshAll();
  }

  onClosed: root.pendingForget = ""

  function forget(ssid) {
    if (root.pendingForget !== ssid) {
      root.pendingForget = ssid;
      root._armedAt = Date.now();
      forgetTimeout.restart();
      return;
    }

    // The second click of a double-click lands here too.
    if (Date.now() - root._armedAt < Application.styleHints.mouseDoubleClickInterval)
      return;

    root.pendingForget = "";
    Services.Network.forget(ssid);
  }

  Timer {
    id: forgetTimeout

    interval: 5000
    onTriggered: root.pendingForget = ""
  }

  Components.StatusBanner {
    Layout.fillWidth: true
    visible: Services.Network.lastError !== "" && Services.Network.passwordRequiredFor === ""
    message: Services.Network.lastError
  }

  Components.Button {
    Layout.fillWidth: true
    visible: Services.Network.isConnected && root._status === "portal"
    variant: "primary"
    text: "Open the sign-in page"
    onClicked: Services.Network.openSignIn()
  }

  // === What is connected ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Network.isConnected
    spacing: Core.Style.spaceS

    ConnectionTile {
      visible: root._wired
      kind: "ethernet"
      icon: "network"
      title: "Ethernet"
      line: "Connected by cable"
    }

    ConnectionTile {
      visible: Services.Network.wifiConnected
      kind: "wifi"
      icon: Services.Network.getSignalIcon(Services.Network.wifiSignal)
      title: Services.Network.wifiSSID
      line: Services.Network.disconnectingFrom === Services.Network.wifiSSID ? "Disconnecting..." : Services.Network.wifiSecurity !== "" && Services.Network.wifiSecurity !== "--" ? `Connected, ${Services.Network.wifiSecurity}` : "Connected"
    }
  }

  // === Saved networks in range ===
  GridLayout {
    Layout.fillWidth: true
    visible: Services.Network.wifiEnabled && root._saved.length > 0
    columns: 2
    columnSpacing: Core.Style.spaceS
    rowSpacing: Core.Style.spaceS
    uniformCellWidths: true

    Repeater {
      model: ScriptModel {
        values: root._saved.map(n => n.ssid)
      }

      delegate: SavedTile {}
    }
  }

  PasswordPrompt {
    visible: root._saved.some(n => n.ssid === Services.Network.passwordRequiredFor)
    ssid: Services.Network.passwordRequiredFor
  }

  // === Everyone else's ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Network.wifiEnabled
    spacing: Core.Style.spaceXXS

    Components.FoldRow {
      open: root.listOpen
      text: {
        if (root.listOpen)
          return Services.Network.isConnected || root._saved.length > 0 ? "Other networks" : "Networks";
        const count = Services.Network.otherNetworks.length;
        return count === 0 ? "Other networks" : count === 1 ? "1 other network" : `${count} other networks`;
      }
      onClicked: root.listOpen = !root.listOpen

      Components.Spinner {
        visible: root.listOpen && root._looking
        size: Core.Style.fontM
        color: Core.Theme.textDim
      }

      Components.Text {
        visible: root.listOpen && root._looking
        text: "Looking"
        size: Core.Style.fontS
        color: Core.Theme.textMuted
      }

      Components.Button {
        visible: root.listOpen && !root._looking && Services.Network.canScan
        text: "Look again"
        textSize: Core.Style.fontS
        textColor: Core.Theme.textDim
        padding: Core.Style.spaceXXS
        onClicked: Services.Network.scan(true)
      }
    }

    Repeater {
      model: ScriptModel {
        values: root.listOpen ? root._strong.map(n => n.ssid) : []
      }

      delegate: NetworkRow {}
    }

    Components.Text {
      Layout.fillWidth: true
      Layout.leftMargin: Core.Style.iconSize + Core.Style.spaceS + Core.Style.spaceXS
      Layout.topMargin: Core.Style.spaceXS
      Layout.bottomMargin: Core.Style.spaceXS
      visible: root.listOpen && Services.Network.otherNetworks.length === 0
      text: root._looking ? "Looking for networks" : "No other network in range"
      color: Core.Theme.textMuted
    }

    Components.FoldRow {
      visible: root.listOpen && root._weak.length > 0
      open: root.weakOpen
      text: root._weak.length === 1 ? "1 weaker network" : `${root._weak.length} weaker networks`
      onClicked: root.weakOpen = !root.weakOpen
    }

    Repeater {
      model: ScriptModel {
        values: root.listOpen && root.weakOpen ? root._weak.map(n => n.ssid) : []
      }

      delegate: NetworkRow {}
    }
  }

  footer: Components.FormRow {
    label: "Wi-Fi"
    toggleChecked: Services.Network.wifiEnabled
    onToggled: checked => Services.Network.setWifiEnabled(checked)
  }

  // What is connected. A tap opens its addresses, and for Wi-Fi the way out.
  component ConnectionTile: Rectangle {
    id: tile

    required property string kind
    property string icon: ""
    property string title: ""
    property string line: ""

    readonly property bool open: root.detailsOf === tile.kind
    // The addresses the service has belong to the cable when both are up.
    readonly property bool hasDetails: tile.kind === (root._wired ? "ethernet" : "wifi")
    readonly property bool armed: tile.kind === "wifi" && root.pendingForget !== "" && root.pendingForget === tile.title
    readonly property int _pad: (Core.Style.controlHeightL - Core.Style.controlHeightS) / 2

    Layout.fillWidth: true
    implicitHeight: tileColumn.implicitHeight
    radius: Core.Style.radiusM
    color: Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint)

    ColumnLayout {
      id: tileColumn

      width: parent.width
      spacing: 0

      Item {
        Layout.fillWidth: true
        implicitHeight: Core.Style.controlHeightL

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.detailsOf = tile.open ? "" : tile.kind
        }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: tile._pad
          anchors.rightMargin: Core.Style.spaceM
          spacing: Core.Style.spaceS

          Rectangle {
            Layout.preferredWidth: Core.Style.controlHeightS
            Layout.preferredHeight: Core.Style.controlHeightS
            radius: Core.Style.radiusM
            color: Core.Theme.accent

            Components.Icon {
              anchors.centerIn: parent
              icon: tile.icon
              size: Core.Style.fontXL
              color: Core.Theme.bg
            }
          }

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Components.Text {
              Layout.fillWidth: true
              text: tile.title
              weight: Core.Style.weightMedium
            }

            Components.Text {
              Layout.fillWidth: true
              text: tile.line
              size: Core.Style.fontXS
              color: Core.Theme.textDim
            }
          }

          Components.Icon {
            icon: "chevron-right"
            size: Core.Style.fontM
            color: Core.Theme.textDim
            rotation: tile.open ? 90 : 0

            Behavior on rotation {
              Components.AnimFast {}
            }
          }
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: tile._pad
        Layout.rightMargin: Core.Style.spaceM
        Layout.bottomMargin: Core.Style.spaceS
        visible: tile.open && tile.hasDetails
        spacing: Core.Style.spaceXXS

        Repeater {
          model: [["Address", Services.Network.activeIP.split("/")[0]], ["Router", Services.Network.activeGateway], ["DNS", Services.Network.activeDNS], ["Interface", Services.Network.activeInterface]]

          delegate: RowLayout {
            id: detail

            required property var modelData

            Layout.fillWidth: true
            spacing: Core.Style.spaceM

            Components.Text {
              Layout.preferredWidth: Core.Style.px(64)
              Layout.alignment: Qt.AlignTop
              text: detail.modelData[0]
              size: Core.Style.fontS
              color: Core.Theme.textDim
            }

            Components.Text {
              Layout.fillWidth: true
              text: detail.modelData[1] || "--"
              size: Core.Style.fontS
              wrapMode: Text.Wrap
              maximumLineCount: 2
            }
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: tile._pad
        Layout.rightMargin: Core.Style.spaceM
        Layout.bottomMargin: Core.Style.spaceS
        visible: tile.open && tile.kind === "wifi"
        spacing: Core.Style.spaceS

        Components.Button {
          variant: "secondary"
          text: "Disconnect"
          textSize: Core.Style.fontS
          padding: Core.Style.spaceXS
          onClicked: Services.Network.disconnect(tile.title)
        }

        Components.Button {
          variant: "secondary"
          text: tile.armed ? "Click again to forget" : "Forget"
          textSize: Core.Style.fontS
          textColor: tile.armed ? Core.Theme.error : Core.Theme.text
          padding: Core.Style.spaceXS
          onClicked: root.forget(tile.title)
        }

        Components.Spacer {}
      }
    }
  }

  // A saved network in range: a tap joins it.
  component SavedTile: Components.Card {
    id: saved

    required property string modelData
    required property int index

    readonly property var network: Services.Network.networks[saved.modelData] ?? ({})
    readonly property string ssid: saved.modelData
    readonly property bool joining: Services.Network.connectingTo === saved.ssid
    readonly property bool busy: saved.joining || Services.Network.forgettingNetwork === saved.ssid
    readonly property bool armed: root.pendingForget === saved.ssid
    // The odd one left over gets the full width.
    readonly property bool wide: root._saved.length % 2 === 1 && saved.index === root._saved.length - 1
    readonly property int _pad: (Core.Style.controlHeightL - Core.Style.controlHeightS) / 2

    Layout.fillWidth: true
    Layout.columnSpan: saved.wide ? 2 : 1
    implicitHeight: Core.Style.controlHeightL
    radius: Core.Style.radiusM

    interactive: !saved.busy
    backgroundColor: saved.armed ? Core.Theme.alpha(Core.Theme.error, Core.Style.opacityTint) : Core.Theme.cardBg
    hoverColor: saved.armed ? Core.Theme.alpha(Core.Theme.error, Core.Style.opacityTintStrong) : Core.Theme.surface

    // While a Forget waits for its second click, a click anywhere else only calls it off.
    onClicked: {
      if (saved.armed)
        root.forget(saved.ssid);
      else if (root.pendingForget !== "")
        root.pendingForget = "";
      else
        Services.Network.connect(saved.ssid);
    }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: saved._pad
      anchors.rightMargin: Core.Style.spaceS
      spacing: Core.Style.spaceS

      Rectangle {
        Layout.preferredWidth: Core.Style.controlHeightS
        Layout.preferredHeight: Core.Style.controlHeightS
        radius: Core.Style.radiusM
        color: saved.armed ? Core.Theme.error : Core.Theme.alpha(Core.Theme.text, Core.Style.opacityHover)

        Components.Icon {
          anchors.centerIn: parent
          visible: !saved.busy
          icon: saved.armed ? "trash" : Services.Network.getSignalIcon(saved.network.signal ?? 0)
          size: Core.Style.fontXL
          color: saved.armed ? Core.Theme.bg : Core.Theme.textDim
        }

        Components.Spinner {
          anchors.centerIn: parent
          visible: saved.busy
          size: Core.Style.fontL
          color: Core.Theme.accent
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        Components.Text {
          Layout.fillWidth: true
          text: saved.ssid
          weight: Core.Style.weightMedium
          color: saved.armed ? Core.Theme.error : Core.Theme.text
        }

        Components.Text {
          Layout.fillWidth: true
          text: saved.armed ? "Forget? Click again" : saved.joining ? "Joining..." : saved.busy ? "Forgetting..." : Services.Network.isConnected ? "Saved, tap to switch" : "Saved, tap to join"
          size: Core.Style.fontXS
          color: saved.armed ? Core.Theme.error : Core.Theme.textDim
        }
      }

      Components.Button {
        Layout.preferredWidth: Core.Style.px(22)
        Layout.preferredHeight: Core.Style.px(22)
        icon: "trash"
        iconSize: Core.Style.fontM
        padding: Core.Style.spaceXXS
        iconColor: Core.Theme.textDim
        tooltipText: "Forget this network"
        // Only while hovered: a half-width tile has no room to keep its place free.
        visible: saved.hovered && !saved.busy && !saved.armed
        onClicked: root.forget(saved.ssid)
      }
    }
  }

  // Someone else's network: a tap joins it, and asks for its password if it needs one.
  component NetworkRow: ColumnLayout {
    id: row

    required property string modelData

    readonly property var network: Services.Network.networks[row.modelData] ?? ({})
    readonly property string ssid: row.modelData
    readonly property bool joining: Services.Network.connectingTo === row.ssid
    readonly property bool asking: Services.Network.passwordRequiredFor === row.ssid

    Layout.fillWidth: true
    spacing: 0

    Rectangle {
      Layout.fillWidth: true
      implicitHeight: rowCells.implicitHeight + Core.Style.spaceXS * 2
      radius: Core.Style.radiusS
      color: rowHover.hovered || row.asking ? Core.Theme.surface : Core.Theme.transparent

      MouseArea {
        anchors.fill: parent
        enabled: !row.joining && !row.asking
        cursorShape: Qt.PointingHandCursor
        onClicked: Services.Network.connect(row.ssid)
      }

      RowLayout {
        id: rowCells

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Core.Style.spaceXS
        anchors.rightMargin: Core.Style.spaceXS
        spacing: Core.Style.spaceS

        Components.Icon {
          Layout.preferredWidth: Core.Style.iconSize
          Layout.preferredHeight: Core.Style.iconSize
          icon: Services.Network.getSignalIcon(row.network.signal ?? 0)
          size: Core.Style.fontL
          color: Core.Theme.textDim
        }

        Components.Text {
          Layout.fillWidth: true
          text: row.ssid
          weight: Core.Style.weightBold
        }

        Components.Spinner {
          visible: row.joining
          size: Core.Style.fontM
          color: Core.Theme.textDim
        }

        Components.Text {
          visible: row.joining || !(row.network.secured ?? true)
          text: row.joining ? "Joining" : "Open"
          size: Core.Style.fontS
          color: row.joining ? Core.Theme.textMuted : Core.Theme.warning
        }

        Components.Icon {
          visible: !row.joining && (row.network.secured ?? true)
          icon: "lock"
          size: Core.Style.fontM
          color: Core.Theme.textMuted
        }
      }

      HoverHandler {
        id: rowHover
      }
    }

    PasswordPrompt {
      Layout.leftMargin: Core.Style.iconSize + Core.Style.spaceS + Core.Style.spaceXS
      Layout.topMargin: Core.Style.spaceXS
      Layout.bottomMargin: Core.Style.spaceS
      visible: row.asking
      ssid: row.ssid
    }
  }

  // Shown once NetworkManager has said it has no key for this network, so open
  // and already-saved networks still join on one click.
  component PasswordPrompt: ColumnLayout {
    id: prompt

    property string ssid: ""

    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    function submit() {
      if (passwordField.text.length === 0)
        return;
      Services.Network.connect(prompt.ssid, passwordField.text);
      passwordField.clear();
    }

    onVisibleChanged: {
      passwordField.clear();
      showPassword.revealed = false;
      if (visible)
        passwordField.forceActiveFocus();
    }

    Components.Text {
      Layout.fillWidth: true
      text: Services.Network.lastError !== "" ? Services.Network.lastError : `Password for ${prompt.ssid}`
      size: Core.Style.fontS
      color: Services.Network.lastError !== "" ? Core.Theme.error : Core.Theme.textDim
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceXS

      Components.TextField {
        id: passwordField

        Layout.fillWidth: true
        placeholder: "Password"
        echoMode: showPassword.revealed ? TextInput.Normal : TextInput.Password
        onAccepted: prompt.submit()
        onCancelled: Services.Network.cancelPasswordPrompt()
      }

      Components.Button {
        id: showPassword

        property bool revealed: false

        icon: revealed ? "eye-off" : "eye"
        iconSize: Core.Style.fontM
        tooltipText: revealed ? "Hide the password" : "Show the password"
        onClicked: revealed = !revealed
      }

      Components.Button {
        variant: "primary"
        text: "Join"
        textSize: Core.Style.fontS
        enabled: passwordField.text.length > 0
        onClicked: prompt.submit()
      }

      Components.Button {
        icon: "close"
        iconSize: Core.Style.fontM
        tooltipText: "Cancel"
        onClicked: Services.Network.cancelPasswordPrompt()
      }
    }
  }
}
