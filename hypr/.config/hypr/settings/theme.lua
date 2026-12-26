-- ── Colors (Tokyo Night) ─────────────────────────────────────────
-- The shell's hyprland-colors.lua overrides these key by key; a bad file keeps them.
local colors = {
	accent = "rgb(7aa2f7)",
	accentAlt = "rgb(bb9af7)",
	inactive = "rgb(565f89)",
	surface = "rgb(1a1b26)",
	text = "rgb(c0caf5)",
	rounding = 12,
	glass = false, -- whether panels are see-through enough to need a blur
	motion = "full", -- "less" or "none"; animations.lua
}

local ok, generated = pcall(function()
	local state = os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")
	return dofile(state .. "/quickshell/hyprland-colors.lua")
end)
if ok and type(generated) == "table" then
	for key, value in pairs(generated) do
		colors[key] = value
	end
end

return {
	colors = colors,

	-- ── Layout ─────────────────────────────────────────
	layout = {
		border_size = 2,
		pip = { w = 640, h = 360 },
	},

	-- ── Default applications ─────────────────────────────────────────
	apps = {
		terminal = "uwsm-app -- alacritty", -- its own systemd scope, not the compositor's
		fileManager = "thunar",
		browser = "chromium",
		lock = "loginctl lock-session", -- hypridle's lock_cmd then starts hyprlock
	},
}
