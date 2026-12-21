local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(string.find(source, "resizeFeedback = function()", 1, true))
local last = assert(string.find(source, '\nfeedback:GetPropertyChangedSignal("AbsoluteSize")', first, true))
local measuredHeight, measuredWidth, keyboardMeasuredHeight = 99.2, nil, 16
local env = {
    feedback = { Visible = true, AbsoluteSize = { X = 196 }, Size = { X = { Offset = -178 }, Y = { Offset = 42 } } },
    feedbackText = { Text = "자국, 다시 살펴봐요!\n★ 별 표시 발견!\n손님: 별 모양을 찾았네요!", TextSize = 14, Font = "GothamBold" },
    feedbackNumber = 0, feedbackPersistent = false, noticeGuide = {},
    keyboardGuide = {Visible = false, Text = "F6: 선택 시도/해제", TextSize = 12, Font = "GothamBold", AbsoluteSize = {X = 196}, Size = {Y = {Offset = 24}}},
    scrollHint = { Visible = false, AbsoluteSize = { X = 196 }, Size = { X = { Offset = -178 }, Y = { Offset = 42 } } },
    scrollHintText = { Text = "복구 상태", TextSize = 14, Font = "GothamBold" },
    pending = false, statusMessage = "복구 상태",
    viewportMeasure = { AbsoluteSize = { Y = 200 } },
    stage = { Position = { Y = { Offset = 60 } }, Size = { Y = { Offset = -60 } }, CanvasPosition = 178, CanvasSize = { Y = { Offset = 500 } }, AbsoluteSize = { Y = 96 } },
    Layout = { headerHeight = 60 },
    Vector2 = { new = function(x, y) return { X = x, Y = y } end },
    UDim2 = {
        new = function(_, x, _, y) return { X = { Offset = x }, Y = { Offset = y } } end,
        fromOffset = function(x, y) return { X = { Offset = x }, Y = { Offset = y } } end,
    },
    TextService = { GetTextSize = function(_, text, size, font, bounds)
        if size == 12 then return {Y = keyboardMeasuredHeight} end
        assert((string.find(text, "별 모양을 찾았네요", 1, true) or text == "복구 상태") and size == 14 and font == "GothamBold")
        measuredWidth = bounds.X
        return { Y = measuredHeight }
    end },
}
local resize, persistent = luau.load(string.sub(source, first, last - 1) .. [[
    return resizeFeedback, function() return feedbackPersistent end
]], { environment = env })()
local function check(viewportHeight, textHeight, expectedHeight)
    env.viewportMeasure.AbsoluteSize.Y = viewportHeight
    measuredHeight = textHeight
    resize()
    assert(env.feedback.Size.Y.Offset == expectedHeight)
    assert(env.feedback.CanvasSize.Y.Offset >= math.ceil(textHeight) + 12)
    assert(env.feedbackText.Size.Y.Offset == math.ceil(textHeight))
    assert(string.find(env.feedbackText.Text, "자국, 다시 살펴봐요!", 1, true) and string.find(env.feedbackText.Text, "별 모양을 찾았네요", 1, true))
    assert(viewportHeight + env.stage.Size.Y.Offset >= 96)
    assert(env.stage.Position.Y.Offset >= 12 + expectedHeight + 2 + 20)
    assert(env.noticeGuide.Position.Y.Offset + 20 <= env.stage.Position.Y.Offset)
    local expectedGuide = math.ceil(textHeight) + 12 > expectedHeight
        and "안내 안, 화면 옆 밀어 더 보기" or "화면 옆을 밀어 더 보기"
    assert(env.noticeGuide.Visible and env.noticeGuide.Text == expectedGuide)
    assert(env.stage.CanvasPosition == 178)
end
check(200, 99.2, 64)
assert(env.feedback.Size.X.Offset == -178, "resizing must keep the help button clear")
assert(measuredWidth == 184 and persistent())
check(200, 170, 64)
check(200, 230, 64)
check(260, 99.2, 112)
check(260, 170, 124)
check(260, 230, 124)
local layout = require("../src/shared/CurioLayout")
for _, screenHeight in { 200, 260 } do
    env.viewportMeasure.AbsoluteSize.Y = screenHeight
    measuredHeight = 230
    resize()
    local panelHeight = screenHeight + env.stage.Size.Y.Offset
    local positions = layout.vertical(panelHeight, 42, 100, true, true, true)
    local scroll = layout.ensureActionsVisible(positions, panelHeight, 0, true)
    assert(positions.actionsTop >= scroll and positions.actionsTop + 72 <= scroll + panelHeight)
