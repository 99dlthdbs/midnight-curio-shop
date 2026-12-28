local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local start = assert(source:find("    local function reflowExhibition()", 1, true))
local stop = assert(source:find("    reflowExhibition()", start, true))
local panel, viewportMeasure = {}, {AbsoluteSize = {X = 677, Y = 316}}
local env = {panel = panel, viewportMeasure = viewportMeasure,
    Vector2 = {new = function(x,y) return {X=x, Y=y} end},
    UDim2 = {new = function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end}}
local reflow = luau.load(source:sub(start, stop-1) .. "\nreturn reflowExhibition", {environment=env})()
local function bounds(width,height)
    viewportMeasure.AbsoluteSize = {X=width,Y=height} reflow()
    local right = panel.Position.xs * width + panel.Position.xo + (1-panel.AnchorPoint.X)*240
    return right-240, right
end
local left, right = bounds(677,316)
assert(left == 218.5 and right == 458.5) -- observed jump begins near x=553
assert(right < 553 and left > 132) -- observed joystick ends near x=132
left, right = bounds(565,260)
assert(left == 162.5 and right == 402.5)
left, right = bounds(1200,800)
assert(left == 948 and right == 1188)
print("Exhibition layout: compact landscape and desktop positions passed")
