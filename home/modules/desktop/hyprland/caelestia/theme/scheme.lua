local ok, colours = pcall(require, "scheme.current")

if not ok or type(colours) ~= "table" then
    colours = {}
end

return {
    primary          = colours.primary or "c2c1ff",
    onSurfaceVariant = colours.onSurfaceVariant or "c8c5d1",
    inversePrimary   = colours.inversePrimary or "595992",
}