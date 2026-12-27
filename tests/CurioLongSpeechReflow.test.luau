local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Layout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function clueInstruction(", 1, true))
local last = assert(source:find("\nfocusInitial = function()", first, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local function node(text) return {Text = text or "", TextSize = 16, Font = "font", Visible = true} end
local function box(n, width, anchor)
    local x = n.Position.X.Scale * width + n.Position.X.Offset
    local w = n.Size.X.Scale * width + n.Size.X.Offset
    return {left = x - w * anchor, right = x + w * (1 - anchor), top = n.Position.Y.Offset, bottom = n.Position.Y.Offset + n.Size.Y.Offset}
end
local function separated(a, b)
    return a.right <= b.left or b.right <= a.left or a.bottom <= b.top or b.bottom <= a.top
end
for _, dimensions in {{320, 196}, {390, 520}, {772, 196}, {874, 342}, {1081, 600}} do
    for _, item in {"musicBox", "pocketWatch"} do
        for _, help in {false, true} do
          for _, foundClues in {false, true} do
           for _, clue in {false, "mark", "repair"} do
            local width, height = dimensions[1], dimensions[2]
            local speechText = "손님의 물건을 살펴보세요.\n찾은 단서를 손님에게 알려주면 원하는 가격이 달라질 수 있어요.\n" .. (item == "musicBox" and "이 오르골 소리를 들으며 잠들곤 했어요." or "소중한 약속이 떠올라요.")
            local buttons = {}
            for _ = 1, 3 do table.insert(buttons, {Text = "보기", TextSize = 14, Font = "font", IsA = function(_, kind) return kind == "TextButton" end, GetAttribute = function() return false end, FindFirstChild = function() return nil end}) end
            local stage = {AbsoluteSize = {X = width, Y = height}, AbsolutePosition = {X = 0}, CanvasPosition = {Y = 17}}
            local panelRight = 12 + math.clamp(width * 0.2, 108, 160)
            local env = {stage = stage, Layout = Layout, selectedClue = clue or nil, helpReading = help,
                state = {phase = "inspect", itemId = item, discovered = {mark = foundClues, repair = foundClues}},
                helpPanel = {AbsoluteSize = {X = panelRight - 12}, AbsolutePosition = {X = 12}},
                purse = node("돈"), speech = node(speechText), tip = node(foundClues and ((item == "musicBox" and "찾은 표시: 점, 마름모, 점" or "찾은 표시: 별") .. "\n찾은 자국: 세 줄\n표시 공개: 희망 가격 +20코인\n자국 공개: 희망 가격 -20코인\n밀어서 돌려봐요.") or "안내"), decline = node(), found = node(), preview = node(),
                actions = {GetChildren = function() return buttons end}, layout = {}, isWatch = function(s) return s.itemId == "pocketWatch" end,
                updateHeaderNotice = function() end,
                -- Deterministic wrapping double: deliberately pessimistic, not an engine font measurement.
                TextService = {GetTextSize = function(_, text, size, _, bounds)
                    local lines = 0
                    for line in (text .. "\n"):gmatch("(.-)\n") do lines += math.max(1, math.ceil(utf8.len(line) * size / math.max(1, bounds.X))) end
                    return {Y = lines * 20}
                end},
                Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end},
                Enum = {FillDirection = {Vertical = "vertical", Horizontal = "horizontal"}}}
            env.found.Visible = foundClues
            local api = luau.load(source:sub(first, last - 1) .. "\nreturn {run = reflow, positions = function() return positions end}", {environment = env})()
            api.run()
            local p = api.positions()
            local speech, controls, preview, actions = box(env.speech, width, 0.5), box(env.decline, width, 0), box(env.preview, width, 0.5), box(env.actions, width, 0.5)
            local wideInspect = width >= 900 and height > 500 and not help
            assert(env.speech.Size.X.Offset == (wideInspect and math.min(320, width * 0.3) or math.min(500, width - 28)) and env.speech.Size.Y.Offset > 46)
            if wideInspect then assert(speech.right <= width * 0.32 + 0.001, "wide speech stays outside the central face zone") end
            assert(separated(speech, controls) and separated(speech, preview) and separated(speech, actions), "long speech must not obscure controls, preview or actions")
            assert(separated(preview, actions), "input targets must not cover the preview")
            assert(controls.right <= width and controls.right - controls.left >= 44 and controls.bottom - controls.top >= 44)
            assert(actions.left >= 0 and actions.right <= width and preview.left >= 0 and preview.right <= width)
            local buttonWidth = buttons[1].Size.X.Scale * (actions.right - actions.left) + buttons[1].Size.X.Offset
            local buttonHeight = buttons[1].Size.Y.Scale * (actions.bottom - actions.top) + buttons[1].Size.Y.Offset
            assert(buttonWidth >= 44 and buttonHeight >= 44, "each action needs a usable input boundary")
            if help then assert(actions.left >= panelRight + 8 - 0.001 and preview.left >= panelRight + 8 - 0.001 and controls.left >= panelRight + 8 - 0.001) end
            local maxScroll = stage.CanvasSize.Y.Offset - height
            assert(speech.bottom <= stage.CanvasSize.Y.Offset and maxScroll >= 0)
            local messageStart = Layout.ensureMessageStartVisible(p, height, maxScroll)
            assert(speech.top >= messageStart and speech.top < messageStart + height)
            local messageEnd = math.clamp(speech.bottom - height, 0, maxScroll)
            assert(speech.bottom <= messageEnd + height and speech.top < messageEnd + height)
            local actionScroll = Layout.ensureActionsVisible(p, height, 0, false)
            assert(actions.top >= actionScroll and actions.bottom <= actionScroll + height)
            assert(stage.CanvasPosition.Y == 17, "reflow must preserve manual scroll")
            local tip = box(env.tip, width, 0.5)
            assert(tip.bottom <= stage.CanvasSize.Y.Offset and separated(tip, actions), "the complete discovery summary must remain scrollable and clear of actions")
           end
          end
        end
    end
end
print("CurioLongSpeechReflow: measured doubles, input boundaries and scroll reachability passed")
