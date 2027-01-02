// What Settings' search looks through: one entry per setting with its page
// and heading. Kept by hand (pages load lazily, so there's nothing to walk):
// a new SettingsField wants a line, `label` matching the field's exactly.
// `keywords` holds words the label lacks. An entry with no matching field
// just opens the page. `key` is the setting behind a field that hides while
// it does nothing (Settings.unused); search leaves it out then.

.pragma library

var entries = [
    // --- Network -----------------------------------------------------------
    { page: "network", section: "Links", label: "Links",       keywords: "status wifi wi-fi wireless radio power iwd on off ssid connected joined in use" },
    { page: "network", section: "Links", label: "Interface",  keywords: "device wlan adapter" },
    { page: "network", section: "Links", label: "IP address", keywords: "ipv4 dhcp address copy" },
    { page: "network", section: "Links", label: "Gateway",    keywords: "router default route copy" },
    { page: "network", section: "Links", label: "MAC",        keywords: "hardware address copy" },
    { page: "network", section: "Links", label: "Speed",      keywords: "bitrate link rate mbit" },
    { page: "network", section: "Links", label: "Signal",     keywords: "strength dbm rssi" },
    { page: "network", section: "Links", label: "Band",       keywords: "frequency ghz 2.4 5 6 channel" },
    { page: "network", section: "Networks", label: "Networks", keywords: "wifi scan rescan ssid connect join passphrase saved known nearby in range other networks strength forget remove" },
    { page: "network", section: "Networks", label: "Other network…", keywords: "hidden ssid connect join passphrase wifi" },
    { page: "network", section: "Networks", label: "Auto-join",   keywords: "autoconnect automatic connect known network" },

    // --- Bluetooth ---------------------------------------------------------
    { page: "bluetooth", section: "",  label: "Bluetooth",    keywords: "bt radio bluez power on off rfkill adapter name hci interface" },
    { page: "bluetooth", section: "Adapter",  label: "Discoverable", keywords: "visible advertise findable timeout" },
    { page: "bluetooth", section: "Adapter",  label: "Pairable",     keywords: "accept pairing requests" },
    { page: "bluetooth", section: "Your devices", label: "Your devices", keywords: "paired connect disconnect rename remove forget trusted address battery level charge earbuds case left right percent" },
    { page: "bluetooth", section: "Your devices", label: "Reconnect by itself", keywords: "trusted auto connect automatic" },
    { page: "bluetooth", section: "Your devices", label: "Pair a new device…", keywords: "add pair scan discover new" },
    { page: "bluetooth", section: "In range", label: "In range",     keywords: "scan discover pair headphones mouse keyboard nearby unnamed" },

    // --- Power & Idle ------------------------------------------------------
    { page: "power", section: "Power", label: "Balanced",      keywords: "profile power mode performance power saver battery ppd" },
    { page: "power", section: "Power", label: "Power",               keywords: "battery level percent charging health time left stop at resume below limit band" },
    { page: "power", section: "Power", label: "Charging",            keywords: "battery charge mode limit cap bios standard adaptive express custom threshold 80 percent" },
    { page: "power", section: "When idle", label: "Dim the screen",    keywords: "idle brightness timeout hypridle" },
    { page: "power", section: "When idle", label: "Lock",              keywords: "idle hyprlock timeout screen lock" },
    { page: "power", section: "When idle", label: "Turn screens off",  keywords: "idle dpms blank timeout" },
    { page: "power", section: "When idle", label: "Suspend",           keywords: "idle sleep timeout on battery plugged in charger unplugged ac" },
    { page: "power", section: "When idle", label: "Suspend on battery", keywords: "idle sleep timeout charger unplugged" },
    { page: "power", section: "When idle", label: "Hibernate",         keywords: "idle timeout hibernation suspend-then-hibernate disk power off battery" },

    // --- VPN ---------------------------------------------------------------
    { page: "vpn", section: "", label: "VPN", keywords: "proton wireguard tunnel privacy connect" },
    { page: "vpn", section: "What goes through it", label: "Route", keywords: "qbittorrent only everything split full tunnel torrent all traffic dns" },
    { page: "vpn", section: "What goes through it", label: "Kill switch", keywords: "block leak drop firewall nftables", key: "vpnKillSwitch" },
    { page: "vpn", section: "What goes through it", label: "Connect at login", keywords: "auto reconnect startup" },
    { page: "vpn", section: "Servers", label: "Servers", keywords: "import from downloads proton wireguard conf file server add country p2p" },
    { page: "vpn", section: "qBittorrent", label: "Only over the VPN", keywords: "qbittorrent torrent bind interface leak" },
    { page: "vpn", section: "qBittorrent", label: "Forwarded port", keywords: "port forwarding nat-pmp natpmp seed listening" },

    // --- Devices -----------------------------------------------------------
    { page: "devices", section: "Phone", label: "Phone", keywords: "android adb scrcpy mirror screen screenshot usb debugging battery ring send file" },
    { page: "devices", section: "Phone", label: "Pair over Wi-Fi", keywords: "wireless debugging qr code adb pair wifi mirror" },
    { page: "devices", section: "Phone", label: "Phone link", keywords: "kde connect look again discover refresh notifications reply ring find my phone clipboard share send files battery pair unpair" },
    { page: "devices", section: "Headset", label: "Headset", keywords: "headsetcontrol arctis steelseries battery wireless" },
    { page: "devices", section: "Headset", label: "Sidetone", keywords: "headset mic monitoring hear own voice feedback" },
    { page: "devices", section: "Headset", label: "Microphone level", keywords: "headset mic gain volume input" },
    { page: "devices", section: "Headset", label: "Turn off when idle", keywords: "headset auto off inactive time sleep timeout" },
    { page: "devices", section: "Headset", label: "Mute light", keywords: "headset mic mute led brightness" },
    { page: "devices", section: "Headset", label: "Volume limiter", keywords: "headset loudness cap hearing" },
    { page: "devices", section: "Headset", label: "Bluetooth at power-on", keywords: "headset bt bluetooth on start" },
    { page: "devices", section: "Headset", label: "Lights", keywords: "headset leds rgb lighting" },
    { page: "devices", section: "Headset", label: "Voice prompts", keywords: "headset spoken announcements beeps" },
    { page: "devices", section: "Mouse", label: "DPI", keywords: "mouse sensitivity cpi resolution libratbag ratbagd gaming" },
    { page: "devices", section: "Mouse", label: "Polling rate", keywords: "mouse report rate hz frequency libratbag" },
    { page: "devices", section: "Mouse", label: "Buttons", keywords: "mouse remap side buttons back forward middle click disable libratbag" },
    { page: "devices", section: "Wireless", label: "Wireless", keywords: "peripherals mouse keyboard controller battery level low upower receiver" },
    { page: "devices", section: "Drives", label: "Drives", keywords: "usb stick disk sd card mount unmount eject open removable udisks" },
    { page: "devices", section: "USB", label: "USB", keywords: "devices plugged in peripherals webcam camera receiver hub speed vendor product id lsusb" },

    // --- Recording ---------------------------------------------------------
    { page: "recording", section: "Instant replay", label: "Instant replay", keywords: "clip shadowplay game save last minute buffer gpu-screen-recorder" },
    { page: "recording", section: "Instant replay", label: "Replay length",  keywords: "seconds minutes buffer memory ram clip", key: "replaySeconds" },
    { page: "recording", section: "Files", label: "Format",     keywords: "codec av1 h264 h.264 avc size quality compatibility nvenc" },
    { page: "recording", section: "Files", label: "Recordings", keywords: "screen record video folder videos mp4 save location change output" },
    { page: "recording", section: "Files", label: "Replays",    keywords: "clips folder videos game mp4 save location change output" },

    // --- Lock Screen -------------------------------------------------------
    { page: "lockscreen", section: "Background", label: "Background",   keywords: "hyprlock wallpaper screenshot plain image" },
    { page: "lockscreen", section: "Background", label: "Blur",         keywords: "hyprlock blur_passes background" },
    { page: "lockscreen", section: "Background", label: "Dim",          keywords: "hyprlock brightness darken background" },
    { page: "lockscreen", section: "Clock",    label: "Clock",        keywords: "hyprlock time 12 24 hour seconds date" },
    { page: "lockscreen", section: "Clock",    label: "Clock size",   keywords: "hyprlock clock big small huge font" },
    { page: "lockscreen", section: "Clock",    label: "Clock place",  keywords: "hyprlock clock position centre top corner" },
    { page: "lockscreen", section: "Clock",    label: "Under the clock", keywords: "hyprlock date media music notifications battery info line" },
    { page: "lockscreen", section: "Background", label: "Lock now",     keywords: "hyprlock preview test" },
    { page: "lockscreen", section: "Unlocking", label: "Grace period", keywords: "hyprlock grace delay password unlock idle" },
    { page: "lockscreen", section: "Fingerprint", label: "Unlock with a fingerprint", keywords: "hyprlock fprintd finger reader sensor biometric" },
    { page: "lockscreen", section: "Fingerprint", label: "Fingers", keywords: "fprintd enroll add remove delete finger thumb index hand" },
    { page: "power", section: "Lid",  label: "When the lid closes", keywords: "lid laptop close suspend sleep screen off lid.sh delay after minutes" },
    { page: "power", section: "Lid",  label: "Lock right away", keywords: "lid close lock immediately" },
    { page: "power", section: "Lid",  label: "Hibernate when shut", keywords: "lid hibernate hibernation suspend-then-hibernate disk power off battery hour" },

    { page: "notifications", section: "Popups", label: "Group by app",          keywords: "stack collapse same app count" },

    // --- Appearance: the changes bar, then each tab (the section) ---------
    { page: "appearance", section: "Changes", label: "Save as default", keywords: "save baseline set default" },
    { page: "appearance", section: "Changes", label: "Reset", keywords: "revert reset to default" },
    { page: "appearance", section: "Changes", label: "Undo all", keywords: "changed modified customised customized differences undo revert" },
    { page: "appearance", section: "Changes", label: "Factory reset", keywords: "stock wipe" },

    { page: "appearance", section: "Colour", label: "Look", keywords: "theme colours colors palette preset arch nord dracula tokyo night catppuccin mocha one dark kanagawa singularity" },
    { page: "appearance", section: "Colour", label: "Palette", keywords: "colour color grayscale wallpaper ramp roles base surface border text custom hex" },
    { page: "appearance", section: "Colour", label: "Shade", keywords: "light dark mode theme variant" },
    { page: "appearance", section: "Colour", label: "Intensity", keywords: "colour color saturation muted neutral subtle balanced vivid expressive", key: "colourScheme" },
    { page: "appearance", section: "Colour", label: "Palette roles", keywords: "colour color ramp roles base bar panel surface overlay border muted subtext text bright custom hex", key: "paletteBase" },
    { page: "appearance", section: "Colour", label: "Accent", keywords: "colour color highlight hue", key: "accent" },
    { page: "appearance", section: "Colour", label: "Hue", keywords: "accent colour color picker wheel", key: "accent" },
    { page: "appearance", section: "Colour", label: "Lightness", keywords: "accent colour color picker light dark", key: "accent" },
    { page: "appearance", section: "Colour", label: "Custom accent", keywords: "colour color hex rgb highlight", key: "accent" },
    { page: "appearance", section: "Colour", label: "Level colour", keywords: "meters levels volume brightness battery fill green second accent" },
    { page: "appearance", section: "Colour", label: "Good", keywords: "status good alert green charging success colour color" },
    { page: "appearance", section: "Colour", label: "Alert", keywords: "status red critical error warning colour color" },
    { page: "appearance", section: "Shape", label: "Border width", keywords: "window border thickness hyprland px" },
    { page: "appearance", section: "Shape", label: "Focused border", keywords: "window active border colour color accent", key: "windowBorderFocused" },
    { page: "appearance", section: "Shape", label: "Unfocused border", keywords: "window inactive border colour color none", key: "windowBorderUnfocused" },
    { page: "appearance", section: "Shape", label: "Focused colour", keywords: "window active border custom hex", key: "windowBorderFocusedHex" },
    { page: "appearance", section: "Shape", label: "Unfocused colour", keywords: "window inactive border custom hex", key: "windowBorderUnfocusedHex" },
    { page: "appearance", section: "Desktop", label: "New wallpaper", keywords: "current background image previous next wallpaper shuffle random login rotate slideshow interval timer" },
    { page: "appearance", section: "Desktop", label: "Series", keywords: "wallpaper series set collection group slideshow water lilies sea sunsets countryside snow fog cities" },
    { page: "appearance", section: "Desktop", label: "Folder", keywords: "wallpaper folder directory images open add" },
    { page: "appearance", section: "Desktop", label: "Fit", keywords: "wallpaper fill fit centre center tile scale swaybg" },

    { page: "appearance", section: "Shape", label: "Style", keywords: "theme frames macos mac apple dock menu bar windows 10 win10 taskbar start menu channel double line solid blocks glass ubuntu gnome yaru dock side left right terminal tui text mode monospace console ruled rail typeset booktabs islands capsule bevel lined modules square raised recessed order" },
    { page: "appearance", section: "Shape", label: "Roundness", keywords: "rounding corners radius panels windows hyprland bar chips", key: "radius" },
    { page: "appearance", section: "Bar", label: "Bar chips", keywords: "modules frame outline outlined bare strip grouped border chip" },
    { page: "appearance", section: "Shape", label: "Finish", keywords: "style options touches tint glow lit inner stroke taskbar heavy blur" },
    { page: "appearance", section: "Shape", label: "Plain", keywords: "flat classic bare text bar no frames shadows simple" },
    { page: "appearance", section: "Shape", label: "Shadows", keywords: "drop shadow depth hard soft finish windows", key: "shadows" },
    { page: "appearance", section: "Shape", label: "Shaded grounds", keywords: "gradient shading bar panels finish", key: "gradient" },
    { page: "appearance", section: "Shape", label: "Heavy lines", keywords: "stroke width border thickness outline finish", key: "heavyLines" },
    { page: "appearance", section: "Shape", label: "Density", keywords: "spacing padding compact roomy normal custom preset" },
    { page: "appearance", section: "Shape", label: "Spacing", keywords: "density gaps padding compact roomy percent" },
    { page: "appearance", section: "Shape", label: "Row height", keywords: "density rows lists fields compact roomy" },
    { page: "appearance", section: "Shape", label: "Window gaps", keywords: "gaps_in between windows hyprland tiling" },
    { page: "appearance", section: "Shape", label: "Edge gaps", keywords: "screen edges gaps_out hyprland bar gap floating islands margin inset windows" },
    { page: "appearance", section: "Shape", label: "See-through", keywords: "opacity transparency translucent glass bar panels terminal thunar" },
    { page: "appearance", section: "Shape", label: "Focused opacity", keywords: "active_opacity transparency" },
    { page: "appearance", section: "Shape", label: "Unfocused opacity", keywords: "inactive_opacity transparency" },
    { page: "appearance", section: "Shape", label: "Dim unfocused", keywords: "dim_inactive" },
    { page: "appearance", section: "Shape", label: "Dim strength", keywords: "dim_strength unfocused darken" },
    { page: "appearance", section: "Shape", label: "Blur", keywords: "hyprland decoration" },
    { page: "appearance", section: "Shape", label: "Blur size", keywords: "hyprland blur radius" },
    { page: "appearance", section: "Shape", label: "Blur passes", keywords: "hyprland blur quality" },
    { page: "appearance", section: "Shape", label: "Window corners", keywords: "rounding radius windows hyprland match" },
    { page: "appearance", section: "Shape", label: "Window rounding", keywords: "radius corners px own", key: "windowRadius" },
    { page: "appearance", section: "Shape", label: "Window shadow", keywords: "drop shadow windows hyprland size small large" },
    { page: "appearance", section: "Shape", label: "Tab bar", keywords: "grouped windows tabs groupbar accent" },

    { page: "appearance", section: "Type", label: "Font", keywords: "typeface family monospace shell bar" },
    { page: "appearance", section: "Type", label: "Font size", keywords: "text scale px" },
    { page: "appearance", section: "Type", label: "Mark", keywords: "heading prefix slash // colons guillemet prompt terminal branch arrow bullet symbol accent bar brackets rule tab filled tag pill colour color accent grey" },
    { page: "appearance", section: "Type", label: "Case", keywords: "headings titles caps capital uppercase title case" },
    { page: "appearance", section: "Type", label: "Heading rule", keywords: "titles line divider", key: "headingRule" },
    { page: "appearance", section: "Type", label: "Heading size", keywords: "headings titles larger smaller font" },
    { page: "appearance", section: "Type", label: "System font", keywords: "typeface family gtk qt apps interface ui" },
    { page: "appearance", section: "Type", label: "Icons", keywords: "icon theme kora apps gtk qt" },
    { page: "appearance", section: "Type", label: "Shell icons", keywords: "icon theme restart shell bar quickshell" },
    { page: "appearance", section: "Type", label: "Cursor", keywords: "pointer mouse theme bibata size px big" },

    { page: "appearance", section: "Bar", label: "Position", keywords: "bar top bottom edge" },
    { page: "appearance", section: "Bar", label: "Dock position", keywords: "dock side left right bottom edge ubuntu glass move", key: "dockPosition" },
    { page: "appearance", section: "Bar", label: "Bar shape", keywords: "bar layout full width floating islands", key: "barStyle" },
    { page: "appearance", section: "Bar", label: "Layout", keywords: "style module order arrangement dock auto-hide menu bar taskbar top bar panel mode status clock pill rounded corners" },
    { page: "appearance", section: "Bar", label: "Height", keywords: "bar height size tall thin px" },
    { page: "appearance", section: "Bar", label: "Separators", keywords: "divider between modules dots lines double stacked capped" },
    { page: "appearance", section: "Bar", label: "Icon size", keywords: "bar glyphs icons size px" },
    { page: "appearance", section: "Bar", label: "Module padding", keywords: "bar chips modules padding room px" },
    { page: "appearance", section: "Bar", label: "Centre anchor", keywords: "pin middle centre clock bar widgets", key: "centreAnchor" },
    { page: "appearance", section: "Bar", label: "Workspaces", keywords: "indicator dots", key: "workspaceStyle" },
    { page: "appearance", section: "Bar", label: "Workspace names", keywords: "label rename workspaces web code chat", key: "workspaceNames" },
    { page: "appearance", section: "Bar", label: "Open windows", keywords: "taskbar tasks apps icons glide lift inset segmented pages fade block accent count tint liquid blob", key: "windowStyle" },
    { page: "appearance", section: "Bar", label: "Window icon size", keywords: "taskbar tasks apps icons bigger smaller size px", key: "windowIconSize" },
    { page: "appearance", section: "Bar", label: "Window icon padding", keywords: "taskbar tasks apps icons spacing compact gap room px", key: "windowIconPadding" },
    { page: "appearance", section: "Bar", label: "Windows shown", keywords: "taskbar workspace all scope", key: "windowScope" },
    { page: "appearance", section: "Bar", label: "App icons", keywords: "tint monochrome grey gray colour color accent tray", key: "iconTint" },
    { page: "appearance", section: "Bar", label: "Clock", keywords: "time date", key: "clockStyle" },
    { page: "appearance", section: "Bar", label: "Clock format", keywords: "custom time date format pattern qt", key: "clockFormat" },
    { page: "appearance", section: "Bar", label: "Control Centre icon", keywords: "button logo glyph arch menu home star cog dashboard" },
    { page: "appearance", section: "Bar", label: "Clock island", keywords: "notch toast", key: "clockIsland" },
    { page: "appearance", section: "Bar", label: "Music visualizer", keywords: "spectrum bars cava music media module off", key: "vizShown" },
    { page: "appearance", section: "Bar", label: "Music title", keywords: "track song artist media module text", key: "musicTitle" },
    { page: "appearance", section: "Bar", label: "Visualizer", keywords: "audio spectrum music bars cava", key: "vizStyle" },
    { page: "appearance", section: "Bar", label: "Level numbers", keywords: "volume brightness battery percent number text gauge fill", key: "levelNumbers" },
    { page: "appearance", section: "Bar", label: "Tray drawer", keywords: "system tray hide collapse chevron pin icons", key: "trayDrawer" },
    { page: "appearance", section: "Bar", label: "Hidden tray icons", keywords: "system tray hide remove unhide show app icons", key: "trayHidden" },
    { page: "appearance", section: "Bar", label: "Visualizer bars", keywords: "audio spectrum bands count cava", key: "vizBars" },
    { page: "appearance", section: "Bar", label: "Hide when silent", keywords: "visualizer music chip paused player", key: "vizHideSilent" },

    { page: "appearance", section: "Panels", label: "Notification popups", keywords: "notifications cards compact banner style" },
    { page: "appearance", section: "Panels", label: "Level popup", keywords: "osd volume brightness popup toast edge number", key: "levelStyle" },
    { page: "appearance", section: "Panels", label: "Flyout width", keywords: "flyouts menus wider narrower width percent" },
    { page: "appearance", section: "Panels", label: "Overlay dimming", keywords: "scrim dark backdrop", key: "scrim" },
    { page: "appearance", section: "Panels", label: "Launcher layout", keywords: "launcher apps grid list preview prompt fzf spotlight home start menu drawer bar mosaic tiles pinned activities gnome overview" },
    { page: "appearance", section: "Panels", label: "Launcher position", keywords: "launcher centre top fullscreen dim", key: "launcherPosition" },
    { page: "appearance", section: "Panels", label: "Launcher details", keywords: "launcher description comment hints keys" },
    { page: "appearance", section: "Panels", label: "Rows shown", keywords: "launcher results rows count height", key: "launcherRows" },
    { page: "appearance", section: "Panels", label: "Open launcher", keywords: "try test preview launcher" },
    { page: "appearance", section: "Panels", label: "Overview", keywords: "try test preview workspace overview" },
    { page: "appearance", section: "Panels", label: "Power menu", keywords: "try test preview shutdown" },
    { page: "appearance", section: "Panels", label: "Window switcher", keywords: "alt tab switcher previews thumbnails icons titles" },
    { page: "appearance", section: "Panels", label: "Switcher blur", keywords: "alt tab background backdrop frosted blur dim" },
    { page: "appearance", section: "Panels", label: "Switcher windows", keywords: "alt tab switcher all workspaces every workspace current scope" },
    { page: "appearance", section: "Panels", label: "Workspace overview", keywords: "super w overview grid row strip spread expose mission control previews" },
    { page: "appearance", section: "Panels", label: "Power menu", keywords: "power menu shutdown reboot logout tiles list fullscreen" },
    { page: "appearance", section: "Panels", label: "Backdrop", keywords: "super w overview alt tab switcher launcher power menu background dim solid clear" },
    { page: "appearance", section: "Desktop", label: "Clock", keywords: "desktop widgets clock time date week wallpaper" },
    { page: "appearance", section: "Desktop", label: "Weather", keywords: "desktop widgets weather forecast temperature wallpaper" },
    { page: "appearance", section: "Desktop", label: "Now playing", keywords: "desktop widgets music media player spotify wallpaper" },
    { page: "appearance", section: "Desktop", label: "System", keywords: "desktop widgets stats cpu gpu ram memory temperature disk storage monitor wallpaper" },
    { page: "appearance", section: "Desktop", label: "System info", keywords: "desktop widgets fastfetch neofetch distro kernel uptime host ip packages cpu gpu hardware" },
    { page: "appearance", section: "Desktop", label: "Sidebar", keywords: "desktop conky system monitor column right edge cpu gpu memory disks network processes fans battery" },
    { page: "appearance", section: "Desktop", label: "Sidebar style", keywords: "desktop conky sidebar edge attached floating card rounded" },
    { page: "appearance", section: "Desktop", label: "Placement", keywords: "desktop widgets edit move drag place position size small medium large right-click menu sticky notes" },

    { page: "appearance", section: "Motion", label: "Animations", keywords: "motion transitions speed" },
    { page: "appearance", section: "Motion", label: "Window speed", keywords: "animation speed windows open close hyprland timeline track", key: "animWindows" },
    { page: "appearance", section: "Motion", label: "Workspace speed", keywords: "animation speed workspaces switch scratchpad", key: "animWorkspaces" },
    { page: "appearance", section: "Motion", label: "Shell speed", keywords: "animation speed flyouts shell hover flyouts open drop fade scale menu popup", key: "animShell" },
    { page: "appearance", section: "Motion", label: "Window animation", keywords: "hyprland open close popin slide fade", key: "windowAnim" },

    // --- Window Rules ------------------------------------------------------
    { page: "windowrules", section: "Apps", label: "Apps",              keywords: "app class rules remembered sizes list" },
    { page: "windowrules", section: "Apps", label: "Add a rule…",       keywords: "app class pick running open now new" },
    { page: "windowrules", section: "Apps", label: "Name",              keywords: "alias rename label title" },
    { page: "windowrules", section: "Apps", label: "Opens",             keywords: "as left float tiled fullscreen fills maximise maximize on top pin always above" },
    { page: "windowrules", section: "Apps", label: "First time",        keywords: "own size filled fills default new" },
    { page: "windowrules", section: "Apps", label: "Last left",         keywords: "remembered size forget memory restore" },
    { page: "windowrules", section: "Apps", label: "Size",              keywords: "natural window dimensions custom percent pixels" },
    { page: "windowrules", section: "Apps", label: "Workspace",         keywords: "where it opens" },
    { page: "windowrules", section: "Popups and dialogs", label: "Block their window", keywords: "came from popup dialog modal block lock parent" },
    { page: "windowrules", section: "Popups and dialogs", label: "Open over it", keywords: "their window popup dialog centre center parent owner" },
    { page: "windowrules", section: "Popups and dialogs", label: "Remember sizes", keywords: "their popup dialog size memory" },
    { page: "windowrules", section: "Workspace layouts", label: "Workspace layouts", keywords: "dwindle monocle tiling pinned" },

    // --- Display -----------------------------------------------------------
    { page: "display", section: "",  label: "Arrangement",  keywords: "monitor position extend duplicate mirror drag order left right above below layout" },
    { page: "display", section: "",  label: "Primary",      keywords: "monitor main workspace 1" },
    { page: "display", section: "",  label: "Workspaces",   keywords: "monitor reset external workspace 1 2 dock" },
    { page: "display", section: "",  label: "Vibrance",     keywords: "digital vibrance saturation colour color vivid nvidia greyscale grayscale shader" },
    { page: "display", section: "",  label: "Variable refresh", keywords: "vrr gsync g-sync freesync adaptive sync tearing stutter games fullscreen" },
    { page: "display", section: "",  label: "Resolution",   keywords: "monitor native mode pixels" },
    { page: "display", section: "",  label: "Refresh rate", keywords: "monitor hz mode" },
    { page: "display", section: "",  label: "Scale",        keywords: "monitor hidpi fractional zoom size" },
    { page: "display", section: "",  label: "Rotation",     keywords: "monitor rotate transform portrait" },

    // --- Notifications -----------------------------------------------------
    { page: "notifications", section: "", label: "Status",                      keywords: "dnd do not disturb silence mute" },
    { page: "notifications", section: "Status", label: "Do Not Disturb",        keywords: "dnd silence mute popups hold" },
    { page: "notifications", section: "Status", label: "History",               keywords: "clear all dismiss open panel centre center list" },
    { page: "notifications", section: "", label: "Apps",                        keywords: "per-app silent silence mute app popups" },
    { page: "notifications", section: "Status", label: "Quiet hours",     keywords: "schedule dnd do not disturb night automatic time" },
    { page: "notifications", section: "Status", label: "Starts",          keywords: "quiet hours schedule dnd from begin time" },
    { page: "notifications", section: "Status", label: "Ends",            keywords: "quiet hours schedule dnd until finish time" },
    { page: "notifications", section: "Popups", label: "Notification popups", keywords: "cards compact banner style look" },
    { page: "notifications", section: "Popups", label: "Popup width",          keywords: "wider narrower width px size" },
    { page: "notifications", section: "Popups", label: "Position",              keywords: "corner where popups appear" },
    { page: "notifications", section: "Popups", label: "Normal",  keywords: "how long timeout duration" },
    { page: "notifications", section: "Popups", label: "Low priority", keywords: "low priority how long timeout duration" },
    { page: "notifications", section: "Popups", label: "Critical", keywords: "how long timeout duration urgent" },

    // --- Audio -------------------------------------------------------------
    { page: "audio", section: "Output", label: "Volume",    keywords: "level loudness mute silence speakers microphone mic off" },
    { page: "audio", section: "Output", label: "Output",    keywords: "default sink speakers headphones hdmi displayport device" },
    { page: "audio", section: "Input",  label: "Input",     keywords: "default source microphone mic device" },
    { page: "audio", section: "Channels", label: "Channels", keywords: "game chat media virtual sinks sonar outputs mix" },
    { page: "audio", section: "Channels", label: "ChatMix",  keywords: "dial balance game chat headset steelseries arctis sonar" },
    // the bands' labels come from Channels.eq; this names their heading
    { page: "audio", section: "", label: "Equalizer", keywords: "eq bass treble mids footsteps voice clarity game chat media tone sound" },
    // the mixer's rows have no fixed label; these name their heading
    { page: "audio", section: "", label: "Playing",   keywords: "mixer per app volume application stream" },
    { page: "audio", section: "", label: "Recording", keywords: "mixer capture app stream microphone" },

    // --- Startup -----------------------------------------------------------
    { page: "autostart", section: "When the PC starts", label: "Start", keywords: "boot default os operating system windows linux arch dual systemd-boot bootloader grub entry" },
    { page: "autostart", section: "When the PC starts", label: "Kernel", keywords: "kernel linux cachyos stock lts zen boot default switch performance" },
    { page: "autostart", section: "When the PC starts", label: "Restart into", keywords: "reboot restart windows bios uefi firmware setup once boot" },
    { page: "autostart", section: "When the PC starts", label: "Sign in at boot", keywords: "autologin auto login password greeter ly boot skip sign in" },
    { page: "autostart", section: "At login", label: "At login",     keywords: "autostart startup login run launch desktop entry" },
    { page: "autostart", section: "At login", label: "Add an app…",  keywords: "autostart add app application start login" },
    { page: "autostart", section: "At login", label: "From packages", keywords: "xdg autostart system installed entry keyring" },

    // --- File Types --------------------------------------------------------
    { page: "filetypes", section: "Common", label: "Web browser",  keywords: "default http https url link mimeapps" },
    { page: "filetypes", section: "Common", label: "File manager", keywords: "default folder directory mimeapps" },
    { page: "filetypes", section: "Common", label: "Text",         keywords: "default editor plain markdown mimeapps" },
    { page: "filetypes", section: "Common", label: "PDF",          keywords: "default viewer mimeapps" },
    { page: "filetypes", section: "Common", label: "Images",       keywords: "default viewer png jpeg mimeapps" },
    { page: "filetypes", section: "Common", label: "Video",        keywords: "default player mp4 mkv mimeapps" },
    { page: "filetypes", section: "Common", label: "Audio",        keywords: "default player mp3 flac mimeapps" },
    { page: "filetypes", section: "Common", label: "Archives",     keywords: "default zip tar mimeapps" },
    { page: "filetypes", section: "Common", label: "Email links",  keywords: "default mailto mimeapps" },

    // --- Terminal ----------------------------------------------------------
    { page: "shell", section: "Terminal", label: "Terminal", keywords: "alacritty ghostty default emulator app" },
    { page: "shell", section: "Terminal", label: "Font size",  keywords: "terminal alacritty ghostty points" },
    { page: "shell", section: "Terminal", label: "Cursor",     keywords: "terminal alacritty ghostty block beam underline shape" },
    { page: "shell", section: "Terminal", label: "Blink",      keywords: "terminal cursor blinking steady" },
    { page: "shell", section: "Fastfetch", label: "Logo", keywords: "fastfetch neofetch ascii art picture banner black hole galaxy pulsar lorenz contours map cherenkov ring neutrino terminal" },
    { page: "shell", section: "Bash aliases", label: "Bash aliases", keywords: "bashrc bash_aliases shortcut command" },
    { page: "shell", section: "Bash aliases", label: "Add an alias…", keywords: "bashrc bash_aliases new shortcut command" },

    // --- Date & Time -------------------------------------------------------
    { page: "datetime", section: "", label: "Network time", keywords: "ntp set automatically sync timesyncd synchronise clock" },
    { page: "datetime", section: "Time zone", label: "Time zone",    keywords: "timezone tz city country region location clock current time utc offset timedatectl" },
    { page: "datetime", section: "Clock and calendar", label: "Hour format", keywords: "12 24 hour am pm clock" },
    { page: "datetime", section: "Clock and calendar", label: "First day of the week", keywords: "calendar monday sunday saturday week start" },

    // --- Software Update ---------------------------------------------------
    { page: "updates", section: "Status",   label: "Status",            keywords: "update now check now last checked last upgrade pacman log syu upgraded" },
    { page: "updates", section: "Status", label: "Repository",     keywords: "singularity git pull commits behind dotfiles clone self update update.sh link.sh new packages" },
    { page: "updates", section: "Status", label: "Check for updates", keywords: "update interval how often pacman checkupdates schedule next check" },
    { page: "updates", section: "Status", label: "Include the AUR",   keywords: "aur yay packages" },
    { page: "updates", section: "Packages", label: "Packages",          keywords: "pending updates available upgrade now yay versions" },
    { page: "updates", section: "Packages", label: "Ignored",           keywords: "ignorepkg hold skip held back ignore a package" },
    { page: "updates", section: "Packages", label: "Remove",            keywords: "uninstall remove a package delete pacman aur yay installed programs apps" },
    { page: "updates", section: "Upkeep",   label: "Orphaned packages", keywords: "orphans unused dependencies pacman maintenance" },
    { page: "updates", section: "Upkeep",   label: "Reclaimable space", keywords: "cache clean up disk space paccache maintenance" },

    // --- Input -------------------------------------------------------------
    { page: "input", section: "Keyboard", label: "Keyboard",          keywords: "layout xkb language us de variant colemak dvorak add a layout" },
    { page: "input", section: "Keyboard", label: "Switch layouts with", keywords: "xkb grp toggle alt shift super space" },
    { page: "input", section: "Keyboard", label: "Caps Lock key",     keywords: "xkb options caps escape ctrl remap" },
    { page: "input", section: "Keyboard", label: "Compose key",       keywords: "xkb accents dead keys alt" },
    { page: "input", section: "Keyboard", label: "Other XKB options", keywords: "xkb options kb_options" },
    { page: "input", section: "Keyboard", label: "Repeat delay",      keywords: "key held repeat" },
    { page: "input", section: "Keyboard", label: "Repeat rate",       keywords: "key held repeat" },
    { page: "input", section: "Keyboard", label: "Try it",            keywords: "key repeat test" },
    { page: "input", section: "Keyboard", label: "Num Lock on at login", keywords: "numlock numpad" },
    { page: "input", section: "Mouse", label: "Pointer speed",        keywords: "sensitivity mouse speed" },
    { page: "input", section: "Mouse", label: "Acceleration",         keywords: "accel flat adaptive pointer" },
    { page: "input", section: "Mouse", label: "Focus follows mouse",  keywords: "sloppy focus hover click" },
    { page: "input", section: "Mouse", label: "Left-handed",          keywords: "buttons swap" },
    { page: "input", section: "Touchpad", label: "Tap to click",      keywords: "trackpad" },
    { page: "input", section: "Touchpad", label: "Click by finger count", keywords: "trackpad right middle" },
    { page: "input", section: "Touchpad", label: "Drag lock",         keywords: "trackpad" },
    { page: "input", section: "Touchpad", label: "Middle-click emulation", keywords: "trackpad paste" },
    { page: "input", section: "Touchpad", label: "Scroll speed",      keywords: "trackpad two finger scroll factor" },
    { page: "input", section: "Touchpad", label: "Natural scrolling", keywords: "trackpad reverse invert" },
    { page: "input", section: "Touchpad", label: "Disable while typing", keywords: "trackpad dwt palm" },

    // --- Keybinds ----------------------------------------------------------
    { page: "keybinds", section: "", label: "Keybinds", keywords: "shortcuts keys bindings super hotkey presets" },
]

