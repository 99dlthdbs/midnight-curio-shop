-- The viewport widths below model the reported Studio transition.  Text,
-- viewport and positions are doubles; this is not a renderer measurement.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Layout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local a = assert(source:find("local function clueInstruction(", 1, true))
local b = assert(source:find("\nfocusInitial = function()", a, true))
local c = assert(source:find('stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()', b, true))
local d = assert(source:find('\nstage:GetPropertyChangedSignal("CanvasPosition")', c, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local function node(text) return {Text = text or "", TextSize = 16, Font = "font", Visible = true} end

assert(not Layout.useLandscapeAnswers(559, 196, true, true, true))
assert(Layout.useLandscapeAnswers(560, 196, true, true, true))
assert(560 * 0.44 * 0.31 - 6 >= 70, "the threshold must fit the symbol pattern and a 44px target")
for _, item in {"musicBox", "pocketWatch"} do
    for _, clue in {"mark", "repair"} do
        for _, mode in {"automatic", "manual", "selected", "pending", "recovering"} do
            local changed, buttons = nil, {}
            for _ = 1, 3 do
                local face = {}
                table.insert(buttons, {Text = "보기", TextSize = 14, Font = "font",
                    IsA = function(_, kind) return kind == "TextButton" end,
                    IsDescendantOf = function() return true end,
                    GetAttribute = function(_, key)
                        if key == "AnswerClue" then return clue end
                        return key == "HasSymbols" and item == "musicBox" and clue == "mark"
                    end,
                    FindFirstChild = function(_, name) return name == "CompactFace" and face or nil end})
            end
            local scroll = mode == "manual" and 54 or 154
            local stage = {Visible = true, AbsoluteSize = {X = 677, Y = 198}, AbsolutePosition = {X = 0, Y = 0},
                CanvasPosition = {X = 0, Y = scroll}}
            function stage:GetPropertyChangedSignal(name)
                assert(name == "AbsoluteSize")
                return {Connect = function(_, fn) changed = fn end}
            end
            local gui = {SelectedObject = mode == "selected" and buttons[2] or nil}
            local panel = {AbsoluteSize = {X = 135.4}, AbsolutePosition = {X = 12}}
            local env = {stage = stage, Layout = Layout, selectedClue = clue, helpReading = true, GuiService = gui,
                state = {phase = "inspect", itemId = item, discovered = {mark = false, repair = false}},
                pending = mode == "pending", recovering = mode == "recovering",
                scrollRevision = 2, viewScrollRevision = mode == "manual" and 1 or 2,
                helpPanel = panel, purse = node("돈"), speech = node("손님"), tip = node(), decline = node(), found = node(), preview = node(),
                actions = {GetChildren = function() return buttons end}, layout = {},
                isWatch = function(s) return s.itemId == "pocketWatch" end, updateHeaderNotice = function() end,
                TextService = {GetTextSize = function() return {Y = 32} end},
                Vector2 = {new = function(x, y) return {X = x, Y = y} end},
                UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end, fromScale = function(x, y) return dim(x, 0, y, 0) end},
                Enum = {FillDirection = {Vertical = "vertical", Horizontal = "horizontal"}}}
            env.found.Visible = false
            local run, getPositions = luau.load(source:sub(a, b - 1) .. "\n" .. source:sub(c, d - 1)
                .. "\nreturn reflow, function() return positions end", {environment = env})()
            run()
            local original = getPositions()
            assert(original.landscapeAnswers and original.landscapeRow and changed)
            for _, width in {565, 677} do
                stage.AbsoluteSize = {X = width, Y = 198}
                panel.AbsoluteSize = {X = width * 0.2}
                changed()
                local p = getPositions()
                assert(p.landscapeAnswers and p.landscapeRow and p.tipTop == original.tipTop and p.previewTop == original.previewTop)
                local current = stage.CanvasPosition.Y
                if mode == "manual" or mode == "pending" or mode == "recovering" then
                    assert(current == scroll, mode .. " must preserve the current scroll")
                else
                    assert(p.tipTop >= current and p.tipTop + env.tip.Size.Y.Offset <= current + 198)
                    assert(p.previewTop >= current and p.previewBottom <= current + 198)
                    assert(p.actionsTop >= current and p.actionsTop + p.actionsHeight <= current + 198)
                end
                local panelRight = 12 + width * 0.2
                local previewLeft = (env.preview.Position.X.Scale - env.preview.Size.X.Scale / 2) * width
                local tipLeft = (env.tip.Position.X.Scale - env.tip.Size.X.Scale / 2) * width
                assert(previewLeft >= panelRight + 8 - 0.001 and tipLeft >= panelRight + 8 - 0.001)
                local hitWidth = buttons[1].Size.X.Scale * (env.actions.Size.X.Scale * width) + buttons[1].Size.X.Offset
                assert(hitWidth >= 70 and env.actions.Size.Y.Offset >= 44)
                assert(gui.SelectedObject == (mode == "selected" and buttons[2] or nil))
            end
        end
    end
end
print("CurioLandscapeResize: 677 to 565 information view and scroll guards passed with doubles")
