-- Interleaved Hyprland IDs must never turn a local shortcut into a monitor switch.
local top, bottom = {id = 1}, {id = 0}
local spaces = {
    {id = 7, monitor = bottom}, {id = 4, monitor = top},
    {id = 2, monitor = bottom}, {id = 1, monitor = top},
    {id = -99, monitor = bottom, special = true},
}
top.active_workspace, bottom.active_workspace = spaces[2], spaces[3]
local active, keys, result = bottom, {}
local removed, destination, gesture, preview, settled
local pointer = {x=20, y=20}
local function client(address, floating)
    return {address=address, at={x=10,y=10}, size={x=100,y=100}, focus_history_id=1,
        floating=floating, mapped=true, visible=true, accepts_input=true}
end
local tile, popup = client("0x1", false), client("0x2", true)
hl = {
    gesture = function(spec) gesture = spec.action end,
    get_config = function(key)
        if key == "gestures.workspace_swipe_distance" then return 300 end
        return true
    end,
    plugin = {vela_swipe = {
        preview = function(from, to, progress) preview = {from, to, progress} end,
        finish = function(id) settled = id end,
    }},
    on = function(name, callback) if name == "workspace.removed" then removed = callback end end,
    get_cursor_pos = function() return pointer end,
    get_monitor_at_cursor = function() return active end,
    get_workspace_windows = function() return {tile, popup} end,
    get_active_monitor = function() return active end,
    get_active_window = function() return {workspace = active.active_workspace, address="0x1"} end,
    get_workspaces = function() return spaces end,
    unbind = function() end,
    bind = function(key, callback) keys[key] = callback end,
    dsp = {
        focus = function(o) return "focus" .. o.workspace end,
        window = {move = function(o) destination = o.window; return "move" .. o.workspace end},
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
pointer.x = 300
check("SHIFT + SPACE", nil)
pointer.x = 20
check("SHIFT + SPACE", "move8")
assert(destination == "address:0x2")
popup.hidden = true
spaces[6] = {id = 8, monitor = bottom}
bottom.active_workspace = spaces[6]
loadBindings()
local function swipe(dx, cancelled, expected)
    result = nil
    gesture.start({})
    for _ = 1, 10 do gesture.update({delta = {x = dx}}) end
    assert(result == nil)
    gesture.finish({cancelled = cancelled})
    assert(result == expected)
    result = nil
    gesture.finish({})
    assert(result == nil)
end
gesture.start({})
gesture.update({delta={x=-90}})
assert(preview[1] == 8 and preview[2] == 7 and preview[3] == 0.3)
gesture.finish({cancelled=true})
assert(settled == 0)
swipe(-100, false, "focus7")
assert(settled == 7 and preview[3] == 1)
bottom.active_workspace = spaces[1]
swipe(-100, true, nil)
swipe(-100, false, "focus9")
assert(settled == 9 and preview[2] == 0)
spaces[7] = {id=9, monitor=bottom}
check("RIGHT", "focus9")
removed(table.remove(spaces))
bottom.active_workspace = spaces[6]
swipe(100, false, "focus2")
swipe(1, false, nil)
swipe(-100, true, nil)
bottom.active_workspace = spaces[3]
swipe(-100, false, "focus8")
bottom.active_workspace = spaces[6]
check("LEFT", "focus2")
check("SHIFT + RIGHT", "move7")
check("SHIFT + SPACE", "move9")
assert(destination == "address:0x1")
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
check("SHIFT + SPACE", "move8")
top.active_special_workspace = spaces[5]
check("SHIFT + UP", nil)
os.remove(temp)
