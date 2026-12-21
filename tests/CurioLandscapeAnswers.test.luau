-- Deterministic geometry and text doubles; these are not Studio or device captures.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Layout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
assert(luau.load(source), "the complete client must compile")
local first = assert(source:find("local function clueInstruction(", 1, true))
local last = assert(source:find("\nfocusInitial = function()", first, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local function node(text) return {Text = text or "", TextSize = 16, Font = "font", Visible = true} end

for _, width in {640, 678, 772} do
    for _, height in {200, 232, 260} do
        for _, item in {"musicBox", "pocketWatch"} do
            for _, clue in {"mark", "repair"} do
                local buttons = {}
                for _ = 1, 3 do table.insert(buttons, {
                    Text = "보기", TextSize = 14, Font = "font",
                    IsA = function(_, kind) return kind == "TextButton" end,
                    GetAttribute = function(_, key) return key == "HasSymbols" and item == "musicBox" and clue == "mark" end,
                }) end
                local stage = {AbsoluteSize = {X = width, Y = height}, AbsolutePosition = {X = 0}, CanvasPosition = {Y = 19}}
                local env = {stage = stage, Layout = Layout, selectedClue = clue, helpReading = false,
                    state = {phase = "inspect", itemId = item, discovered = {mark = false, repair = false}},
                    purse = node("돈"), speech = node("손님"), tip = node(), decline = node(), found = node(), preview = node(),
                    actions = {GetChildren = function() return buttons end}, layout = {},
                    isWatch = function(s) return s.itemId == "pocketWatch" end, updateHeaderNotice = function() end,
                    TextService = {GetTextSize = function() return {Y = 32} end},
                    Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                    UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end},
                    Enum = {FillDirection = {Vertical = "vertical", Horizontal = "horizontal"}}}
                env.found.Visible = false
                local api = luau.load(source:sub(first, last - 1) .. "\nreturn reflow, function() return positions end", {environment = env})
                local run, getPositions = api()
                run()
                local p = getPositions()
                assert(p.landscapeAnswers and env.layout.FillDirection == "vertical")
                local previewRight = (env.preview.Position.X.Scale + env.preview.Size.X.Scale / 2) * width
                local actionsLeft = (env.actions.Position.X.Scale - env.actions.Size.X.Scale / 2) * width
                assert(previewRight < actionsLeft and env.preview.Size.Y.Offset == 160)
                assert(buttons[1].Size.Y.Offset == 72 and env.actions.Size.X.Scale * width >= 44)
                local scroll = Layout.ensureActionsVisible(p, height, 0, true)
                assert(p.previewTop >= scroll and p.previewBottom <= scroll + height)
                if height >= 232 then assert(p.actionsTop + p.actionsHeight <= scroll + height) end
                local bottom = p.canvasHeight - height
                assert(p.actionsTop + p.actionsHeight <= bottom + height, "last answer is reachable by scrolling")
                assert(stage.CanvasPosition.Y == 19, "reflow must preserve the manual scroll")
            end
        end
    end
end

-- The actual selection handler scrolls a focused lower answer into view when
-- the stage is too short for all three rows; it does not change the selection.
do
    local buttonStart = assert(source:find("local function makeButton(", 1, true))
    local buttonEnd = assert(source:find("\nlocal function compactVisual(", buttonStart, true))
    local stage = {Visible = true, AbsolutePosition = {Y = 0}, AbsoluteSize = {Y = 200},
        CanvasPosition = {Y = 200}, CanvasSize = {Y = {Offset = 600}}}
    local selected, recorded
    local node = {Activated = {Connect = function() end}, SelectionGained = {Connect = function(_, fn) selected = fn end},
        AbsolutePosition = {Y = 160}, AbsoluteSize = {Y = 72}, IsDescendantOf = function(_, parent) return parent == stage end}
    local env = {stage = stage, Instance = {new = function() return node end}, palette = {cream = 1, ink = 2},
        Enum = {Font = {GothamBold = 1}, GuiNavigationDirection = {None = 0}},
        UDim2 = {new = dim}, Vector2 = {new = function(x, y) return {X = x, Y = y} end},
        rounded = function() end, recordSelectionScroll = function(n) recorded = n end}
    local make = luau.load(source:sub(buttonStart, buttonEnd - 1) .. "\nreturn makeButton", {environment = env})()
    assert(make(stage, "Answer3", "세 줄", function() end) == node)
    selected(0)
    assert(stage.CanvasPosition.Y == 232 and recorded == node)
end

-- A selected clue puts notices to the right of the center; pending, recovery,
-- help, portrait and extremely short screens retain the existing notice path.
local a = assert(source:find("local function compactClueHeader()", 1, true))
local b = assert(source:find("\nupdateHeaderNotice = function()", a, true))
local env = {viewportMeasure = {AbsoluteSize = {X = 678, Y = 316}}, selectedClue = "mark", stage = {Visible = true}, pending = false, recovering = false, helpReading = false}
local geometry, flags = luau.load(source:sub(a, b - 1) .. [[
    return compactClueHeader, function(p, r, h, clue) pending, recovering, helpReading, selectedClue = p, r, h, clue end
]], {environment = env})()
local left, width = geometry()
assert(left >= 678 * 0.63 and left + width <= 678 - 70)
flags(true, false, false, "mark") assert(geometry() == nil)
flags(false, true, false, "mark") assert(geometry() == nil)
flags(false, false, true, "mark") assert(geometry() == nil)
flags(false, false, false, nil) assert(geometry() == nil)
flags(false, false, false, "repair")
env.viewportMeasure.AbsoluteSize = {X = 320, Y = 568} assert(geometry() == nil)
env.viewportMeasure.AbsoluteSize = {X = 640, Y = 200} assert(geometry() == nil)

-- Exercise the real notice update and sizing together, including restoration
-- when a request or recovery takes precedence over a clue result.
do
    local headerEnd = assert(source:find("\nlocal purse =", b, true))
    local resizeStart = assert(source:find("resizeFeedback = function()", headerEnd, true))
    local resizeEnd = assert(source:find('\nfeedback:GetPropertyChangedSignal("AbsoluteSize")', resizeStart, true))
    local stage = {Visible = true, CanvasPosition = {Y = 17}, CanvasSize = dim(0, 0, 0, 800),
        AbsoluteSize = {X = 678, Y = 220}, Position = dim(0, 0, 0, 60), Size = dim(1, 0, 1, -60)}
    local close = {}
    local feedback = {Visible = true, Position = dim(0, 110, 0, 12), Size = dim(1, -178, 0, 42), AbsoluteSize = {X = 175}}
    local hint = {Visible = false, Position = dim(.5, 21, 0, 12), Size = dim(1, -178, 0, 42), AbsoluteSize = {X = 175}}
    local e = {stage = stage, viewportMeasure = {AbsoluteSize = {X = 678, Y = 316}},
        selectedClue = "mark", state = {phase = "inspect"}, pending = false, recovering = false, helpReading = false,
        feedback = feedback, feedbackText = {Text = "긴 결과", TextSize = 14, Font = "font"}, feedbackNumber = 0, feedbackPersistent = false,
        scrollHint = hint, scrollHintText = {Text = "", TextSize = 14, Font = "font"}, scrollHintLimit = {MaxSize = {X = 10000}},
        statusMessage = "", recoveryNotice = {}, help = {}, close = close,
        keyboardGuide = {Visible = false, Size = dim(1, -124, 0, 24), AbsoluteSize = {X = 175}}, noticeGuide = {},
        Layout = Layout, GuiService = {GuiNavigationEnabled = true},
        UserInputService = {GetLastInputType = function() return "Mouse" end}, isGamepadInput = function() return false end,
        Vector2 = {zero = {X = 0, Y = 0}, new = function(x, y) return {X = x, Y = y} end},
        UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end},
        TextService = {GetTextSize = function(_, _, size) return {Y = size == 12 and 18 or 100} end}}
    local run, request, selectClose, persistent, finishClue = luau.load(source:sub(a, headerEnd - 1) .. "\n" .. source:sub(resizeStart, resizeEnd - 1) .. [[
        return updateHeaderNotice, function(p, r) pending, recovering = p, r end,
            function() GuiService.SelectedObject = close end, function() return feedbackPersistent end,
            function() selectedClue = nil end
    ]], {environment = e})()
    run()
    assert(feedback.Position.X.Offset >= 678 * 0.63 and feedback.Size.X.Scale == 0)
    assert(feedback.Size.Y.Offset == 64 and feedback.CanvasSize.Y.Offset == 112 and persistent())
    assert(e.noticeGuide.Visible and e.noticeGuide.Position.X.Offset == feedback.Position.X.Offset)
    assert(stage.CanvasPosition.Y == 17 and stage.Position.Y.Offset >= e.noticeGuide.Position.Y.Offset + 20)
    selectClose() run()
    assert(e.keyboardGuide.Visible and e.keyboardGuide.Position.X.Offset == feedback.Position.X.Offset)
    assert(stage.Position.Y.Offset >= e.keyboardGuide.Position.Y.Offset + e.keyboardGuide.Size.Y.Offset)
    finishClue() run()
    assert(feedback.Visible and feedback.Position.X.Offset >= 678 * 0.63, "confirmed discovery retains the side notice")
    request(true, false) run()
    assert(not feedback.Visible and hint.Visible and hint.Size.X.Scale == 1 and hint.Size.X.Offset == -124)
    request(false, true) run()
    assert(e.recoveryNotice.Visible and not hint.Visible and stage.CanvasPosition.Y == 17)
end
print("CurioLandscapeAnswers: preview, 44px actions, scrolling and notice geometry passed with doubles")
