pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* NotificationCenter - what arrived, one stack of cards per app
*
* The header says what is new. Urgent ones stay on top until removed; the rest
* sit under New, since the panel was last closed, or Earlier. New cards wear
* their app's colour and show more of their text; seen ones are grey and short.
* What a stack does not show is named on the edge under it.
*/
Components.SlidingPanel {
  id: root

  panelId: "notifications"
  panelWidth: Core.Style.panelWidthWide

  readonly property var _all: Services.Notification.history
  readonly property real _seenAt: Services.Notification.seenAt
  readonly property bool _quiet: Services.Notification.doNotDisturb
  readonly property real _today: {
    const day = new Date(Services.Time.now);
    day.setHours(0, 0, 0, 0);
    return day.getTime();
  }

  readonly property var _urgent: root._all.filter(row => root._section(row) === "urgent")
  readonly property var _fresh: root._all.filter(row => root._section(row) === "new")
  readonly property var _older: root._all.filter(row => root._section(row) === "older")
  readonly property int _held: root._all.filter(row => row.held && row.time > root._seenAt).length

  // One group per app in each section, and in it one thread per title: a chat's
  // messages share theirs. Delegates are keyed and look their data up here, so a
  // new notification does not rebuild the cards that are already drawn.
  readonly property var _groups: {
    const groups = [];
    for (const row of root._all) {
      const section = root._section(row);
      let group = groups.find(g => g.section === section && g.app === row.appName);
      if (!group) {
        group = {
          key: `${section}:${row.appName}`,
          section: section,
          app: row.appName,
          image: row.image,
          rows: [],
          threads: []
        };
        groups.push(group);
      }
      group.rows.push(row);
      const thread = group.threads.find(t => t.title === row.summary);
      if (thread)
        thread.rows.push(row);
      else
        group.threads.push({
          key: `${group.key}:${row.summary}`,
          title: row.summary,
          rows: [row]
        });
    }
    return groups;
  }

  property bool showOlder: false

  headerIcon: root._urgent.length > 0 ? "warning" : root._quiet ? "bell-off" : root._fresh.length > 0 ? "bell" : "check"
  headerIconColor: root._urgent.length > 0 ? Core.Theme.error : root._quiet ? Core.Theme.warning : root._fresh.length > 0 ? Core.Theme.accent : Core.Theme.success
  headerTitle: {
    if (root._urgent.length > 0)
      return root._fresh.length > 0 ? `${root._urgent.length} urgent, ${root._fresh.length} new` : `${root._urgent.length} urgent`;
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
    const groups = [...root._keys("urgent"), ...root._keys("new")].map(key => root._groups.find(group => group.key === key));
    if (root._quiet && root._urgent.length === 0)
      return root._held > 0 ? `${root._held} held back so far` : "Urgent ones still pop up";
    if (groups.length > 0) {
      const apps = groups.slice(0, 3).map(group => group.rows.length > 1 ? `${group.app} ${group.rows.length}` : group.app);
      const more = groups.length - apps.length;
      return apps.join(", ") + (more > 0 ? ` and ${more} more` : "");
    }
    return root._all.length > 0 ? `${root._all.length} earlier` : "No notifications";
  }

  onOpened: Services.Notification.markAllRead()
  onClosed: Services.Notification.markSeen()

  function _section(row) {
    if (row.urgency === Core.Enums.Urgency.Critical)
      return "urgent";
    if (row.time > root._seenAt)
      return "new";
    return row.time < root._today ? "older" : "earlier";
  }

  function _keys(section) {
    return root._groups.filter(group => group.section === section).map(group => group.key);
  }

  function _since() {
    if (root._seenAt <= 0)
      return "";
    if (root._seenAt >= root._today)
      return ` since ${Qt.formatTime(new Date(root._seenAt), "h:mm AP")}`;
    return root._seenAt >= root._today - 86400000 ? " since yesterday" : ` since ${Qt.formatDate(new Date(root._seenAt), "MMM d")}`;
  }

  function _within(item, card) {
    while (item && item !== card)
      item = item.parent;
    return item === card;
  }

  function _clear(rows) {
    for (const row of rows)
      Services.Notification.removeFromHistory(row.id);
  }

  Components.AnimatedColumn {
    Layout.fillWidth: true
    visible: root._all.length > 0
    animated: root.revealed
    spacing: Core.Style.spaceS

    // === Urgent ===
    Repeater {
      model: ScriptModel {
        values: root._keys("urgent")
      }

      delegate: Stack {}
    }

    // === New ===
    SectionLabel {
      visible: root._fresh.length > 0
      text: root._fresh.every(row => row.held) ? "New, held back" : "New"
    }

    Repeater {
      model: ScriptModel {
        values: root._keys("new")
      }

      delegate: Stack {}
    }

    // === Earlier ===
    SectionLabel {
      visible: root._all.length > root._urgent.length + root._fresh.length
      text: "Earlier"
    }

    Repeater {
      model: ScriptModel {
        values: root._keys("earlier")
      }

      delegate: Stack {}
    }

    Components.FoldRow {
      width: parent.width
      visible: root._older.length > 0
      open: root.showOlder
      text: root.showOlder ? "Before today" : `${root._older.length} more from before today`
      onClicked: root.showOlder = !root.showOlder
    }

    Repeater {
      model: ScriptModel {
        values: root.showOlder ? root._keys("older") : []
      }

      delegate: Stack {}
    }
  }

  Components.EmptyState {
    Layout.fillWidth: true
    Layout.preferredHeight: Core.Style.controlHeightL * 2
    visible: root._all.length === 0
    icon: "bell"
    message: "New notifications are kept here"
  }

  // === Do Not Disturb, and clearing ===
  footer: RowLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceS

    Components.Segmented {
      Layout.fillWidth: true
      choices: [
        {
          value: "off",
          label: "Notify",
          tip: "Show every notification"
        },
        {
          value: "hour",
          label: "1 hour",
          tip: "Hold pop-ups back for an hour"
        },
        {
          value: "morning",
          label: "Until morning",
          tip: `Hold pop-ups back until ${Services.Notification.morningHour}:00`
        },
        {
          value: "on",
          label: "Quiet",
          tip: "Hold pop-ups back until you turn this off"
        }
      ]
      current: Services.Notification.quietChoice
      onChosen: value => Services.Notification.setQuiet(value)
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
    leftPadding: Core.Style.spaceXS
    topPadding: Core.Style.spaceXS
    size: Core.Style.fontS
    color: Core.Theme.textMuted
  }

  // An app's notifications as joined cards, over the edge of the ones left out.
  component Stack: Components.AnimatedColumn {
    id: stack

    required property string modelData

    readonly property var group: root._groups.find(group => group.key === stack.modelData) ?? ({
        section: "",
        app: "",
        image: "",
        rows: [],
        threads: []
      })
    readonly property bool urgent: stack.group.section === "urgent"
    readonly property bool fresh: stack.urgent || stack.group.section === "new"
    readonly property int room: stack.urgent ? 99 : stack.fresh ? 3 : 1
    readonly property var behind: stack.group.threads.slice(stack.room)
    property bool open: false

    width: parent.width
    animated: root.revealed
    spacing: Core.Style.spaceXXS

    Repeater {
      id: cards

      model: ScriptModel {
        values: (stack.open ? stack.group.threads : stack.group.threads.slice(0, stack.room)).map(thread => thread.key)
      }

      delegate: Components.NotificationCard {
        id: card

        required property string modelData
        required property int index

        readonly property var rows: stack.group.threads.find(thread => thread.key === card.modelData)?.rows ?? []
        readonly property var newest: card.rows[0] ?? ({
            summary: "",
            picture: "",
            time: 0,
            live: false,
            actions: []
          })
        readonly property int _joint: Core.Style.px(3)

        function remove() {
          // Lost with the card, the focus would take Escape along, so it moves on first.
          if (root._within(card.Window.activeFocusItem, card)) {
            let next = card.nextItemInFocusChain();
            while (root._within(next, card))
              next = next.nextItemInFocusChain();
            next.forceActiveFocus();
          }
          root._clear(card.rows);
        }

        width: parent.width
        topLeftRadius: card.heading ? radius : card._joint
        topRightRadius: topLeftRadius
        bottomLeftRadius: card.index === cards.count - 1 ? radius : card._joint
        bottomRightRadius: bottomLeftRadius

        heading: card.index === 0
        app: stack.group.app
        count: stack.group.rows.length
        icon: stack.group.image
        picture: card.newest.live ? card.newest.picture : ""
        title: card.newest.summary
        messages: card.rows.map(row => row.body)
        actions: card.newest.live ? card.newest.actions : []
        age: Services.Time.age(card.newest.time)
        urgent: stack.urgent
        roomy: stack.fresh

        backgroundColor: stack.fresh ? Core.Theme.alpha(card.tone, 0.12) : Core.Theme.cardBg
        hoverColor: stack.fresh ? Core.Theme.alpha(card.tone, Core.Style.opacityTintStrong) : Core.Theme.surface
        activeColor: stack.fresh ? Core.Theme.alpha(card.tone, Core.Style.opacityTintStrong + Core.Style.opacityHover) : Core.Theme.surfaceActive
        interactive: card.canOpen || card.cut || stack.behind.length > 0
        activeFocusOnTab: true

        tools: Components.Button {
          height: Core.Style.fontM + Core.Style.spaceXS * 2
          visible: card.heading && stack.group.rows.length > card.rows.length
          text: `Clear ${stack.group.rows.length}`
          textSize: Core.Style.fontS
          textColor: Core.Theme.textDim
          padding: Core.Style.spaceXS
          onClicked: root._clear(stack.group.rows)
        }

        // An action answers the notification, so its card has done its job.
        onActed: identifier => {
          if (Services.Notification.invokeAction(card.newest.id, identifier))
            card.remove();
        }
        onCloseClicked: card.remove()
        onRightClicked: card.remove()
        onSpareClicked: {
          if (stack.behind.length > 0)
            stack.open = !stack.open;
        }
        Keys.onDeletePressed: card.remove()
      }
    }

    Item {
      width: parent.width
      height: edge.height
      visible: stack.behind.length > 0

      Components.FoldRow {
        id: edge

        x: Core.Style.spaceS
        width: parent.width - x * 2
        height: implicitHeight
        radius: 0
        bottomLeftRadius: Core.Style.radiusM
        bottomRightRadius: Core.Style.radiusM
        // Opaque: it slides over the cards it opens.
        color: Qt.tint(Core.Theme.bg, Core.Theme.alpha(Core.Theme.surface, edgeHover.hovered ? 0.8 : 0.3))
        open: stack.open
        text: stack.open ? "Show less" : `${stack.behind.length} more: ${stack.behind.map(thread => thread.title).join(", ")}`
        onClicked: stack.open = !stack.open
      }

      HoverHandler {
        id: edgeHover
      }
    }
  }
}
