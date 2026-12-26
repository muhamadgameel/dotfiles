pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* LauncherPanel - one box that finds and starts things
*
* Text finds apps, projects, open windows, commands, themes and, from three letters on,
* files, and works out sums. ">" lists the commands of Hyprland's palette alone, "~"
* files, ":" emoji and ";" the clipboard history, which shows up nowhere else: it can
* hold passwords. "remind 10 call Ahmed" sets a reminder. Panels.argument is what the box
* starts with. The card beside the list is about the row that is picked, with what else
* can be done with it.
*/
PanelWindow {
  id: root

  readonly property bool isOpen: Services.Panels.isOpen("launcher", Services.Panels.targetScreen)
  readonly property int rowHeight: Core.Style.px(52)
  readonly property int rows: 8
  readonly property int frameWidth: Core.Style.px(760)
  readonly property string home: Quickshell.env("HOME")

  // Follows isOpen from the window's first frame on: before that nobody would see it grow.
  property bool revealed: false
  // The clock's island, { x, width } on the screen, which it grows out of.
  property var from: ({
      x: (root.screen?.width ?? 0) / 2,
      width: 0
    })
  readonly property bool atTop: Config.Config.barPosition === "top"
  // A pick that needs the keyboard or the screen without the launcher: it runs once that is gone.
  property var after: null
  property int growDuration: 0

  readonly property string mode: [">", ":", ";", "~"].includes(input.text.charAt(0)) ? input.text.charAt(0) : ""
  readonly property alias inputText: input.text
  readonly property string query: input.text.slice(root.mode.length).trim().toLowerCase()
  readonly property bool reminding: /^remind\s/i.test(input.text)

  // === What there is to find ===

  // desktop id, or a project's path → launches
  readonly property var counts: {
    const counts = {};
    for (const line of launches.text().split("\n")) {
      const at = line.lastIndexOf("|");
      if (at > 0)
        counts[line.slice(0, at)] = Number(line.slice(at + 1));
    }
    return counts;
  }

  readonly property var apps: DesktopEntries.applications.values.map(entry => root.item("app", entry.name, [entry.genericName, entry.comment].find(text => text && text !== entry.name) ?? "", [entry.genericName, entry.comment, entry.id, ...entry.keywords].join(" "), {
      icon: entry.icon,
      entry: entry,
      count: root.counts[entry.id] ?? 0
    })).sort((a, b) => b.count - a.count || a.lower.localeCompare(b.lower))

  // The windows, commands and themes. Read when something is typed, which keeps opening
  // quick, and once: a title that changes later would rebuild the list under the selection.
  property var others: []

  onInputTextChanged: {
    if (["", ">"].includes(root.mode) && input.text !== "" && root.others.length === 0) {
      root.others = [...root.windows(), ...root.commands(), ...root.themes()];
      projectList.running = true;
    }
  }

  property var projects: []
  // What the last search found, or what changed lately before the first one.
  property var files: []

  // What to look for among the files; null while they aren't wanted.
  readonly property var wanted: root.mode === "~" ? (root.query.length > 1 ? root.query : "") : root.mode === "" && root.query.length > 2 && !root.reminding ? root.query : null
  property var searched: null

  onWantedChanged: searchDelay.restart()

  function search() {
    if (fileList.running || root.wanted === null || root.wanted === root.searched)
      return;
    root.searched = root.wanted;
    fileList.command = ["bash", Quickshell.shellPath("services/scripts/find-files.sh"), root.home, Config.Config.projectsDirectory, ...root.parts(root.wanted)];
    fileList.running = true;
  }

  // "docs/invoice 12" is three words to look for.
  function parts(text) {
    return text.split(/[\s/]+/).filter(part => part !== "");
  }

  // "~/Documents" for the folder a path is in.
  function folder(path) {
    return path.slice(0, path.lastIndexOf("/")).replace(root.home, "~");
  }

  property var emoji: []
  property var clips: []

  function windows() {
    return Hyprland.toplevels.values.filter(window => window.title !== "" && window.workspace?.id > 0).map(window => {
      const id = window.wayland?.appId ?? "";
      const app = DesktopEntries.heuristicLookup(id);
      return root.item("window", window.title, `${app?.name ?? id}, open on workspace ${window.workspace.id}`, `${app?.name ?? ""} ${id}`, {
        icon: app?.icon || id,
        address: window.address
      });
    });
  }

  // One line per bind and keyless command, "name<tab>keys", in the order the config's run() counts them.
  function commands() {
    return paletteFile.text().split("\n").map((line, index) => {
      const [name, keys = ""] = line.split("\t");
      const last = keys.split(" + ").pop();
      // Ten binds are "Go to workspace" and four "Move focus": the key tells them apart.
      const which = /^(\d|left|right|up|down)$/.test(last) ? ` ${last === "0" ? 10 : last}` : "";
      return root.item("command", name + which, "Command", "", {
        glyph: root.glyphs.find(([pattern]) => pattern.test(name))?.[1] ?? "chevron-right",
        keys: keys.split(" + ").map(key => key.replace(/^XF86/, "").replace(/^[A-Z]{2,}$/, word => word.charAt(0) + word.slice(1).toLowerCase())).join("+"),
        index: index
      });
    }).filter(command => command.name !== "");
  }

  // The first pattern a command's name matches gives its icon.
  readonly property var glyphs: Object.entries({
    camera: /screenshot|capture/i,
    video: /record|picture-in/i,
    bell: /notif|disturb|reminder/i,
    copy: /clipboard/i,
    volume: /volume|audio|mute/i,
    music: /play|track|seek|media/i,
    "brightness-high": /brightness|night/i,
    image: /wallpaper/i,
    window: /window|group|focus|floating|split|layout|fullscreen|maximize/i,
    grid: /workspace|scratchpad/i,
    lock: /lock/i,
    power: /power|restart/i,
    keyboard: /keyboard|emoji/i,
    settings: /settings/i
  }).map(([glyph, pattern]) => [pattern, glyph])

  function themes() {
    return Core.Themes.names.map(name => root.item("theme", Core.Themes.label(name), name === Core.Theme.name ? "Theme, in use now" : Core.Themes.get(name).dark ? "Theme" : "Theme, light", "theme", {
        glyph: "palette",
        theme: name
      }));
  }

  function item(kind, name, detail, more, rest) {
    return Object.assign({
      kind: kind,
      name: name,
      detail: detail,
      lower: root.plain(name),
      words: root.words(name),
      more: root.words(more)
    }, rest);
  }

  // Split at ASCII's spaces and signs but the plus: this engine's \p{L} matches no letter.
  function words(text) {
    return root.plain(text).split(/[\s!-*,-\/:-@\[-`{-~]+/);
  }

  // === Finding ===

  readonly property var results: {
    const parts = root.mode === "~" ? root.parts(root.query) : root.query.split(/\s+/);
    if (root.mode === ";")
      return root.clips.filter(clip => parts.every(part => clip.lower.includes(part)));
    if (root.mode === ":")
      return root.query === "" ? root.emoji : root.find(root.emoji, parts);
    if (root.mode === "~")
      return parts.length === 0 ? root.files : root.find(root.files, parts);
    if (root.mode === ">") {
      const commands = root.others.filter(item => ["command", "theme"].includes(item.kind));
      return root.query === "" ? commands : root.find(commands, parts);
    }
    if (root.reminding)
      return [root.reminder(input.text)];
    if (root.query === "")
      return root.apps;
    // The files last, whatever they match: they arrive late, and must not move what is picked.
    return [...root.sum(root.query), ...root.find([...root.apps, ...root.projects, ...root.others], parts), ...(root.wanted === null ? [] : root.find(root.files.filter(file => !root.projects.some(project => project.path === file.path)), root.parts(root.query)).slice(0, 5))];
  }

  // What matches equally well keeps its order, apps by their launches first. The place
  // decides it by hand: this engine's sort shuffles equals.
  function find(items, words) {
    const parts = words.map(root.plain);
    const hits = [];
    items.forEach((item, place) => {
      let rank = 0;
      for (let i = 0; i < parts.length && rank < 8; i++)
        rank = Math.max(rank, root.rank(item, parts[i]));
      if (rank < 8)
        hits.push({
          item: item,
          place: place,
          rank: rank
        });
    });
    return hits.sort((a, b) => a.rank - b.rank || a.place - b.place).map(hit => hit.item);
  }

  // How well an item matches, best first: its name is the text, starts with it, has a word
  // that does, holds it, has words that begin with its pieces ("vsc", "nightl"), a word of
  // its description starts with it, its name holds the letters in order and close together,
  // or a word has one letter wrong. 8 is no match.
  function rank(item, text) {
    const at = item.lower.indexOf(text);
    if (at === 0)
      return item.lower.length === text.length ? 0 : 1;
    if (at > 0)
      return item.words.some(word => word.startsWith(text)) ? 2 : 3;
    if (text.length > 1 && root.initials(item.words, text, 0))
      return 4;
    if (item.more.some(word => word.startsWith(text)))
      return 5;
    const spread = text.length > 1 ? root.spread(item.lower, text) : Infinity;
    // Up to twice as long as what was typed: further apart it is chance.
    if (spread <= text.length)
      return 6 + spread / (text.length + 1);
    if (text.length > 3 && (item.words.some(word => root.almost(word, text)) || item.more.some(word => root.almost(word, text))))
      return 7;
    return 8;
  }

  // Whether the text is the beginnings of some of the words, in their order.
  function initials(words, text, from) {
    for (let i = from; i < words.length; i++) {
      const word = words[i];
      let same = 0;
      while (same < text.length && word[same] === text[same])
        same++;
      if (same === text.length)
        return true;
      for (; same > 0; same--) {
        if (root.initials(words, text.slice(same), i + 1))
          return true;
      }
    }
    return false;
  }

  // How many other letters stand between those of the text, where they are closest.
  function spread(name, text) {
    let best = Infinity;
    for (let start = name.indexOf(text[0]); start >= 0; start = name.indexOf(text[0], start + 1)) {
      let at = start;
      for (let i = 1; i < text.length && at >= 0; i++)
        at = name.indexOf(text[i], at + 1);
      if (at < 0)
        break;
      // One that starts inside a word is worth less: "stm" is Steam before System.
      const inside = /[a-z\d]/.test(name[start - 1] ?? "") ? 2 : 0;
      best = Math.min(best, at - start + 1 - text.length + inside);
    }
    return best;
  }

  // Whether the word starts with the text but for one letter: wrong, missing, too many, or
  // two in the wrong order.
  function almost(word, text) {
    if (word[0] !== text[0])
      return false;
    let i = 1;
    while (i < text.length && word[i] === text[i])
      i++;
    const rest = (from, at) => word.startsWith(text.slice(from), at);
    return rest(i + 1, i + 1) || rest(i, i + 1) || rest(i + 1, i) || (word[i] === text[i + 1] && word[i + 1] === text[i] && rest(i + 2, i + 2));
  }

  // Without accents: "cafe" finds "Café".
  function plain(text) {
    return text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
  }

  // "249*1.15", "2^10" or "sqrt(2)/3" as a list of its one result, else an empty one.
  // Nothing but numbers, operators and these names reaches eval.
  function sum(text) {
    const names = "sqrt|sin|cos|tan|log10|log2|log|exp|abs|round|floor|ceil|pi";
    if (!/\d/.test(text) || !/[-+*\/%^(]/.test(text.slice(1)) || !new RegExp(`^(?:[\\d.,+\\-*/%^()\\s]|\\b(?:${names})(?![a-z]))+$`).test(text))
      return [];
    try {
      const value = eval(text.replace(/,/g, "").replace(/\^/g, "**").replace(new RegExp(`\\b(${names})(?![a-z0-9])`, "g"), name => name === "pi" ? "Math.PI" : `Math.${name}`));
      // Twelve digits hide what binary fractions leave behind: 249 * 1.15 is 286.34999999999997.
      const shown = String(Number(value.toPrecision(12)));
      return Number.isFinite(value) ? [root.item("sum", shown, "Enter copies the result", "", {
          glyph: "calculator",
          copy: shown
        })] : [];
    } catch (error) {
      return [];
    }
  }

  // "remind 10 call Ahmed", "remind 90s tea" or "remind 1h30m". A bare number is minutes.
  function reminder(text) {
    const asked = /^remind\s+(?:me\s+)?(?:in\s+)?((?:\d+(?:s|min|m|h|d))+|\d+)(?:\s+(.*))?$/i.exec(text.trim());
    if (!asked)
      return root.item("hint", "Remind me in…", "The time comes first: 10 call Ahmed, 90s tea, or 2h", "", {
        glyph: "clock"
      });
    const when = /\D/.test(asked[1]) ? asked[1].toLowerCase() : `${asked[1]}min`;
    return root.item("reminder", asked[2] ?? "Time is up", `Enter sets a reminder in ${when.replace(/\d+/g, " $& ").trim()}`, "", {
      glyph: "clock",
      when: when
    });
  }

  // === Picking with the pointer ===
  // The pointer picks the row it rests on, but only once it has really moved: one that was
  // there when the launcher opened, or is nudged while typing, must not change the pick.
  readonly property var picked: root.results[list.currentIndex]
  property var pointerAt: null
  property bool pointing: false

  function point(index, at) {
    root.pointerAt = root.pointerAt ?? at;
    root.pointing = root.pointing || Math.hypot(at.x - root.pointerAt.x, at.y - root.pointerAt.y) > Core.Style.px(12);
    if (!root.pointing || index === list.currentIndex)
      return;
    if (pointDelay.running && pointDelay.index === index)
      return;
    pointDelay.index = index;
    pointDelay.restart();
  }

  function unpoint() {
    root.pointing = false;
    root.pointerAt = null;
    pointDelay.stop();
  }

  // Shorter than a rest, longer than crossing a row on the way to the card.
  Timer {
    id: pointDelay

    property int index: 0

    interval: 90
    onTriggered: list.currentIndex = index
  }

  // === Doing ===

  // What can be done with an item, each { label, icon, key, task }. Enter does the first,
  // Control and the letter another one. Without a task it is task(item), and one with `run`
  // instead leaves the launcher open.
  function actions(item) {
    const action = (label, icon, key, task) => ({
          label: label,
          icon: icon,
          key: key,
          task: task
        });
    const terminal = (folder, ...command) => Core.Utils.app(["alacritty", "--working-directory", folder, ...command]);
    const show = folder => action("Show the folder", "folder", "O", Core.Utils.app(["xdg-open", folder]));
    switch (item.kind) {
    case "app":
      return [action("Open", "external-link", "")];
    case "window":
      return [action("Go to it", "window", "")];
    case "command":
      return [action("Run it", "chevron-right", "")];
    case "theme":
      return [action("Use it", "check", "")];
    case "reminder":
      return [action("Set it", "check", "")];
    case "project":
      return [action("Open in Zed", "code", "", Core.Utils.app(["zeditor", item.path])), action("Open a terminal there", "terminal", "T", terminal(item.path)), ...(item.isGit ? [action("Open lazygit", "git", "G", terminal(item.path, "-e", "lazygit"))] : []), show(item.path)];
    case "file":
      return item.isFolder ? [action("Open", "folder", "", Core.Utils.app(["xdg-open", item.path])), action("Open a terminal there", "terminal", "T", terminal(item.path))] : [action("Open", "external-link", "", Core.Utils.app(["xdg-open", item.path])), show(item.path.slice(0, item.path.lastIndexOf("/")))];
    case "clip":
      return [action("Copy it", "copy", ""), Object.assign(action("Delete it", "trash", "D"), {
          run: () => {
            // The newest is what a paste would still give.
            const paste = item.id === root.clips[0].id ? "; wl-copy --clear" : "";
            Quickshell.execDetached(["sh", "-c", `printf "%s\\t" "$1" | cliphist delete${paste}`, "clip", item.id]);
            root.clips = root.clips.filter(clip => clip.id !== item.id);
          }
        }), Object.assign(action(wipe.pending ? "Press again to clear all" : "Clear the history", "trash", "X"), {
          run: () => {
            if (!wipe.ask("clips"))
              return;
            Quickshell.execDetached(["sh", "-c", "cliphist wipe; wl-copy --clear"]);
            root.clips = [];
          }
        })];
    case "emoji":
    case "sum":
      return [action("Copy it", "copy", "")];
    }
    return [];
  }

  Core.Confirm {
    id: wipe
  }

  function act(item, key) {
    const action = item ? root.actions(item).find(action => action.key === (key ?? "")) : undefined;
    if (!action)
      return;
    if (action.run) {
      const at = list.currentIndex;
      action.run();
      list.currentIndex = Core.Utils.clamp(at, 0, Math.max(0, list.count - 1));
      return;
    }
    const id = item.entry?.id ?? (item.kind === "project" ? item.path : "");
    if (id !== "") {
      const counts = Object.assign({}, root.counts, {
        [id]: (root.counts[id] ?? 0) + 1
      });
      launches.setText(Object.entries(counts).map(([id, count]) => `${id}|${count}\n`).join(""));
    }
    if (item.kind === "theme")
      Config.Settings.set("theme", item.theme);
    if (item.kind === "reminder")
      Services.Reminders.set(item.when, item.name);
    const task = action.task ?? root.task(item);
    if (["window", "command"].includes(item.kind))
      root.after = task;
    else if (task)
      Quickshell.execDetached(task);
    Services.Panels.close();
  }

  // The program that does what an item stands for.
  function task(item) {
    switch (item.kind) {
    case "app":
      return Core.Utils.app([...(item.entry.runInTerminal ? ["alacritty", "-T", item.name, "-e"] : []), ...item.entry.command], item.entry.workingDirectory);
    // Through hyprctl and not the shell's own socket: Hyprland refuses to focus a window while the
    // launcher still holds the keyboard, and starting a program takes longer than letting go of it.
    case "window":
      return ["hyprctl", "eval", `hl.dispatch(hl.dsp.focus({ window = "address:0x${item.address}" }))`];
    case "command":
      return ["hyprctl", "eval", `package.loaded['settings.keybinds'].run(${item.index})`];
    case "clip":
      return ["sh", "-c", 'cliphist decode "$1" | wl-copy', "clip", item.id];
    case "sum":
    case "emoji":
      return ["wl-copy", "--", item.copy];
    }
    return null;
  }

  onModeChanged: {
    if (root.mode === ":" && root.emoji.length === 0)
      emojiList.running = true;
    if (root.mode === ";" && root.clips.length === 0)
      clipList.running = true;
  }

  Core.Command {
    id: projectList

    command: ["sh", "-c", 'cd -- "$1" && fd --type directory --max-depth 1 && fd --threads 1 --hidden --max-depth 4 --prune "^\\.git$"', "projects", Config.Config.projectsDirectory]
    onDone: (code, out) => {
      const found = {};
      for (const line of out.split("\n").filter(line => line !== "")) {
        const name = line.replace(/^\.\//, "").replace(/\/$/, "");
        const isGit = name.endsWith("/.git");
        const folder = isGit ? name.slice(0, -5) : name;
        found[folder] = found[folder] || isGit;
      }
      root.projects = Object.keys(found).map(name => {
        const path = `${Config.Config.projectsDirectory}/${name}`;
        return root.item("project", name.slice(name.lastIndexOf("/") + 1), `Project in ${root.folder(path)}`, `project ${name}`, {
          glyph: "rocket",
          path: path,
          isGit: found[name],
          count: root.counts[path] ?? 0
        });
      }).sort((a, b) => b.count - a.count || a.lower.localeCompare(b.lower));
    }
  }

  // A pause in the typing, so that a word is looked for once and not letter by letter.
  Timer {
    id: searchDelay
    interval: 80
    onTriggered: root.search()
  }

  Core.Command {
    id: fileList

    tag: "Launcher"
    onDone: (code, out) => {
      const picked = list.currentIndex;
      root.files = out.split("\n").filter(line => line !== "").map(line => {
        const [type, size, changed, ...rest] = line.split("\t");
        const path = rest.join("\t");
        const isFolder = type === "directory";
        const extension = isFolder ? "" : path.slice(path.lastIndexOf(".") + 1).toLowerCase();
        const age = Services.Time.age(changed * 1000);
        return root.item("file", path.slice(path.lastIndexOf("/") + 1), `${root.folder(path)}, ${/ [mhd]$/.test(age) ? `${age} ago` : age}`, root.folder(path), {
          glyph: isFolder ? "folder" : ({
              image: "image",
              video: "video",
              audio: "music"
            })[root.kindOf(extension)] ?? "file",
          path: path,
          isFolder: isFolder,
          extension: extension,
          size: Number(size)
        });
      });
      list.currentIndex = Core.Utils.clamp(picked, 0, Math.max(0, list.count - 1));
      // What was typed meanwhile, once this one has ended.
      Qt.callLater(root.search);
    }
  }

  function kindOf(extension) {
    return Object.entries({
      image: ["png", "jpg", "jpeg", "webp", "gif", "avif", "svg", "bmp", "heic"],
      video: ["mp4", "mkv", "webm", "mov", "avi"],
      audio: ["mp3", "flac", "ogg", "opus", "wav", "m4a"]
    }).find(([, extensions]) => extensions.includes(extension))?.[0] ?? "";
  }

  Core.Command {
    id: emojiList

    tag: "Launcher"
    command: ["python3", Quickshell.shellPath("services/scripts/emoji.py")]
    onDone: (code, out) => root.emoji = out.trim().split("\n").map(line => {
        const [character, name = ""] = line.split("\t");
        return root.item("emoji", name, "", "", {
          copy: character
        });
      })
  }

  Core.Command {
    id: clipList

    tag: "Launcher"
    command: ["cliphist", "list"]
    onDone: (code, out) => root.clips = out.split("\n").filter(line => line !== "").map(line => {
        const at = line.indexOf("\t");
        const picture = /^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/.exec(line.slice(at + 1));
        return root.item("clip", picture ? `Picture, ${picture[3]} × ${picture[4]}` : line.slice(at + 1).trim(), picture ? `${picture[2]}, ${picture[1]}` : "", "", {
          id: line.slice(0, at),
          picture: picture !== null,
          glyph: "copy"
        });
      })
  }

  screen: Services.Panels.targetScreen
  visible: root.isOpen || frame.grown > 0
  color: Core.Theme.transparent

  onVisibleChanged: {
    if (visible)
      return;
    // Cleared first: a window that goes reports it twice, and a command must not run twice.
    const task = root.after;
    root.after = null;
    if (task)
      Quickshell.execDetached(task);
    Qt.callLater(() => Services.Panels.release("launcher"));
  }

  function start() {
    root.after = null;
    input.text = Services.Panels.argument;
  }

  // The duration first: a binding on isOpen would still have the old one when it starts.
  function reveal(on, duration) {
    root.growDuration = Core.Style.duration(duration);
    root.revealed = on;
  }

  Component.onCompleted: root.start()

  // It can be opened again before it has closed.
  onIsOpenChanged: {
    if (root.isOpen)
      root.start();
    else
      root.reveal(false, root.after ? Core.Style.animFaster : Core.Style.animFast);
  }

  Connections {
    target: Services.Panels

    function onArgumentChanged() {
      if (root.isOpen)
        root.start();
    }
  }

  Connections {
    target: frame.Window.window
    enabled: root.isOpen && !root.revealed

    function onFrameSwapped() {
      root.reveal(true, Core.Style.animNormal);
    }
  }

  implicitWidth: Core.Style.windowLength(root.frameWidth)
  implicitHeight: Core.Style.windowLength(Core.Style.spaceM * 2 + Core.Style.spaceS * 3 + Core.Style.controlHeightM + 1 + root.rows * root.rowHeight + hints.implicitHeight)

  // Over the island it grows out of.
  anchors.top: root.atTop
  anchors.bottom: !root.atTop
  margins.top: Core.Style.islandGap - Core.Style.spaceXXS
  margins.bottom: Core.Style.islandGap - Core.Style.spaceXXS

  mask: Region {
    item: place
  }

  WlrLayershell.namespace: "quickshell-launcher-panel"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.exclusionMode: ExclusionMode.Ignore
  WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  // "<desktop id>|<launches>", a line per app.
  FileView {
    id: launches

    path: `${Config.Settings.directory}/launches`
    blockLoading: true
    // The panel is gone soon after a launch, and a write still under way with it.
    blockWrites: true
    printErrors: false
  }

  FileView {
    id: paletteFile

    path: `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr-palette`
    blockLoading: true
    printErrors: false
  }

  // Where the frame stands once it is open, for the input region too, which would not follow
  // it there.
  Item {
    id: place

    x: Core.Style.snap((parent.width - width) / 2, root.devicePixelRatio)
    y: Core.Style.snap(root.atTop ? Core.Style.spaceXXS : parent.height - height - Core.Style.spaceXXS, root.devicePixelRatio)
    width: Core.Style.snap(root.frameWidth, root.devicePixelRatio)
    height: Core.Style.snap(column.implicitHeight + Core.Style.spaceM * 2, root.devicePixelRatio)
  }

  Rectangle {
    id: frame

    // From 0, the island, to 1, the launcher.
    property real grown: root.revealed ? 1 : 0

    function between(from, to) {
      return from + (to - from) * frame.grown;
    }

    x: frame.between(root.from.x - ((root.screen?.width ?? 0) - root.width) / 2, place.x)
    y: root.atTop ? place.y : place.y + place.height - height
    width: frame.between(root.from.width, place.width)
    height: frame.between(Core.Style.islandHeight, place.height)
    opacity: Math.min(1, frame.grown * 3)
    clip: true
    radius: frame.between(Core.Style.pill(Core.Style.islandHeight), Core.Style.radiusL)
    color: Core.Theme.panelBg

    Behavior on grown {
      NumberAnimation {
        duration: root.growDuration
        easing.type: Core.Style.easeStandard
      }
    }

    border {
      color: Core.Theme.surfaceHover
      width: Core.Style.borderThin
    }

    // For Panels.dismiss(): a click on the launcher is not a click away from it.
    HoverHandler {
      onHoveredChanged: Services.Panels.pointerOverPanel = hovered
    }

    ColumnLayout {
      id: column

      // It stays where it will be while the frame grows over it.
      x: place.x - frame.x + Core.Style.spaceM
      y: place.y - frame.y + Core.Style.spaceM
      width: place.width - Core.Style.spaceM * 2
      opacity: Math.max(0, frame.grown * 1.6 - 0.6)
      spacing: Core.Style.spaceS

      RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Core.Style.spaceS
        Layout.rightMargin: Core.Style.spaceS
        spacing: Core.Style.spaceM

        Components.Icon {
          icon: ({
              ">": "chevron-right",
              ":": "heart",
              ";": "copy",
              "~": "folder"
            })[root.mode] ?? (root.results[0]?.kind === "sum" ? "calculator" : "search")
          size: Core.Style.fontXL
          color: Core.Theme.accent
        }

        TextInput {
          id: input

          Layout.fillWidth: true
          Layout.preferredHeight: Core.Style.controlHeightM
          verticalAlignment: TextInput.AlignVCenter
          focus: true
          clip: true
          color: Core.Theme.text
          selectionColor: Core.Theme.accent
          selectedTextColor: Core.Theme.bg
          font.family: Core.Style.fontFamily
          font.pixelSize: Core.Style.fontXL

          onTextChanged: {
            list.currentIndex = 0;
            root.unpoint();
          }

          Keys.onPressed: event => {
            root.unpoint();
            const page = event.key === Qt.Key_PageDown ? root.rows : event.key === Qt.Key_PageUp ? -root.rows : 0;
            if (page !== 0)
              list.currentIndex = Core.Utils.clamp(list.currentIndex + page, 0, list.count - 1);
            else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab)
              list.incrementCurrentIndex();
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab)
              list.decrementCurrentIndex();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
              root.act(root.results[list.currentIndex]);
            else if (event.modifiers === Qt.ControlModifier && root.picked && root.actions(root.picked).some(action => action.key !== "" && action.key.charCodeAt(0) === event.key))
              root.act(root.picked, String.fromCharCode(event.key));
            else if (event.key === Qt.Key_Escape)
              Services.Panels.close();
            else
              return;
            event.accepted = true;
          }

          Components.Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: "Search apps, projects, files and commands"
            size: Core.Style.fontXL
            color: Core.Theme.textMuted
          }
        }

        Components.Text {
          text: list.count
          size: Core.Style.fontS
          color: Core.Theme.textMuted
        }
      }

      Components.Divider {
        Layout.fillWidth: true
      }

      RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: root.rows * root.rowHeight
        spacing: Core.Style.spaceM

        ListView {
          id: list

          Layout.fillWidth: true
          Layout.fillHeight: true
          clip: true
          keyNavigationWraps: true
          highlightMoveDuration: 0
          model: root.results

          delegate: Rectangle {
            id: row

            required property var modelData
            required property int index

            readonly property bool current: ListView.isCurrentItem

            width: ListView.view.width
            height: root.rowHeight
            radius: Core.Style.radiusM
            color: row.current ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : rowHover.hovered ? Core.Theme.cardBg : Core.Theme.transparent

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Core.Style.spaceS
              anchors.rightMargin: Core.Style.spaceM
              spacing: Core.Style.spaceM

              Rectangle {
                id: badge

                readonly property var colors: row.modelData.theme ? Core.Themes.get(row.modelData.theme) : null

                implicitWidth: Core.Style.px(row.modelData.picture ? 61 : 30)
                implicitHeight: Core.Style.px(row.modelData.picture ? 38 : 30)
                radius: Core.Style.radiusS
                color: badge.colors ? badge.colors.bg : row.modelData.glyph ? Core.Theme.surface : Core.Theme.transparent

                IconImage {
                  anchors.fill: parent
                  visible: row.modelData.icon !== undefined
                  source: visible ? Core.Icons.app(row.modelData.icon) : ""
                }

                Components.Text {
                  anchors.centerIn: parent
                  visible: row.modelData.kind !== "app" && row.modelData.kind !== "window"
                  text: row.modelData.kind === "emoji" ? row.modelData.copy : Core.Icons.get(row.modelData.glyph ?? "")
                  size: row.modelData.kind === "emoji" ? Core.Style.px(22) : Core.Style.fontL
                  font.family: row.modelData.kind === "emoji" ? Core.Style.fontFamily : Core.Icons.fontFamily
                  color: badge.colors ? badge.colors.accent : row.current ? Core.Theme.accent : Core.Theme.textDim
                }

                Loader {
                  anchors.fill: parent
                  active: row.modelData.picture === true

                  sourceComponent: Image {
                    id: picture

                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(width * 2, height * 2)

                    // From memory: what was copied is not written to a file.
                    Core.Command {
                      running: true
                      command: ["sh", "-c", 'cliphist decode "$1" | base64 -w0', "clip", row.modelData.id]
                      onDone: (code, out) => picture.source = `data:image/png;base64,${out}`
                    }
                  }
                }
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Components.Text {
                  Layout.fillWidth: true
                  text: row.modelData.name
                  color: row.current ? Core.Theme.accent : Core.Theme.text
                }

                Components.Text {
                  Layout.fillWidth: true
                  visible: text !== ""
                  text: row.modelData.detail
                  size: Core.Style.fontXS
                  color: Core.Theme.textDim
                }
              }

              Rectangle {
                visible: (row.modelData.keys ?? "") !== ""
                implicitWidth: keyLabel.implicitWidth + Core.Style.spaceS * 2
                implicitHeight: keyLabel.implicitHeight + Core.Style.spaceXS
                radius: Core.Style.radiusS
                color: Core.Theme.surface

                Components.Text {
                  id: keyLabel

                  anchors.centerIn: parent
                  text: row.modelData.keys ?? ""
                  size: Core.Style.fontXS
                  color: Core.Theme.textDim
                }
              }
            }

            HoverHandler {
              id: rowHover

              cursorShape: Qt.PointingHandCursor
              onPointChanged: root.point(row.index, point.scenePosition)
              onHoveredChanged: {
                if (!hovered)
                  pointDelay.stop();
              }
            }

            TapHandler {
              onTapped: root.act(row.modelData)
            }
          }

          Components.Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: emojiList.running || clipList.running ? "" : root.mode === ";" && root.clips.length === 0 ? "The history is empty" : "Nothing matches"
            color: Core.Theme.textMuted
          }
        }

        // A new one for each item, so that nothing of the last one can show in it.
        Repeater {
          model: ScriptModel {
            values: root.picked ? [root.picked] : []
          }

          LauncherCard {
            required property var modelData

            Layout.preferredWidth: Core.Style.px(280)
            Layout.fillHeight: true
            item: modelData
            actions: root.actions(modelData)
            onChosen: key => root.act(modelData, key)
          }
        }
      }

      RowLayout {
        id: hints

        Layout.leftMargin: Core.Style.spaceS
        spacing: Core.Style.spaceXS

        Repeater {
          model: [[">", "commands"], ["~", "files"], [";", "clipboard"], [":", "emoji"], ["249*1.15", "a sum"], ["remind 10 tea", "a reminder"]]

          RowLayout {
            id: hint

            required property var modelData

            Layout.rightMargin: Core.Style.spaceM
            spacing: Core.Style.spaceXS

            Rectangle {
              implicitWidth: Math.max(implicitHeight, starts.implicitWidth + Core.Style.spaceS)
              implicitHeight: starts.implicitHeight + Core.Style.spaceXS
              radius: Core.Style.radiusS / 2
              color: hint.modelData[0] === root.mode ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : Core.Theme.cardBg

              Components.Text {
                id: starts

                anchors.centerIn: parent
                text: hint.modelData[0]
                size: Core.Style.fontXS
                color: Core.Theme.accent
              }
            }

            Components.Text {
              text: hint.modelData[1]
              size: Core.Style.fontXS
              color: Core.Theme.textMuted
            }
          }
        }
      }
    }
  }
}
