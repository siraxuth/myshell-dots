-- Share the visual order with Dock across config reloads in this session.
local path = os.getenv("XDG_RUNTIME_DIR") .. "/hypr/" .. os.getenv("HYPRLAND_INSTANCE_SIGNATURE") .. "/vela-order"
local order = {}
local file = io.open(path, "r")
if file then
    for id in file:read("*a"):gmatch("%d+") do table.insert(order, tonumber(id)) end
    file:close()
else
    assert(io.open(path, "w")):close()
end

local function publish()
    local out = assert(io.open(path .. ".tmp", "w"))
    out:write(table.concat(order, " "))
    out:close()
    assert(os.rename(path .. ".tmp", path))
end

-- The removed workspace handle has already expired when this event arrives.
hl.on("workspace.removed", function()
    local live, kept = {}, {}
    for _, space in ipairs(hl.get_workspaces()) do live[space.id] = true end
    for _, id in ipairs(order) do
        if live[id] then table.insert(kept, id) end
    end
    if #kept ~= #order then
        order = kept
        publish()
    end
end)

-- A floating window can cover the focused tile. Prefer the topmost hit.
local function underPointer(current)
    local p = hl.get_cursor_pos()
    if not p then return end
    local best, bestLayer, bestHistory
    for _, w in ipairs(hl.get_workspace_windows(current)) do
        local a, size = w.at, w.size
        if w.mapped and w.visible and not w.hidden and not w.pinned and w.accepts_input
            and p.x >= a.x and p.x < a.x + size.x and p.y >= a.y and p.y < a.y + size.y then
            local layer = w.floating and 1 or 0
            if (w.fullscreen or 0) >= 2 then layer = 2 end
            local history = w.focus_history_id >= 0 and w.focus_history_id or math.huge
            if not best or layer > bestLayer or (layer == bestLayer and history < bestHistory) then
                best, bestLayer, bestHistory = w, layer, history
            end
        end
    end
    return best
end

-- Use the compositor's real IDs, but never traverse another output's workspaces.
local function navigate(step, move)
    local insert = step == 0 and move
    local monitor = insert and hl.get_monitor_at_cursor() or hl.get_active_monitor()
    local current = monitor and monitor.active_workspace
    if not current or monitor.active_special_workspace then return end
    local window
    if insert then
        window = underPointer(current)
        if not window then return end
    elseif move then
        window = hl.get_active_window()
        if not window or not window.workspace or window.workspace.id ~= current.id then return end
    end

    local ranks, ids, localIds, highest = {}, {}, {}, 0
    for i, id in ipairs(order) do ranks[id] = i end
    for _, space in ipairs(hl.get_workspaces()) do
        local id = space.id
        if id and id > 0 and not space.special then
            highest = math.max(highest, id)
            table.insert(ids, id)
            localIds[id] = space.monitor and space.monitor.id == monitor.id
        end
    end
    table.sort(ids, function(a, b)
        return (ranks[a] or (#order + a)) < (ranks[b] or (#order + b))
    end)
    local target
    for i, id in ipairs(ids) do
        if id == current.id then
            if step ~= 0 then
                for j = i + step, step > 0 and #ids or 1, step do
                    if localIds[ids[j]] then target = ids[j]; break end
                end
            end
            -- Focus-only arrows stop at the edge. Moving a window extends it.
            if not target and (step == 0 or move) then
                target = highest + 1
                table.insert(ids, step < 0 and i or i + 1, target)
                order = ids
                publish()
            end
            break
        end
    end
    if not target then return end
    if move then
        hl.dispatch(hl.dsp.window.move({ workspace = target, window = "address:" .. window.address }))
    else
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
end

local function bind(keys, step, move)
    hl.unbind(keys)
    local handle = hl.bind(keys, function() navigate(step, move) end)
    if RiceDesktopBindings and RiceCanonicalBind then
        RiceDesktopBindings[RiceCanonicalBind(keys)] = { handle }
    end
end

for key, step in pairs({ LEFT = -1, RIGHT = 1, UP = -1, DOWN = 1 }) do
    bind("CTRL + SUPER + SHIFT + " .. key, step, true)
    if key == "LEFT" or key == "RIGHT" then
        bind("CTRL + SUPER + " .. key, step, false)
    end
end
bind("CTRL + SUPER + SHIFT + SPACE", 0, true)

-- The built-in workspace gesture follows compositor IDs, not the Dock order.
-- Commit once on release, even if the gesture spans several screen widths.
local swipe
local gesture = {
    start = function()
        local m = hl.get_active_monitor()
        swipe = m and m.active_workspace and not m.active_special_workspace
            and { monitor = m.id, workspace = m.active_workspace.id, dx = 0 } or nil
    end,
    update = function(event)
        if swipe and event.delta then swipe.dx = swipe.dx + event.delta.x end
    end,
    finish = function(event)
        local drag = swipe
        swipe = nil
        if not drag or event.cancelled or math.abs(drag.dx) < 36 then return end
        local m = hl.get_active_monitor()
        if not m or m.id ~= drag.monitor or not m.active_workspace
            or m.active_workspace.id ~= drag.workspace then return end
        local invert = hl.get_config("gestures.workspace_swipe_invert")
        local step = drag.dx < 0 and 1 or -1
        navigate(invert == false and -step or step, false)
    end,
}
hl.gesture({ fingers = 3, direction = "horizontal", action = "unset" })
hl.gesture({ fingers = 3, direction = "horizontal", action = gesture })
return navigate
