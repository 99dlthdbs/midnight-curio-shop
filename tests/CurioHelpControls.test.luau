local fs = require("@lune/fs")
local luau = require("@lune/luau")
local layoutModule = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function clueInstruction(", 1, true))
local last = assert(source:find("\nfocusInitial = function()", first, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local function node() return {Text = "", TextSize = 16, Font = "font", Visible = true} end
for _, dimensions in {{320, 196}, {559, 196}, {560, 196}, {565, 196}, {568, 196}, {640, 196}, {678, 196}, {360, 500}, {240, 196}, {772, 196}} do
    for _, item in {"musicBox", "pocketWatch"} do
        for _, clue in {"mark", "repair"} do
            for _, discovered in {{false, false}, {true, false}, {false, true}, {true, true}} do
                local width, height = dimensions[1], dimensions[2]
                local foundVisible = discovered[1] or discovered[2]
                local buttons = {}
                for _ = 1, 3 do
                    table.insert(buttons, {Text = "보기", TextSize = 14, Font = "font", IsA = function(_, kind) return kind == "TextButton" end,
                        GetAttribute = function(_, key) return key == "HasSymbols" and item == "musicBox" and clue == "mark" end})
                end
                local stage = {AbsoluteSize = {X = width, Y = height}, AbsolutePosition = {X = 0}, CanvasPosition = {Y = 123}}
                local decline, found = node(), node()
                found.Visible = foundVisible
                local panelRight = 12 + math.clamp(width * 0.2, 108, 160)
                local env = {stage = stage, Layout = layoutModule, selectedClue = clue, helpReading = true,
                    state = {phase = "inspect", itemId = item, discovered = {mark = discovered[1], repair = discovered[2]}},
                    helpPanel = {AbsoluteSize = {X = panelRight - 12}, AbsolutePosition = {X = 12}},
                    purse = node(), speech = node(), tip = node(), decline = decline, found = found, preview = node(),
                    actions = {GetChildren = function() return buttons end}, layout = {},
                    isWatch = function(s) return s.itemId == "pocketWatch" end,
                    updateHeaderNotice = function() end,
                    TextService = {GetTextSize = function() return {Y = 32} end},
                    Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                    UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end},
                    Enum = {FillDirection = {Vertical = "vertical", Horizontal = "horizontal"}}}
                local api = luau.load(source:sub(first, last - 1) .. [[
                    return {run = reflow, setHelp = function(v) helpReading = v end}
                ]], {environment = env})()
                api.run()
                assert(decline.Position.X.Offset >= panelRight + 8 and decline.Size.X.Offset >= 44 and decline.Size.Y.Offset == 44)
                assert(decline.Position.X.Offset + decline.Size.X.Offset <= width - 14 + 0.001)
                if foundVisible then
                    local foundLeft = width - 14 - found.Size.X.Offset
                    assert(foundLeft >= panelRight + 8 - 0.001)
                    local sameRow = found.Position.Y.Offset < decline.Position.Y.Offset + decline.Size.Y.Offset
                    if sameRow then assert(foundLeft >= decline.Position.X.Offset + decline.Size.X.Offset + 8 - 0.001)
                    else
                        assert(found.Position.Y.Offset >= decline.Position.Y.Offset + decline.Size.Y.Offset + 8)
                        if env.preview.Position.Y.Offset >= decline.Position.Y.Offset then
                            local previewTop = env.preview.Position.Y.Offset
                            local previewBottom = previewTop + env.preview.Size.Y.Offset
                            assert(found.Position.Y.Offset >= previewBottom or found.Position.Y.Offset + found.Size.Y.Offset <= previewTop,
                                "clue status must not cover the preview")
                        end
                    end
                end
                if height <= 260 and width >= 300 and width < layoutModule.landscapeMinWidth then
                    assert(decline.Position.X.Offset >= width * 0.6, "back control must stay near the edge of the scene")
                    assert(decline.Position.Y.Offset + decline.Size.Y.Offset <= env.preview.Position.Y.Offset,
                        "back control must not cover the item preview")
                    if foundVisible then
                        assert(found.Position.Y.Offset >= env.preview.Position.Y.Offset + env.preview.Size.Y.Offset + 8)
                        assert(env.tip.Position.Y.Offset >= found.Position.Y.Offset + found.Size.Y.Offset + 8)
                    end
                end
                assert(stage.CanvasPosition.Y == 123, "reflow must not override a user scroll")
                env.helpPanel.AbsoluteSize.X = 0
                env.helpPanel.AbsolutePosition.X = 0
                api.run()
                assert(decline.Position.X.Offset >= panelRight + 8, "unmeasured panels must reserve their eventual position")
                env.helpPanel.AbsoluteSize.X = panelRight - 12
                env.helpPanel.AbsolutePosition.X = 12
                api.setHelp(false)
                api.run()
                assert(decline.Position.X.Offset == 14 and decline.Size.X.Offset == 88)
                assert(found.Size.X.Offset == 150 and stage.CanvasPosition.Y == 123)
            end
        end
    end
end

-- Trade speech is measured after reserving the open story pane, even for long text.
for _, width in {565, 677, 1280} do
    for _, phase in {"negotiate", "counter"} do
        for _, item in {"musicBox", "pocketWatch"} do
            local panelRight = 12 + math.clamp(width * 0.2, 108, 160)
            local buttons = {}
            for _ = 1, phase == "negotiate" and 3 or 2 do
                table.insert(buttons, {Text = "가격 조작", TextSize = 16, Font = "font",
                    IsA = function(_, kind) return kind == "TextButton" end, GetAttribute = function() return nil end})
            end
            local stage = {AbsoluteSize = {X = width, Y = 196}, AbsolutePosition = {X = 0}, CanvasPosition = {Y = 0}}
            local speech = node()
            speech.Text = string.rep("긴 가격 안내 ", 80)
            local env = {stage = stage, Layout = layoutModule, helpReading = true,
                state = {phase = phase, itemId = item, discovered = {mark = true, repair = true}},
                helpPanel = {AbsoluteSize = {X = panelRight - 12}, AbsolutePosition = {X = 12}},
                purse = node(), speech = speech, tip = node(), decline = node(), found = node(), preview = node(),
                actions = {GetChildren = function() return buttons end}, layout = {},
                updateHeaderNotice = function() end,
                TextService = {GetTextSize = function(_, text, _, _, bounds)
                    return {Y = math.ceil(utf8.len(text) * 10 / math.max(1, bounds.X)) * 18}
                end},
                Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end},
                Enum = {FillDirection = {Vertical = "vertical", Horizontal = "horizontal"}}}
            env.preview.Visible = false
            local api = luau.load(source:sub(first, last - 1) .. [[
                return {run = reflow, setHelp = function(v) helpReading = v end}
            ]], {environment = env})()
            api.run()
            assert(speech.Position.X.Offset - speech.Size.X.Offset / 2 >= panelRight + 8 - 0.001,
                "trade speech must stay right of the story pane")
            assert(speech.Position.X.Offset + speech.Size.X.Offset / 2 <= width - 14 + 0.001)
            assert(speech.Size.Y.Offset > 46, "long price guidance must expand and remain scrollable")
            for _, button in buttons do
                local actualWidth = button.Size.X.Scale * env.actions.Size.X.Scale * width + button.Size.X.Offset
                local actualHeight = button.Size.Y.Scale * env.actions.Size.Y.Offset + button.Size.Y.Offset
                assert(actualWidth >= 44 and actualHeight >= 44, "trade actions retain touch targets")
            end
            api.setHelp(false) api.run()
            assert(speech.Position.X.Offset == width / 2 and speech.Size.X.Offset == math.min(500, width - 28))
        end
    end
end

print("CurioHelpControls: actual reflow separates the back button for both items and clues")
