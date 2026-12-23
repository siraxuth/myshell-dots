-- Interleaved Hyprland IDs must never turn a local shortcut into a monitor switch.
local top, bottom = {id = 1}, {id = 0}
local spaces = {
    {id = 7, monitor = bottom}, {id = 4, monitor = top},
    {id = 2, monitor = bottom}, {id = 1, monitor = top},
    {id = -99, monitor = bottom, special = true},
}
top.active_workspace, bottom.active_workspace = spaces[2], spaces[3]
local active, keys, result = bottom, {}
local removed
hl = {
    on = function(_, callback) removed = callback end,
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
local temp = os.tmpname()
local env = setmetatable({io = {open = function(_, mode) return io.open(temp, mode) end},
    os = {getenv = function() return "test" end, rename = function() return true end}}, {__index = _G})
local loadBindings = assert(loadfile("home/.config/hypr/vela-workspaces.lua", "t", env))
loadBindings()
local function check(key, expected)
    result = nil
    keys["CTRL + SUPER + " .. key]()
    assert(result == expected, key .. " returned " .. tostring(result))
end
check("SHIFT + DOWN", "move7")
check("LEFT", nil)
check("SHIFT + LEFT", "move8")
spaces[6] = {id = 8, monitor = bottom}
check("LEFT", "focus8")
removed(table.remove(spaces))
check("RIGHT", "focus7")
check("SHIFT + SPACE", "focus8")
spaces[6] = {id = 8, monitor = bottom}
bottom.active_workspace = spaces[6]
loadBindings()
check("LEFT", "focus2")
check("SHIFT + RIGHT", "move7")
check("SHIFT + SPACE", "focus9")
spaces[7] = {id = 9, monitor = bottom}
bottom.active_workspace = spaces[7]
check("LEFT", "focus8")
check("RIGHT", "focus7")
removed(table.remove(spaces))
removed(table.remove(spaces))
active = top
check("RIGHT", nil)
check("SHIFT + RIGHT", "move8")
spaces[6] = {id = 8, monitor = top}
check("RIGHT", "focus8")
removed(table.remove(spaces))
check("SHIFT + UP", "move1")
check("LEFT", "focus1")
check("SHIFT + SPACE", "focus8")
top.active_special_workspace = spaces[5]
check("SHIFT + UP", nil)
os.remove(temp)
