local theme = require("settings.theme")

-- ── Global ───────────────────────────────────────────────────────────

hl.window_rule({
	name = "suppress-maximize",
	match = { class = ".*" },
	suppress_event = "maximize",
})

hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})

-- ── Floating: system utilities ───────────────────────────────────────

hl.window_rule({ match = { class = "nm-connection-editor" }, float = true })
hl.window_rule({ match = { class = "^(protonvpn-app|proton\\.vpn\\.app\\.gtk)$" }, float = true, center = true })

hl.window_rule({
	name = "pavucontrol",
	match = { class = "org.pulseaudio.pavucontrol" },
	float = true,
	size = { 800, 600 },
})

-- ── Floating: dialogs and prompts ────────────────────────────────────

-- The portal's file dialogs have no parent window, so Hyprland doesn't float them itself.
hl.window_rule({ match = { class = "^xdg-desktop-portal-gtk$" }, float = true })
-- "Open With…" is the portal's app chooser, not a file dialog.
hl.window_rule({
	match = {
		class = "^xdg-desktop-portal-gtk$",
		title = "^(Open|Save|Select).*",
		initial_title = "negative:Open With.*",
	},
	size = { 900, 600 },
})
-- Thunar's rename and copy dialogs have no parent either. Only main windows end in " - Thunar".
hl.window_rule({ match = { class = "^[Tt]hunar$", title = "negative:.* - Thunar" }, float = true })

hl.window_rule({
	name = "password-prompts",
	match = { class = "^(gcr-prompter|org\\.gnupg\\.pinentry-.*|pinentry-.*)$" },
	float = true,
	center = true,
	stay_focused = true,
	no_screen_share = true,
})
hl.window_rule({ match = { class = "^zenity$" }, float = true, center = true })

-- ── Floating: desktop apps ───────────────────────────────────────────

for _, class in ipairs({ "org.gnome.Loupe", "org.gnome.FileRoller" }) do
	hl.window_rule({ match = { class = class }, float = true })
end

-- The terminal SUPER+equal opens (keybinds.lua).
hl.window_rule({
	name = "calculator",
	match = { class = "^calculator$" },
	float = true,
	center = true,
	size = { 620, 440 },
})

-- ── Privacy ──────────────────────────────────────────────────────────

-- The app, and the browser extension popped out into a window of its own. The extension's
-- popup inside the browser is part of the browser's window: no rule can hide it.
hl.window_rule({
	match = { class = "^(?i)(bitwarden|chrome-nngceckbapebfimnlniiiahkandclblb-Default)$" },
	no_screen_share = true,
})

-- ── Picture-in-picture ───────────────────────────────────────────────

-- `move` sees the window's original size, not the one set here, so the corner uses the target size.
local pip = theme.layout.pip
local margin = theme.layout.border_size
hl.window_rule({
	name = "browser-pip",
	match = { title = "^Picture[- ]in[- ][Pp]icture$" },
	float = true,
	pin = true,
	keep_aspect_ratio = true,
	size = { pip.w, pip.h },
	move = ("monitor_w-%d monitor_h-%d"):format(pip.w + margin, pip.h + margin),
})

hl.window_rule({ name = "pinned-no-dim", match = { pin = true }, no_dim = true })

-- ── Steam ────────────────────────────────────────────────────────────

hl.window_rule({ match = { class = "steam", title = "^(Friends List)$" }, float = true })
hl.window_rule({ match = { class = "steam", title = "^(Steam Settings)$" }, float = true })

hl.window_rule({
	name = "steam-stay-focused",
	match = { class = "steam", title = "^()$" },
	stay_focused = true,
})

-- ── Transparency ─────────────────────────────────────────────────────
-- "active inactive" -- multiplied, not absolute (append " override" for absolute).

hl.window_rule({ match = { class = "Alacritty" }, opacity = "1.0 0.92" })

-- ── Games and idle ───────────────────────────────────────────────────
-- The same pattern as `_gameClass` in quickshell/services/GameMode.qml (hypr/README.md).
local games = "^(steam_app_[0-9]+|gamescope)$"

-- Fullscreen video and games keep the screen awake even when paused; the apps only ask while playing.
-- chrome-*-Default are the web apps (desktop/.local/share/applications/web-*.desktop).
for _, class in ipairs({ "mpv", "^(chromium|chrome-.*-Default)$", "org.gnome.Loupe", games }) do
	hl.window_rule({ match = { class = class }, idle_inhibit = "fullscreen" })
end

-- direct_scanout = 2 (behavior.lua) scans out only "game" content, which XWayland can't report.
hl.window_rule({ match = { class = games }, content = "game" })

-- ── Tearing ──────────────────────────────────────────────────────────
-- allow_tearing (look.lua) is only the master switch; delete this rule for plain vsync.
hl.window_rule({ match = { class = games }, immediate = true })

-- ── Layer rules ──────────────────────────────────────────────────────

-- The shell's password prompt, as the password-prompts rule above does for windows.
hl.layer_rule({ match = { namespace = "^quickshell-password-panel$" }, no_screen_share = true })

-- slurp and hyprpicker: grim captures the moment they exit, and a fading overlay would be in the shot.
hl.layer_rule({ match = { namespace = "^(selection|hyprpicker)$" }, no_anim = true })

-- quickshell's bar: only behind its islands, not in the clear window around them
hl.layer_rule({ match = { namespace = "^quickshell-bar$" }, blur = true, ignore_alpha = 0.3 })

-- The panels and the OSD run their own animation; a compositor one on top of it
-- animates them twice.
hl.layer_rule({ match = { namespace = "^quickshell-(.*panel|osd-.*)$" }, no_anim = true })

-- ── Workspace rules: smart gaps ──────────────────────────────────────
-- One tiled window (w[tv1]) or one fullscreen window (f[1]) gets no gaps,
-- no border and no rounding. `s[false]` excludes special workspaces.

for _, ws in ipairs({ "w[tv1]s[false]", "f[1]s[false]" }) do
	hl.workspace_rule({ workspace = ws, gaps_out = 0, gaps_in = 0 })
	hl.window_rule({
		match = { float = false, workspace = ws },
		border_size = 0,
		rounding = 0,
	})
end

-- ── Workspace 10: the scrolling layout, on trial ─────────────────────
hl.workspace_rule({ workspace = "10", layout = "scrolling" })

-- ── Scratchpad ───────────────────────────────────────────────────────
hl.on("workspace.created", function(ws)
	if ws.addressable_name == "special:magic" and ws.is_empty then
		hl.exec_cmd(theme.apps.terminal .. " --title scratchpad")
	end
end)

hl.window_rule({
	name = "scratchpad-terminal",
	match = { class = "^Alacritty$", initial_title = "^scratchpad$" },
	float = true,
	size = "monitor_w*0.85 monitor_h*0.8",
	move = "monitor_w*0.075 36",
	border_size = 0,
})
