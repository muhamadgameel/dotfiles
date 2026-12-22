-- The Hyprland that shows the login screen; /usr/local/bin/greeter starts it.

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
-- As in the desktop's settings/monitors.lua.
hl.monitor({ output = "eDP-1", mode = "2560x1600@240", position = "0x0", scale = 4 / 3 })

hl.config({
	input = {
		kb_layout = "us,ara",
		numlock_by_default = true,
		sensitivity = 0.4,
		touchpad = { natural_scroll = true },
	},
	animations = { enabled = false },
	cursor = { sync_gsettings_theme = false },
	misc = {
		background_color = 0x000000,
		disable_hyprland_logo = true,
		disable_splash_rendering = true,
		disable_watchdog_warning = true,
	},
	ecosystem = { no_update_news = true, no_donation_nag = true },
	xwayland = { enabled = false },
})

hl.bind(
	"SUPER + space",
	hl.dsp.exec_cmd("hyprctl switchxkblayout all next"),
	{ description = "Switch keyboard layout" }
)

-- The file tells the script that a login went through. Without it a text login takes over.
hl.on("hyprland.start", function()
	hl.exec_cmd([[qs -p /usr/local/share/greeter && touch "$HOME/logged-in"; hyprctl eval 'hl.dispatch(hl.dsp.exit())']])
end)
