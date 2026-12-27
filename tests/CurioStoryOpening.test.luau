-- The real header and layout functions, with deterministic wrapping in place of Roblox font rendering.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Layout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local a = assert(source:find("updateHeaderNotice = function()", 1, true))
local b = assert(source:find("local purse =", a, true))
local c = assert(source:find("resizeFeedback = function()", 1, true))
local d = assert(source:find("\nfeedback:GetPropertyChangedSignal(\"AbsoluteSize\")", c, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
for _, width in {320, 568, 772} do
    for _, story in {"이 오르골 소리를 들으며 잠들곤 했어요.", "이 시계는 소중한 약속을 떠올리게 해요."} do
        local screenHeight = 256
        local bubbleWidth = math.min(360, width - 178)
        local hint = {AbsoluteSize = {X = bubbleWidth}, Position = dim(.5, 21, 0, 12), Size = dim(1, -178, 0, 42)}
        local stage = {Visible = true, CanvasPosition = {Y = 0}, CanvasSize = dim(0, 0, 0, 600), AbsoluteSize = {Y = 196}, Position = dim(0, 0, 0, 60), Size = dim(1, 0, 1, -60)}
        local icon = {Visible = false}
        local face = {FindFirstChild = function(_, name) if name == "StoryIcon" then return icon end end}
        local help = {FindFirstChild = function(_, name) if name == "CompactFace" then return face end end}
        local env = {stage = stage, state = {phase = "inspect"}, customerStory = {text = story}, statusMessage = "", pending = false, recovering = false,
            scrollHint = hint, scrollHintLimit = {MaxSize = {X = 360}}, scrollHintText = {TextSize = 14, Font = "font"},
            feedback = {Visible = false, Size = dim(1, -178, 0, 42)}, feedbackText = {}, feedbackNumber = 0,
            recoveryNotice = {}, help = help, keyboardGuide = {Visible = false, Size = dim(1, -124, 0, 24), AbsoluteSize = {X = bubbleWidth}, TextSize = 12, Font = "font"}, noticeGuide = {},
            viewportMeasure = {AbsoluteSize = {Y = screenHeight}}, Layout = Layout,
            GuiService = {GuiNavigationEnabled = true}, UserInputService = {GetLastInputType = function() return "Mouse" end}, isGamepadInput = function() return false end,
            Vector2 = {zero = {X = 0, Y = 0}, new = function(x, y) return {X = x, Y = y} end},
            UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end},
            TextService = {GetTextSize = function(_, text, size, _, bounds)
                local lines = 0
                for line in (text .. "\n"):gmatch("(.-)\n") do lines += math.max(1, math.ceil(utf8.len(line) * size / bounds.X)) end
                return {Y = lines * 18}
            end}}
        local run, setStatus, setRecovery = luau.load(source:sub(a, b - 1) .. source:sub(c, d - 1) .. "\nreturn updateHeaderNotice, function(value) statusMessage = value end, function(value) recovering = value end", {environment = env})()
        run()
        assert(hint.Visible and env.scrollHintText.Text == "손님: " .. story)
        assert(hint.Position.Y.Offset == 12 and hint.Position.Y.Offset + hint.Size.Y.Offset <= stage.Position.Y.Offset)
        assert(hint.CanvasSize.Y.Offset >= env.scrollHintText.Size.Y.Offset + 12)
        if width >= 568 then assert(hint.CanvasSize.Y.Offset <= hint.Size.Y.Offset, "short landscape story fits without scrolling under the test measurement")
        elseif hint.CanvasSize.Y.Offset > hint.Size.Y.Offset then assert(env.noticeGuide.Visible and env.noticeGuide.Text:find("안내 안", 1, true)) end
        local height = screenHeight + stage.Size.Y.Offset
        local p = Layout.vertical(height, 42, 120, true, true, false, 40, false, width, false)
        local initial = Layout.initialOffset(p, height)
        assert(initial == 0 and p.previewBottom - p.previewTop >= 80 and p.previewBottom <= height)
        local actionScroll = Layout.ensureActionsVisible(p, height, initial, false)
        assert(p.actionsTop >= actionScroll and p.actionsTop + p.actionsHeight <= actionScroll + height)
        assert(stage.CanvasPosition.Y == 0, "showing the story does not scroll the stage")
        for _, phase in {"negotiate", "counter"} do
            env.state.phase = phase
            run()
            assert(help.Visible and help.Text == "손님 이야기 열기" and face.Text == "사연" and icon.Visible,
                "trade action keeps its visible short name and story icon")
            setRecovery(true) run()
            assert(not help.Visible and env.recoveryNotice.Visible, "recovery takes precedence")
            setRecovery(false)
        end
        env.state.phase = "inspect"
        local status = string.rep("오류 안내 ", 25)
        setStatus(status)
        run()
        assert(env.scrollHintText.Text:sub(1, #status) == status and env.scrollHintText.Text:find(story, 1, true))
        assert(hint.CanvasSize.Y.Offset > hint.Size.Y.Offset and env.noticeGuide.Visible and env.noticeGuide.Text:find("안내 안", 1, true))
        assert(hint.CanvasSize.Y.Offset - hint.Size.Y.Offset >= 0 and stage.CanvasPosition.Y == 0)
    end
end

do
    local start = assert(source:find("do\n    local face = help:FindFirstChild", 1, true))
    local finish = assert(source:find("\nhelpPanel = Instance.new", start, true))
    local nodes, face = {}, {ZIndex = 11}
    local env = {help = {FindFirstChild = function() return face end},
        Instance = {new = function(class) assert(class == "Frame") local n = {} table.insert(nodes, n) return n end},
        UDim2 = {fromOffset = function(x, y) return {X = x, Y = y} end},
        Enum = {TextYAlignment = {Bottom = "bottom"}}, palette = {ink = 1, cream = 2},
        rounded = function() end}
    luau.load(source:sub(start, finish - 1), {environment = env})()
    assert(#nodes == 5 and nodes[1].Name == "StoryIcon" and nodes[2].Name == "Tail")
    assert(nodes[1].Size.X == 18 and nodes[1].Size.Y == 11 and not nodes[1].Visible)
    for _, node in nodes do assert(not node.Active and not node.Selectable, "icon shapes cannot capture input") end
    assert(source:find("help.Size = UDim2.fromOffset(44, 44)", 1, true), "the story control retains a 44px hit target")
end
print("CurioStoryOpening: fixed header story, scroll guidance and preview-first actions passed with text doubles")
