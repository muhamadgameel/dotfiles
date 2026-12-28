pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import "../config" as Config
import "../core" as Core
import "../services" as Services

/**
* Notification - the notification server, what is on screen and what arrived
*
* A row is { id, appName, summary, body, image, picture, actions, urgent, duration,
* time, live, held }. `popups` and `history` hold the same rows, newest first, and a
* change puts a new row in the old one's place.
*/
Singleton {
  id: root

  // How many pop-ups are on screen at once, and how many there are with the ones waiting
  // for room.
  readonly property int maxVisible: 5
  readonly property int maxActive: 20

  // === State ===
  // The saved setting, or what holds pop-ups back for now: a shared screen, where everyone
  // in the call would read them, or game mode. Neither writes the setting, so your own
  // choice is as it was when they end.
  readonly property bool doNotDisturb: Config.Config.doNotDisturb || root.quietWhile !== ""
  readonly property string quietWhile: Services.Privacy.screenShared ? "the screen is shared" : Services.GameMode.active && Config.Config.gameHoldPopups ? "a game runs" : ""

  // A pop-up that is already there when a share starts would be in it.
  readonly property bool _shared: Services.Privacy.screenShared
  on_SharedChanged: {
    if (root._shared)
      root.popups = root.popups.filter(row => row.urgent);
  }

  readonly property int unreadCount: root._panelOpen ? 0 : root.history.filter(row => row.time > root.seenAt).length

  // When the saved Do Not Disturb ends by itself, in ms since the epoch; 0 while
  // it is off or has no end.
  readonly property real quietUntil: Config.Config.doNotDisturb ? Config.Config.doNotDisturbUntil : 0
  readonly property string quietUntilText: root.quietUntil > 0 ? Services.Time.clock(root.quietUntil) : ""
  readonly property int morningHour: 7

  // "off", "hour", "morning" or "on": the saved choice, whatever `quietWhile` adds.
  readonly property string quietChoice: {
    if (!Config.Config.doNotDisturb)
      return "off";
    if (root.quietUntil === 0)
      return "on";
    const end = new Date(root.quietUntil);
    return end.getHours() === root.morningHour && end.getMinutes() === 0 ? "morning" : "hour";
  }

  // Off the wall clock: a Timer would run late by however long the laptop slept.
  // Ended a tick later: turning it off from inside this binding's own change is
  // a binding loop, which leaves quietOver stuck at true.
  readonly property bool quietOver: root.quietUntil > 0 && Services.Time.now >= root.quietUntil
  onQuietOverChanged: Qt.callLater(root._endQuiet)
  Component.onCompleted: Qt.callLater(root._endQuiet)

  // Rows that arrived after this are new to the user. It moves when the panel closes.
  readonly property real seenAt: Number(saved.seenAt)
  readonly property bool _panelOpen: Services.Panels.openPanel === "notifications"
  on_PanelOpenChanged: {
    if (!root._panelOpen)
      saved.seenAt = String(Date.now());
  }

  property var popups: []
  property var history: []

  // The pop-up under the pointer. Its time stands still, on every screen.
  property string pointedAt: ""

  // The colours in each row's icon. Read as the row arrives and not by the panel, whose
  // cards would change colour while it slides in.
  Variants {
    id: palettes

    model: [...new Set([...root.popups, ...root.history].map(row => row.image))].filter(image => image !== "")

    ColorQuantizer {
      id: palette

      property string modelData
      // Its colours are in, or are not coming: it does not say when a file cannot be read.
      property bool settled: colors.length > 0
      property Timer patience: Timer {
        interval: 200
        running: true
        onTriggered: palette.settled = true
      }

      // It reads files only: an icon's address holds the file's path, or its name in the theme.
      source: modelData.replace("image://icon//", "file:///").replace(/^image:\/\/icon\/(.+)$/, "file:///usr/share/icons/hicolor/256x256/apps/$1.png")
      depth: 3
      rescaleSize: 64
    }
  }

  // id -> the notification itself, while it is open.
  property var _open: ({})

  onPopupsChanged: Qt.callLater(root._settle)
  onHistoryChanged: Qt.callLater(root._settle)

  // After a change: saves the history, and closes what nothing here needs any more. A
  // notification is needed while its pop-up is there, and one with actions while its
  // history row is there to run them.
  function _settle() {
    saved.history = JSON.stringify(root.history);
    const needed = [...root.popups, ...root.history.filter(row => row.actions.length > 0)].map(row => row.id);
    for (const id of Object.keys(root._open).filter(id => !needed.includes(id)))
      root._open[id].dismiss();
  }

  // The history survives a hot reload. As JSON: a reload carries values over to the
  // new engine, not objects. A restart starts empty.
  PersistentProperties {
    id: saved

    reloadableId: "notifications"

    property string history: "[]"
    property string seenAt: "0"

    // The notifications themselves do not survive a reload, so no row is live.
    onReloaded: root.history = JSON.parse(history).map(row => Object.assign(row, {
        live: false
      }))
  }

  // === Notification Server ===
  NotificationServer {
    id: server
    keepOnReload: false
    imageSupported: true
    actionsSupported: true
    onNotification: n => root._receive(n)
  }

  // === Public API ===

  function hidePopup(id) {
    root.popups = root.popups.filter(row => row.id !== id);
  }

  function remove(ids) {
    root.history = root.history.filter(row => !ids.includes(row.id));
  }

  function clearHistory() {
    root.history = [];
  }

  // An icon's colours: none when it cannot be read, null until that is known.
  function iconColors(image) {
    if (image === "")
      return [];
    const palette = [...palettes.instances].find(palette => palette.modelData === image);
    return palette?.settled ? palette.colors : null;
  }

  function setQuiet(choice) {
    const minute = 60000;
    if (choice === "hour") {
      Config.Config.setDoNotDisturb(true, Math.floor(Date.now() / minute + 60) * minute);
    } else if (choice === "morning") {
      const end = new Date();
      if (end.getHours() >= root.morningHour)
        end.setDate(end.getDate() + 1);
      end.setHours(root.morningHour, 0, 0, 0);
      Config.Config.setDoNotDisturb(true, end.getTime());
    } else {
      Config.Config.setDoNotDisturb(choice === "on");
    }
  }

  function _endQuiet() {
    if (root.quietOver)
      Config.Config.setDoNotDisturb(false);
  }

  function invokeAction(id, identifier) {
    const action = root._open[id]?.actions.find(action => action.identifier === identifier);
    action?.invoke();
    return action !== undefined;
  }

  // === Arrivals ===

  function _receive(n) {
    // Not n.id alone: the server counts from one again after a reload.
    const id = `${Date.now()}-${n.id}`;
    const content = root._content(n);
    // The island in the bar shows a reminder, unless a fullscreen window covers that.
    const inIsland = Services.Reminders.isReminder(content) && Services.GameMode.fullscreenWindow === null;
    const shown = (!root.doNotDisturb || content.urgent) && !inIsland;
    const row = Object.assign({
      id: id,
      time: Date.now(),
      live: shown || content.actions.length > 0,
      held: !shown && !inIsland
    }, content);

    if (row.live)
      root._keepOpen(n, id);
    root.history = [row, ...root.history].slice(0, Config.Config.notificationHistoryLimit);
    if (shown)
      root.popups = [row, ...root.popups].slice(0, root.maxActive);
    if (Services.Reminders.isReminder(row))
      Services.Reminders.ring();
    // From zsh, when a long command ends.
    if (shown && n.appName === "Terminal")
      Services.Sounds.play("complete");
  }

  function _keepOpen(n, id) {
    n.tracked = true;
    root._open[id] = n;

    // An app updates a notification field by field: read them once they are all in.
    const update = () => {
      if (root._open[id])
        root._change(id, root._content(n));
    };
    for (const changed of [n.summaryChanged, n.bodyChanged, n.appNameChanged, n.urgencyChanged, n.appIconChanged, n.imageChanged, n.actionsChanged])
      changed.connect(() => Qt.callLater(update));

    n.closed.connect(() => {
      delete root._open[id];
      root.hidePopup(id);
      root._change(id, {
        live: false
      });
    });
  }

  function _change(id, fields) {
    const changed = rows => rows.map(row => row.id === id ? Object.assign({}, row, fields) : row);
    root.popups = changed(root.popups);
    root.history = changed(root.history);
  }

  // The fields an app can change by updating a notification in place.
  function _content(n) {
    const site = root._site(n);
    // Pixel data, or a temporary file, as Chromium sends a sender's photo: gone when the
    // notification closes, so it is only good while the row is live.
    const picture = /^image:\/\/(qsimage\/|icon\/\/tmp\/)/.test(n.image) ? n.image : "";

    return {
      summary: n.summary,
      body: Core.Utils.stripTags(site ? n.body.slice(site.address.length).trim() : n.body),
      appName: site ? site.app?.name ?? site.address : Core.Utils.formatAppName(n.appName || n.desktopEntry),
      urgent: n.urgency === NotificationUrgency.Critical,
      image: n.image && !picture ? n.image : root._appIcon(n, site),
      picture: picture,
      actions: n.actions.map(action => ({
            text: action.text || "Action",
            identifier: action.identifier
          })),
      // In ms, or -1 to stay until it is dismissed.
      duration: n.expireTimeout === 0 ? -1 : (n.expireTimeout > 0 ? n.expireTimeout : [3000, 5000, 10000][n.urgency] ?? 5000) * Config.Config.popupStay
    };
  }

  // Chromium sends every site's notifications as its own, with a Settings button and the
  // site's address on the first line. `app` is the launcher that opens it as a web app.
  function _site(n) {
    const sent = /chrom/i.test(n.appName) && (n.actions || []).some(action => action.identifier === "settings");
    const address = sent ? /^\S+[.:]\S+(?=\n|$)/.exec(n.body)?.[0] : undefined;
    return address ? {
      address: address,
      app: DesktopEntries.applications.values.find(entry => entry.execString.includes(`--app=https://${address}/`))
    } : null;
  }

  function _appIcon(n, site) {
    if (site?.app)
      return Core.Icons.app(site.app.icon);

    // The icon it names, or its app's.
    const appIcon = name => name ? DesktopEntries.heuristicLookup(name)?.icon : "";
    for (const icon of [n.appIcon, n.desktopEntry, appIcon(n.desktopEntry), appIcon(n.appName), appIcon(n.appIcon)]) {
      const path = icon ? Quickshell.iconPath(icon, true) : "";
      if (path)
        return path;
    }
    return "";
  }
}
