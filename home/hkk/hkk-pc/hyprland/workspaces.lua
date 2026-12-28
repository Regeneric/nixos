return function(left, right, count)
    local names = { left, right }
    local desks = {}
    local switching = false

    local function number(ws)
        if ws and not ws.special and ws.id and ws.id >= 1 and ws.id <= count * 2 then
            return (ws.id - 1) % count + 1
        end
    end

    local function selectPair(n)
        if not n or switching then return end
        switching = true
        for side, name in ipairs(names) do
            local mon = hl.get_monitor(name)
            local target = n + (side - 1) * count
            if mon and mon.enabled and (not mon.active_workspace or mon.active_workspace.id ~= target) then
                mon:set_workspace(target)
            end
        end
        switching = false
    end

    function desks.show(n)
        return function() selectPair(n) end
    end

    function desks.move(side, n, follow)
        return function()
            local dest = hl.get_monitor(names[side])
            if not dest or not dest.enabled or not hl.get_active_window() then return end
            hl.dispatch(hl.dsp.window.move({ workspace = n + (side - 1) * count, follow = follow }))
            if follow then selectPair(n) end
        end
    end

    function desks.step(delta, move)
        return function()
            local mon = hl.get_active_monitor()
            local n = mon and number(mon.active_workspace)
            if not n then return end
            n = (n - 1 + delta) % count + 1
            if move then
                desks.move(mon.name == right and 2 or 1, n, true)()
            else
                selectPair(n)
            end
        end
    end

    function desks.empty()
        for n = 1, count do
            local a, b = hl.get_workspace(n), hl.get_workspace(n + count)
            if (not a or a.windows == 0) and (not b or b.windows == 0) then
                selectPair(n)
                return
            end
        end
    end

    local function resync()
        local mon = hl.get_monitor(left) or hl.get_monitor(right)
        if mon then selectPair(number(mon.active_workspace) or 1) end
    end

    hl.on("workspace.active", function(ws) selectPair(number(ws)) end)
    hl.on("hyprland.start", resync)
    hl.on("config.reloaded", resync)
    hl.on("monitor.layout_changed", resync)
    return desks
end