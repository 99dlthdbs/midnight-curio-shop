local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(string.find(source, "resizeFeedback = function()", 1, true))
local last = assert(string.find(source, '\nfeedback:GetPropertyChangedSignal("AbsoluteSize")', first, true))
local measuredHeight, measuredWidth = 55, nil
local env = {
    feedback = { Visible = true, Text = "★ 별 표시 발견!\n손님: 별 모양을 찾았네요!", TextSize = 14,
        Font = "GothamBold", AbsoluteSize = { X = 196 }, Size = { Y = { Offset = 42 } } },
    stage = { Position = { Y = { Offset = 60 } }, Size = { Y = { Offset = -60 } }, CanvasPosition = 178 },
    Layout = { headerHeight = 60 },
    Vector2 = { new = function(x, y) return { X = x, Y = y } end },
    UDim2 = {
        new = function(_, _, _, y) return { Y = { Offset = y } } end,
        fromOffset = function(_, y) return { Y = { Offset = y } } end,
    },
    TextService = { GetTextSize = function(_, text, size, font, bounds)
        assert(string.find(text, "별 모양을 찾았네요", 1, true) and size == 14 and font == "GothamBold")
        measuredWidth = bounds.X
        return { Y = measuredHeight }
    end },
}
local resize = luau.load(string.sub(source, first, last - 1) .. [[
    resizeFeedback()
    assert(feedback.Size.Y.Offset == 67)
    assert(stage.Position.Y.Offset == 85 and stage.Size.Y.Offset == -85)
    assert(stage.Position.Y.Offset >= 12 + feedback.Size.Y.Offset)
    assert(stage.CanvasPosition == 178)
    return resizeFeedback
]], { environment = env })()
assert(measuredWidth == 184)
measuredHeight = 28
env.feedback.AbsoluteSize.X = 260
resize()
assert(measuredWidth == 248 and env.feedback.Size.Y.Offset == 42 and env.stage.Position.Y.Offset == 60)
measuredHeight = 55
env.feedback.AbsoluteSize.X = 196
resize()
env.feedback.Visible = false
resize()
assert(env.feedback.Size.Y.Offset == 42 and env.stage.Position.Y.Offset == 60 and env.stage.CanvasPosition == 178)
print("CurioFeedback: measured height, resize and reset passed with text service doubles")
