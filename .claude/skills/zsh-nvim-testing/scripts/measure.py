#!/usr/bin/env python3
"""measure.py - how fast the terminal side is, before and after a change, and what the
desktop shell costs.

    measure.py                    everything, in about half a minute
    measure.py prompt nvim git    only these parts; "shell" is the desktop shell
    measure.py --against main~3   compare with that commit instead of HEAD
    measure.py shell --pid 1234   another Quickshell, such as a rig

The terminal parts run the config of a commit and the one in the working tree in turns,
so both meet the same power state. Everything they start sees a throwaway copy of the
home folder, no network and no display. With no change to compare, the two columns show
the noise. Linux only: it needs bubblewrap.
"""
import argparse
import os
import re
import select
import shutil
import statistics
import subprocess
import sys
import time

from ptyshell import ANSI, Pty

PARTS = ("shell", "prompt", "git", "nvim")
PACKAGES = ("zsh", "starship", "gitconfig", "nvim")
REPO = subprocess.check_output(["git", "-C", os.path.dirname(__file__), "rev-parse", "--show-toplevel"], text=True).strip()
RUNS = 15

TSX = "// paintmark\nimport { useState } from 'react'\n" + "".join(
    f"""
export function Row{i}({{ name, count }}: {{ name: string; count: number }}) {{
  const [open, setOpen] = useState<boolean>(false)
  return <li className="row" onClick={{() => setOpen(!open)}}>{{open ? name : `${{count}} more`}}</li>
}}
"""
    for i in range(80)
)


def sandbox(args):
    """Run this script again where nothing it starts can reach the real home or the session."""
    home, run = os.path.expanduser("~"), os.environ["XDG_RUNTIME_DIR"]
    hidden = ("WAYLAND_DISPLAY", "DISPLAY", "DBUS_SESSION_BUS_ADDRESS", "SSH_AUTH_SOCK", "TMUX", "NVIM", "ZSH_PROFILE")
    cmd = ["bwrap", "--ro-bind", "/", "/", "--dev-bind", "/dev", "/dev", "--proc", "/proc"]
    cmd += ["--overlay-src", home, "--tmp-overlay", home, "--tmpfs", "/tmp", "--tmpfs", run]
    cmd += ["--unshare-net", "--unshare-pid", "--die-with-parent", "--chdir", REPO]
    cmd += [word for name in hidden for word in ("--unsetenv", name)]
    cmd += ["--setenv", "MEASURE_SANDBOX", "1", "--setenv", "TERM", "xterm-256color", "--setenv", "COLORTERM", "truecolor"]
    sys.stdout.flush()
    return subprocess.run([*cmd, sys.executable, __file__, *args]).returncode


def config_home(side, ref=None):
    """The repo's packages merged into one home, as stow would link them."""
    home = f"/tmp/{side}"
    os.makedirs(f"{home}/cache")
    if ref:
        tar = subprocess.run(["git", "archive", ref, *PACKAGES], stdout=subprocess.PIPE, check=True).stdout
        subprocess.run(["tar", "-x", "--strip-components=1", "-C", home], input=tar, check=True)
    else:
        files = subprocess.check_output(["git", "ls-files", "-coz", "--exclude-standard", *PACKAGES], text=True)
        for path in filter(os.path.isfile, files.split("\0")):
            target = f"{home}/{path.split('/', 1)[1]}"
            os.makedirs(os.path.dirname(target), exist_ok=True)
            shutil.copy2(path, target)
    config = f"{home}/.config"
    return dict(os.environ, XDG_CONFIG_HOME=config, ZDOTDIR=f"{config}/zsh", XDG_CACHE_HOME=f"{home}/cache")


def wait_for(term, text, limit=20):
    """Seconds on the clock when `text` reached the terminal."""
    seen, end = b"", time.monotonic() + limit
    while time.monotonic() < end:
        if not select.select([term.fd], [], [], 0.5)[0]:
            continue
        try:
            chunk = os.read(term.fd, 65536)
        except OSError:
            break
        now = time.monotonic()
        term.answer(chunk)
        seen += chunk
        if text in ANSI.sub("", seen.decode(errors="replace")):
            return now
    sys.exit(f"measure: {text!r} never appeared; the last output was\n{seen.decode(errors='replace')[-800:]}")


def leave(term, keys):
    term.send(keys)
    term.read(quiet=2)
    term.close()


def zsh_start(env, times):
    began = time.monotonic()
    term = Pty(["zsh", "-i"], env=env, cwd=REPO)
    prompt = wait_for(term, "❯")
    term.send(" echo $((6*7))done\r")
    ran = wait_for(term, "42done")
    times["first prompt"].append(prompt - began)
    times["first command has run"].append(ran - began)
    for _ in range(3):
        term.send(" echo $((6*7))done\r")
        ran = wait_for(term, "42done")
        times["next prompt"].append(wait_for(term, "❯") - ran)
    leave(term, " exit\r")


def nvim_start(env, times, kind):
    began = time.monotonic()
    term = Pty(["nvim", f"sample.{kind}"], env=env, cwd="/tmp/work")
    times[f"nvim, a .{kind} file"].append(wait_for(term, "paintmark") - began)
    leave(term, ":qa!\r")