// every entry with its page's name folded in, plus one per page; `pages` is
// the Settings window's own list
function build(pages, capabilities, unused) {
    var byId = {}
    var out = []
    for (var i = 0; i < pages.length; i++) {
        var pg = pages[i]
        byId[pg.id] = { page: pg }
        out.push({
            page: pg.id,
            pageLabel: pg.label,
            icon: pg.icon,
            section: "",
            heading: "",
            label: pg.label,
            isPage: true,
            haystack: (pg.label + " " + (pg.blurb || "")).toLowerCase(),
        })
    }
    for (var j = 0; j < entries.length; j++) {
        var e = entries[j], p = byId[e.page]
        if (!p || (e.key && unused && unused[e.key])) continue
        var required = e.section === "Lid" ? "lid"
            : e.section === "Touchpad" ? "touchpad"
            : e.section === "Fingerprint" ? "fingerprint"
            : e.page === "power" && e.label === "Charging" ? "charging"
            : e.page === "power" && e.label === "Dim the screen" ? "backlight"
            : e.page === "power" && e.label === "Suspend on battery" ? "battery" : ""
        if (required && !(capabilities && capabilities[required])) continue
        out.push({
            page: e.page,
            pageLabel: p.page.label,
            icon: p.page.icon,
            section: e.section,
            heading: headingOf(e.page, e.section, e.label),
            label: e.label,
            isPage: false,
            haystack: (e.label + " " + e.section + " " + p.page.label + " " + (e.keywords || "")).toLowerCase(),
        })
    }
    return out
}

