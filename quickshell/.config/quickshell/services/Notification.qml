pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import "../config" as Config
import "../core" as Core
import "../services" as Services

/**
* Notification Service
* Manages notification server, active popups, and history.
*/
Singleton {
  id: root

  // === Configuration ===
  // How many popups are on screen at once.
  property int maxVisible: 5

  property int maxActive: 20

  readonly property int maxHistory: Config.Config.notificationHistoryLimit

  // Duration per urgency level: [low, normal, critical]
  property var urgencyDurations: [3000, 5000, 10000]

  // === State ===
  // The saved setting, or game mode holding popups back. Game mode never writes
  // the setting, so turning it off leaves your own choice exactly as it was.
  readonly property bool doNotDisturb: Config.Config.doNotDisturb || Services.GameMode.active
  property alias unreadCount: saved.unread

  // When the saved Do Not Disturb ends by itself, in ms since the epoch; 0 while
  // it is off or has no end.
  readonly property real quietUntil: Config.Config.doNotDisturb ? Config.Config.doNotDisturbUntil : 0
  readonly property string quietUntilText: root.quietUntil > 0 ? Qt.formatTime(new Date(root.quietUntil), "h:mm AP") : ""
  readonly property int morningHour: 7

  // "off", "hour", "morning" or "on": the saved choice, whatever game mode adds.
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

  // === Models ===
  property ListModel activeList: ListModel {}
  property ListModel historyList: ListModel {}

  // The history as plain rows, newest first, for a view that groups and filters.
  property var history: []

  // The colours in each row's icon. Read as the row arrives and not by the panel, whose
  // cards would change colour while it slides in.
  Variants {
    id: palettes

    model: [...new Set(root.history.map(row => row.image))].filter(image => image !== "")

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

  // === Internal ===
  property var _active: ({})  // id -> {notification, watcher, meta}

  // History and the unread count survive a hot reload. As JSON: a reload carries
  // values over to the new engine, not objects. A restart starts empty.
  PersistentProperties {
    id: saved

    reloadableId: "notifications"

    property string history: "[]"
    property int unread: 0
    property string seenAt: "0"

    // The notifications themselves do not survive a reload, so no row is live.
    onReloaded: {
      for (const row of JSON.parse(history))
        root.historyList.append(Object.assign(row, {
          timestamp: new Date(row.timestamp),
          live: false,
          held: row.held === true
        }));
      Qt.callLater(root._saveHistory);
    }
  }

  // === Notification Server ===
  NotificationServer {
    id: server
    keepOnReload: false
    imageSupported: true
    actionsSupported: true
    onNotification: n => root._handleNotification(n)
  }

  // === Watcher Component ===
  Component {
    id: watcherComponent

    QtObject {
      id: watcher
      required property var notification
      required property string dataId
      required property var service

      property Connections _conn: Connections {
        target: watcher.notification
        function onSummaryChanged() {
          watcher.service._updateFromSource(watcher.dataId);
        }
        function onBodyChanged() {
          watcher.service._updateFromSource(watcher.dataId);
        }
        function onAppNameChanged() {
          watcher.service._updateFromSource(watcher.dataId);
        }
        function onUrgencyChanged() {
          watcher.service._updateFromSource(watcher.dataId);
        }
        function onAppIconChanged() {
          watcher.service._updateFromSource(watcher.dataId);
        }
        function onImageChanged() {
          watcher.service._updateFromSource(watcher.dataId);
        }
        function onActionsChanged() {
          watcher.service._updateFromSource(watcher.dataId);
        }
      }
    }
  }

  // === Timeout Timer ===
  Timer {
    interval: 100
    repeat: true
    running: root.activeList.count > 0 && !root._waiting
    onTriggered: root._expireDue()
    // A fresh start, so the first tick does not count the time spent idle.
    onRunningChanged: root._lastTick = Date.now()
  }

  property real _lastTick: 0
  // Nothing on screen can expire (persistent or hovered), so the timer rests until
  // a popup arrives, resumes or changes.
  property bool _waiting: false

  // === Signals ===
  signal animateAndRemove(string notificationId)

  // === Public API ===

  // Takes the pop-up away. A notification with actions stays open while its
  // history row is there to run them; any other is closed, and the app is told.
  function hidePopup(id) {
    Core.Utils.removeFromModel(activeList, "id", id);
    const kept = _active[id]?.notification?.actions?.length > 0 && Core.Utils.findInModel(historyList, "id", id) >= 0;
    if (!kept)
      close(id);
  }

  function close(id) {
    const entry = _active[id];
    if (!entry)
      return;

    // If notification exists, dismiss it - the closed signal will call _remove()
    // Otherwise, clean up directly (notification may have been closed externally)
    if (entry.notification) {
      entry.notification.dismiss();
    } else {
      _remove(id);
    }
  }

  // An icon's colours: none when it cannot be read, null until that is known.
  function iconColors(image) {
    if (image === "")
      return [];
    const palette = [...palettes.instances].find(palette => palette.modelData === image);
    return palette?.settled ? palette.colors : null;
  }

  function markSeen() {
    saved.seenAt = String(Date.now());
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

  function invokeAction(id, actionId) {
    const entry = _active[id];
    if (!entry?.notification?.actions)
      return false;

    for (const action of entry.notification.actions) {
      if (action.identifier === actionId) {
        action.invoke();
        return true;
      }
    }
    return false;
  }

  // The share of its time a pop-up has left, or -1 for one that stays.
  function timeLeft(id) {
    const meta = _active[id]?.meta;
    if (!meta || meta.duration < 0)
      return -1;
    return Math.max(0, 1 - ((meta.paused ? meta.pausedAt : Date.now()) - meta.startTime) / meta.duration);
  }

  function pauseTimeout(id) {
    const entry = _active[id];
    if (entry && !entry.meta.paused) {
      entry.meta.paused = true;
      entry.meta.pausedAt = Date.now();
    }
  }

  function resumeTimeout(id) {
    const entry = _active[id];
    if (entry && entry.meta.paused) {
      entry.meta.startTime += Date.now() - entry.meta.pausedAt;
      entry.meta.paused = false;
      root._waiting = false;
    }
  }

  function removeFromHistory(id) {
    if (Core.Utils.removeFromModel(historyList, "id", id)) {
      unreadCount = Math.max(0, unreadCount - 1);
      Qt.callLater(root._saveHistory);
      _closeUnlessShown(id);
    }
  }

  function clearHistory() {
    const ids = [];
    for (let i = 0; i < historyList.count; i++)
      ids.push(historyList.get(i).id);
    historyList.clear();
    unreadCount = 0;
    Qt.callLater(root._saveHistory);
    for (const id of ids)
      _closeUnlessShown(id);
  }

  // A row that is gone has no use for its notification, unless the pop-up still shows it.
  function _closeUnlessShown(id) {
    if (Core.Utils.findInModel(activeList, "id", id) < 0)
      close(id);
  }

  function markAllRead() {
    unreadCount = 0;
  }

  // === Internal Handlers ===

  function _handleNotification(n) {
    const data = _createData(n);
    const shown = !doNotDisturb || data.urgency === Core.Enums.Urgency.Critical;
    const kept = shown || (n.actions || []).length > 0;

    _addToHistory(Object.assign({}, data, {
      live: kept,
      held: !shown
    }));
    if (kept)
      _track(n, data);
    if (shown)
      _show(data);
  }

  function _createData(n) {
    return Object.assign({
      id: Core.Utils.generateId("notif"),
      expireTimeout: n.expireTimeout,
      timestamp: new Date()
    }, _content(n));
  }

  // The fields an app can change by updating a notification in place.
  function _content(n) {
    const actions = (n.actions || []).map(a => ({
          text: a.text || "Action",
          identifier: a.identifier || ""
        }));
    const site = _site(n);
    // Pixel data, or a temporary file, as Chromium sends a sender's photo: gone when the
    // notification closes, so it is only good while the row is live.
    const picture = /^image:\/\/(qsimage\/|icon\/\/tmp\/)/.test(n.image) ? n.image : "";

    return {
      summary: n.summary || "",
      body: Core.Utils.stripTags(site ? n.body.slice(site.address.length).trim() : n.body || ""),
      appName: site ? site.app?.name ?? site.address : Core.Utils.formatAppName(n.appName || n.desktopEntry || ""),
      urgency: (n.urgency >= 0 && n.urgency <= 2) ? n.urgency : 1,
      image: n.image && !picture ? n.image : _appIcon(n),
      picture: picture,
      actionsJson: JSON.stringify(actions)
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

  function _appIcon(n) {
    const webApp = _site(n)?.app;
    if (webApp)
      return Core.Icons.app(webApp.icon);

    // Try to resolve icon from various sources
    const iconSources = [n.appIcon, n.desktopEntry].filter(s => s && s !== "");

    for (const iconName of iconSources) {
      // Try direct icon theme lookup
      let resolved = Quickshell.iconPath(iconName, true);
      if (resolved && resolved !== "") {
        return resolved;
      }
    }

    // Fallback: look up desktop entry by app name to get the correct icon
    const lookupNames = [n.desktopEntry, n.appName, n.appIcon].filter(s => s && s !== "");
    for (const name of lookupNames) {
      const entry = DesktopEntries.heuristicLookup(name);
      if (entry && entry.icon) {
        const resolved = Quickshell.iconPath(entry.icon, true);
        if (resolved && resolved !== "")
          return resolved;
        // No icon on disk for this entry: keep going. An unconditional return
        // here meant only the first candidate name was ever tried.
      }
    }

    return "";
  }

  // Keeps the notification open: its pop-up and its history row act through it.
  function _track(notification, data) {
    const watcher = watcherComponent.createObject(root, {
      notification: notification,
      dataId: data.id,
      service: root
    });

    const duration = _calculateDuration(data);

    _active[data.id] = {
      notification: notification,
      watcher: watcher,
      meta: {
        startTime: Date.now(),
        duration: duration,
        paused: false,
        pausedAt: 0
      }
    };

    notification.tracked = true;

    // Kept on the entry so _cleanup can disconnect it. An anonymous closure
    // stayed attached to the notification for its entire lifetime.
    const onClosed = () => root._remove(data.id);
    _active[data.id].onClosed = onClosed;
    notification.closed.connect(onClosed);
  }

  function _show(data) {
    activeList.insert(0, data);
    root._waiting = false;

    // Only the backstop is enforced here. Everything between maxVisible and
    // maxActive stays in the model and waits for room. The ids are
    // collected first, so the loop does not walk a model it is shrinking.
    const overflow = [];
    for (let i = maxActive; i < activeList.count; i++)
      overflow.push(activeList.get(i).id);
    for (const id of overflow)
      hidePopup(id);
  }

  function _calculateDuration(data) {
    if (data.expireTimeout === 0)
      return -1;  // Never expires
    if (data.expireTimeout > 0)
      return data.expireTimeout;
    return urgencyDurations[data.urgency];
  }

  function _updateFromSource(id) {
    const entry = _active[id];
    if (!entry)
      return;

    const n = entry.notification;
    const content = _content(n);

    // The history row is a separate copy of the same data. Updating only the
    // popup left the notification center showing the first version.
    Core.Utils.updateModelItem(activeList, "id", id, content);
    Core.Utils.updateModelItem(historyList, "id", id, content);
    Qt.callLater(root._saveHistory);

    // Update duration if urgency changed
    entry.meta.duration = _calculateDuration({
      urgency: content.urgency,
      expireTimeout: n.expireTimeout
    });
    root._waiting = false;
  }

  function _remove(id) {
    if (!_active[id])
      return;
    Core.Utils.removeFromModel(activeList, "id", id);
    if (Core.Utils.updateModelItem(historyList, "id", id, {
      live: false
    }))
      Qt.callLater(root._saveHistory);
    _cleanup(id);
  }

  function _cleanup(id) {
    const entry = _active[id];
    if (!entry)
      return;

    if (entry.onClosed && entry.notification) {
      try {
        entry.notification.closed.disconnect(entry.onClosed);
      } catch (e) {
        // Notification already gone - nothing left to disconnect from.
      }
    }

    entry.watcher?.destroy();
    delete _active[id];
  }

  // === Timeouts ===

  function _expireDue() {
    const now = Date.now();
    const tick = now - root._lastTick;
    root._lastTick = now;
    const expired = [];
    let running = false;

    for (let i = 0; i < activeList.count; i++) {
      const item = activeList.get(i);
      const entry = _active[item.id];
      if (!entry)
        continue;

      const meta = entry.meta;

      // Queued below the visible stack: the clock stands still until the card
      // has a slot, by pushing its start forward by this tick. Without this a
      // burst of eight low-urgency notifications all expired together at 3 s,
      // and the three that were queued only flashed on screen as they went.
      // One pushed down mid-countdown keeps the time it had left.
      if (i >= maxVisible) {
        meta.startTime += tick;
        running = true;
        continue;
      }

      if (meta.duration < 0 || meta.paused || meta.expired)
        continue;
      running = true;

      if (now - meta.startTime >= meta.duration) {
        // Collected rather than dispatched here: emitting mutates activeList
        // underneath this loop. Marked so the next ticks, which run while the
        // card animates out, do not send it again.
        meta.expired = true;
        expired.push(item.id);
      }
    }

    // Everything that expired this tick goes at once. Dispatching one per tick
    // capped removals at 10/s, so a burst visibly trickled away.
    for (const id of expired) {
      animateAndRemove(id);
    }
    root._waiting = !running;
  }

  // === History ===

  function _addToHistory(data) {
    historyList.insert(0, data);
    unreadCount++;

    while (historyList.count > maxHistory) {
      const last = historyList.get(historyList.count - 1).id;
      historyList.remove(historyList.count - 1);
      _closeUnlessShown(last);
    }
    Qt.callLater(root._saveHistory);
  }

  function _saveHistory() {
    const rows = [];
    for (let i = 0; i < historyList.count; i++)
      rows.push(historyList.get(i));
    saved.history = JSON.stringify(rows);
    root.history = JSON.parse(saved.history).map(row => Object.assign(row, {
        time: Date.parse(row.timestamp),
        actions: Core.Utils.parseJson(row.actionsJson, [])
      }));
  }
}
