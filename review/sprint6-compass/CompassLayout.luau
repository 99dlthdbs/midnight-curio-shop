-- Synthetic side reservations; not measured Roblox overlay bounds.
local Layout = {}
function Layout.panel(width, height)
    local margin = height <= 400 and (width >= 500 and 144 or math.floor(width * 0.225)) or math.floor(width * 0.05)
    return margin, math.max(1, width - 2 * margin)
end
return Layout
