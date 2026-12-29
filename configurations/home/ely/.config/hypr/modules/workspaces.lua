------------------------------
-- WINDOWS AND WORKSPACES
------------------------------

-- Fix XWayland dragging issues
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

hl.window_rule({
	name = "float-share-picker",
	match = { class = "hyprland-share-picker" },
	float = true,
	center = true,
})

-- Disable blur for xwayland context menus
hl.window_rule({ match = { class = "^$", title = "^$" }, no_blur = true })

-- Disable blur for every window
-- hl.window_rule({ match = { class = ".*" }, no_blur = true })

hl.layer_rule({
	match = { namespace = "^(notifications|clipboard)$" },
	no_screen_share = true,
})

-- Krita → workspace 4 (opaque & no blur so Hyprland never alters canvas colors)
hl.window_rule({
	name = "krita",
	match = { class = "^(krita|org[.]kde[.]krita)$" },
	workspace = 4,
	opacity = "1.0 override",
	no_blur = true,
})

-- Discord / Vesktop / Telegram / ZapFast / Salinha → workspace 5
hl.window_rule({
	name = "socials",
	-- Salinha's class is "Salinha" (StartupWMClass), so both spellings
	match = { class = "^(vesktop|discord.*|com[.]discord[.].*|org[.]telegram[.]desktop|zapfast|salinha|Salinha)$" },
	workspace = 5,
})

-- Workspace 5: chat apps in the main area, the rest in a side column
-- (layout defined in modules/layouts.lua)
-- Lua layouts are referenced with the "lua:" prefix
hl.workspace_rule({ workspace = "5", layout = "lua:socials" })

-- Music players → scratchpad (special:scratch, toggled in modules/keybinds.lua).
-- Silent: a player starting (autostart, launcher) stays hidden in the
-- scratchpad without taking focus; the bind shows it.
hl.window_rule({
	name = "music",
	-- Spotify's class is "Spotify" or "spotify" depending on X11/Wayland
	match = { class = "^(com[.]github[.]th_ch[.]youtube_music|pear-desktop|[Ss]potify|spotifast|rocks[.]spotifast[.]spotifast)$" },
	workspace = "special:scratch silent",
})

-- Steam → workspace 9
hl.window_rule({
	name = "steam",
	match = {
		class = "^(steam)$",
	},
	workspace = 9,
	idle_inhibit = "fullscreen",
})
hl.window_rule({
	match = { class = "^steam.*" },
	opacity = "1 override 1 override",
})
hl.window_rule({
	match = {
		class = "steam",
		title = "Friends List",
	},
	size = {
		460,
		800,
	},
	float = true,
})
hl.window_rule({
	name = "steam-dialogs",
	match = {
		class = "^steam$",
		title = "^(Steam Settings|Special Offers|Sign in to Steam)$",
	},
	float = true,
	center = true,
})

-- Other game launchers (Epic, Heroic, Lutris, PrismLauncher, PengVIn) → workspace 9
hl.window_rule({
	name = "game-launchers",
	match = {
		class = "^(EpicGamesLauncher|heroic|net[.]lutris[.]Lutris|lutris|org[.]prismlauncher[.]PrismLauncher|pengvin)$",
	},
	workspace = 9,
})

-- Jogos → workspace 10, fullscreen, sem borda
hl.window_rule({
	name = "games",
	match = { class = "^(steam_app_[0-9]+|dota2|cs2|gamescope|bg3|pengvin-title)$" },
	workspace = 10,
	fullscreen = true,
	border_size = 0,
	render_unfocused = true,
	idle_inhibit = "fullscreen",
})

-- Workspace 10: sem gaps/rounding/blur/anim/sombra
hl.window_rule({
	name = "gaming-workspace",
	match = { workspace = "10" },
	border_size = 0,
	rounding = 0,
	opacity = "1.0 override",
	no_blur = true,
	no_anim = true,
	no_shadow = true,
	decorate = false,
	immediate = true,
})

-- Workspace 10: sem gaps
hl.workspace_rule({ workspace = "10", gaps_in = 0, gaps_out = 0 })

-- Dev tools / infra → workspace 6
hl.window_rule({
	name = "dev-tools",
	match = { class = "^(bruno|Docker Desktop|DBeaver)$" },
	workspace = 6,
})

-- Unity / Unreal → workspace 6 (silent so slow startups and child windows do not
-- steal focus while working elsewhere), with compositor effects disabled.
hl.window_rule({
	name = "fix-engines",
	match = { class = "^(Unity|unityhub|UnrealEditor|UnrealEngine|unreal)$" },
	workspace = "6 silent",
	rounding = 0,
	opacity = "1.0 override",
	no_blur = true,
	no_anim = true,
	no_shadow = true,
	decorate = false,
})
-- Keep floating Unreal/Unity popups, menus and tooltips from stealing focus on XWayland
hl.window_rule({
	name = "fix-engines-popups",
	match = {
		class = "^(Unity|UnrealEditor|UnrealEngine|unreal)$",
		float = true,
	},
	no_follow_mouse = true,
	no_initial_focus = true,
})

-- Fix IntelliJ IDEA floating popups stealing focus
hl.window_rule({
	name = "fix-intellij",
	match = {
		class = "^(jetbrains-.*)$",
		float = true,
	},
	no_follow_mouse = true,
	no_initial_focus = true,
})

