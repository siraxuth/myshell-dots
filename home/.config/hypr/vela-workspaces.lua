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

-- Use the compositor's real IDs, but never traverse another output's workspaces.
local function navigate(step, move)
    local monitor = hl.get_active_monitor()
    local current = monitor and monitor.active_workspace
    if not current or monitor.active_special_workspace then return end
    if move then
        local window = hl.get_active_window()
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
        hl.dispatch(hl.dsp.window.move({ workspace = target }))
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
bind("CTRL + SUPER + SHIFT + SPACE", 0, false)
return navigate