// Appearance's headings, by tab: what a tab's setting sits under, for the
// path a search hit shows (Page › Tab › Section). A tab with one section
// (Colour, Motion's Speed) needs none.
var appearanceHeadings = {
    Shape: { "Style": ["Style", "Roundness", "Finish", "Plain", "Shadows", "Shaded grounds", "Heavy lines"],
             "Space": ["Density", "Spacing", "Row height", "Window gaps", "Edge gaps"],
             "Glass": ["See-through", "Focused opacity", "Unfocused opacity", "Dim unfocused", "Dim strength", "Blur", "Blur size", "Blur passes"],
             "Window borders": ["Border width", "Focused border", "Unfocused border", "Focused colour", "Unfocused colour"],
             "Windows": ["Window corners", "Window rounding", "Window shadow", "Tab bar"] },
    Type: { "Shell font": ["Font", "Font size"],
            "Headings": ["Mark", "Case", "Heading rule", "Heading size"],
            "Apps": ["System font", "Icons", "Cursor"] },
    Bar: { "Bar": ["Position", "Dock position", "Bar shape", "Bar chips", "Layout", "Height", "Icon size", "Module padding", "Level numbers", "App icons", "Separators", "Centre anchor"],
           "Workspaces": ["Workspaces", "Workspace names"],
           "Open windows": ["Open windows", "Window icon size", "Window icon padding", "Windows shown"],
           "Clock": ["Clock", "Clock format", "Clock island"],
           "Control Centre": ["Control Centre icon"],
           "Music": ["Music visualizer", "Music title", "Visualizer", "Visualizer bars", "Hide when silent"],
           "Tray": ["Tray drawer", "Hidden tray icons"] },
    Panels: { "Popups": ["Notification popups", "Level popup", "Flyout width"],
              "Launcher": ["Launcher layout", "Launcher position", "Launcher details", "Rows shown"],
              "Overlays": ["Window switcher", "Switcher blur", "Switcher windows", "Workspace overview", "Power menu", "Backdrop", "Overlay dimming"] },
    Desktop: { "Wallpaper": ["Series", "New wallpaper", "Folder", "Fit"],
               "Desktop widgets": ["Clock", "Weather", "Now playing", "System", "System info", "Sidebar", "Sidebar style", "Placement"] },
    Motion: { "Animations": ["Window speed", "Workspace speed", "Shell speed", "Window animation"] }
}

