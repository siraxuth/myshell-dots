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
local function navigate(step, move, previewOnly, extend)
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
            if not target and not previewOnly and (step == 0 or move or (extend and step > 0)) then
                target = highest + 1
                -- New IDs already sort last on this display. Avoid rewriting the
                -- order file and waking every Dock while the swipe settles.
                if not (extend and step > 0) then
                    table.insert(ids, step < 0 and i or i + 1, target)
                    order = ids
                    publish()
                end
            end
            break
        end
    end
    if previewOnly or not target then return target end
    if move then
        hl.dispatch(hl.dsp.window.move({ workspace = target, window = "address:" .. window.address }))
    else
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
    return target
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
local function renderer()
    return hl.plugin and hl.plugin.vela_swipe
end

local function cancelSwipe()
    if swipe and renderer() then renderer().finish(0) end
    swipe = nil
end

local gesture = {
    start = function()
        cancelSwipe()
        local m = hl.get_active_monitor()
        if not m or not m.active_workspace or m.active_special_workspace then return end
        local distance = hl.get_config("gestures.workspace_swipe_distance")
        swipe = {
            monitor = m.id, workspace = m.active_workspace.id, dx = 0,
            direction = hl.get_config("gestures.workspace_swipe_invert") == false and 1 or -1,
            distance = math.max(1, distance or 300),
            left = navigate(-1, false, true), right = navigate(1, false, true),
        }
    end,
    update = function(event)
        if not swipe or not event.delta then return end
        local dx = event.delta.x * swipe.direction
        swipe.dx = math.max(-swipe.distance, math.min(swipe.distance, swipe.dx + dx))
        local progress = swipe.dx / swipe.distance
        local target = swipe.right
        if progress < 0 then
            target = swipe.left
            if not target then progress = progress * 0.09 end
        end
        local view = renderer()
        if view then view.preview(swipe.workspace, target or 0, progress) end
    end,
    finish = function(event)
        local drag = swipe
        if not drag then return end
        local m = hl.get_active_monitor()
        if event.cancelled or math.abs(drag.dx) < math.min(36, drag.distance * 0.5)
            or not m or m.id ~= drag.monitor or not m.active_workspace or m.active_special_workspace
            or m.active_workspace.id ~= drag.workspace then
            cancelSwipe()
            return
        end
        local step = drag.dx < 0 and -1 or 1
        local expected = drag.right
        if step < 0 then expected = drag.left end
        if navigate(step, false, true) ~= expected then cancelSwipe(); return end
        swipe = nil
        local target = navigate(step, false, false, true)
        if renderer() then renderer().finish(target or 0) end
    end,
}
hl.on("hyprland.start", function()
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/vela-swipe-start")
end)
hl.on("monitor.removed", cancelSwipe)
hl.on("config.reloaded", function()
    if renderer() then renderer().finish(0) end
end)
hl.gesture({ fingers = 3, direction = "horizontal", action = gesture })
return navigate
