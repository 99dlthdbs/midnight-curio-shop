local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rules = require("../src/shared/CurioRules")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local helpText\n", 1, true))
local last = assert(source:find("\npreview =", first, true))
local function run(change)
    local stage = {Visible = true, CanvasPosition = {X = 0, Y = 15}}
    local gui = {SelectedObject = {}}
    local infoValues = {Visible = false, CanvasPosition = {X = 0, Y = 9}}
    local info
    info = setmetatable({}, {__index = infoValues, __newindex = function(_, key, value)
        if key == "Visible" and not value and gui.SelectedObject == info then gui.SelectedObject = {Name = "Decline"} end
        infoValues[key] = value
    end})
    local panelChild = {IsDescendantOf = function(_, parent) return parent == info end}
    local updates, transfers = 0, 0
    local env = {stage = stage, helpPanel = info, helpPanelText = {}, GuiService = gui,
        state = {phase = "inspect", discovered = {mark = true, repair = false}, disclosed = {mark = false, repair = false}}, speech = {Text = "기존 대사"}, Rules = rules,
        Vector2 = {zero = {X = 0, Y = 0}}, help = {Visible = true, Selectable = true, FindFirstChild = function() return nil end},
        close = {Visible = true, Selectable = true},
        updateHeaderNotice = function() updates += 1 end,
        keyboardEntry = {transfer = function(_, from, to) assert(from == info and to == env.help) transfers += 1 end}}
    env.keyboardEntry.transfer = function(_, from, to) assert((from == info or from == panelChild) and to == env.help) transfers += 1 end
    local api = luau.load(source:sub(first, last - 1) .. [[
        return {open = showHelp, dismiss = dismissHelp, reading = function() return helpReading end,
            setPhase = function(v) state.phase = v end, setBusy = function(p, r) pending, recovering = p, r end}
    ]], {environment = env})()
    local initialSelection = gui.SelectedObject
    api.open()
    assert(api.reading() and info.Visible and info.CanvasPosition.Y == 0 and updates == 1)
    assert(stage.CanvasPosition.Y == 15 and env.speech.Text == "기존 대사" and gui.SelectedObject == initialSelection)
    assert(env.helpPanelText.Text:find("표시 공개 +20코인", 1, true) and env.helpPanelText.Text:find("자국 공개 -20코인", 1, true))
    assert(env.helpPanelText.Text:find("아래로 밀어 더 보기", 1, true), "long information identifies the scroll path")
    assert(env.helpPanelText.Text:find("이름표는 표시", 1, true) and env.helpPanelText.Text:find("빈 원은 아직 못 찾음", 1, true), "icon help remains available on request")
    assert(env.helpPanelText.Text:find("표시 찾음, 자국 아직 못 찾음", 1, true), "help reports actual state in words")
    if change == "scroll" then stage.CanvasPosition = {X = 0, Y = 100}
    elseif change == "focus" then gui.SelectedObject = {}
    elseif change == "panel-focus" then gui.SelectedObject = info
    elseif change == "child-focus" then gui.SelectedObject = panelChild
    elseif change == "resize" then stage.AbsoluteSize = {X = 772, Y = 196}
    elseif change == "phase" then api.setPhase("negotiate")
    elseif change == "pending" then api.setBusy(true, false)
    elseif change == "recovering" then api.setBusy(false, true)
    elseif change == "close" then stage.Visible = false
    elseif change == "new-message" then env.speech.Text = "새 오류"
    elseif change == "panel-scroll" then info.CanvasPosition = {X = 0, Y = 75} end
    local beforePosition, beforeSelection = stage.CanvasPosition, gui.SelectedObject
    api.dismiss()
    assert(not api.reading() and not info.Visible and updates == 2)
    assert(stage.CanvasPosition == beforePosition, change .. " must not move the stage")
    if change == "panel-focus" or change == "child-focus" then assert(gui.SelectedObject == env.help and transfers == 1)
    else assert(gui.SelectedObject == beforeSelection and transfers == 0) end
    assert(env.speech.Text == (change == "new-message" and "새 오류" or "기존 대사"))
