-- Interleaved Hyprland IDs must never turn a local shortcut into a monitor switch.
local top, bottom = {id = 1}, {id = 0}
local spaces = {
    {id = 7, monitor = bottom}, {id = 4, monitor = top},
    {id = 2, monitor = bottom}, {id = 1, monitor = top},
    {id = -99, monitor = bottom, special = true},
}
top.active_workspace, bottom.active_workspace = spaces[2], spaces[3]
local active, keys, result = bottom, {}
hl = {
    get_active_monitor = function() return active end,
    get_active_window = function() return {workspace = active.active_workspace} end,
    get_workspaces = function() return spaces end,
    unbind = function() end,
    bind = function(key, callback) keys[key] = callback end,
    dsp = {
        focus = function(o) return "focus" .. o.workspace end,
        window = {move = function(o) return "move" .. o.workspace end},
    },
    dispatch = function(action) result = action end,
}
dofile("home/.config/hypr/vela-workspaces.lua")
local function check(key, expected)
    result = nil
    keys["CTRL + SUPER + " .. key]()
    assert(result == expected, key .. " returned " .. tostring(result))
end
check("SHIFT + DOWN", "move7")
check("SHIFT + LEFT", nil)
check("RIGHT", "focus7")
check("SHIFT + SPACE", "focus8")
active = top
check("SHIFT + RIGHT", nil)
check("SHIFT + UP", "move1")
check("LEFT", "focus1")
check("SHIFT + SPACE", "focus8")
top.active_special_workspace = spaces[5]
check("SHIFT + UP", nil)
