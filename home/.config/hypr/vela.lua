-- Include once from hyprland.lua. Keep monitor and keyboard choices in your own config.
local bin = os.getenv("HOME") .. "/.local/bin/"
hl.on("hyprland.start", function() hl.exec_cmd(bin .. "vela start") end)
for keys, action in pairs({
    ["ALT + SPACE"] = "launcher",
    ["SUPER + SHIFT + code:25"] = "wallpaper",
    ["SUPER + SHIFT + code:39"] = "capture",
    ["SUPER + ALT + D"] = "dashboard",
    ["SUPER + ALT + M"] = "settings",
    ["SUPER + SHIFT + R"] = "record"
}) do
    hl.bind(keys, hl.dsp.exec_cmd(bin .. "vela " .. action))
end
hl.bind("CTRL + SUPER + code:25", hl.dsp.exec_cmd(bin .. "desktop-set edit on"))
hl.window_rule({
    name = "vela-picker",
    match = { class = "^io[.]vela[.]Picker$" },
    float = true, center = true, opaque = true, no_anim = true,
})
hl.on("hyprland.start", function() hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/vela-picker background") end)
hl.bind("SUPER + PERIOD", hl.dsp.exec_cmd(bin .. "vela-picker emoji"))
hl.bind("SUPER + V", hl.dsp.exec_cmd(bin .. "vela-picker clipboard"))
require("vela-cursor-config")
hl.on("hyprland.start", function()
    hl.exec_cmd(bin .. "vela-cursor-start")
end)
require("vela-workspaces")