end
for _, change in {"none", "scroll", "focus", "panel-focus", "child-focus", "resize", "phase", "pending", "recovering", "close", "new-message", "panel-scroll"} do run(change) end
local resizeFirst = assert(source:find("local function resizeHelpPanel()", 1, true))
local resizeLast = assert(source:find('\nhelpPanel:GetPropertyChangedSignal("AbsoluteSize")', resizeFirst, true))
local measuredWidth
local panel = {AbsoluteSize = {X = 108}, CanvasPosition = {Y = 37}}
local panelText = {Text = "상세 안내", TextSize = 14, Font = "GothamBold"}
local resize = luau.load(source:sub(resizeFirst, resizeLast - 1) .. "\nreturn resizeHelpPanel", {environment = {
    helpPanel = panel, helpPanelText = panelText, helpPanelLimit = {},
    Vector2 = {new = function(x, y) return {X = x, Y = y} end},
    UDim2 = {new = function(_, x, _, y) return {X = {Offset = x}, Y = {Offset = y}} end,
        fromOffset = function(x, y) return {X = {Offset = x}, Y = {Offset = y}} end},
    TextService = {GetTextSize = function(_, _, _, _, bounds) measuredWidth = bounds.X return {Y = 260} end},
}})()
resize()
assert(measuredWidth == 96 and panel.CanvasSize.Y.Offset == 272 and panelText.Size.Y.Offset == 260)
assert(panel.CanvasPosition.Y == 37, "resizing must keep the panel reading position")
panel.AbsoluteSize.X = 154
resize()
assert(measuredWidth == 142 and panel.CanvasPosition.Y == 37)
do
    -- Model the engine clamping the real layout's canvas after text reflows.
    -- A later resize must keep the current valid position, including any
    -- deliberate user movement after the clamp, rather than restore a stale one.
    for _, item in {"musicBox", "pocketWatch"} do
        for _, clue in {"mark", "repair"} do
            for _, userOffset in {false, 170} do
                local values = {AbsoluteSize = {X = 113, Y = 220}, CanvasPosition = {X = 0, Y = 394}}
                local info = setmetatable({}, {__index = values, __newindex = function(_, key, value)
                    values[key] = value
                    if key == "CanvasSize" then
                        values.CanvasPosition = {X = 0, Y = math.min(values.CanvasPosition.Y, math.max(0, value.Y.Offset - values.AbsoluteSize.Y))}
                    end
                end})
                local label = {Text = "사연", TextSize = 14, Font = "font"}
                local stage, selection = {CanvasPosition = {Y = 12}}, {}
                local e = {helpPanel = info, helpPanelText = label, stage = stage,
                    state = {itemId = item}, selectedClue = clue, GuiService = {SelectedObject = selection},
                    Vector2 = {new = function(x,y) return {X=x,Y=y} end},
                    UDim2 = {new = function(_,x,_,y) return {X={Offset=x},Y={Offset=y}} end,
                        fromOffset = function(x,y) return {X={Offset=x},Y={Offset=y}} end},
                    TextService = {GetTextSize = function(_,_,_,_,bounds) return {Y = bounds.X < 120 and 602 or 554} end}}
                local resize = luau.load(source:sub(resizeFirst, resizeLast - 1) .. "\nreturn resizeHelpPanel", {environment=e})()
                resize()
                assert(info.CanvasSize.Y.Offset - 220 == 394 and info.CanvasPosition.Y == 394)
                values.AbsoluteSize = {X = 135, Y = 220}
                resize()
                assert(info.CanvasSize.Y.Offset - 220 == 346 and info.CanvasPosition.Y == 346, "out of range position must clamp")
                if userOffset then info.CanvasPosition = {X = 0, Y = userOffset} end
                values.AbsoluteSize = {X = 113, Y = 220}
                resize()
                assert(info.CanvasPosition.Y == (userOffset or 346), "valid reading position must not jump on return")
                assert(stage.CanvasPosition.Y == 12 and e.GuiService.SelectedObject == selection, "resize must preserve stage and focus")
            end
        end
    end
end
do
    -- The compact inspect view appends its real information nodes inside the
    -- pane without changing either the user's reading or outer scene scroll.
    local info = {AbsoluteSize = {X = 113}, CanvasPosition = {Y = 80}}
    local label = {Text = "긴 안내", TextSize = 14, Font = "font"}
    local decline = {Parent = info, Visible = true, Text = "안 살래요", TextSize = 16, Font = "font"}
    local money = {Parent = info, Visible = true, Text = "잔액", TextSize = 14, Font = "font"}
    local story = {Parent = info, Visible = true, Text = "긴 사연", TextSize = 16, Font = "font"}
    local hidden = {Parent = info, Visible = false, Text = "미발견", TextSize = 14, Font = "font"}
    local detail = {Parent = info, Visible = true, Text = "확인한 단서", TextSize = 17, Font = "font"}
    local outer = {CanvasPosition = {Y = 250}}
    local e = {helpPanel = info, helpPanelText = label, stage = outer,
        figma = {mode = true, decline = decline, detailsNodes = {money, story, decline, hidden, detail}},
        Vector2 = {zero = {X = 0, Y = 0}, new = function(x,y) return {X=x,Y=y} end},
        UDim2 = {new = function(_,x,_,y) return {X={Offset=x},Y={Offset=y}} end,
            fromOffset = function(x,y) return {X={Offset=x},Y={Offset=y}} end},
        TextService = {GetTextSize = function(_,text) return {Y = text == "긴 사연" and 210 or 45} end}}
    local layoutPane = luau.load(source:sub(resizeFirst, resizeLast - 1) .. "\nreturn resizeHelpPanel", {environment=e})()
    layoutPane()
    assert(decline.Size.Y.Offset == 44 and label.Position.Y.Offset == 58)
    assert(story.Size.Y.Offset >= 222 and detail.Position.Y.Offset > story.Position.Y.Offset)
    assert(info.CanvasSize.Y.Offset > detail.Position.Y.Offset + detail.Size.Y.Offset)
    assert(info.CanvasPosition.Y == 80 and outer.CanvasPosition.Y == 250)
