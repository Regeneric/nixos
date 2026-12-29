local window = hl.dsp.window

local function round(n)
    return math.floor(n + 0.5)
end

local function normalize()
    local win = hl.get_active_window()
    if not win or not win.floating or win.fullscreen ~= 0 or not win.monitor then
        return
    end

    local mode = win.monitor.mode
    hl.dispatch(window.set_prop({ window = win, prop = "keep_aspect_ratio", value = "unset" }))
    hl.dispatch(window.resize({
        window = win,
        x = round(mode.width * 0.55),
        y = round(mode.height * 0.70),
    }))
    hl.dispatch(window.center({ window = win }))
end

local function pip()
    local win = hl.get_active_window()
    if not win or win.fullscreen ~= 0 or not win.monitor then
        return
    end

    local mon, size = win.monitor, win.size
    if size.x <= 0 or size.y <= 0 then return end

    local mode, reserved = mon.mode, mon.reserved
    local margin = round(math.min(mode.width, mode.height) * 0.03)
    local available = mode.width - reserved.left - reserved.right - 2 * margin
    local factor = math.min(mode.height * 0.25 / size.y, available / size.x)
    local w, h = round(size.x * factor), round(size.y * factor)
    if w < 1 or h < 1 then return end

    hl.dispatch(window.float({ window = win, action = "on" }))
    hl.dispatch(window.resize({ window = win, x = w, y = h }))
    local actual = win.size
    hl.dispatch(window.move({
        window = win,
        x = mon.x + mode.width - reserved.right - margin - actual.x,
        y = mon.y + mode.height - reserved.bottom - margin - actual.y,
    }))
    hl.dispatch(window.pin({ window = win, action = "on" }))
    hl.dispatch(window.set_prop({ window = win, prop = "keep_aspect_ratio", value = "true" }))
end

return { normalize = normalize, pip = pip }