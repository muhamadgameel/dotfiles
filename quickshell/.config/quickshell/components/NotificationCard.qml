pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../core" as Core
import "../services" as Services

import "." as Components

/**
* NotificationCard - Reusable notification card layout
*
* Displays notification content with:
* - App icon, name, timestamp
* - Summary and body text
* - Action buttons
* - Close button
* - Urgency indicator
*
* Usage:
*   NotificationCard {
*       notificationData: model
*       onCloseClicked: dismiss()
*       onActionClicked: handleAction(actionId)
*   }
*/
Components.Card {
  id: root

  // === Properties ===
  property var notificationData: null

  // Extracted data (with fallbacks)
  readonly property string summary: notificationData?.summary ?? "No summary"
  readonly property string body: notificationData?.body ?? ""
  readonly property string appName: notificationData?.appName ?? "Unknown"
  readonly property int urgency: notificationData?.urgency ?? 1
  readonly property var timestamp: notificationData?.timestamp ?? null
  readonly property string image: notificationData?.image ?? ""
  readonly property var actions: Core.Utils.parseJson(notificationData?.actionsJson ?? "[]")

  // === Signals ===
  signal closeClicked
  signal actionClicked(string actionId)

  // === Card Configuration ===
  radius: Core.Style.radiusL
  borderColor: Core.Theme.overlay
  borderWidth: Core.Style.borderThin
  backgroundColor: Core.Theme.bg
  hoverColor: Core.Theme.surfaceHover

  implicitHeight: contentColumn.implicitHeight + Core.Style.spaceM * 2

  interactive: true

  // === Content ===
  ColumnLayout {
    id: contentColumn
    anchors.fill: parent
    anchors.margins: Core.Style.spaceS

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceM
      Layout.leftMargin: Core.Style.spaceXS
      Layout.topMargin: Core.Style.spaceXS
      Layout.bottomMargin: Core.Style.spaceXS

      // App icon
      Components.Icon {
        Layout.alignment: Qt.AlignTop
        icon: root.image || "bell"
        size: Core.Style.px(40)
        padding: Core.Style.px(8)
        radius: Core.Style.radiusM
        backgroundColor: Core.Theme.surface
        color: Core.Theme.text
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: Core.Style.spaceXS

        // Header with app name and timestamp
        RowLayout {
          Layout.fillWidth: true
          spacing: Core.Style.spaceXS

          // Urgency dot
          Components.StatusDot {
            Layout.alignment: Qt.AlignVCenter
            size: Core.Style.px(6)
            color: Core.Theme.urgencyColor(root.urgency)
          }

          Components.Text {
            text: root.appName
            size: Core.Style.fontS
            font.weight: Font.Bold
            color: Core.Theme.accent
          }

          Components.Text {
            text: root.timestamp ? (" · " + Services.Time.formatRelativeTime(root.timestamp)) : ""
            size: Core.Style.fontXS
            color: Core.Theme.textMuted
            visible: text.length > 0
          }
        }

        // Summary
        Components.Text {
          text: root.summary
          size: Core.Style.fontL
          font.weight: Font.Medium
          color: Core.Theme.text
          wrapMode: Text.WrapAtWordBoundaryOrAnywhere
          maximumLineCount: 2
          visible: text.length > 0
          Layout.fillWidth: true
        }

        // Body
        Components.Text {
          text: root.body
          size: Core.Style.fontM
          color: Core.Theme.textDim
          wrapMode: Text.WrapAtWordBoundaryOrAnywhere
          maximumLineCount: 4
          visible: text.length > 0
          Layout.fillWidth: true
        }

        // Actions
        Flow {
          Layout.fillWidth: true
          spacing: Core.Style.spaceXS
          Layout.topMargin: Core.Style.spaceS
          visible: root.actions.length > 0

          Repeater {
            model: root.actions

            delegate: Components.Button {
              required property var modelData

              readonly property var actionData: modelData

              text: actionData.text
              variant: "secondary"
              implicitHeight: Core.Style.px(26)
              onClicked: root.actionClicked(actionData.identifier || "")
            }
          }
        }
      }

      // === Close Button ===
      Components.Button {
        id: closeButton
        Layout.alignment: Qt.AlignTop
        Layout.rightMargin: Core.Style.spaceXS
        icon: "close"
        variant: "danger"
        onClicked: root.closeClicked()
      }
    }
  }
}