end

-- Trade stories are one short customer utterance; unusually long text remains scrollable.
for _, phase in {"negotiate", "counter"} do
    for _, width in {113, 135, 160} do
        local measuredHeight = 54
        local testPanel = {AbsoluteSize = {X = width}, CanvasPosition = {Y = 0}}
        local testText = {Text = "손님: 이야기", TextSize = 14, Font = "font"}
        local limit = {}
        testPanel.FindFirstChildOfClass = function() return limit end
        local run, setReading = luau.load(source:sub(resizeFirst, resizeLast - 1) .. [[
            return resizeHelpPanel, function(value) helpReading = value end
        ]], {environment = {
            state = {phase = phase}, helpReading = true, helpPanel = testPanel, helpPanelText = testText, helpPanelLimit = limit,
            Vector2 = {new = function(x, y) return {X = x, Y = y} end},
            UDim2 = {new = function(_, x, _, y) return {X = {Offset = x}, Y = {Offset = y}} end,
                fromOffset = function(x, y) return {X = {Offset = x}, Y = {Offset = y}} end},
            TextService = {GetTextSize = function() return {Y = measuredHeight} end},
        }})()
        run()
        assert(limit.MaxSize.Y == 66 and testPanel.CanvasSize.Y.Offset == 66, "short speech fits its content")
        measuredHeight = 260
        run()
        assert(limit.MaxSize.Y == 120 and testPanel.CanvasSize.Y.Offset == 272, "long speech stays bounded and scrollable")
        setReading(false) run()
        assert(limit.MaxSize.Y == 220, "closing restores the existing information pane limit")
    end
end

local layout = require("../src/shared/CurioLayout")
local center, width = layout.previewFirstColumns(true)
for _, viewportWidth in {600, 772, 1200} do
    local panelRight = 12 + math.clamp(viewportWidth * 0.2, 108, 160)
    assert(panelRight < viewportWidth * (center - width / 2), "the panel must not cover the landscape preview hit area")
end
for _, viewportWidth in {240, 320, 360, 568, 600, 772, 1200} do
    local panelRight = 12 + math.clamp(viewportWidth * 0.2, 108, 160)
    for _, old in {{0.5, 0.9}, {0.5, 0.54}, {0.25, 0.44}, {0.5, 0.7}} do
        local x, span = layout.avoidHelpPanel(viewportWidth, old[1], old[2], panelRight)
        if span > 0 then
            assert((x - span / 2) * viewportWidth >= panelRight + 8 - 0.0001)
            assert((x + span / 2) * viewportWidth <= viewportWidth + 0.0001)
        end
    end
end
for _, viewportWidth in {240, 320, 360, 568, 600, 772} do
    for _, discovered in {false, true} do
        for _, clue in {false, true} do
            local side = layout.useSideBySide(viewportWidth, 196, true, clue)
            local p = layout.vertical(196, 42, 80, true, true, clue, 80, side, viewportWidth, discovered)
            local x, span = layout.columns(side)
            if p.previewFirst then x, span = layout.previewFirstColumns(p.sideTools) end
            local panelRight = 12 + math.clamp(viewportWidth * 0.2, 108, 160)
            local safeX, safeSpan = layout.avoidHelpPanel(viewportWidth, x, span, panelRight)
            assert(safeSpan * viewportWidth >= 44, "preview input must remain usable for each actual layout")
            assert((safeX - safeSpan / 2) * viewportWidth >= panelRight + 8 - 0.0001)
            local actionX, actionSpan = select(3, layout.columns(side))
            if p.sideTools then actionX, actionSpan = 0.88, 0.2 end
            local safeActionX, safeActionSpan = layout.avoidHelpPanel(viewportWidth, actionX, actionSpan, panelRight)
            local actionWidth = safeActionSpan * viewportWidth
            assert((safeActionX - safeActionSpan / 2) * viewportWidth >= panelRight + 8 - 0.0001)
            if p.sideTools then
                assert(actionWidth >= 44)
            else
                for _, hasSymbols in {false, true} do
                    local vertical, needed, rowHeight = layout.helpActionStack(viewportWidth, safeActionSpan, false, 3, hasSymbols)
                    local minimum = hasSymbols and 70 or 44
                    if vertical then
                        assert(actionWidth >= minimum, "stacked actions and their symbols must fit")
                        assert(rowHeight == (hasSymbols and 72 or 44))
                        local copy = table.clone(p)
                        layout.expandHelpActions(copy, needed)
                        assert(copy.actionsHeight >= needed and copy.canvasHeight >= copy.actionsTop + needed)
                        if copy.tipTop >= copy.actionsTop then assert(copy.tipTop >= copy.actionsTop + copy.actionsHeight) end
                        if copy.purseTop and copy.purseTop >= copy.actionsTop then assert(copy.purseTop >= copy.actionsTop + copy.actionsHeight) end
                    else
                        assert(actionWidth * 0.31 - 6 >= minimum)
                    end
                end
            end
        end
    end
end
print("CurioHelpScroll: independent panel preserves stage, speech and focus with doubles")
