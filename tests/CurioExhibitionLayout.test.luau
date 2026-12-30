local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local start = assert(source:find("    local function reflowExhibition()", 1, true))
local stop = assert(source:find("    reflowExhibition()", start, true))
local panel, viewportMeasure = {Visible = false}, {AbsoluteSize = {X = 677, Y = 316}}
local stage, help, open, split = {Visible = false}, {Visible = false}, {}, false
local figma, state = {mode = false}, {phase = "closed"}
local view, label = {}, {}
local row = {IsA = function(_, kind) return kind == "Frame" end, FindFirstChild = function(_, name) return name == "ItemView" and view or label end}
local list = {GetChildren = function() return {row, row} end}
local env = {panel = panel, list = list, open = open, help = help, figma = figma, state = state, stage = stage, applyStageSplit = function(value) split = value end, viewportMeasure = viewportMeasure,
    Vector2 = {new = function(x,y) return {X=x, Y=y} end},
    UDim2 = {new = function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end,
        fromOffset = function(x,y) return {xs=0,xo=x,ys=0,yo=y} end}}
local reflow = luau.load(source:sub(start, stop-1) .. "\nreturn reflowExhibition", {environment=env})()
local function bounds(width,height)
    viewportMeasure.AbsoluteSize = {X=width,Y=height} reflow()
    local right = panel.Position.xs * width + panel.Position.xo + (1-panel.AnchorPoint.X)*panel.Size.xo
    return right-panel.Size.xo, right
end
local left, right = bounds(677,316)
assert(left == 288.5 and right == 488.5 and panel.Size.xo == 200 and panel.Size.yo == 160)
assert(right < 553 and left > 132) -- previously observed controls, not a new engine measurement
assert(row.Size.yo == 60 and view.Size.xo == 56 and label.Position.xo == 60 and list.CanvasSize.yo == 128)
left, right = bounds(565,260)
assert(left == 232.5 and right == 432.5 and panel.Size.yo == 160)
stage.Visible, panel.Visible = true, true
left, right = bounds(565,338)
assert(split and left == 353 and right == 553) -- stage reserves 220px, leaving an 8px gap
panel.Visible, stage.Visible = false, true
figma.mode, state.phase = true, "inspect"
left, right = bounds(677,338)
assert(open.Position.yo == 60 and open.Position.yo >= 12 + 44) -- balance ends at 56
assert(open.Position.yo + 44 + 8 <= 112) -- first inspection tool starts at 112
figma.mode, state.phase = false, "closed"
stage.Visible, panel.Visible = false, false
help.Visible = true
left, right = bounds(565,260)
assert(open.Position.yo == 60 and panel.Position.yo == 109 and panel.Size.yo == 143)
assert(open.Position.yo >= 56 and open.Position.yo + 44 <= panel.Position.yo)
assert(row.Size.yo == 55 and view.Size.xo == 51 and list.CanvasSize.yo == 118)
help.Visible = false
left, right = bounds(1200,800)
assert(left == 948 and right == 1188 and panel.Size.yo == 220)
assert(row.Size.yo == 80 and view.Size.xo == 74 and label.Position.xo == 78 and list.CanvasSize.yo == 168)
left, right = bounds(400,300)
assert(left == 80 and right == 320 and panel.Size.yo == 220) -- untouched smaller viewport
print("Exhibition panel layout: compact, rows, scrolling extent, resize and desktop passed")