-- App desktop do Bitwarden
hl.window_rule({
	name = "bitwarden-desktop",
	match = {
		class = "^Bitwarden$",
	},
	no_screen_share = true,
	center = true,
	float = true,
	size = { "(monitor_w*0.55)", "(monitor_h*0.65)" },
})

hl.window_rule({
	name = "moonlight",
	match = {
		class = "^com[.]moonlight_stream[.]Moonlight$",
	},
	workspace = 10,
	fullscreen = true,
	idle_inhibit = "fullscreen",
})

-- Dolphin: float centered over any workspace so quick file lookups do not break tiling.
-- `float = false` limits this to the main window so child dialogs (Properties,
-- Confirm Delete, Rename, etc.), which KDE already opens floating, keep their native size.
hl.window_rule({
	name = "dolphin-float",
	match = {
		class = "^org[.]kde[.]dolphin$",
		float = false,
	},
	float = true,
	center = true,
	size = { "(monitor_w*0.68)", "(monitor_h*0.70)" },
})

-- btop (SUPER+T): float centered over any workspace without disturbing tiling
hl.window_rule({
	name = "btop-float",
	match = {
		class = "^btop-float$",
	},
	float = true,
	center = true,
	size = { "(monitor_w*0.72)", "(monitor_h*0.72)" },
})

-- Picture-in-Picture (top right, below the top bar)
hl.window_rule({
	match = { title = "^(([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture)|([Ii]magem em imagem))(.*)$" },
	float = true,
	pin = true,
	keep_aspect_ratio = true,
	size = { 600, 338 },
	border_size = 0,
	opacity = "1 override 1 override",
	move = { "(monitor_w-window_w-40)", "(monitor_h*0.06)" },
})

-- Google Meet PiP uses "Meet - <code>" without the browser's " - Helium" /
-- " - Google Chrome" / " — Mozilla Firefox" suffix, so matching no spaces
-- after "Meet - " avoids catching full tabbed browser windows on a Meet call.
hl.window_rule({
	match = {
		class = "^(helium|helium-browser|google-chrome|chromium|firefox|librewolf|brave-browser)$",
		title = "^Meet - [^ ]+$",
	},
	float = true,
	pin = true,
	size = { 600, 338 },
	border_size = 0,
	opacity = "1 override 1 override",
	move = {
		"(monitor_w-window_w-40)",
		"(monitor_h-window_h-40)",
	},
})

hl.layer_rule({
	match = { namespace = "^(selection|hyprpicker)$" },
	no_anim = true,
})

-- Floating (centered)
local dialogs = {
	"^(Open File)(.*)$",
	"^(Select a File)(.*)$",
	"^(Open Folder)(.*)$",
	"^(Save As)(.*)$",
	"^(Library)(.*)$",
	"^(File Upload)(.*)$",
	"^(.*)(wants to save)$",
	"^(.*)(wants to open)$",
	"^(Firefox - Choose User Profile)",
}
for _, title in ipairs(dialogs) do
	hl.window_rule({ match = { title = title }, float = true, center = true })
end
hl.window_rule({ match = { class = "xdg-desktop-portal-gtk" }, float = true, center = true })
hl.window_rule({ match = { class = "^(ark|org[.]kde[.]ark)$" }, float = true, center = true })
hl.window_rule({ match = { class = "^kitty$", title = "^Google Drive$" }, float = true, center = true })
hl.window_rule({
	match = { class = "^(pavucontrol|org.pulseaudio.pavucontrol|nm-connection-editor)$" },
	float = true,
	center = true,
	size = { "(monitor_w*0.45)", "(monitor_h*0.45)" },
})

-- Floating
hl.window_rule({ match = { class = ".*plasmawindowed.*" }, float = true })
hl.window_rule({ match = { class = "kcm_.*" }, float = true })
hl.window_rule({ match = { class = ".*bluedevilwizard" }, float = true })
hl.window_rule({ match = { title = ".*Shell conflicts.*" }, float = true })
hl.window_rule({
	match = { class = "org.freedesktop.impl.portal.desktop.kde" },
	float = true,
	center = true,
	size = { "(monitor_w*0.60)", "(monitor_h*0.65)" },
})
hl.window_rule({
	match = { class = "^(Zotero)$" },
	float = true,
	size = { "(monitor_w*0.45)", "(monitor_h*0.45)" },
})

-- Screen sharing
hl.window_rule({
	match = { title = ".*is sharing (a window|your screen).*" },
	float = true,
	pin = true,
	move = { "(monitor_w*.5-window_w*.5)", "(monitor_h-window_h-12)" },
})

-- --- Tearing ---
hl.window_rule({ match = { title = ".*\\.exe" }, immediate = true })
hl.window_rule({ match = { title = ".*[Mm]inecraft.*" }, immediate = true })
hl.window_rule({ match = { class = "^(steam_app).*" }, immediate = true })

-- No shadow for tiled windows
hl.window_rule({ match = { float = false }, no_shadow = true })

hl.workspace_rule({
	workspace = "f[1]",
	gaps_out = 0,
	border_size = 0,
	no_rounding = true,
})
