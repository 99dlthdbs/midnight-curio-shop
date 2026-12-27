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

for _, width in {560, 565, 568, 599, 600, 640, 677, 678, 772} do
    for _, height in {96, 120, 142, 154, 160, 166, 178, 186, 198, 200, 232, 260} do
        for _, item in {"musicBox", "pocketWatch"} do
            for _, clue in {"mark", "repair"} do
              for _, fits in {true, false} do
               for _, measuredTipHeight in {32, 100} do
                local buttons = {}
                local answers = clue == "repair" and {"한 줄", "두 줄", "세 줄"}
                    or item == "pocketWatch" and {"★\n별", "◆\n마름모", "●\n원"}
                    or {"점, 마름모, 점", "마름모, 점, 마름모", "점, 점, 마름모"}
                for _, text in answers do
                    local face = {}
                    table.insert(buttons, {
                        Text = text, TextSize = 14, Font = "font", face = face,
                        IsA = function(_, kind) return kind == "TextButton" end,
                        GetAttribute = function(_, key)
                            if key == "AnswerClue" then return clue end
                            return key == "HasSymbols" and item == "musicBox" and clue == "mark"
                        end,
                        FindFirstChild = function(_, name) return name == "CompactFace" and face or nil end,
                    })
                end
                local stage = {AbsoluteSize = {X = width, Y = height}, AbsolutePosition = {X = 0}, CanvasPosition = {Y = 19}}
                local measuredWidths = {}
                local env = {stage = stage, Layout = Layout, selectedClue = clue, helpReading = false,
                    state = {phase = "inspect", itemId = item, discovered = {mark = false, repair = false}},
                    helpPanel = {AbsoluteSize = {X = math.clamp(width * 0.2, 108, 160)}, AbsolutePosition = {X = 12}},
                    purse = node("돈"), speech = node("손님"), tip = node(), decline = node(), found = node(), preview = node(),
                    actions = {GetChildren = function() return buttons end}, layout = {},
                    isWatch = function(s) return s.itemId == "pocketWatch" end, updateHeaderNotice = function() end,
                    TextService = {GetTextSize = function(_, text, _, _, bounds)
                        for _, answer in answers do if text == answer then table.insert(measuredWidths, bounds.X) return {Y = fits and 32 or 100} end end
                        if text:find("밀어", 1, true) then return {Y = measuredTipHeight} end
                        return {Y = 32}
                    end},
                    Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                    UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end, fromScale = function(x, y) return dim(x, 0, y, 0) end},
                    Enum = {FillDirection = {Vertical = "vertical", Horizontal = "horizontal"}}}
                env.found.Visible = false
                local api = luau.load(source:sub(first, last - 1) .. "\nreturn reflow, function() return positions end, function(v) helpReading = v end", {environment = env})
                local run, getPositions, setHelp = api()
                run()
                local p = getPositions()
                assert(p.landscapeAnswers and p.landscapeRow == fits)
                local originalTipX, originalTipWidth, originalTipHeight = env.tip.Position.X.Scale, env.tip.Size.X.Scale, env.tip.Size.Y.Offset
                assert(env.layout.FillDirection == (fits and "horizontal" or "vertical"))
                local question = clue == "repair" and "수선 자국은 몇 줄일까요?"
                    or item == "pocketWatch" and "시계 표시와 같은 모양을 골라요" or "뚜껑 표시와 같은 모양을 골라요"
                assert(env.tip.Text:sub(1, #question) == question and env.tip.Text:find("밀어", 1, true))
                assert(env.preview.Position.X.Scale == 0.5 and p.actionsTop >= p.previewBottom + 8)
                assert(p.actionsTop >= p.tipTop + env.tip.Size.Y.Offset + 8)
                if fits and height >= 180 and env.tip.Size.Y.Offset <= height - 100 then
                    assert(p.actionsTop + p.actionsHeight <= p.tipTop + height - 20, "answer row leaves a lower safety margin")
                    local staleOffset = math.max(0, p.tipTop - 20)
                    local safeOffset = Layout.ensureActionsVisible(p, height, staleOffset, true)
                    assert(p.actionsTop + p.actionsHeight <= safeOffset + height - 20, "automatic focus restores the lower margin")
                end
                local buttonWidth = buttons[1].Size.X.Scale * (env.actions.Size.X.Scale * width) + buttons[1].Size.X.Offset
                local buttonHeight = buttons[1].Size.Y.Scale * env.actions.Size.Y.Offset + buttons[1].Size.Y.Offset
                assert(buttonWidth >= 44 and buttonHeight >= 44)
                if fits then assert(buttons[1].face.Position.X.Scale == 0.5 and buttons[1].face.Size.X.Offset <= buttonWidth) end
				local required = (fits and 32 or 100) + (item == "musicBox" and clue == "mark" and (fits and 12 or 28) or (fits and 0 or 12))
				assert(buttonHeight - (fits and 4 or 0) >= required, "text and symbol space fit inside the visible face")
                if not fits then
                    assert(math.abs(measuredWidths[#measuredWidths] - (math.min(820, width * 0.76) - 12)) < 0.001, "fallback measures the full answer width")
                    assert(p.actionsHeight == 3 * buttonHeight + 16)
                end
                if fits then assert(3 * buttonWidth + 16 <= env.actions.Size.X.Scale * width, "answer hit areas must not overlap") end
                local scroll = Layout.ensureActionsVisible(p, height, 0, true)
                assert(p.previewTop >= scroll and p.previewBottom <= scroll + height)
                assert(p.tipTop >= scroll and p.tipTop < scroll + height, "the question starts in the first view")
                if env.tip.Size.Y.Offset <= height then assert(p.tipTop + env.tip.Size.Y.Offset <= scroll + height) end
                if fits and p.actionsTop + p.actionsHeight - p.tipTop <= height then assert(p.actionsTop + p.actionsHeight <= scroll + height) end
                local bottom = p.canvasHeight - height
                assert(p.actionsTop + p.actionsHeight <= bottom + height, "last answer is reachable by scrolling")
                if not fits then
                    for index = 1, 3 do
                        local rowTop = p.actionsTop + (index - 1) * (buttonHeight + 8)
                        local atStart = math.clamp(rowTop, 0, bottom)
                        local atEnd = math.clamp(rowTop + buttonHeight - height, 0, bottom)
                        assert(rowTop >= atStart and rowTop < atStart + height)
                        assert(rowTop + buttonHeight <= atEnd + height)
                        if buttonHeight <= height then assert(rowTop >= atEnd) end
                    end
                end
                assert(stage.CanvasPosition.Y == 19, "reflow must preserve the manual scroll")
                setHelp(true) run()
                if fits then assert(buttons[1].face.Position.X.Scale == 0.5 and buttons[1].face.Size.X.Offset <= buttonWidth) end
                assert(stage.CanvasPosition.Y == 19, "opening help must not make reflow discard manual scroll")
                assert(math.abs(env.tip.Position.X.Scale - originalTipX) < 0.00001 and math.abs(env.tip.Size.X.Scale - originalTipWidth) < 0.00001 and env.tip.Size.Y.Offset == originalTipHeight,
                    "landscape information must preserve the already clear question geometry")
                local helpPositions = getPositions()
                assert(helpPositions.landscapeAnswers and helpPositions.tipTop == p.tipTop and helpPositions.previewTop == p.previewTop,
                    "opening information keeps the question and preview at the same scroll coordinates")
                local panelRight = 12 + math.clamp(width * 0.2, 108, 160)
                local helpPreviewLeft = (env.preview.Position.X.Scale - env.preview.Size.X.Scale / 2) * width
                local helpTipLeft = (env.tip.Position.X.Scale - env.tip.Size.X.Scale / 2) * width
                assert(helpPreviewLeft >= panelRight + 8 - 0.001 and helpTipLeft >= panelRight + 8 - 0.001,
                    "the information panel must not cover preview or question")
                local helpHeight = buttons[1].Size.Y.Scale * env.actions.Size.Y.Offset + buttons[1].Size.Y.Offset
                assert(helpHeight >= required, "the answer text remains readable with the information panel open")
                if not fits then
                    assert(env.layout.FillDirection == "vertical" and helpPositions.actionsHeight >= 3 * helpHeight + 16)
                    assert(helpPositions.actionsTop + helpPositions.actionsHeight <= helpPositions.canvasHeight)
                end
                setHelp(false) run()
                stage.CanvasPosition.Y = scroll
                setHelp(true) run()
                helpPositions = getPositions()
                assert(stage.CanvasPosition.Y == scroll and helpPositions.tipTop >= scroll)
                assert(helpPositions.previewTop >= scroll and helpPositions.previewBottom <= scroll + height,
                    "opening information after automatic focus leaves the item visible")
                if env.tip.Size.Y.Offset <= height then assert(helpPositions.tipTop + env.tip.Size.Y.Offset <= scroll + height) end
                if fits and helpPositions.actionsTop + helpPositions.actionsHeight - helpPositions.tipTop <= height then assert(helpPositions.actionsTop + helpPositions.actionsHeight <= scroll + height) end
               end
              end
            end
        end
    end
end

-- The visible answer face is inset while the button and its selection target
-- keep their full dimensions, including for the music-box symbols.
do
    local visualStart = assert(source:find("local function compactAnswer(", 1, true))
    local visualEnd = assert(source:find("\nlocal start =", visualStart, true))
    local face
    local node = {Text = "점, 마름모, 점", TextSize = 14, ZIndex = 2,
        SetAttribute = function(self, key, value) self[key] = value end}
    local visualEnv = {textLabel = function(_, name, label) assert(name == "CompactFace") face = {Text = label} return face end,
        UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end, fromScale = function(x, y) return dim(x, 0, y, 0) end},
        Enum = {TextYAlignment = {Bottom = "bottom", Center = "center"}}, palette = {cream = 1}, rounded = function() end}
    local visual = luau.load(source:sub(visualStart, visualEnd - 1) .. "\nreturn compactAnswer", {environment = visualEnv})()
    visual(node, true)
    assert(node.CompactVisual and node.BackgroundTransparency == 1 and node.TextTransparency == 1)
    assert(face.Text == node.Text and face.TextSize == 14 and face.TextYAlignment == "bottom")
    assert(face.Position.X.Offset == 0 and face.Position.Y.Offset == 0 and face.Size.X.Offset == 0 and face.Size.Y.Offset == 0)
    assert(face.ZIndex == node.ZIndex + 1 and source:find("shape.ZIndex = choice.ZIndex + 2", 1, true))
    visual(node, false)
    assert(face.TextYAlignment == "center")
end

-- The actual selection handler scrolls a focused lower answer into view when
-- the stage is too short for all three rows; it does not change the selection.
do
    local buttonStart = assert(source:find("local function makeButton(", 1, true))
    local buttonEnd = assert(source:find("\n-- Small native shapes", buttonStart, true))
    local stage = {Visible = true, AbsolutePosition = {Y = 0}, AbsoluteSize = {Y = 200},
        CanvasPosition = {Y = 200}, CanvasSize = {Y = {Offset = 600}}}
    local selected, recorded
    local node = {Activated = {Connect = function() end}, SelectionGained = {Connect = function(_, fn) selected = fn end},
        AbsolutePosition = {Y = 160}, AbsoluteSize = {Y = 72}, IsDescendantOf = function(_, parent) return parent == stage end}
    local env = {stage = stage, Instance = {new = function() return node end}, palette = {cream = 1, ink = 2},
        Enum = {Font = {GothamBold = 1}, GuiNavigationDirection = {None = 0}},
        UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim}, Vector2 = {new = function(x, y) return {X = x, Y = y} end},
        rounded = function() end, recordSelectionScroll = function(n) recorded = n end}
    local make = luau.load(source:sub(buttonStart, buttonEnd - 1) .. "\nreturn makeButton", {environment = env})()
    assert(make(stage, "Answer3", "세 줄", function() end) == node)
    selected(0)
    assert(stage.CanvasPosition.Y == 232 and recorded == node)
    stage.AbsoluteSize.Y = 96
    stage.CanvasPosition.Y = 200
    node.AbsolutePosition.Y = 128
    node.AbsoluteSize.Y = 134
    selected(0)
    assert(stage.CanvasPosition.Y == 328 and recorded == node, "an oversized focused answer starts at its first line")
end

-- Reflowing an already focused oversized answer around an information-panel
-- transition reveals its beginning unless a later manual scroll took over.
do
    local focusStart = assert(source:find("local function recordSelectionScroll(", 1, true))
    local focusEnd = assert(source:find("\nlocal function rounded(", focusStart, true))
    for _, item in {"musicBox", "pocketWatch"} do
        for _, clue in {"mark", "repair"} do
            for _, manual in {false, true} do
                local jobs = {}
                local stage = {Visible = true, AbsolutePosition = {Y = 0}, AbsoluteSize = {X = 677, Y = 96},
                    CanvasPosition = {X = 0, Y = 200}, CanvasSize = {Y = {Offset = 1000}}}
                local node = {Visible = true, Active = true, Selectable = true, Parent = stage,
                    AbsoluteSize = {Y = 134}, AbsolutePosition = {Y = 0}, IsDescendantOf = function(_, p) return p == stage end}
                local gui = {SelectedObject = node}
                local e = {stage = stage, GuiService = gui, state = {phase = "inspect", itemId = item}, selectedClue = clue,
                    selectionRevision = 1, sizeRevision = 1, scrollRevision = 1, viewEpoch = 1,
                    helpRefocusGeneration = 0, focusContextRevision = 0, baselineGeneration = 0,
                    Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                    task = {defer = function(fn) table.insert(jobs, fn) end}}
                local api = luau.load(source:sub(focusStart, focusEnd - 1) .. [[
                    return {record = recordSelectionScroll, capture = captureHelpFocus, queue = queueHelpFocus,
                        help = function(v) helpReading = v end, scroll = function() scrollRevision += 1 end}
                ]], {environment = e})()
                local function flush() while #jobs > 0 do table.remove(jobs, 1)() end end
                api.record(node) flush()
                local ticket = assert(api.capture())
                api.help(true)
                node.AbsolutePosition.Y = 128
                api.queue(ticket, true)
                if manual then stage.CanvasPosition = {X = 0, Y = 235} api.scroll() end
                flush()
                assert(stage.CanvasPosition.Y == (manual and 235 or 328) and gui.SelectedObject == node)
            end
        end
    end
end

-- A selected clue keeps notices to the right, including with information open;
-- pending, recovery, portrait and extremely short screens retain the old path.
local a = assert(source:find("local function compactClueHeader()", 1, true))
local b = assert(source:find("\nupdateHeaderNotice = function()", a, true))
local env = {viewportMeasure = {AbsoluteSize = {X = 678, Y = 316}}, state = {phase = "inspect"}, selectedClue = "mark", stage = {Visible = true}, pending = false, recovering = false, helpReading = false, Layout = Layout}
local geometry, flags = luau.load(source:sub(a, b - 1) .. [[
    return compactClueHeader, function(p, r, h, clue) pending, recovering, helpReading, selectedClue = p, r, h, clue end
]], {environment = env})()
local left, width = geometry()
assert(left >= 678 * 0.63 and left + width <= 678 - 70)
flags(true, false, false, "mark") assert(geometry() == nil)
flags(false, true, false, "mark") assert(geometry() == nil)
flags(false, false, true, "mark") assert(geometry() ~= nil)
flags(false, false, false, nil) assert(geometry() ~= nil, "the basic tool screen keeps the compact header")
env.state.phase = "negotiate"
for _, busy in {{false,false},{true,false},{false,true}} do
    flags(busy[1],busy[2],false,nil)
    local tradeLeft, tradeWidth = geometry()
    assert(tradeLeft >= 678 * 0.65 and tradeLeft + tradeWidth <= 678 - 70, "trade and recovery notices leave the center clear")
end
flags(false,false,false,nil)
env.state.phase = "inspect"
flags(false, false, false, "repair")
env.viewportMeasure.AbsoluteSize = {X = 565, Y = 338} assert(geometry() ~= nil)
env.viewportMeasure.AbsoluteSize = {X = 559, Y = 338} assert(geometry() == nil)
env.viewportMeasure.AbsoluteSize = {X = 320, Y = 568} assert(geometry() == nil)
env.viewportMeasure.AbsoluteSize = {X = 640, Y = 200} assert(geometry() == nil)
env.viewportMeasure.AbsoluteSize = {X = 1081, Y = 660}
for _, busy in {{false, false}, {true, false}, {false, true}} do
    flags(busy[1], busy[2], false, "mark")
    local wideLeft, wideWidth = geometry()
    assert(wideLeft >= 1081 * 0.71 and wideLeft + wideWidth <= 1081 - 70,
        "wide notices and recovery remain outside the central face area")
end

-- Exercise the real notice update and sizing together, including restoration
-- when a request or recovery takes precedence over a clue result.
do
    local headerEnd = assert(source:find("\nlocal purse =", b, true))
    local resizeStart = assert(source:find("resizeFeedback = function()", headerEnd, true))
    local resizeEnd = assert(source:find('\nfeedback:GetPropertyChangedSignal("AbsoluteSize")', resizeStart, true))
    local viewportStart = assert(source:find('viewportMeasure:GetPropertyChangedSignal("AbsoluteSize")', resizeEnd, true))
    local viewportEnd = assert(source:find("\n-- Stack the status row", viewportStart, true))
    local stage = {Visible = true, CanvasPosition = {Y = 17}, CanvasSize = dim(0, 0, 0, 800),
        AbsoluteSize = {X = 678, Y = 220}, Position = dim(0, 0, 0, 60), Size = dim(1, 0, 1, -60)}
    local close = {}
    local feedback = {Visible = true, Position = dim(0, 110, 0, 12), Size = dim(1, -178, 0, 42), AbsoluteSize = {X = 175}}
    local hint = {Visible = false, Position = dim(.5, 21, 0, 12), Size = dim(1, -178, 0, 42), AbsoluteSize = {X = 175}}
    local e = {stage = stage, viewportMeasure = {AbsoluteSize = {X = 678, Y = 316}},
        selectedClue = "mark", state = {phase = "inspect"}, pending = false, recovering = false, helpReading = false,
        feedback = feedback, feedbackText = {Text = "긴 결과", TextSize = 14, Font = "font"}, feedbackNumber = 0, feedbackPersistent = false,
        scrollHint = hint, scrollHintText = {Text = "", TextSize = 14, Font = "font"}, scrollHintLimit = {MaxSize = {X = 10000}},
        statusMessage = "", recoveryNotice = {}, help = {}, close = close, customerBubble = {},
        keyboardGuide = {Visible = false, Size = dim(1, -124, 0, 24), AbsoluteSize = {X = 175}}, noticeGuide = {},
        Layout = Layout, GuiService = {GuiNavigationEnabled = true},
        UserInputService = {GetLastInputType = function() return "Mouse" end}, isGamepadInput = function() return false end,
        Vector2 = {zero = {X = 0, Y = 0}, new = function(x, y) return {X = x, Y = y} end},
        UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end, fromScale = function(x, y) return dim(x, 0, y, 0) end},
        TextService = {GetTextSize = function(_, _, size) return {Y = size == 12 and 18 or 100} end}}
    local viewportChanged
    function e.viewportMeasure:GetPropertyChangedSignal(name)
        assert(name == "AbsoluteSize") return {Connect = function(_, fn) viewportChanged = fn end}
    end
    local run, request, selectClose, persistent, finishClue, backToClue, setHelp, expireFeedback = luau.load(source:sub(a, headerEnd - 1) .. "\n" .. source:sub(resizeStart, resizeEnd - 1)
        .. "\n" .. source:sub(viewportStart, viewportEnd - 1) .. [[
        return updateHeaderNotice, function(p, r) pending, recovering = p, r end,
            function() GuiService.SelectedObject = close end, function() return feedbackPersistent end,
            function() selectedClue = nil end,
            function() selectedClue = "mark" feedback.Visible = false GuiService.SelectedObject = nil end,
            function(v) helpReading = v end,
            function() feedback.Visible = false end
    ]], {environment = e})()
    run()
    assert(feedback.Position.X.Offset >= 678 * 0.63 and feedback.Size.X.Scale == 0)
    assert(feedback.Size.Y.Offset == 64 and feedback.CanvasSize.Y.Offset == 112 and persistent())
    assert(e.noticeGuide.Visible and e.noticeGuide.Position.X.Offset == feedback.Position.X.Offset)
    assert(stage.CanvasPosition.Y == 17 and stage.Position.Y.Offset >= e.noticeGuide.Position.Y.Offset + 20)
    e.viewportMeasure.AbsoluteSize = {X = 565, Y = 338}
    assert(viewportChanged) viewportChanged()
    assert(feedback.Position.X.Offset == math.floor(565 * 0.72) and feedback.Size.X.Offset == 565 - math.floor(565 * 0.72) - 70,
        "a later viewport size event must move and resize the notice")
    assert(stage.CanvasPosition.Y == 17)
    e.viewportMeasure.AbsoluteSize = {X = 678, Y = 316}
    viewportChanged()
    local oldHeader = stage.Position.Y.Offset
    setHelp(true) run()
    assert(feedback.Position.X.Offset >= 678 * 0.63 and stage.Position.Y.Offset == oldHeader and stage.CanvasPosition.Y == 17)
    setHelp(false) run()
    selectClose() run()
    assert(not e.keyboardGuide.Visible, "unrelated focus does not show key instructions")
    finishClue() run()
    assert(feedback.Visible and feedback.Position.X.Offset >= 678 * 0.63, "confirmed discovery retains the side notice")
    expireFeedback() run()
    assert(hint.Position.X.Offset >= 678 * 0.72, "the basic screen remains compact after feedback expires")
    for _, item in {"musicBox", "pocketWatch"} do
        for _, clue in {"mark", "repair"} do
            e.state.itemId = item
            e.state.discovered = {mark = clue == "mark", repair = clue == "repair"}
            run()
            assert(e.customerBubble.Visible and e.help.Visible and e.customerBubble.Text == "공개 가격은\n가격·사연에서",
                "confirmed discovery points to the available price and story panel")
        end
    end
    e.state.discovered = {mark = false, repair = false}
    run()
    assert(e.customerBubble.Text == "이거 봐 주실래요?", "undiscovered clues do not receive a discovery prompt")
    backToClue() run()
    assert(e.noticeGuide.Visible and hint.Visible, "overflowing answers have a scroll cue before any response")
    e.viewportMeasure.AbsoluteSize = {X = 1081, Y = 660}
    viewportChanged()
    local wideLeft = math.floor(1081 * 0.72)
    assert(hint.Position.X.Offset - hint.Size.X.Offset / 2 == wideLeft and not e.customerBubble.Visible,
        "the wide greeting moves aside without adding a second bubble")
    assert(e.noticeGuide.Position.X.Offset == wideLeft and stage.CanvasPosition.Y == 17)
    feedback.Visible = true
    run()
    assert(feedback.Position.X.Offset == wideLeft and e.noticeGuide.Position.X.Offset == wideLeft,
        "discovery feedback and its scroll guide stay beside the face")
    request(true, false) run()
    assert(hint.Visible and hint.Position.X.Offset - hint.Size.X.Offset / 2 == wideLeft)
    request(false, true) run()
    assert(e.recoveryNotice.Visible and e.recoveryNotice.Position.X.Offset == wideLeft and e.recoveryNotice.Size.X.Offset >= 44)
    assert(stage.CanvasPosition.Y == 17, "wide notice changes do not reset user scroll")
    request(false, false)
    e.viewportMeasure.AbsoluteSize = {X = 678, Y = 316}
    viewportChanged()
    request(true, false) run()
    assert(not feedback.Visible and hint.Visible and hint.Size.X.Scale == 1 and hint.Size.X.Offset == -124)
    request(false, true) run()
    assert(e.recoveryNotice.Visible and not hint.Visible and stage.CanvasPosition.Y == 17)
end

-- The actual result focus helper returns to the preview instead of the lower guidance.
do
    local start = assert(source:find("focusPreview = function()", 1, true))
    local finish = assert(source:find("\nfocusMessage = function()", start, true))
    local stage = {AbsoluteSize = {Y = 198}, CanvasPosition = {Y = 316}}
    local env = {stage = stage, positions = {previewTop = 49, previewBottom = 155, canvasHeight = 700}, Layout = Layout,
        Vector2 = {new = function(x, y) return {X = x, Y = y} end}, scrollRevision = 7}
    local run = luau.load(source:sub(start, finish - 1) .. "\nreturn focusPreview", {environment = env})()
    run()
    assert(stage.CanvasPosition.Y == 49 and stage.CanvasPosition.Y + 198 >= env.positions.previewBottom)
end
print("CurioLandscapeAnswers: preview, 44px actions, scrolling and notice geometry passed with doubles")
