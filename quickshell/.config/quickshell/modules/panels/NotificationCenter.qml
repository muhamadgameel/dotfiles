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

  // Short enough for the space under an icon.
  function _age(time) {
    const minutes = Math.floor((Services.Time.now - time) / 60000);
    if (minutes < 1)
      return "now";
    if (minutes < 60)
      return `${minutes} m`;
    if (minutes < 1440)
      return `${Math.floor(minutes / 60)} h`;
    return minutes < 10080 ? `${Math.floor(minutes / 1440)} d` : Qt.formatDate(new Date(time), "MMM d");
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

  // Arabic lines are far taller than Latin ones, so the pitch is set.
  component Words: Components.Text {
    wrapMode: Text.Wrap
    lineHeightMode: Text.FixedHeight
    lineHeight: Math.round(size * 1.35)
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

    // The app's own colour: the most vivid one in its icon or, with none to read, one of
    // the theme's, always the same for a name. Set to a lightness that reads as text.
    readonly property color tone: {
      if (stack.urgent)
        return Core.Theme.error;
      const vivid = c => c.hsvSaturation * c.hsvValue;
      const best = [...Services.Notification.iconColors(stack.group.image)].sort((a, b) => vivid(b) - vivid(a))[0];
      const sum = [...stack.group.app].reduce((total, letter) => total + letter.charCodeAt(0), 0);
      const own = best && vivid(best) > 0.15 ? best : Qt.color(Core.Theme.term[10 + sum % 5]);
      return Qt.hsla(own.hslHue, Math.min(own.hslSaturation, 0.75), Core.Theme.isDark ? 0.72 : 0.38, 1);
    }

    width: parent.width
    animated: root.revealed
    spacing: Core.Style.spaceXXS

    Repeater {
      id: cards

      model: ScriptModel {
        values: (stack.open ? stack.group.threads : stack.group.threads.slice(0, stack.room)).map(thread => thread.key)
      }

      delegate: Components.Card {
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
        readonly property bool first: card.index === 0
        // The sender's photo, mostly.
        readonly property string picture: card.newest.live && !stack.urgent ? card.newest.picture : ""
        readonly property bool canOpen: card.newest.live && card.newest.actions.some(action => action.identifier === "default")

        property bool expanded: false
        // Whether a click has more of its text to show, or to hide again.
        readonly property bool cut: card.expanded || title.truncated || body.truncated

        // A later card has no app's line to hold the controls, so they go at the end of its
        // title, which in Arabic is the left one.
        readonly property bool _toolsLeft: !card.first && title.effectiveHorizontalAlignment === Text.AlignRight
        readonly property int _pad: Core.Style.px(10)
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

        // An action answers the notification, so its card has done its job.
        function act(identifier) {
          if (Services.Notification.invokeAction(card.newest.id, identifier))
            card.remove();
        }

        width: parent.width
        implicitHeight: Math.max(side.implicitHeight, cells.implicitHeight) + card._pad * 2
        radius: Core.Style.radiusM
        topLeftRadius: card.first ? radius : card._joint
        topRightRadius: topLeftRadius
        bottomLeftRadius: card.index === cards.count - 1 ? radius : card._joint
        bottomRightRadius: bottomLeftRadius

        backgroundColor: stack.fresh ? Core.Theme.alpha(stack.tone, 0.12) : Core.Theme.cardBg
        hoverColor: stack.fresh ? Core.Theme.alpha(stack.tone, Core.Style.opacityTintStrong) : Core.Theme.surface
        interactive: card.canOpen || card.cut || stack.behind.length > 0
        activeFocusOnTab: true

        onClicked: {
          if (card.canOpen)
            card.act("default");
          else if (card.cut)
            card.expanded = !card.expanded;
          else if (stack.behind.length > 0)
            stack.open = !stack.open;
        }
        Keys.onDeletePressed: card.remove()

        TapHandler {
          acceptedButtons: Qt.RightButton
          onTapped: card.remove()
        }

        // The time goes under the icon, where there is room for it anyway.
        Column {
          id: side

          x: card._pad
          y: card._pad
          width: Core.Style.controlHeightS
          spacing: Core.Style.px(3)

          Rectangle {
            visible: card.first || card.picture !== ""
            width: parent.width
            height: width
            radius: Core.Style.radiusM
            color: stack.urgent ? Core.Theme.error : Core.Theme.alpha(stack.tone, Core.Style.opacityTintStrong)

            Components.Icon {
              anchors.centerIn: parent
              visible: photo.status !== Image.Ready
              icon: stack.urgent ? "warning" : stack.group.image
              size: stack.urgent ? Core.Style.fontXL : Core.Style.px(22)
              color: Core.Theme.bg
            }

            Components.Text {
              anchors.centerIn: parent
              visible: !stack.urgent && stack.group.image === "" && photo.status !== Image.Ready
              text: stack.group.app.charAt(0).toUpperCase()
              size: Core.Style.fontXL
              weight: Core.Style.weightBold
              color: stack.tone
            }

            Components.RoundedImage {
              id: photo

              anchors.fill: parent
              source: card.picture
              sourceSize: Qt.size(width * 2, height * 2)
              radius: parent.radius
            }
          }

          Components.Text {
            width: parent.width
            height: card.first || card.picture !== "" ? implicitHeight : title.lineHeight
            horizontalAlignment: Text.AlignHCenter
            text: root._age(card.newest.time)
            size: Core.Style.fontXS
            color: Core.Theme.textMuted
          }
        }

        ColumnLayout {
          id: cells

          anchors.left: side.right
          anchors.right: parent.right
          anchors.leftMargin: card._pad
          anchors.rightMargin: card._pad
          y: card._pad
          spacing: 0

          Components.Text {
            Layout.fillWidth: true
            Layout.rightMargin: tools.width
            visible: card.first
            text: stack.group.rows.length > 1 ? `${stack.group.app} ${stack.group.rows.length}` : stack.group.app
            size: Core.Style.fontS
            color: stack.tone
          }

          Words {
            id: title

            Layout.fillWidth: true
            Layout.leftMargin: card._toolsLeft ? tools.width : 0
            Layout.rightMargin: card.first || card._toolsLeft ? 0 : tools.width
            visible: text !== ""
            text: card.newest.summary.replace(/\s+/g, " ").trim()
            weight: Core.Style.weightBold
            maximumLineCount: card.expanded ? 9 : stack.fresh ? 2 : 1
          }

          Words {
            id: body

            Layout.fillWidth: true
            visible: text !== ""
            text: {
              const roomy = stack.fresh || card.expanded;
              const parts = card.rows.map(row => row.body.replace(/\s*\n\s*/g, roomy ? "\n" : " ").trim()).filter(part => part !== "");
              return parts.map(part => roomy && parts.length > 1 ? `• ${part}` : part).join("\n");
            }
            weight: Core.Style.weightNormal
            color: Core.Theme.textDim
            maximumLineCount: card.expanded ? 99 : stack.fresh ? 3 : 1
          }

          // The notification's own buttons, while it is still open to take them.
          Flow {
            Layout.fillWidth: true
            Layout.topMargin: Core.Style.spaceS
            visible: buttons.count > 0
            spacing: Core.Style.spaceXS

            Repeater {
              id: buttons

              // Chromium puts a Settings button on every site's notification.
              model: card.newest.live ? card.newest.actions.filter(action => !["default", "settings"].includes(action.identifier)).slice(0, 3) : []

              delegate: Components.Button {
                id: answer

                required property var modelData

                backgroundColor: Core.Theme.alpha(stack.tone, Core.Style.opacityTint)
                hoverColor: Core.Theme.alpha(stack.tone, 0.3)
                text: answer.modelData.text
                textSize: Core.Style.fontS
                padding: Core.Style.spaceXS
                onClicked: card.act(answer.modelData.identifier)
              }
            }
          }
        }

        Row {
          id: tools

          x: card._toolsLeft ? cells.x : card.width - width - Core.Style.spaceXS
          y: Core.Style.spaceXS
          // Kept in the layout, so hovering a card does not move its title.
          enabled: card.hovered || stack.urgent
          opacity: enabled ? 1 : 0

          Behavior on opacity {
            Components.AnimFast {}
          }

          Components.Button {
            height: closeButton.height
            visible: card.first && stack.group.rows.length > card.rows.length
            text: `Clear ${stack.group.rows.length}`
            textSize: Core.Style.fontS
            textColor: Core.Theme.textDim
            padding: Core.Style.spaceXS
            onClicked: root._clear(stack.group.rows)
          }

          Components.Button {
            visible: card.cut
            icon: "chevron-right"
            iconSize: Core.Style.fontM
            iconColor: Core.Theme.textDim
            padding: Core.Style.spaceXS
            rotation: card.expanded ? 90 : 0
            tooltipText: card.expanded ? "Show less" : "Show the whole text"
            tooltipDirection: "left"
            onClicked: card.expanded = !card.expanded
          }

          Components.Button {
            id: closeButton

            icon: "close"
            iconSize: Core.Style.fontM
            iconColor: Core.Theme.textDim
            padding: Core.Style.spaceXS
            onClicked: card.remove()
          }
        }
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
