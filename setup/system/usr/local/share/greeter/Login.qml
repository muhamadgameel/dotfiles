pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Greetd
import Quickshell.Services.UPower

// Laid out and coloured like hypr/hyprlock.conf, in the default theme.
Rectangle {
  id: root

  property bool asks: true

  readonly property color accent: "#7aa2f7"
  readonly property color surface: "#e61a1b26"
  readonly property color textColor: "#c0caf5"
  readonly property color dim: "#a9b1d6"
  readonly property color errorColor: "#f7768e"
  readonly property color warning: "#e0af68"
  readonly property string font: "JetBrainsMono Nerd Font"

  // The accounts a person logs in to.
  readonly property var users: passwd.text().split("\n").map(line => line.split(":")).filter(entry => entry[2] >= 1000 && entry[2] < 60000 && !/(nologin|false)$/.test(entry[6] ?? "")).map(entry => ({
        name: entry[0],
        shell: entry[6]
      }))
  property int userIndex: 0
  readonly property string user: root.users[root.userIndex]?.name ?? ""

  property string note: ""
  readonly property bool busy: Greetd.state !== GreetdState.Inactive

  // Hyprland starts every keyboard on its first layout.
  property string layout: "English (US)"

  gradient: Gradient {
    GradientStop {
      position: 0
      color: "#1a1b26"
    }

    GradientStop {
      position: 1
      color: "#24304a"
    }
  }

  function submit() {
    if (root.busy || field.text === "" || root.user === "")
      return;
    root.note = "";
    // The attempt starts here and not when the last one failed: greetd's answer to
    // ending that one reads as a login if a new one is already under way.
    Greetd.createSession(root.user);
  }

  // Through a login shell, as SDDM does it: ~/.zshenv is where the session's XDG paths and
  // ZDOTDIR come from. greetd joins the words into one line for sh, hence the inner quotes.
  // uwsm logs to the journal as well, and what it prints would flash up on the text screen.
  function launch() {
    const command = /^Exec=(.*)$/m.exec(session.text())?.[1] ?? "uwsm start hyprland.desktop";
    // The type has to be there when logind registers the session, or it counts as a text one.
    Greetd.launch([root.users[root.userIndex].shell, "--login", "-c", `'exec ${command} >/dev/null'`], ["XDG_SESSION_TYPE=wayland", "XDG_SESSION_DESKTOP=Hyprland", "XDG_CURRENT_DESKTOP=Hyprland", "DESKTOP_SESSION=hyprland-uwsm"]);
  }

  FileView {
    id: passwd

    path: "/etc/passwd"
    blockLoading: true
  }

  FileView {
    id: session

    path: "/usr/share/wayland-sessions/hyprland-uwsm.desktop"
    blockLoading: true
  }

  Connections {
    target: Greetd
    enabled: root.asks

    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (responseRequired)
        Greetd.respond(field.text);
      else if (error)
        root.note = message;
    }

    function onAuthFailure(message) {
      // PAM's own words, such as how long the account is locked, stay.
      root.note = root.note || "Wrong password";
      field.clear();
      shake.restart();
      Qt.callLater(field.forceActiveFocus);
    }

    // One also follows every refused password: Quickshell cancels the attempt, and greetd
    // can no longer reach the helper that made it.
    function onError(error) {
      root.note = root.note || error;
      Qt.callLater(field.forceActiveFocus);
    }

    // greetd wants the greeter gone as soon as it has the session, so the fade comes first.
    function onReadyToLaunch() {
      field.clear();
      leave.start();
    }
  }

  Connections {
    target: Hyprland

    function onRawEvent(event) {
      if (event.name === "activelayout")
        root.layout = event.data.slice(event.data.indexOf(",") + 1);
    }
  }

  NumberAnimation {
    id: leave

    target: root
    property: "opacity"
    to: 0
    duration: 150
    onFinished: root.launch()
  }

  SystemClock {
    id: clock

    precision: SystemClock.Minutes
  }

  component Label: Text {
    anchors.horizontalCenter: parent.horizontalCenter
    color: root.dim
    font.family: root.font
    textFormat: Text.PlainText
  }

  component CornerButton: Text {
    id: button

    property string tip: ""

    signal clicked

    color: buttonHover.hovered ? root.textColor : root.dim
    font.family: root.font
    font.pixelSize: 22
    textFormat: Text.PlainText

    HoverHandler {
      id: buttonHover

      cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
      onTapped: button.clicked()
    }

    Text {
      anchors.right: parent.right
      anchors.bottom: parent.top
      anchors.bottomMargin: 8
      visible: buttonHover.hovered
      text: button.tip
      color: root.dim
      font.family: root.font
      font.pixelSize: 13
    }
  }

  Item {
    id: content

    anchors.fill: parent
    visible: root.asks

    Item {
      anchors.centerIn: parent
      width: 350

      Label {
        y: -200 - height / 2
        text: Qt.formatTime(clock.date, "HH:mm")
        color: root.textColor
        font.pixelSize: 120
      }

      Label {
        y: -100 - height / 2
        text: Qt.formatDate(clock.date, "dddd, MMMM dd")
        font.pixelSize: 24
      }

      Label {
        y: 50 - height / 2
        text: `Hi, ${root.user}`
        font.pixelSize: 18

        TapHandler {
          enabled: root.users.length > 1 && !root.busy
          onTapped: root.userIndex = (root.userIndex + 1) % root.users.length
        }
      }

      Rectangle {
        id: box

        y: 120 - height / 2
        width: 350
        height: 55
        radius: 15
        color: root.surface

        border {
          width: 2
          color: root.note !== "" ? root.errorColor : root.accent
        }

        transform: Translate {
          id: offset
        }

        SequentialAnimation {
          id: shake

          loops: 2

          NumberAnimation {
            target: offset
            property: "x"
            to: 9
            duration: 50
          }

          NumberAnimation {
            target: offset
            property: "x"
            to: -9
            duration: 100
          }

          NumberAnimation {
            target: offset
            property: "x"
            to: 0
            duration: 50
          }
        }

        TextInput {
          id: field

          anchors.fill: parent
          anchors.leftMargin: 20
          anchors.rightMargin: 20
          horizontalAlignment: TextInput.AlignHCenter
          verticalAlignment: TextInput.AlignVCenter
          focus: true
          enabled: !root.busy
          opacity: root.busy ? 0 : 1
          clip: true
          echoMode: TextInput.Password
          passwordCharacter: "●"
          color: root.textColor
          font.family: root.font
          font.pixelSize: 16
          onAccepted: root.submit()
        }

        Label {
          anchors.verticalCenter: parent.verticalCenter
          visible: field.text === "" || root.busy
          text: root.busy ? "Checking…" : "\uf023  Enter Password..."
          font.pixelSize: 15
          font.italic: true
        }
      }

      Label {
        y: 165
        width: 520
        horizontalAlignment: Text.AlignHCenter
        text: root.note
        color: root.errorColor
        font.pixelSize: 14
        wrapMode: Text.Wrap
      }

      // A password in the wrong layout is a wrong password.
      Label {
        y: 220
        text: `\uf11c  ${root.layout.slice(0, 2).toUpperCase()}`
        color: root.layout.startsWith("English") ? root.dim : root.warning
        font.pixelSize: 14

        TapHandler {
          onTapped: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])
        }
      }
    }

    Row {
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.margins: 28
      spacing: 26

      CornerButton {
        visible: UPower.displayDevice.isLaptopBattery
        text: `${UPower.onBattery ? "\uf241" : "\uf1e6"} ${Math.round(UPower.displayDevice.percentage * 100)}%`
        font.pixelSize: 15
        anchors.verticalCenter: parent.verticalCenter
      }

      CornerButton {
        text: "\uf186"
        tip: "Suspend"
        onClicked: Quickshell.execDetached(["systemctl", "suspend"])
      }

      CornerButton {
        text: "\uf021"
        tip: "Restart"
        onClicked: Quickshell.execDetached(["systemctl", "reboot"])
      }

      CornerButton {
        text: "\uf011"
        tip: "Shut down"
        onClicked: Quickshell.execDetached(["systemctl", "poweroff"])
      }
    }
  }
}
