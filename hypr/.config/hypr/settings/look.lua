local theme = require("settings.theme")

-- Blurs what is behind a panel, while the shell draws panels clear enough to read through.
local panelBlur = hl.layer_rule({
	match = { namespace = "^quickshell-(.*panel|osd-.*)$" },
	blur = true,
	ignore_alpha = 0.7,
	enabled = false,
})

-- Every colour option, the corners, the gaps, the dimming and the panels' blur. The shell's ThemeSync calls it through hyprctl eval when they change.
local function paint(colors)
	local active = { colors = { colors.accent, colors.accentAlt }, angle = 45 }
	hl.config({
		general = {
			col = { active_border = active, inactive_border = colors.inactive },
			gaps_in = colors.gaps,
			gaps_out = 2 * colors.gaps,
		},
		-- The groupbar redraws its tabs only when these border colours are set, so both go in one call.
		group = {
			col = { border_active = active, border_inactive = colors.inactive },
			groupbar = {
				col = { active = colors.accent, inactive = colors.surface },
				text_color = colors.surface,
				text_color_inactive = colors.text,
				gradient_rounding = math.floor(colors.rounding / 2),
			},
		},
		decoration = { rounding = colors.rounding, dim_inactive = colors.dim > 0, dim_strength = colors.dim },
	})
	panelBlur:set_enabled(colors.glass)
end

hl.config({
	general = {
		border_size = theme.layout.border_size,

		-- Drag borders and gaps to resize.
		resize_on_border = true,

		-- Only takes effect on windows carrying the `immediate` rule.
		-- See the tearing section in settings/rules.lua.
		allow_tearing = true,

		snap = {
			enabled = true,
		},
	},

	decoration = {
		blur = {
			size = 4,
			passes = 2,
			noise = 0.02,
			vibrancy = 0.2,
		},

		shadow = {
			range = 20,
			offset = { 0, 4 },
		},

		motion_blur = {
			enabled = true,
		},

		dim_special = 0.6,
	},
})

-- ── Window groups ────────────────────────────────────────────────────
-- Tabs filled with the colours from paint().
hl.config({
	group = {
		groupbar = {
			font_size = 11,
			height = 22,
			gradients = true,
			gradient_round_only_edges = false,
			gaps_in = 4,
			gaps_out = 4,
			indicator_height = 0,
		},
	},
})

paint(theme.colors)

-- ── Layout: dwindle ──────────────────────────────────────────────────
hl.config({
	dwindle = {
		preserve_split = true,
		force_split = 2, -- always split to the right / bottom
	},
})

-- ── Layout: master ───────────────────────────────────────────────────
hl.config({
	master = {
		new_status = "master",
		mfact = 0.6, -- master window takes 60% of the screen
	},
})

-- ── Layout: scrolling ────────────────────────────────────────────────
hl.config({
	scrolling = {
		wrap_swapcol = false, -- a column moved past either end stays there
	},
})

return { paint = paint }
