local ok, colours = pcall(require, "scheme.current")

if not ok or type(colours) ~= "table" then
    colours = {}
end

return {
    primary          = colours.primary or "c2c1ff",
    onPrimary        = colours.onPrimary or "2b2b60",
    secondary        = colours.secondary or "c6c4dd",
    outline          = colours.outline or "92909c",
    onSurfaceVariant = colours.onSurfaceVariant or "c8c5d1",
    inversePrimary   = colours.inversePrimary or "595992",
}