pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Polkit
import Quickshell.Wayland

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services
import "../ipc" as Ipc

/**
* PasswordPrompt - asks for the password when an app needs more rights
*
* The session's polkit agent. polkit takes one per session, and Quickshell asks
* to be it once, when the shell starts: another agent running then keeps the job.
*/
Scope {
  PolkitAgent {
    id: agent
  }

  LazyLoader {
    active: agent.isActive

    PanelWindow {
      id: root

      readonly property var flow: agent.flow
      readonly property bool waiting: root.flow?.isResponseRequired ?? false
      readonly property bool wrong: (root.flow?.failed ?? false) && root.waiting
      // Keys meant for the window that had the keyboard a moment ago are dropped until
      // then: with an Enter among them they would count as a wrong password.
      property bool ready: false

      readonly property string note: {
        if (!root.flow)
          return "";
        if (!root.waiting)
          return "Checking…";
        // PAM's own words first, such as how long the account is locked.
        return root.flow.supplementaryMessage || (root.wrong ? "Wrong password, try again" : "");
      }

      function submit() {
        if (root.waiting && field.text !== "")
          root.flow.submit(field.text);
      }

      function cancel() {
        root.flow?.cancelAuthenticationRequest();
      }

      screen: Ipc.Targets.focusedScreen
      color: Core.Theme.transparent

      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      WlrLayershell.namespace: "quickshell-password-panel"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      Component.onCompleted: Services.Panels.closeNow()

      onWaitingChanged: {
        field.clear();
        if (!root.waiting)
          return;
        if (root.flow.failed)
          shake.restart();
        Qt.callLater(field.forceActiveFocus);
      }

      Timer {
        running: true
        interval: 400
        onTriggered: {
          root.ready = true;
          field.forceActiveFocus();
        }
      }

      // A click beside the card does nothing: cancelling counts as a failed login.
      Rectangle {
        anchors.fill: parent
        color: Core.Theme.alpha(Core.Theme.shadow, 0.4)

        Components.AnimFast on opacity {
          from: 0
          to: 1
        }

        Rectangle {
          id: card

          anchors.centerIn: parent
          width: Core.Style.px(400)
          height: column.implicitHeight + Core.Style.spaceL * 2
          radius: Core.Style.radiusL
          color: Core.Theme.panelBg

          border {
            color: root.wrong ? Core.Theme.error : Core.Theme.surfaceHover
            width: Core.Style.borderThin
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
              to: Core.Style.px(8)
              duration: Core.Style.duration(50)
            }

            NumberAnimation {
              target: offset
              property: "x"
              to: -Core.Style.px(8)
              duration: Core.Style.duration(100)
            }

            NumberAnimation {
              target: offset
              property: "x"
              to: 0
              duration: Core.Style.duration(50)
            }
          }

          ColumnLayout {
            id: column

            anchors {
              left: parent.left
              right: parent.right
              top: parent.top
              margins: Core.Style.spaceL
            }

            spacing: Core.Style.spaceM

            RowLayout {
              Layout.fillWidth: true
              spacing: Core.Style.spaceM

              Rectangle {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Core.Style.controlHeightM
                implicitHeight: Core.Style.controlHeightM
                radius: Core.Style.radiusM
                color: Core.Theme.alpha(lock.color, Core.Style.opacityTint)

                Components.Icon {
                  id: lock

                  anchors.centerIn: parent
                  icon: "lock"
                  size: Core.Style.fontXL
                  color: root.wrong ? Core.Theme.error : Core.Theme.accent
                }
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: Core.Style.spaceXXS

                Components.Text {
                  Layout.fillWidth: true
                  text: root.flow?.selectedIdentity ? `Password for ${root.flow.selectedIdentity.displayName}` : ""
                  size: Core.Style.fontXL
                  weight: Core.Style.weightBold
                }

                Components.Text {
                  Layout.fillWidth: true
                  text: root.flow?.message ?? ""
                  color: Core.Theme.textDim
                  wrapMode: Text.Wrap
                  maximumLineCount: 4
                }
              }
            }

            RowLayout {
              Layout.fillWidth: true
              spacing: Core.Style.spaceXS

              Components.TextField {
                id: field

                Layout.fillWidth: true
                enabled: root.ready && root.waiting
                opacity: enabled || !root.ready ? 1 : Core.Style.opacityDisabled
                // PAM's prompt, "Password: ", without its colon.
                placeholder: (root.flow?.inputPrompt ?? "").replace(/:\s*$/, "")
                echoMode: reveal.on || (root.flow?.responseVisible ?? false) ? TextInput.Normal : TextInput.Password
                onAccepted: root.submit()
                onCancelled: root.cancel()
              }

              // A password in the wrong layout is a wrong password.
              Components.Button {
                visible: Services.KeyboardLayout.hasChoice
                variant: "secondary"
                text: Services.KeyboardLayout.label
                textSize: Core.Style.fontS
                textColor: Services.KeyboardLayout.isDefault ? Core.Theme.textDim : Core.Theme.warning
                tooltipText: `Typing in ${Services.KeyboardLayout.name}. Click to switch`
                onClicked: {
                  Services.KeyboardLayout.next();
                  field.forceActiveFocus();
                }
              }

              Components.Button {
                id: reveal

                property bool on: false

                variant: "secondary"
                icon: reveal.on ? "eye-off" : "eye"
                tooltipText: reveal.on ? "Hide the password" : "Show the password"
                onClicked: {
                  reveal.on = !reveal.on;
                  field.forceActiveFocus();
                }
              }
            }

            RowLayout {
              Layout.fillWidth: true
              spacing: Core.Style.spaceS

              Components.Text {
                Layout.fillWidth: true
                text: root.note
                size: Core.Style.fontS
                color: root.waiting && (root.wrong || (root.flow?.supplementaryIsError ?? false)) ? Core.Theme.error : Core.Theme.textDim
                wrapMode: Text.Wrap
                maximumLineCount: 2
              }

              Components.Button {
                variant: "secondary"
                text: "Cancel"
                onClicked: root.cancel()
              }

              Components.Button {
                variant: "primary"
                text: "Allow"
                enabled: root.waiting && field.text !== ""
                opacity: enabled ? 1 : Core.Style.opacityDisabled
                onClicked: root.submit()
              }
            }
          }
        }
      }
    }
  }
}
