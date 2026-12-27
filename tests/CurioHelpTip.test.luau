-- Deterministic text and geometry doubles; sizes here are injected stage sizes,
-- not measurements of an actual Studio or physical device.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Layout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function clueInstruction(", 1, true))
local last = assert(source:find("\nfocusInitial = function()", first, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local function node(text) return {Text = text or "", TextSize = 16, Font = "font", Visible = true} end
local function textHeight(text, size, width)
    local lines = 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
        lines += math.max(1, math.ceil(utf8.len(line) * size / math.max(1, width)))
    end
    return lines * 20
end

for _, width in {240, 320, 360, 500, 559, 560, 565, 568, 580, 599, 600, 677} do
    for _, height in {120, 200, 260} do
        for _, item in {"musicBox", "pocketWatch"} do
            for _, clue in {"mark", "repair"} do
                for _, long in {false, true} do
                    for _, discovered in {false, true} do
                        local panelWidth = math.clamp(width * 0.2, 108, 160)
                        local panelRight = 12 + panelWidth
                        local buttons, answers, tipBounds, injectedTipHeight = {}, {}, {}, nil
                        local labels = clue == "repair" and {"한 줄", "두 줄", "세 줄"}
                            or item == "pocketWatch" and {"★\n별", "◆\n마름모", "●\n원"}
                            or {"점, 마름모, 점", "마름모, 점, 마름모", "점, 점, 마름모"}
                        for _, text in labels do
                            answers[text] = true
                            local face = {}
                            table.insert(buttons, {Text = text, TextSize = 14, Font = "font", face = face,
                                IsA = function(_, kind) return kind == "TextButton" end,
                                GetAttribute = function(_, key)
                                    if key == "AnswerClue" then return clue end
                                    return key == "HasSymbols" and item == "musicBox" and clue == "mark"
                                end,
                                FindFirstChild = function(_, name) return name == "CompactFace" and face or nil end})
                        end
                        local stage = {AbsoluteSize = {X = width, Y = height}, AbsolutePosition = {X = 0}, CanvasPosition = {Y = 123}}
                        local env = {stage = stage, Layout = Layout, selectedClue = clue, helpReading = true,
                            state = {phase = "inspect", itemId = item, discovered = {mark = discovered, repair = false}},
                            helpPanel = {AbsoluteSize = {X = panelWidth}, AbsolutePosition = {X = 12}},
                            purse = node("돈"), speech = node("손님"), tip = node(), decline = node(), found = node(), preview = node(),
                            actions = {GetChildren = function() return buttons end}, layout = {},
                            isWatch = function(s) return s.itemId == "pocketWatch" end, updateHeaderNotice = function() end,
                            TextService = {GetTextSize = function(_, text, size, _, bounds)
                                if answers[text] then return {Y = long and 100 or 32} end
                                if text:find("밀어", 1, true) then
                                    table.insert(tipBounds, bounds.X)
                                    return {Y = injectedTipHeight or textHeight(text, size, bounds.X)}
                                end
                                return {Y = 32}
                            end},
                            Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                            UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end, fromScale = function(x, y) return dim(x, 0, y, 0) end},
                            Enum = {FillDirection = {Vertical = "vertical", Horizontal = "horizontal"}}}
                        env.found.Visible = discovered
                        local run, getPositions = luau.load(source:sub(first, last - 1) .. "\nreturn reflow, function() return positions end", {environment = env})()
                        run()
                        local p = getPositions()
                        local tipLeft = (env.tip.Position.X.Scale - env.tip.Size.X.Scale / 2) * width
                        local tipRight = (env.tip.Position.X.Scale + env.tip.Size.X.Scale / 2) * width
                        assert(tipLeft >= panelRight + 8 - 0.001 and tipRight <= width + 0.001, "information panel must not cover the question")
                        local actualTextWidth = math.max(1, env.tip.Size.X.Scale * width - 12)
                        assert(math.abs(tipBounds[#tipBounds] - actualTextWidth) < 0.001, "question must be measured at its displayed width")
                        assert(env.tip.Size.Y.Offset >= textHeight(env.tip.Text, env.tip.TextSize, actualTextWidth) + 8)
                        assert(p.tipTop + env.tip.Size.Y.Offset <= p.canvasHeight and p.actionsTop + (p.actionsHeight or 72) <= p.canvasHeight)
                        if width < 600 then assert(p.actionsTop >= p.tipTop + env.tip.Size.Y.Offset, "question must not overlap answers") end
                        local actionsWidth = env.actions.Size.X.Scale * width + env.actions.Size.X.Offset
                        local buttonWidth = buttons[1].Size.X.Scale * actionsWidth + buttons[1].Size.X.Offset
                        local buttonHeight = buttons[1].Size.Y.Scale * env.actions.Size.Y.Offset + buttons[1].Size.Y.Offset
                        assert(buttonWidth >= 44 and buttonHeight >= 44, "each answer retains a usable hit area")
						local reserve = p.landscapeAnswers and p.landscapeRow and (item == "musicBox" and clue == "mark" and 12 or 0) or (item == "musicBox" and clue == "mark" and 28 or 12)
                        assert(buttonHeight >= (long and 100 or 32) + reserve, "measured answer must fit its visible face")
                        local maxScroll = math.max(0, p.canvasHeight - height)
                        local startScroll = math.clamp(p.tipTop, 0, maxScroll)
                        local endScroll = math.clamp(p.actionsTop + (p.actionsHeight or 72) - height, 0, maxScroll)
                        assert(p.tipTop >= startScroll and p.tipTop < startScroll + height)
                        assert(p.actionsTop + (p.actionsHeight or 72) <= endScroll + height)
                        assert(stage.CanvasPosition.Y == 123, "reflow must preserve a manual scroll")
                        if width == 580 and height == 200 then
                            injectedTipHeight = 52 -- 60px question box after padding, matching the reported calculation.
                            run()
                            local left = (env.tip.Position.X.Scale - env.tip.Size.X.Scale / 2) * width
                            assert(env.tip.Size.Y.Offset == 60 and left >= 136 - 0.001)
                            assert(stage.CanvasPosition.Y == 123)
                        end
                    end
                end
            end
        end
    end
end

-- Focus restoration around a 580px information-panel transition uses the
-- selected answer's new geometry, unless a later user or recovery action wins.
do
    local focusFirst = assert(source:find("local function recordSelectionScroll(", 1, true))
    local focusLast = assert(source:find("\nlocal function rounded(", focusFirst, true))
    for _, item in {"musicBox", "pocketWatch"} do
        for _, clue in {"mark", "repair"} do
            for _, change in {"none", "manual", "pending", "recovering"} do
                local jobs = {}
                local stage = {Visible = true, AbsolutePosition = {Y = 0}, AbsoluteSize = {X = 580, Y = 200},
                    CanvasPosition = {X = 0, Y = 250}, CanvasSize = {Y = {Offset = 1000}}}
                local button = {Visible = true, Active = true, Selectable = true, Parent = stage,
                    AbsoluteSize = {Y = 72}, AbsolutePosition = {Y = 50}, IsDescendantOf = function(_, p) return p == stage end}
                local gui = {SelectedObject = button}
                local env = {stage = stage, GuiService = gui, state = {phase = "inspect", itemId = item}, selectedClue = clue,
                    selectionRevision = 1, sizeRevision = 1, scrollRevision = 1, viewEpoch = 1,
                    helpRefocusGeneration = 0, focusContextRevision = 0, baselineGeneration = 0,
                    Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                    task = {defer = function(fn) table.insert(jobs, fn) end}}
                local api = luau.load(source:sub(focusFirst, focusLast - 1) .. [[
                    return {record = recordSelectionScroll, capture = captureHelpFocus, queue = queueHelpFocus,
                        help = function(v) helpReading = v end, scroll = function() scrollRevision += 1 end,
                        busy = function(p, r) pending, recovering = p, r focusContextRevision += 1 end}
                ]], {environment = env})()
                local function flush() while #jobs > 0 do table.remove(jobs, 1)() end end
                api.record(button) flush()
                local ticket = assert(api.capture())
                api.help(true)
                button.AbsolutePosition.Y = 130 -- New position after the question wraps.
                api.queue(ticket, true)
                if change == "manual" then stage.CanvasPosition = {X = 0, Y = 210} api.scroll()
                elseif change == "pending" then api.busy(true, false)
                elseif change == "recovering" then api.busy(false, true) end
                flush()
                local expected = change == "none" and 252 or change == "manual" and 210 or 250
                assert(stage.CanvasPosition.Y == expected and gui.SelectedObject == button)
            end
        end
    end
end
print("CurioHelpTip: information panel, measured question and answer reachability passed with doubles")
