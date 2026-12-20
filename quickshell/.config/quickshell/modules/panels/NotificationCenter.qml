pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* NotificationCenter - what arrived, one group per app
*
* The header says what is new. Urgent ones stay on top until removed; the rest
* sit under New, since the panel was last closed, or Earlier.
*/
Components.SlidingPanel {
  id: root

  panelId: "notifications"
  panelWidth: Core.Style.panelWidthWide
  contentSpacing: Core.Style.spaceM

  readonly property var _all: Services.Notification.history
  readonly property real _seenAt: Services.Notification.seenAt
  readonly property bool _quiet: Services.Notification.doNotDisturb
  readonly property real _today: {
    const day = new Date(Services.Time.now);
    day.setHours(0, 0, 0, 0);
    return day.getTime();
  }

  readonly property var _urgent: root._all.filter(row => row.urgency === Core.Enums.Urgency.Critical)
  readonly property var _plain: root._all.filter(row => row.urgency !== Core.Enums.Urgency.Critical)
  readonly property var _fresh: root._plain.filter(row => row.time > root._seenAt)
  readonly property var _seen: root._plain.filter(row => row.time <= root._seenAt)
  readonly property var _older: root._seen.filter(row => row.time < root._today)
  readonly property var _freshUrgent: root._urgent.filter(row => row.time > root._seenAt)
  readonly property int _held: root._all.filter(row => row.held && row.time > root._seenAt).length

  readonly property var _freshGroups: root._groupsOf(root._fresh, "new")
  readonly property var _earlierGroups: root._groupsOf(root._seen.filter(row => row.time >= root._today), "earlier")
  readonly property var _olderGroups: root._groupsOf(root._older, "older")

  // Delegates are keyed by group and by row id and look their data up here, so
  // a new notification does not rebuild the rows that are already drawn.
  readonly property var _groups: {
    const byKey = {};
    for (const group of [...root._freshGroups, ...root._earlierGroups, ...root._olderGroups])
      byKey[group.key] = group;
    return byKey;
  }
  readonly property var _rows: {
    const byId = {};
    for (const row of root._all)
      byId[row.id] = row;
    return byId;
  }
  readonly property var _blank: ({
      id: "",
      summary: "",
      body: "",
      appName: "",
      image: "",
      time: 0,
      actions: [],
      live: false
    })

  property bool showOlder: false

  readonly property int _closeSize: Core.Style.px(18)

  headerIcon: root._freshUrgent.length > 0 ? "warning" : root._quiet ? "bell-off" : root._fresh.length > 0 ? "bell" : "check"
  headerIconColor: root._freshUrgent.length > 0 ? Core.Theme.error : root._quiet ? Core.Theme.warning : root._fresh.length > 0 ? Core.Theme.accent : Core.Theme.success
  headerTitle: {
    if (root._freshUrgent.length > 0)
      return root._freshUrgent[0].summary || root._freshUrgent[0].appName;
    if (root._quiet) {
      if (Services.Notification.quietChoice === "off")
        return "Quiet while a game runs";
      return Services.Notification.quietUntil > 0 ? `Quiet until ${Services.Notification.quietUntilText}` : "Do Not Disturb is on";
    }
    if (root._fresh.length > 0)
      return `${root._fresh.length} new${root._since()}`;
    return "All caught up";
  }
  headerSubtitle: {
    if (root._freshUrgent.length > 0)
      return root._oneLine(root._freshUrgent[0].body) || root._freshUrgent[0].appName;
    if (root._quiet)
      return root._held > 0 ? `${root._held} held back so far` : "Urgent ones still pop up";
    if (root._fresh.length > 0) {
      const apps = root._freshGroups.slice(0, 3).map(group => group.rows.length > 1 ? `${group.app} ${group.rows.length}` : group.app);
      const more = root._freshGroups.length - apps.length;
      return apps.join(", ") + (more > 0 ? ` and ${more} more` : "");
    }
    return root._all.length > 0 ? `${root._all.length} earlier` : "No notifications";
  }

  onOpened: Services.Notification.markAllRead()
  onClosed: Services.Notification.markSeen()

  function _groupsOf(rows, section) {
    const groups = [];
    const byApp = {};
    for (const row of rows) {
      if (!byApp[row.appName]) {
        byApp[row.appName] = {
          key: `${section}:${row.appName}`,
          app: row.appName,
          rows: []
        };
        groups.push(byApp[row.appName]);
      }
      byApp[row.appName].rows.push(row);
    }
    return groups;
  }

  function _since() {
    if (root._seenAt <= 0)
      return "";
    if (root._seenAt >= root._today)
      return ` since ${Qt.formatTime(new Date(root._seenAt), "hh:mm AP")}`;
    return root._seenAt >= root._today - 86400000 ? " since yesterday" : ` since ${Qt.formatDate(new Date(root._seenAt), "MMM d")}`;
  }

  function _age(time) {
    const minutes = Math.floor((Services.Time.now - time) / 60000);
    if (minutes < 1)
      return "now";
    if (minutes < 60)
      return `${minutes} m`;
    if (time >= root._today)
      return `${Math.floor(minutes / 60)} h`;
    return time >= root._today - 86400000 ? "Yesterday" : Qt.formatDate(new Date(time), "MMM d");
  }

  function _oneLine(text) {
    return text.replace(/\s+/g, " ").trim();
  }

  // An action answers the notification, so its row has done its job.
  function _act(row, identifier) {
    if (Services.Notification.invokeAction(row.id, identifier))
      Services.Notification.removeFromHistory(row.id);
  }

  function _clear(rows) {
    for (const row of rows)
      Services.Notification.removeFromHistory(row.id);
  }

  // === Urgent ===
  Repeater {
    model: ScriptModel {
      values: root._urgent.map(row => row.id)
    }

    delegate: Line {
      required property string modelData

      Layout.fillWidth: true
      row: root._rows[modelData] ?? root._blank
      standalone: true
      urgent: true
    }
  }

  // === New ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: root._freshGroups.length > 0
    spacing: Core.Style.spaceXXS

    SectionLabel {
      text: root._fresh.every(row => row.held) ? "New, held back" : "New"
    }

    Repeater {
      model: ScriptModel {
        values: root._freshGroups.map(group => group.key)
      }

      delegate: Group {}
    }
  }

  // === Earlier ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: root._seen.length > 0
    spacing: Core.Style.spaceXXS

    SectionLabel {
      text: "Earlier"
    }

    Repeater {
      model: ScriptModel {
        values: root._earlierGroups.map(group => group.key)
      }

      delegate: Group {}
    }

    Rectangle {
      id: olderFold

      Layout.fillWidth: true
      visible: root._older.length > 0
      implicitHeight: foldCells.implicitHeight + Core.Style.spaceXS * 2
      radius: Core.Style.radiusS
      color: foldHover.hovered ? Core.Theme.surface : Core.Theme.transparent

      RowLayout {
        id: foldCells

        anchors.fill: parent
        anchors.leftMargin: Core.Style.spaceXS
        anchors.rightMargin: Core.Style.spaceXS
        spacing: Core.Style.spaceS

        Components.Icon {
          Layout.preferredWidth: Core.Style.iconSize
          icon: "chevron-right"
          size: Core.Style.fontM
          color: Core.Theme.textDim
          rotation: root.showOlder ? 90 : 0

          Behavior on rotation {
            Components.AnimFast {}
          }
        }

        Components.Text {
          Layout.fillWidth: true
          text: root.showOlder ? "Before today" : `${root._older.length} more from before today`
          color: Core.Theme.textDim
        }
      }

      HoverHandler {
        id: foldHover
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.showOlder = !root.showOlder
      }
    }

    Repeater {
      model: ScriptModel {
        values: root.showOlder ? root._olderGroups.map(group => group.key) : []
      }

      delegate: Group {}
    }
  }

  Components.EmptyState {
    Layout.fillWidth: true
    Layout.preferredHeight: Core.Style.controlHeightL * 2
    visible: root._all.length === 0
    icon: "check"
    message: "No notifications"
  }

  // === Do Not Disturb, and clearing ===
  footer: RowLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceS

    Rectangle {
      Layout.fillWidth: true
      implicitHeight: Core.Style.px(34)
      radius: Core.Style.radiusM
      color: Core.Theme.cardBg

      RowLayout {
        anchors.fill: parent
        anchors.margins: Core.Style.px(3)
        spacing: 0
        uniformCellSizes: true

        Repeater {
          model: [
            {
              choice: "off",
              label: "Notify",
              tip: "Show every notification"
            },
            {
              choice: "hour",
              label: "1 hour",
              tip: "Hold pop-ups back for an hour"
            },
            {
              choice: "morning",
              label: "Until morning",
              tip: `Hold pop-ups back until ${Services.Notification.morningHour}:00`
            },
            {
              choice: "on",
              label: "Quiet",
              tip: "Hold pop-ups back until you turn this off"
            },
          ]

          delegate: Components.Button {
            id: quietButton

            required property var modelData

            readonly property bool current: Services.Notification.quietChoice === quietButton.modelData.choice

            Layout.fillWidth: true
            Layout.fillHeight: true
            backgroundColor: quietButton.current ? Core.Theme.surfaceHover : Core.Theme.transparent
            text: quietButton.modelData.label
            textSize: Core.Style.fontS
            textColor: quietButton.current ? Core.Theme.text : Core.Theme.textDim
            tooltipText: quietButton.modelData.tip
            onClicked: Services.Notification.setQuiet(quietButton.modelData.choice)
          }
        }
      }
    }

    Components.Button {
      Layout.preferredWidth: Core.Style.px(34)
      Layout.preferredHeight: Core.Style.px(34)
      visible: root._all.length > 0
      variant: "danger"
      radius: Core.Style.radiusM
      backgroundColor: Core.Theme.cardBg
      icon: "trash"
      iconColor: hovered ? Core.Theme.bg : Core.Theme.textDim
      tooltipText: "Clear all"
      tooltipDirection: "left"
      onClicked: Services.Notification.clearHistory()
    }
  }

  component SectionLabel: Components.Text {
    Layout.leftMargin: Core.Style.spaceXS
    Layout.bottomMargin: Core.Style.spaceXXS
    size: Core.Style.fontS
    color: Core.Theme.textMuted
  }

  // One notification on one row: who, what, its buttons, when.
  component Line: Rectangle {
    id: line

    required property var row
    // Alone, it carries the app's icon; in a group it sits under the group's.
    property bool standalone: false
    property bool urgent: false

    readonly property bool canOpen: line.row.live && line.row.actions.some(action => action.identifier === "default")

    implicitHeight: cells.implicitHeight + (line.urgent ? Core.Style.spaceS : Core.Style.spaceXS) * 2
    radius: line.urgent ? Core.Style.radiusM : Core.Style.radiusS
    color: line.urgent ? Core.Theme.alpha(Core.Theme.error, Core.Style.opacityTint) : lineHover.hovered ? Core.Theme.surface : Core.Theme.transparent

    MouseArea {
      anchors.fill: parent
      enabled: line.canOpen
      cursorShape: Qt.PointingHandCursor
      onClicked: root._act(line.row, "default")
    }

    ColumnLayout {
      id: cells

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: line.urgent ? Core.Style.spaceS : Core.Style.spaceXS
      anchors.rightMargin: Core.Style.spaceXS
      spacing: Core.Style.spaceXS

      RowLayout {
        Layout.fillWidth: true
        spacing: Core.Style.spaceS

        Item {
          Layout.alignment: Qt.AlignTop
          Layout.preferredWidth: Core.Style.iconSize
          Layout.preferredHeight: Core.Style.iconSize

          Components.Icon {
            anchors.centerIn: parent
            visible: line.standalone
            icon: line.urgent ? "warning" : line.row.image || "bell"
            size: line.urgent || line.row.image ? Core.Style.iconSize : Core.Style.fontL
            color: line.urgent ? Core.Theme.error : Core.Theme.textDim
          }
        }

        Components.Text {
          Layout.alignment: Qt.AlignTop
          Layout.maximumWidth: Math.round(cells.width * 0.45)
          visible: text !== ""
          text: root._oneLine(line.row.summary)
          weight: Core.Style.weightBold
          color: line.urgent ? Core.Theme.error : Core.Theme.text
        }

        Components.Text {
          Layout.fillWidth: true
          Layout.alignment: Qt.AlignTop
          text: line.row.body
          color: Core.Theme.textDim
          wrapMode: Text.Wrap
          maximumLineCount: 3
        }

        Components.Text {
          Layout.alignment: Qt.AlignTop
          text: root._age(line.row.time)
          size: Core.Style.fontS
          color: Core.Theme.textMuted
        }

        Components.Button {
          Layout.alignment: Qt.AlignTop
          Layout.preferredWidth: root._closeSize
          Layout.preferredHeight: root._closeSize
          icon: "close"
          iconSize: Core.Style.fontS
          padding: Core.Style.spaceXXS
          iconColor: Core.Theme.textDim
          // Kept in the layout, so hovering a line does not shift its text.
          opacity: line.urgent || lineHover.hovered ? 1 : 0
          enabled: opacity > 0
          onClicked: Services.Notification.removeFromHistory(line.row.id)
        }
      }

      // The notification's own buttons, while it is still open to take them.
      RowLayout {
        Layout.leftMargin: Core.Style.iconSize + Core.Style.spaceS
        visible: actionButtons.count > 0
        spacing: Core.Style.spaceXS

        Repeater {
          id: actionButtons

          model: line.row.live ? line.row.actions.filter(action => action.identifier !== "default").slice(0, 3) : []

          delegate: Components.Button {
            id: actionButton

            required property var modelData

            variant: "secondary"
            text: actionButton.modelData.text
            textSize: Core.Style.fontS
            padding: Core.Style.spaceXXS
            onClicked: root._act(line.row, actionButton.modelData.identifier)
          }
        }
      }
    }

    HoverHandler {
      id: lineHover
    }
  }

  // An app's notifications. One alone is just its line; more get a heading that
  // opens and closes them, and New ones start open.
  component Group: ColumnLayout {
    id: group

    required property string modelData

    readonly property var entry: root._groups[group.modelData] ?? ({
        app: "",
        rows: []
      })
    readonly property var newest: group.entry.rows[0] ?? root._blank
    readonly property bool single: group.entry.rows.length === 1
    property bool open: group.modelData.startsWith("new:")

    Layout.fillWidth: true
    spacing: 0

    Rectangle {
      Layout.fillWidth: true
      visible: !group.single
      implicitHeight: headCells.implicitHeight + Core.Style.spaceXS * 2
      radius: Core.Style.radiusS
      color: headHover.hovered ? Core.Theme.surface : Core.Theme.transparent

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: group.open = !group.open
      }

      RowLayout {
        id: headCells

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Core.Style.spaceXS
        anchors.rightMargin: Core.Style.spaceXS
        spacing: Core.Style.spaceS

        Components.Icon {
          Layout.preferredWidth: Core.Style.iconSize
          Layout.preferredHeight: Core.Style.iconSize
          icon: group.newest.image || "bell"
          size: group.newest.image ? Core.Style.iconSize : Core.Style.fontL
          color: Core.Theme.textDim
        }

        Components.Text {
          text: group.entry.app
          weight: Core.Style.weightBold
        }

        Components.Badge {
          text: String(group.entry.rows.length)
        }

        Components.Text {
          Layout.fillWidth: true
          text: group.open ? "" : root._oneLine([group.newest.summary, group.newest.body].filter(part => part !== "").join(": "))
          color: Core.Theme.textDim
        }

        Components.Text {
          visible: !headHover.hovered
          text: root._age(group.newest.time)
          size: Core.Style.fontS
          color: Core.Theme.textMuted
        }

        Components.Button {
          visible: headHover.hovered
          text: `Clear ${group.entry.rows.length}`
          textSize: Core.Style.fontS
          textColor: Core.Theme.textDim
          padding: Core.Style.spaceXXS
          onClicked: root._clear(group.entry.rows)
        }

        // The lines' close buttons sit here, so the times line up.
        Item {
          Layout.preferredWidth: root._closeSize
          visible: !headHover.hovered
        }
      }

      HoverHandler {
        id: headHover
      }
    }

    Repeater {
      model: ScriptModel {
        values: group.single || group.open ? group.entry.rows.map(row => row.id) : []
      }

      delegate: Line {
        required property string modelData

        Layout.fillWidth: true
        row: root._rows[modelData] ?? root._blank
        standalone: group.single
      }
    }
  }
}
