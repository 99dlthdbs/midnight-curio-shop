local fs = require("@lune/fs")
local luau = require("@lune/luau")
local layoutModule = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function clueInstruction(", 1, true))
local last = assert(source:find("\nfocusInitial = function()", first, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local function node() return {Text = "", TextSize = 16, Font = "font", Visible = true} end
for _, dimensions in {{320, 196}, {568, 196}, {360, 500}, {240, 196}, {772, 196}} do
    for _, item in {"musicBox", "pocketWatch"} do
        for _, clue in {"mark", "repair"} do
            for _, foundVisible in {false, true} do
                local width, height = dimensions[1], dimensions[2]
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
                    state = {phase = "inspect", itemId = item, discovered = {mark = foundVisible, repair = foundVisible}},
                    helpPanel = {AbsoluteSize = {X = panelRight - 12}, AbsolutePosition = {X = 12}},
                    purse = node(), speech = node(), tip = node(), decline = decline, found = found, preview = node(),
                    actions = {GetChildren = function() return buttons end}, layout = {},
                    isWatch = function(s) return s.itemId == "pocketWatch" end,
                    updateHeaderNotice = function() end,
                    TextService = {GetTextSize = function() return {Y = 32} end},
                    Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                    UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end},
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
                            assert(env.preview.Position.Y.Offset >= found.Position.Y.Offset + found.Size.Y.Offset,
                                "stacked clue status must not cover the preview")
                        end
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
print("CurioHelpControls: actual reflow separates the back button for both items and clues")
