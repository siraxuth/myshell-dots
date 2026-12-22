-- Use the compositor's real IDs, but never traverse another output's workspaces.
local function navigate(step, move)
    local monitor = hl.get_active_monitor()
    local current = monitor and monitor.active_workspace
    if not current or monitor.active_special_workspace then return end
    if move then
        local window = hl.get_active_window()
        if not window or not window.workspace or window.workspace.id ~= current.id then return end
    end

    local target, highest = nil, 0
    for _, space in ipairs(hl.get_workspaces()) do
        local id = space.id
        if id and id > 0 and not space.special then
            highest = math.max(highest, id)
            if step ~= 0 and space.monitor and space.monitor.id == monitor.id
                and (id - current.id) * step > 0
                and (not target or (id - target) * step < 0) then
                target = id
            end
        end
    end
    if step == 0 then target = highest + 1 end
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