end
-- Rotation gives the text more space without changing the main scroll position.
env.feedback.AbsoluteSize.X = 260
env.stage.CanvasSize.Y.Offset = 80
measuredHeight = 99.2
resize()
assert(measuredWidth == 248 and env.feedback.Size.Y.Offset == 112)
assert(not env.noticeGuide.Visible)
env.viewportMeasure.AbsoluteSize.Y = 200
resize()
assert(env.noticeGuide.Visible and env.noticeGuide.Text == "안내 안을 밀어 더 보기")
measuredHeight = 28
env.stage.CanvasSize.Y.Offset = 500
resize()
assert(env.noticeGuide.Visible and env.noticeGuide.Text == "화면 옆을 밀어 더 보기")
local priorCanvasHeight = env.feedback.CanvasSize.Y.Offset
env.feedback.CanvasPosition = 31
env.feedback.Visible = false
resize()
assert(env.feedback.Size.Y.Offset == 42 and env.stage.Position.Y.Offset == 60 and env.stage.CanvasPosition == 178)
assert(env.feedback.CanvasSize.Y.Offset == priorCanvasHeight and env.feedback.CanvasPosition == 31)
assert(not env.noticeGuide.Visible)
-- Long status remains scrollable while the stage has its own visible guide.
env.scrollHint.Visible = true
env.scrollHint.CanvasPosition = 7
measuredHeight = 170
resize()
assert(env.scrollHint.Size.Y.Offset == 64 and env.scrollHint.CanvasSize.Y.Offset == 182)
assert(env.scrollHint.CanvasPosition == 7 and env.stage.CanvasPosition == 178)
assert(env.noticeGuide.Visible and env.noticeGuide.Text == "안내 안, 화면 옆 밀어 더 보기")
assert(env.stage.Position.Y.Offset >= env.noticeGuide.Position.Y.Offset + 20)
measuredHeight = 28
resize()
assert(env.noticeGuide.Visible and env.noticeGuide.Text == "화면 옆을 밀어 더 보기")
env.stage.CanvasSize.Y.Offset = 80
measuredHeight = 170
resize()
assert(env.noticeGuide.Visible and env.noticeGuide.Text == "안내 안을 밀어 더 보기")
measuredHeight = 28
resize()
assert(not env.noticeGuide.Visible and env.stage.Position.Y.Offset == 60)
-- Injected extreme status, not a measurement of a real message or font.
env.viewportMeasure.AbsoluteSize.Y = 402
env.stage.CanvasSize.Y.Offset = 500
env.stage.AbsoluteSize.Y = 342
measuredHeight = 300
resize()
assert(env.scrollHint.Size.Y.Offset == 266 and env.scrollHint.CanvasSize.Y.Offset == 312)
assert(402 + env.stage.Size.Y.Offset == 96)
local p = layout.vertical(96, 42, 100, true, true, false, 80, true)
local top = math.clamp(p.previewTop, 0, p.canvasHeight - 96)
local bottom = math.clamp(p.previewBottom - 96, 0, p.canvasHeight - 96)
assert(p.previewBottom - p.previewTop == 160 and p.previewBottom > top + 96)
assert(p.previewTop < bottom and p.previewBottom <= bottom + 96)
assert(env.noticeGuide.Visible and env.scrollHint.CanvasPosition == 7 and env.stage.CanvasPosition == 178)
-- The fixed keyboard guide remains outside the scrolling panel and below each notice.
for _, screenHeight in {200, 320} do
  for _, kind in {"feedback", "status"} do
    env.viewportMeasure.AbsoluteSize.Y = screenHeight
    env.keyboardGuide.Visible = true
    env.feedback.Visible = kind == "feedback"
    env.scrollHint.Visible = kind == "status"
    env.stage.CanvasSize.Y.Offset = 600
    env.stage.AbsoluteSize.Y = 100
    measuredHeight = 230
    resize()
    local notice = kind == "feedback" and env.feedback or env.scrollHint
    assert(env.keyboardGuide.Position.X.Offset == 110)
    assert(env.keyboardGuide.Position.Y.Offset >= 12 + notice.Size.Y.Offset)
    assert(env.noticeGuide.Visible and env.keyboardGuide.Position.Y.Offset >= env.noticeGuide.Position.Y.Offset + 20)
    assert(env.stage.Position.Y.Offset >= env.keyboardGuide.Position.Y.Offset + 24)
    assert(screenHeight + env.stage.Size.Y.Offset >= 96)
    assert(notice.CanvasSize.Y.Offset == 242, "long notices remain scrollable")
  end
end
env.viewportMeasure.AbsoluteSize.Y = 320
env.feedback.Visible = true
env.scrollHint.Visible = false
keyboardMeasuredHeight = 34
resize()
assert(env.keyboardGuide.Size.Y.Offset == 42, "wrapped keyboard guidance must fit its measured text")
assert(env.stage.Position.Y.Offset >= env.keyboardGuide.Position.Y.Offset + 42)
assert(320 + env.stage.Size.Y.Offset >= 96)
assert(env.feedback.CanvasSize.Y.Offset == 242)
keyboardMeasuredHeight = 16
env.feedback.Visible = false
env.scrollHint.Visible = false
env.viewportMeasure.AbsoluteSize.Y = 320
resize()
assert(env.keyboardGuide.Position.Y.Offset == 56 and env.stage.Position.Y.Offset >= 80)
print("CurioFeedback: bounded header, keyboard guide and scroll canvas passed with text service doubles")
