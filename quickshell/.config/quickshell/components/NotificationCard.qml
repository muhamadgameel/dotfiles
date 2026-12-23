pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

import "../core" as Core
import "../services" as Services

import "." as Components

/**
* NotificationCard - one notification, or the messages that share its title
*
* The app's icon or the sender's photo with the time under it, and beside it the
* text at full width, in the app's own colour. The pop-ups and the notification
* panel both draw this one.
*
* A click runs the default action or, without one, shows the rest of a text that
* is cut. The controls show while the pointer is on the card.
*
* Usage:
*   NotificationCard {
*       app: row.appName
*       icon: row.image
*       title: row.summary
*       messages: [row.body]
*       onActed: identifier => invoke(identifier)
*       onCloseClicked: remove()
*   }
*/
Components.Card {
  id: root

  // === What it says ===
  property string app: ""
  // How many of the app's notifications it speaks for; more than one is shown.
  property int count: 1
  property string icon: ""
  // The sender's photo, mostly: it takes the icon's place.
  property string picture: ""
  property string title: ""
  // The texts, newest first: a chat's messages share a title.
  property var messages: []
  property var actions: []
  property string age: ""
  property bool urgent: false

  // === How it shows ===
  // Off for a card joined to one of the same app above it.
  property bool heading: true
  // More lines of its text.
  property bool roomy: true
  property int chipSize: Core.Style.controlHeightS
  // The share of its time left, as a ring around the icon. Below 0 there is none.
  property real timeLeft: -1
  // Controls to put before its own.
  property alias tools: extraTools.data

  property bool expanded: false
  // Whether a click has more of its text to show, or to hide again.
  readonly property bool cut: root.expanded || titleText.truncated || bodyText.truncated
  readonly property bool canOpen: root.actions.some(action => action.identifier === "default")

  // The app's own colour: the most vivid one in its icon or, with none to read, one of
  // the theme's, always the same for a name. Set to a lightness that reads as text.
  readonly property color tone: {
    if (root.urgent)
      return Core.Theme.error;
    const colors = Services.Notification.iconColors(root.icon);
    // Still being read, for the first pop-up of an app: grey, for the colour to fade in from.
    if (!colors)
      return Core.Theme.textDim;
    const vivid = c => c.hsvSaturation * c.hsvValue;
    const best = [...colors].sort((a, b) => vivid(b) - vivid(a))[0];
    const sum = [...root.app].reduce((total, letter) => total + letter.charCodeAt(0), 0);
    const own = best && vivid(best) > 0.15 ? best : Qt.color(Core.Theme.term[10 + sum % 5]);
    return Qt.hsla(own.hslHue, Math.min(own.hslSaturation, 0.75), Core.Theme.isDark ? 0.72 : 0.38, 1);
  }

  signal acted(string identifier)
  signal closeClicked
  signal rightClicked
  // A click the card has no use for itself.
  signal spareClicked

  // A joined card has no app's line to hold the controls, so they go at the end of its
  // title, which in Arabic is the left one.
  readonly property bool _toolsLeft: !root.heading && titleText.effectiveHorizontalAlignment === Text.AlignRight
  readonly property bool _hasChip: root.heading || (root.picture !== "" && !root.urgent)
  readonly property int _pad: Core.Style.px(10)

  implicitHeight: Math.max(side.implicitHeight, cells.implicitHeight) + root._pad * 2
  radius: Core.Style.radiusM
  interactive: root.canOpen || root.cut

  onClicked: {
    if (root.canOpen)
      root.acted("default");
    else if (root.cut)
      root.expanded = !root.expanded;
    else
      root.spareClicked();
  }

  TapHandler {
    acceptedButtons: Qt.RightButton
    onTapped: root.rightClicked()
  }

  // The time goes under the icon, where there is room for it anyway.
  Column {
    id: side

    x: root._pad
    y: root._pad
    width: root.chipSize
    spacing: Core.Style.px(3)

    Rectangle {
      id: chip

      visible: root._hasChip
      width: parent.width
      height: width
      radius: Core.Style.radiusM
      color: root.urgent ? Core.Theme.error : Core.Theme.alpha(root.tone, Core.Style.opacityTintStrong)

      Components.Icon {
        anchors.centerIn: parent
        visible: photo.status !== Image.Ready
        icon: root.urgent ? "warning" : root.icon
        size: root.urgent ? Core.Style.fontXL : Core.Style.px(22)
        color: Core.Theme.bg
      }

      Components.Text {
        anchors.centerIn: parent
        visible: !root.urgent && root.icon === "" && photo.status !== Image.Ready
        text: root.app.charAt(0).toUpperCase()
        size: Core.Style.fontXL
        weight: Core.Style.weightBold
        color: root.tone
      }

      Components.RoundedImage {
        id: photo

        anchors.fill: parent
        source: root.urgent ? "" : root.picture
        sourceSize: Qt.size(width * 2, height * 2)
        radius: parent.radius
      }

      Shape {
        id: ring

        anchors.fill: parent
        anchors.margins: -Core.Style.px(3)
        visible: root.timeLeft >= 0
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          strokeColor: root.tone
          strokeWidth: Core.Style.px(2)
          fillColor: Core.Theme.transparent
          capStyle: ShapePath.RoundCap
          trim.end: Math.max(0, root.timeLeft)

          PathRectangle {
            width: ring.width
            height: ring.height
            radius: chip.radius + Core.Style.px(3)
          }
        }
      }
    }

    Components.Text {
      width: parent.width
      height: root._hasChip ? implicitHeight : titleText.lineHeight
      visible: root.age !== ""
      horizontalAlignment: Text.AlignHCenter
      text: root.age
      size: Core.Style.fontXS
      color: Core.Theme.textMuted
    }
  }

  ColumnLayout {
    id: cells

    anchors.left: side.right
    anchors.right: parent.right
    anchors.leftMargin: root._pad
    anchors.rightMargin: root._pad
    y: root._pad
    spacing: 0

    Components.Text {
      Layout.fillWidth: true
      Layout.rightMargin: controls.width
      visible: root.heading
      text: root.count > 1 ? `${root.app} ${root.count}` : root.app
      size: Core.Style.fontS
      color: root.tone
    }

    // Arabic lines are far taller than Latin ones, so both texts set the pitch.
    Components.Text {
      id: titleText

      Layout.fillWidth: true
      Layout.leftMargin: root._toolsLeft ? controls.width : 0
      Layout.rightMargin: root.heading || root._toolsLeft ? 0 : controls.width
      visible: text !== ""
      text: root.title.replace(/\s+/g, " ").trim()
      weight: Core.Style.weightBold
      wrapMode: Text.Wrap
      lineHeightMode: Text.FixedHeight
      lineHeight: Math.round(size * 1.35)
      maximumLineCount: root.expanded ? 9 : root.roomy ? 2 : 1
    }

    Components.Text {
      id: bodyText

      Layout.fillWidth: true
      visible: text !== ""
      text: {
        const airy = root.roomy || root.expanded;
        const parts = root.messages.map(message => message.replace(/\s*\n\s*/g, airy ? "\n" : " ").trim()).filter(part => part !== "");
        return parts.map(part => airy && parts.length > 1 ? `• ${part}` : part).join("\n");
      }
      weight: Core.Style.weightNormal
      color: Core.Theme.textDim
      wrapMode: Text.Wrap
      lineHeightMode: Text.FixedHeight
      lineHeight: Math.round(size * 1.35)
      maximumLineCount: root.expanded ? 99 : root.roomy ? 3 : 1
    }

    Flow {
      Layout.fillWidth: true
      Layout.topMargin: Core.Style.spaceS
      visible: buttons.count > 0
      spacing: Core.Style.spaceXS

      Repeater {
        id: buttons

        // A click on the card is the default one, and Chromium puts a Settings button on
        // every site's notification.
        model: root.actions.filter(action => !["default", "settings"].includes(action.identifier)).slice(0, 3)

        delegate: Components.Button {
          id: answer

          required property var modelData

          backgroundColor: Core.Theme.alpha(root.tone, Core.Style.opacityTint)
          hoverColor: Core.Theme.alpha(root.tone, 0.3)
          text: answer.modelData.text
          textSize: Core.Style.fontS
          padding: Core.Style.spaceXS
          onClicked: root.acted(answer.modelData.identifier)
        }
      }
    }
  }

  Row {
    id: controls

    x: root._toolsLeft ? cells.x : root.width - width - Core.Style.spaceXS
    y: Core.Style.spaceXS
    // Kept in the layout, so hovering a card does not move its title.
    enabled: root.hovered || root.urgent
    opacity: enabled ? 1 : 0

    Behavior on opacity {
      Components.AnimFast {}
    }

    Row {
      id: extraTools
    }

    Components.Button {
      visible: root.cut
      icon: "chevron-right"
      iconSize: Core.Style.fontM
      iconColor: Core.Theme.textDim
      padding: Core.Style.spaceXS
      rotation: root.expanded ? 90 : 0
      tooltipText: root.expanded ? "Show less" : "Show the whole text"
      tooltipDirection: "left"
      onClicked: root.expanded = !root.expanded
    }

    Components.Button {
      icon: "close"
      iconSize: Core.Style.fontM
      iconColor: Core.Theme.textDim
      padding: Core.Style.spaceXS
      onClicked: root.closeClicked()
    }
  }
}
