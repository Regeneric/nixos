local utils = require("mp.utils")
local state = os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state"

local function apply()
    local file = io.open(state .. "/caelestia/scheme.json", "r")
    if not file then return end

    local scheme = utils.parse_json(file:read("*a"))
    file:close()

    local c = scheme and scheme.colours
    if not c then return end

    local colors = table.concat({
        "foreground=" .. c.primary,
        "foreground_text=" .. c.onPrimary,
        "background=" .. c.surfaceContainer,
        "background_text=" .. c.onSurface,
        "window_border=" .. c.surface,
        "curtain=" .. c.surface,
        "match=" .. c.secondary,
        "error=" .. c.error,
    }, ",")

    local opts = mp.get_property_native("script-opts", {})
    opts["uosc-color"] = colors
    mp.set_property_native("script-opts", opts)
end

mp.register_event("file-loaded", apply)