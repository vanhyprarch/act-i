-- Act I — Hyprland configuration (Hyprland 0.57, Lua config)
-- Hyprland hosts the Quickshell menu and the Flatpak apps (YouTube, apps added
-- from Flathub). Kodi and Moonlight run outside it, directly on KMS (Moonlight on
-- NVIDIA: a fullscreen window in here, see the act1-moonlight window rule).
-- Kodi runs outside Hyprland, directly on KMS/GBM (see act1-session).

---- MONITOR ----
-- The TV (connector found by act1-hw: HDMI-A-1 on the T8 Plus, any HDMI/DP
-- elsewhere). Mode and scale from Settings → Device Settings → Video (written by
-- act1-video before Hyprland starts: the UI always 1920x1080 logical). Without
-- it: 4K TV 4K60 scaled 2x, other TVs their preferred mode. 10-bit output so HDR
-- has headroom; SDR colour management for the menu.
local function hw()
    local t = {}
    local ok, p = pcall(io.popen, os.getenv("HOME") .. "/act1/bin/act1-hw")
    if ok and p then
        for line in p:lines() do
            local k, v = line:match("^([%u_%d]+)=(.*)$")
            if k then t[k] = v end
        end
        p:close()
    end
    return t
end
local function menu_mode()
    local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "") .. "/act1/menu-mode")
    if not f then return nil end
    local mode, scale = (f:read("*l") or ""):match("^(%S+)%s+(%S+)$")
    f:close()
    return mode, tonumber(scale)
end
local HW = hw()
local tv_4k = HW.TV_4K == "1"
local mm, ms = menu_mode()
hl.monitor({
    output   = HW.CONNECTOR or "",
    mode     = mm or (tv_4k and "3840x2160@60" or "preferred"),
    position = "0x0",
    scale    = ms or (tv_4k and 2 or 1),
    bitdepth = 10,
    cm       = "srgb",
})
-- Any other output: sensible defaults.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

---- AUTOSTART ----
hl.on("hyprland.start", function()
    hl.exec_cmd("quickshell -c act1")
    hl.exec_cmd(os.getenv("HOME") .. "/act1/bin/act1-pad")   -- controllers drive the menu
end)

---- ENV ----
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

---- KEYBOARD ----
-- Follow the system keyboard (localectl / installer choice) instead of
-- hardcoding a layout. Re-read on every Hyprland start and config reload.
local function system_keymap()
    local km = { LAYOUT = "us", MODEL = "", VARIANT = "", OPTIONS = "" }
    local ok, p = pcall(io.popen, os.getenv("HOME") .. "/act1/bin/act1-keymap")
    if ok and p then
        for line in p:lines() do
            local k, v = line:match("^(%u+)=(.*)$")
            if k then km[k] = v end
        end
        p:close()
    end
    return km
end
local keymap = system_keymap()

---- LOOK ----
hl.config({
    general = {
        gaps_in = 0, gaps_out = 0, border_size = 0,
        layout = "dwindle",
        allow_tearing = false,
    },
    decoration = {
        rounding = 0,
        shadow = { enabled = false },
        blur   = { enabled = false },
    },
    animations = { enabled = true },
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
        background_color        = "rgb(000000)",
    },
    -- No "Hyprland updated to …" / donation windows on the TV (seen on the UM870's first
    -- boot after installing from the ISO, 2026-12-08)
    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },
    render = {
        -- Automatic switch to HDR for a fullscreen HDR client: OFF by default —
        -- Plexamp made Hyprland re-modeset the HDMI output ~100 times a second
        -- ("No signal"). bin/act1-hdr-auto turns it on only around apps that
        -- present HDR properly (YouTube with YouTube HDR on, windowed Moonlight).
        cm_auto_hdr = 0,
        direct_scanout = 1,
    },
    cursor = {
        inactive_timeout = 3,
        hide_on_key_press = true,
    },
    input = {
        kb_layout  = keymap.LAYOUT,
        kb_model   = keymap.MODEL,
        kb_variant = keymap.VARIANT,
        kb_options = keymap.OPTIONS,
        follow_mouse = 1,
    },
})

---- CONTENT TYPE: what the TV is told over HDMI (bin/act1-content-type has the full list) ----
-- Web apps are films and series: "video" is sent as Cinema while they are fullscreen.
-- Everything else here (menu, YouTube, Flathub apps) stays Graphics, Hyprland's default.
-- "act1-webapp" is the window class bin/act1-webapps gives them: a Chrome the user
-- installs is not matched.
hl.window_rule({
    name    = "act1-webapps-cinema",
    match   = { class = "act1-webapp" },
    content = "video",
})

-- Moonlight inside Hyprland (NVIDIA only: bin/act1-moonlight --hyprland; on Intel / AMD it runs
-- on KMS): every Moonlight window fullscreen — the stream opens a window of its own, and
-- Hyprland switches the TV to HDR only for a fullscreen window (bin/act1-moonlight turns the
-- automatic HDR switch on while Moonlight runs). "game" for the TV's game mode.
-- Before changing this or updating Moonlight / NVIDIA / Hyprland: TECHNICAL.md "Moonlight on NVIDIA".
hl.window_rule({
    name       = "act1-moonlight",
    match      = { class = "com.moonlight_stream.Moonlight" },
    fullscreen = true,
    content    = "game",
})

---- APPS: hold Esc for 2 s = close the app on screen, back to the Act I menu ----
-- For apps without their own way out. Esc still reaches the app (non_consuming);
-- releasing it earlier cancels. Only acts when an app window has the focus.
-- (a oneshot timer can't be re-armed once used or disabled: a new one per press)
local esc_hold = nil
local function close_app()
    esc_hold = nil
    if hl.get_active_window() then
        hl.exec_cmd(os.getenv("HOME") .. "/act1/bin/act1-close-app")
    end
end
hl.bind("Escape", function()
    if esc_hold then esc_hold:set_enabled(false) end
    esc_hold = hl.timer(close_app, { timeout = 2000, type = "oneshot" })
end, { non_consuming = true })
hl.bind("Escape", function()
    if esc_hold then esc_hold:set_enabled(false); esc_hold = nil end
end, { release = true, non_consuming = true })

---- KEYBINDINGS (maintenance) ----
local mod = "SUPER"
hl.bind(mod .. " + Return",       hl.dsp.exec_cmd("foot"))
hl.bind(mod .. " + Q",            hl.dsp.window.close())
hl.bind(mod .. " + SHIFT + R",    hl.dsp.exec_cmd("pkill -x quickshell; quickshell -c act1"))
hl.bind(mod .. " + SHIFT + E",    hl.dsp.exec_cmd("act1-ctl shell"))
