return function(games)
    for id, p in pairs(games) do
        if p.workspace or p.monitor or p.fullscreen ~= nil then
            hl.window_rule({
                match = { class = "^steam_app_" .. id .. "$" },
                workspace = p.workspace and tostring(p.workspace),
                monitor = p.monitor,
                fullscreen = p.fullscreen,
                suppress_event = p.fullscreen == false and "fullscreen" or nil,
            })
        end
    end

    -- A generic class alone cannot identify the game.
    hl.on("window.open", function(w)
        if w.class ~= "gamescope" and w.class ~= "steam_app_default" then return end
        if not w.pid or w.pid <= 0 then return end
        local f = io.open("/proc/" .. w.pid .. "/environ", "rb")
        if not f then return end
        local env = "\0" .. (f:read("*a") or "")
        f:close()
        local id = env:match("%zSteamAppId=(%d+)%z") or env:match("%zSteamGameId=(%d+)%z")
        local p = games[id]
        if not p then return end

        local mon = p.monitor and hl.get_monitor(p.monitor)
        local ws = p.workspace
        if not ws and mon and mon.enabled and mon.active_workspace then
            ws = mon.active_workspace.id
        end
        if ws and (not w.workspace or w.workspace.id ~= ws) then
            hl.dispatch(hl.dsp.window.move({ window = w, workspace = ws, follow = true }))
        end
        if p.fullscreen ~= nil then
            hl.dispatch(hl.dsp.window.fullscreen({
                window = w, mode = "fullscreen", action = p.fullscreen and "set" or "unset",
            }))
        end
    end)
end