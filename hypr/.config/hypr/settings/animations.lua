-- ── Curves ───────────────────────────────────────────────────────────
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeOutExpo", { type = "bezier", points = { { 0.16, 1 }, { 0.30, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("smooth", { type = "bezier", points = { { 0.05, 0.9 }, { 0.10, 1.05 } } })
hl.curve("easeOutCubic", { type = "bezier", points = { { 0.33, 1 }, { 0.68, 1 } } })

hl.curve("easy", { type = "spring", mass = 1, stiffness = 450, damping = 34 })

-- ── Animation leaves ─────────────────────────────────────────────────
local leaves = {
	{ leaf = "global", speed = 4, bezier = "smooth" },

	-- Windows
	{ leaf = "windows", speed = 4, spring = "easy", style = "popin 80%" },
	{ leaf = "windowsOut", speed = 1.5, bezier = "easeOutQuint", style = "popin 80%" },
	{ leaf = "windowsMove", speed = 3, spring = "easy" },

	-- Fades
	{ leaf = "fade", speed = 2, bezier = "easeOutCubic" },
	{ leaf = "fadeIn", speed = 3, bezier = "easeOutExpo" },
	{ leaf = "fadeOut", speed = 1.5, bezier = "linear" },

	-- Borders
	{ leaf = "border", speed = 2, bezier = "easeOutQuint" },

	-- Workspaces
	{ leaf = "workspaces", speed = 2.5, bezier = "easeOutExpo", style = "slide" },
	{ leaf = "specialWorkspace", speed = 4, bezier = "easeOutExpo", style = "slidevert" },

	-- Layers (bar, launcher, notifications)
	{ leaf = "layers", speed = 3, bezier = "easeOutQuint", style = "fade" },
	{ leaf = "layersIn", speed = 3, bezier = "easeOutExpo", style = "fade" },
	{ leaf = "layersOut", speed = 2, bezier = "linear", style = "fade" },

	-- Night light: the colour change when hyprsunset sets a temperature
	{ leaf = "__internal_fadeCTM", speed = 10, bezier = "linear" },
}

-- "none", "less", which is half as long, without the bounce and the motion blur, or "full". The
-- shell's ThemeSync calls it through hyprctl eval when the setting changes.
local function move(motion)
	hl.config({
		animations = { enabled = motion ~= "none" },
		decoration = { motion_blur = { enabled = motion == "full" } },
	})
	for _, leaf in ipairs(leaves) do
		local less = motion == "less"
		hl.animation({
			leaf = leaf.leaf,
			enabled = true,
			speed = less and leaf.speed / 2 or leaf.speed,
			bezier = less and leaf.spring and "easeOutQuint" or leaf.bezier,
			spring = not less and leaf.spring or nil,
			style = leaf.style,
		})
	end
end

move(require("settings.theme").colors.motion)

return { move = move }
