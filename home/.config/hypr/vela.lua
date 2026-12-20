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
