-- A conservative synthetic reservation, not a measurement of Roblox controls.
local Layout = {}
function Layout.panel(width, height)
    local margin
    if height <= 400 then
        margin = width >= 500 and 144 or math.floor(width * 0.225)
    else
        margin = math.floor(width * 0.05)
    end
    return margin, math.max(1, width - 2 * margin)
end
return Layout