// the heading an Appearance setting sits under ("" when its tab has one)
function headingOf(page, section, label) {
    if (page !== "appearance" || !appearanceHeadings[section]) return ""
    var groups = appearanceHeadings[section]
    for (var h in groups)
        if (groups[h].indexOf(label) >= 0) return h
    return ""
}

// where a hit lives, for the line under its name: Page › Section (› Heading)
function path(entry) {
    if (entry.isPage) return "Section"
    var parts = [entry.pageLabel]
    if (entry.section !== "") parts.push(entry.section)
    if (entry.heading !== "") parts.push(entry.heading)
    return parts.join(" › ")
}

// every query word must appear; ranked by the best score against the label
function score(entry, words) {
    var label = entry.label.toLowerCase()
    var best = 0
    for (var i = 0; i < words.length; i++) {
        var w = words[i]
        if (entry.haystack.indexOf(w) < 0) return 0
        var at = label.indexOf(w)
        var here = at === 0 ? 4
            : at > 0 && label.charAt(at - 1) === " " ? 3
            : at > 0 ? 2
            : 1
        if (here > best) best = here
    }
    return best
}

function search(index, query, limit) {
    var words = query.toLowerCase().split(/\s+/).filter(w => w !== "")
    if (words.length === 0) return []
    var hits = []
    for (var i = 0; i < index.length; i++) {
        var s = score(index[i], words)
        // the original order breaks ties, so a page's settings stay in the
        // order they appear on it
        if (s > 0) hits.push({ entry: index[i], score: s, at: i })
    }
    hits.sort((a, b) => b.score - a.score || a.at - b.at)
    return hits.slice(0, limit || 12).map(h => h.entry)
}