def git_status(env, times):
    began = time.monotonic()
    subprocess.run(["git", "status"], env=env, cwd=REPO, stdout=subprocess.DEVNULL, check=True)
    times["git status"].append(time.monotonic() - began)


def terminal(parts, ref):
    os.makedirs("/tmp/work")
    lua = subprocess.check_output(["git", "show", f"{ref}:nvim/.config/nvim/lua/plugins/lsp.lua"], text=True)
    for kind, text in (("txt", "paintmark\n"), ("lua", f"-- paintmark\n{lua}"), ("tsx", TSX)):
        with open(f"/tmp/work/sample.{kind}", "w") as file:
            file.write(text)

    jobs = []
    if "prompt" in parts:
        jobs.append((("first prompt", "first command has run", "next prompt"), zsh_start, ()))
    if "git" in parts:
        jobs.append((("git status",), git_status, ()))
    if "nvim" in parts:
        for kind in ("txt", "lua", "tsx"):
            jobs.append(((f"nvim, a .{kind} file",), nvim_start, (kind,)))

    sides = {ref: config_home("before", ref), "now": config_home("now")}
    if subprocess.run(["diff", "-rq", "/tmp/before/.config", "/tmp/now/.config"], stdout=subprocess.DEVNULL).returncode == 0:
        print(f"\nThese configs are the same as in {ref}, so any difference is noise.")
    print(f"\n{'ms, median (middle half)':26}{ref[:16]:>20}{'now':>20}")
    for labels, job, extra in jobs:
        times = {side: {label: [] for label in labels} for side in sides}
        # The first start of each side fills its caches and is thrown away.
        for run in range(RUNS + 1):
            for side in sorted(sides, reverse=run % 2):
                job(sides[side], times[side], *extra)
            if run == 0:
                times = {side: {label: [] for label in labels} for side in sides}
        for label in labels:
            cells, medians = "", []
            for side in sides:
                low, median, high = (1000 * q for q in statistics.quantiles(times[side][label], n=4))
                medians.append(median)
                cells += f"{f'{median:.1f} ({low:.0f}-{high:.0f})':>20}"
            print(f"{label:26}{cells}{100 * (medians[1] / medians[0] - 1):+8.0f}%", flush=True)


def desktop_shell(pid):
    def show(name):
        return subprocess.check_output(["systemctl", "--user", "show", "quickshell", "-p", name, "--value"], text=True).strip()

    live = pid is None
    pid = pid or int(show("MainPID"))
    if not pid:
        sys.exit("measure: the shell is not running")

    def wakeups():
        total = 0
        for task in os.listdir(f"/proc/{pid}/task"):
            try:
                with open(f"/proc/{pid}/task/{task}/status") as file:
                    total += int(re.search(r"^voluntary_ctxt_switches:\s*(\d+)", file.read(), re.M)[1])
            except FileNotFoundError:
                pass
        return total

    with open(f"/proc/{pid}/smaps_rollup") as file:
        memory = {k: int(v) / 1024 for k, v in re.findall(r"^(\w+):\s+(\d+) kB", file.read(), re.M)}
    with open(f"/proc/{pid}/stat") as file:
        fields = file.read().rsplit(")", 1)[1].split()
    with open("/proc/uptime") as file:
        age = float(file.read().split()[0]) - int(fields[19]) / os.sysconf("SC_CLK_TCK")
    cpu = (int(fields[11]) + int(fields[12])) / os.sysconf("SC_CLK_TCK")

    rates, last = [], wakeups()
    for _ in range(10):
        time.sleep(1)
        now = wakeups()
        rates.append(max(0, now - last))
        last = now

    print(f"\ndesktop shell, pid {pid}, up {age / 3600:.1f} h")
    print(f"{'memory':26}{memory['Pss']:.0f} MB, {memory['Private_Dirty']:.0f} its own, {memory['AnonHugePages']:.0f} in huge pages")
    if live:
        print(f"{'with its child processes':26}{int(show('MemoryCurrent')) / 2**20:.0f} MB, file cache included")
    print(f"{'CPU since it started':26}{100 * cpu / age:.2f}% of a core")
    print(f"{'wake-ups a second':26}{min(rates)} at the quietest, {statistics.median(rates):.0f} median, {max(rates)} at the busiest")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("parts", nargs="*", metavar="part", help=", ".join(PARTS))
    parser.add_argument("--against", default="HEAD", metavar="REF")
    parser.add_argument("--pid", type=int)
    args = parser.parse_args()
    if unknown := set(args.parts) - set(PARTS):
        parser.error(f"no part called {', '.join(sorted(unknown))}")
    if subprocess.run(["git", "-C", REPO, "rev-parse", "-q", "--verify", f"{args.against}^{{commit}}"], stdout=subprocess.DEVNULL).returncode:
        parser.error(f"no commit called {args.against}")
    parts = args.parts or PARTS

    if os.environ.get("MEASURE_SANDBOX"):
        return terminal(parts, args.against)
    profile = subprocess.run(["powerprofilesctl", "get"], capture_output=True, text=True).stdout.strip()
    print(f"power profile: {profile or 'unknown'}")
    if "shell" in parts:
        desktop_shell(args.pid)
    if set(parts) - {"shell"}:
        return sandbox(sys.argv[1:])


if __name__ == "__main__":
    sys.exit(main())
