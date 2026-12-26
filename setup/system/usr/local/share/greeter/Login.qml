pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Greetd
import Quickshell.Services.UPower

// Laid out like hypr/hyprlock.conf, in the default theme. The wallpaper is in a home folder,
// which this can't read: it draws a night of its own.
Rectangle {
  id: root

  property bool asks: true

  readonly property color accent: "#7aa2f7"
  readonly property color surface: "#e61a1b26"
  readonly property color edge: "#292e42"
  readonly property color textColor: "#c0caf5"
  readonly property color dim: "#ccffffff"
  readonly property color errorColor: "#f7768e"
  readonly property color warning: "#e0af68"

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

  color: "#0e0f1c"

  Item {
    anchors.fill: parent

    Shape {
      anchors.fill: parent

      ShapePath {
        strokeWidth: -1
        fillGradient: RadialGradient {
          centerX: root.width * 0.7
          centerY: root.height * 0.34
          centerRadius: root.width * 0.42
          focalX: centerX
          focalY: centerY

          GradientStop {
            position: 0
            color: "#6b5154"
          }

          GradientStop {
            position: 0.45
            color: "#332b42"
          }

          GradientStop {
            position: 1
            color: "#14152a"
          }
        }

        PathRectangle {
          width: root.width
          height: root.height
        }
      }
    }

    Rectangle {
      x: root.width * 0.7 - width / 2
      y: root.height * 0.34 - height / 2
      width: root.height * 0.15
      height: width
      radius: width / 2
      color: "#a37d6d"
    }

    // Where a hill begins, how high its waves are and where they start, and its colour.
    Repeater {
      model: [[0.52, 0.035, 0.4, "#2a274e"], [0.61, 0.03, 2.6, "#201f44"], [0.73, 0.04, 4.4, "#171934"], [0.87, 0.025, 1.2, "#0e0f1c"]]

      Shape {
        id: hill

        required property var modelData

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          strokeWidth: -1
          fillColor: hill.modelData[3]

          PathPolyline {
            path: {
              const [top, height, start] = hill.modelData;
              const points = [Qt.point(0, root.height)];
              for (let i = 0; i <= 96; i++) {
                const x = i / 96;
                points.push(Qt.point(x * root.width, (top - height * (Math.sin(x * 7 + start) + 0.4 * Math.sin(x * 17 + start * 2)) / 1.4) * root.height));
              }
              points.push(Qt.point(root.width, root.height), points[0]);
              return points;
            }
          }
        }
      }
    }
  }

  function nextUser() {
    if (!root.busy)
      root.userIndex = (root.userIndex + 1) % root.users.length;
    field.forceActiveFocus();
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
    font.family: "Roboto"
    textFormat: Text.PlainText
  }

  component CornerButton: Text {
    id: button

    property string tip: ""

    signal clicked

    activeFocusOnTab: true
    color: button.activeFocus ? root.accent : buttonHover.hovered ? "white" : root.dim
    font.family: "Symbols Nerd Font Mono"
    font.pixelSize: 24
    textFormat: Text.PlainText

    Keys.onReturnPressed: button.clicked()
    Keys.onEnterPressed: button.clicked()
    Keys.onSpacePressed: button.clicked()
    Keys.onEscapePressed: field.forceActiveFocus()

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
      visible: buttonHover.hovered || button.activeFocus
      text: button.tip
      color: root.dim
      font.family: "Roboto"
      font.pixelSize: 14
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
        y: -190 - height / 2
        text: Qt.formatTime(clock.date, "h:mm AP").replace(/ .*/, "")
        color: "white"
        font.weight: Font.Light
        font.pixelSize: 188
      }

      Label {
        y: -70 - height / 2
        text: Qt.formatDate(clock.date, "dddd d MMMM")
        color: "white"
        font.pixelSize: 25
      }

      Rectangle {
        id: box

        y: 190 - height / 2
        anchors.horizontalCenter: parent.horizontalCenter
        width: 300
        height: 54
        radius: height / 2
        color: root.surface

        border {
          width: 1
          color: root.note !== "" ? root.errorColor : root.busy ? root.accent : root.edge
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

        Text {
          x: 18
          anchors.verticalCenter: parent.verticalCenter
          text: "\udb80\udf3e"
          color: root.textColor
          font.family: "Symbols Nerd Font Mono"
          font.pixelSize: 19
        }

        TextInput {
          id: field

          anchors.fill: parent
          anchors.leftMargin: 44
          anchors.rightMargin: 44
          activeFocusOnTab: true
          horizontalAlignment: TextInput.AlignHCenter
          verticalAlignment: TextInput.AlignVCenter
          focus: true
          enabled: !root.busy
          opacity: root.busy ? 0 : 1
          clip: true
          echoMode: TextInput.Password
          passwordCharacter: "●"
          cursorDelegate: Item {}
          color: root.textColor
          font.family: "Roboto"
          font.pixelSize: 17
          onAccepted: root.submit()
        }

        Label {
          anchors.verticalCenter: parent.verticalCenter
          visible: field.text === "" || root.busy
          text: root.busy ? "Checking…" : `Password for ${root.user}`
          color: root.textColor
          font.pixelSize: 17
        }
      }

      Label {
        y: 252 - 10
        width: 520
        horizontalAlignment: Text.AlignHCenter
        text: root.note !== "" ? root.note : UPower.displayDevice.isLaptopBattery ? `${Math.round(UPower.displayDevice.percentage * 100)}%${UPower.onBattery ? "" : ", plugged in"}` : ""
        color: root.note !== "" ? root.errorColor : root.dim
        font.pixelSize: 16
        wrapMode: Text.Wrap
      }

      // A password in the wrong layout is a wrong password.
      Label {
        y: 290
        text: root.layout.slice(0, 2).toUpperCase()
        color: root.layout.startsWith("English") ? root.dim : root.warning
        font.pixelSize: 15

        TapHandler {
          onTapped: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])
        }
      }

      Label {
        y: 330
        visible: root.users.length > 1
        activeFocusOnTab: visible
        text: "Log in as someone else"
        color: activeFocus ? root.accent : root.dim
        font.pixelSize: 15
        Keys.onReturnPressed: root.nextUser()

        TapHandler {
          onTapped: root.nextUser()
        }
      }
    }

    Row {
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.margins: 28
      spacing: 26

      CornerButton {
        text: "\udb81\udd94"
        tip: "Suspend"
        onClicked: Quickshell.execDetached(["systemctl", "suspend"])
      }

      CornerButton {
        text: "\udb81\udc53"
        tip: "Restart"
        onClicked: Quickshell.execDetached(["systemctl", "reboot"])
      }

      CornerButton {
        text: "\udb81\udc25"
        tip: "Shut down"
        onClicked: Quickshell.execDetached(["systemctl", "poweroff"])
      }
    }
  }
}
