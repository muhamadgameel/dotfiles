hl.config({
	input = {
		-- ── Keyboard ─────────────────────────────────────────────────
		kb_layout = "us,ara",
		numlock_by_default = true,

		repeat_rate = 50,
		repeat_delay = 300,

		-- ── Touchpad ─────────────────────────────────────────────────
		touchpad = {
			middle_button_emulation = true,
		},
	},
})

-- What the shell's settings choose. ThemeSync calls it through hyprctl eval when they change.
local function point(chosen)
	hl.config({
		input = {
			sensitivity = chosen.pointer,
			scroll_factor = 1.4 * chosen.scroll,
			natural_scroll = chosen.naturalMouse,
			touchpad = {
				scroll_factor = 0.8 * chosen.scroll,
				natural_scroll = chosen.naturalTouchpad,
			},
		},
	})
end

point(require("settings.theme").colors)

-- ── Gestures ─────────────────────────────────────────────────────────
-- Three fingers left/right: switch workspaces.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Three fingers up: show or hide the scratchpad, as SUPER+S does.
hl.gesture({ fingers = 3, direction = "up", action = "special", workspace_name = "magic" })

-- A gesture takes a function, not a dispatcher, and runs it once when the fingers lift.
local function run(dispatcher)
	return function()
		hl.dispatch(dispatcher)
	end
end

-- Three fingers down: open or close the launcher, as SUPER+D does.
hl.gesture({ fingers = 3, direction = "down", action = run(hl.dsp.global("quickshell:panelLauncher")) })

-- Four fingers up: every workspace at once, as SUPER+W does.
hl.gesture({ fingers = 4, direction = "up", action = run(hl.dsp.global("quickshell:panelOverview")) })

-- Four fingers left/right: take the window to the next or previous workspace and follow it.
hl.gesture({ fingers = 4, direction = "left", action = run(hl.dsp.window.move({ workspace = "r+1", follow = true })) })
hl.gesture({ fingers = 4, direction = "right", action = run(hl.dsp.window.move({ workspace = "r-1", follow = true })) })

-- 3x at the cursor, and back. The built-in cursor_zoom gesture keeps a state of its own, so a key can't undo it.
local function zoom()
	hl.config({ cursor = { zoom_factor = hl.get_config("cursor.zoom_factor") > 1 and 1 or 3 } })
end

-- SUPER + two-finger pinch, either way, as SUPER+CTRL+Z does.
-- Hyprland acts on a gesture without taking it from the app, so the plain pinch stays theirs.
hl.gesture({ fingers = 2, mods = "SUPER", direction = "pinch", action = { start = zoom } })

return { point = point, zoom = zoom }
