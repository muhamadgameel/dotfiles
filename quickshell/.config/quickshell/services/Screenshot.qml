pragma Singleton

import QtQuick
import Quickshell

import "../config" as Config
import "../core" as Core
import "../services" as Services

/**
* Screenshot - grim/slurp capture
*
* Destinations match the existing keybinds in hypr/settings/keybinds.lua
* (~/Pictures/Screenshots, created if missing) so the menu and the keys agree
* on where things land.
*/
Singleton {
  id: root

  readonly property string directoryExpr: '"$(xdg-user-dir PICTURES)/Screenshots"'

  // How an area is picked: the screen dims around it, and its size stands beside it.
  readonly property string picker: `slurp -d -b '#00000080' -s '#00000000' -B '#00000080' -c '${Core.Theme.accent}ff' -w 2`

  // Set while a capture is running, so the UI can show progress and the menu
  // can hide itself out of the shot.
  property bool capturing: false

  // Path of the most recent capture, "" if none this session.
  property string lastPath: ""

  // === The newest picture, in the bar's middle island for a moment ===

  // What became of it, while that is news.
  property string news: ""
  // Whether it has a file, which is lastPath then, or went to the clipboard alone.
  property bool newsFile: false
  // The pointer is on it, so it stays.
  property bool held: false

  readonly property int newsMs: 6000

  onHeldChanged: root.held ? newsTimer.stop() : newsTimer.restart()

  Timer {
    id: newsTimer
    interval: root.newsFile ? root.newsMs : Config.Config.osdDuration
    onTriggered: root.news = ""
  }

  function _tell(what, hasFile) {
    root.newsFile = hasFile;
    root.news = what;
    if (!root.held)
      newsTimer.restart();
  }

  function _filename() {
    return `${root.directoryExpr}/"$(date +%Y-%m-%d_%H-%M-%S)".png`;
  }

  /**
  * @param mode - "region" (drag) | "window" (pick one) | "output" | "screen" |
  *               "text" (drag; the words in it go to the clipboard)
  * @param toClipboard - copy instead of saving to disk
  * @param delaySeconds - wait before capturing
  * @return "" once the capture is on its way, or why it is not
  */
  function capture(mode, toClipboard, delaySeconds) {
    if (!["region", "window", "output", "screen", "text"].includes(mode))
      return `unknown mode "${mode}"`;

    if (capturing) {
      Core.Logger.w("Screenshot", `ignoring ${mode}: a capture is already in progress`);
      return "a capture is already in progress";
    }

    // Latched here rather than in _start(), so a second request during the wait
    // is refused like any other overlapping one.
    capturing = true;
    // The last picture must not be in this one, so its island gets the time to close.
    settleTimer.interval = root.surfaceSettleMs + (root.news !== "" ? Core.Style.duration(Core.Style.animNormal) : 0);
    root.news = "";
    root._pending = ({
        mode: mode,
        toClipboard: toClipboard === true,
        delaySeconds: delaySeconds > 0 ? delaySeconds : 0
      });
    watchdog.restart();

    // Close whatever is open rather than only waiting for it. A capture asked
    // for from a keybind or `qs ipc call` has no panel politely closing itself
    // in the background, and without this the request would sit waiting for a
    // teardown that was never coming. It also means no panel can end up in a
    // shot no matter which entry point was used.
    Services.Panels.close();
    root._settleIfClear();
    return "";
  }

  // === Waiting for the shell to get out of the shot ===

  // The request in flight, held while the panels finish closing.
  property var _pending: null

  // Time between the panel window being destroyed and the compositor having
  // actually repainted without it. A couple of frames.
  readonly property int surfaceSettleMs: 120

  /**
  * Start the settle countdown once no panel window is left.
  *
  * Panels.retainedPanel is the authority on that: it holds a panel alive
  * through its close animation and clears when the loader tears the window
  * down. Watching it rather than copying the animation duration means the wait
  * stays correct if that timing is ever retuned.
  */
  function _settleIfClear() {
    if (root._pending && Services.Panels.retainedPanel === "")
      settleTimer.restart();
  }

  Connections {
    target: Services.Panels

    function onRetainedPanelChanged() {
      root._settleIfClear();
    }
  }

  Timer {
    id: settleTimer
    repeat: false

    onTriggered: {
      const request = root._pending;
      root._pending = null;
      if (request)
        root._start(request.mode, request.toClipboard, request.delaySeconds);
    }
  }

  function _start(mode, toClipboard, delaySeconds) {
    // set -e so a failed grim does not go on to report a file it never wrote.
    // exec </dev/null so slurp does not sit waiting on a pipe
    const lines = ["set -eo pipefail", "exec </dev/null"];

    if (delaySeconds > 0)
      lines.push(`sleep ${delaySeconds}`);

    let geometry = "";

    if (mode === "region" || mode === "text") {
      // Cancelling is a normal outcome, not a failure: slurp exits non-zero and
      // this leaves quietly rather than handing grim an empty -g and letting it
      // complain about invalid geometry.
      lines.push(`geom=$(${root.picker}) || exit 0`);
      lines.push('[ -n "$geom" ] || exit 0');
      geometry = '-g "$geom" ';
    } else if (mode === "window") {
      lines.push('rects=$(jq -rn --argjson m "$(hyprctl monitors -j)" --argjson c "$(hyprctl clients -j)" \'($m | map(.activeWorkspace.id)) as $ws | $c[] | select(.mapped and (.hidden | not) and (.workspace.id | IN($ws[]))) | "\\(.at[0]),\\(.at[1]) \\(.size[0])x\\(.size[1])"\')');
      lines.push('[ -n "$rects" ] || { echo "no windows on screen to pick" >&2; exit 1; }');
      lines.push(`geom=$(echo "$rects" | ${root.picker} -r) || exit 0`);
      lines.push('[ -n "$geom" ] || exit 0');
      geometry = '-g "$geom" ';
    } else if (mode === "output") {
      geometry = `-o "$(hyprctl -j activeworkspace | jq -r '.monitor')" `;
    }

    if (mode === "text") {
      // On stderr tesseract says how it guessed the resolution, every time.
      lines.push(`text=$(grim ${geometry}- | tesseract stdin stdout -l eng+ara 2>/dev/null) || { notify-send -a Screenshot "Text grab failed" "Is tesseract installed?"; exit 1; }`);
      lines.push('case $text in *[![:space:]]*) ;; *) notify-send -a Screenshot "No text found"; exit 0 ;; esac');
      lines.push('printf %s "$text" | wl-copy >/dev/null 2>&1');
      lines.push('notify-send -a Screenshot -- "Text copied" "$text"');
    } else if (toClipboard) {
      // wl-copy stays resident to serve the selection, so its stdio is sent to
      // /dev/null; left attached it would hold the collectors' pipes open and
      // the capture would never look finished.
      lines.push(`grim ${geometry}- | wl-copy --type image/png >/dev/null 2>&1`);
      lines.push("echo CLIPBOARD");
    } else {
      lines.push(`mkdir -p ${root.directoryExpr}`);
      lines.push(`f=${root._filename()}`);
      lines.push(`grim ${geometry}"$f"`);
      lines.push('echo "$f"');
    }

    _proc.mode = mode;
    _proc.command = ["sh", "-c", lines.join("\n")];
    _proc.running = true;
  }

  // A capture that never finishes must not disable the feature until the next
  // restart. Generous enough that a slow deliberate selection is never cut short.
  readonly property int watchdogMs: 180000

  Timer {
    id: watchdog
    interval: root.watchdogMs
    repeat: false
    onTriggered: {
      if (!root.capturing)
        return;
      const what = root._pending ? root._pending.mode : _proc.mode;
      Core.Logger.w("Screenshot", `capture '${what}' did not finish in ${root.watchdogMs / 1000}s, cancelling`);
      settleTimer.stop();
      root._pending = null;
      _proc.running = false;
      root.capturing = false;
    }
  }

  Core.Command {
    id: _proc

    property string mode: ""
    running: false

    onDone: (code, out, err) => {
      const path = out.trim();
      if (path === "CLIPBOARD") {
        root._tell("Copied", false);
      } else if (path !== "") {
        root.lastPath = path;
        root._tell("Saved", true);
        Core.Logger.i("Screenshot", `Saved ${path}`);
      }

      // A cancelled selection exits 0 from the script itself, so anything
      // reaching here is a real problem. The explicit check is for the
      // cancellation paths that still write to stderr.
      const problem = err.trim();
      if (problem !== "" && !problem.includes("selection cancelled"))
        Core.Logger.w("Screenshot", problem);

      watchdog.stop();
      root.capturing = false;
    }
  }

  /**
  * Forget lastPath if the file is no longer on disk.
  *
  * Checked when the panel opens rather than watched continuously: it only
  * matters at the moment someone can actually click those buttons, and a
  * watcher on a path that is usually absent earns nothing.
  */
  function verifyLastPath() {
    if (lastPath === "" || _existsProc.running)
      return;

    _existsProc.candidate = lastPath;
    _existsProc.command = ["test", "-e", lastPath];
    _existsProc.running = true;
  }

  Core.Command {
    id: _existsProc

    // The path this check was started for. A capture can finish while the check
    // is in flight, and clearing lastPath then would throw away a live file.
    property string candidate: ""

    running: false

    onDone: code => {
      if (code === 0 || root.lastPath !== _existsProc.candidate)
        return;

      Core.Logger.i("Screenshot", `forgetting ${_existsProc.candidate}, no longer on disk`);
      root.lastPath = "";
    }
  }

  /**
  * Open the most recent capture in the default image viewer.
  */
  function openLast() {
    if (lastPath === "")
      return;
    Quickshell.execDetached(Core.Utils.app(["xdg-open", lastPath]));
  }

  /**
  * Open the most recent capture in swappy, in its own unit: as a child of the
  * shell it would be closed by a shell restart, drawing and all.
  */
  function editLast() {
    if (lastPath === "")
      return;
    Quickshell.execDetached(Core.Utils.app(["swappy", "-f", lastPath]));
  }

  /**
  * Copy the most recent capture to the clipboard.
  */
  function copyLast() {
    if (lastPath === "")
      return;
    Quickshell.execDetached(["sh", "-c", 'wl-copy --type image/png < "$1"', "quickshell-copy", lastPath]);
    if (root.news !== "")
      root._tell("Copied", true);
  }

  /**
  * Open the folder of the most recent capture.
  */
  function showLast() {
    if (lastPath === "")
      return;
    Quickshell.execDetached(Core.Utils.app(["xdg-open", lastPath.slice(0, lastPath.lastIndexOf("/"))]));
  }

  /**
  * Move the most recent capture to the trash.
  */
  function trashLast() {
    if (lastPath === "" || _trash.running)
      return;
    _trash.path = lastPath;
    _trash.running = true;
  }

  Core.Command {
    id: _trash

    property string path: ""
    command: ["gio", "trash", "--", _trash.path]

    onDone: (code, out, err) => {
      if (code !== 0) {
        Core.Logger.w("Screenshot", `could not trash ${_trash.path}: ${err.trim()}`);
        root._tell("Not deleted", true);
        return;
      }
      if (root.lastPath === _trash.path)
        root.lastPath = "";
      // Said, not just gone: the pointer would be on the player's button at once.
      root._tell("Deleted", false);
    }
  }
}
