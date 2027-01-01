-- A conservative synthetic reservation, not a measurement of Roblox controls.
local Layout = {}
function Layout.panel(width, height)
    -- The movement hit frame can extend far beyond its visible circle. On a
    -- short landscape view, shift to the right and leave room for jump.
    -- The frame's actual bounds are not known; this is a QA candidate only.
    if height <= 400 and width >= 500 then
        local left = math.floor(width * 0.5)
        local right = math.max(left + 1, width - 96)
        return left, right - left
    end
    local margin
    if height <= 400 then
        margin = math.floor(width * 0.225)
    else
        margin = math.floor(width * 0.05)
    end
    return margin, math.max(1, width - 2 * margin)
end
return Layout
