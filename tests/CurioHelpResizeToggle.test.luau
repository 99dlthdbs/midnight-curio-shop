local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rules = require("../src/shared/CurioRules")
local layout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function recordSelectionScroll(", 1, true))
local last = assert(source:find("\nlocal function rounded(", first, true))
local helpFirst = assert(source:find("local helpText\n", 1, true))
local helpLast = assert(source:find("\npreview =", helpFirst, true))
local resizeFirst = assert(source:find('stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()', 1, true))
local resizeLast = assert(source:find('\nstage:GetPropertyChangedSignal("CanvasPosition")', resizeFirst, true))
local function scenario(item, clue, transition, change)
    local jobs, callback, node = {}, nil, nil
    local panel = {Visible = transition == "close"}
    local values = {Visible = true, AbsolutePosition = {Y = 0}, AbsoluteSize = {X = 600, Y = 196},
        CanvasPosition = {X = 0, Y = transition == "close" and 158 or 328}, CanvasSize = {Y = {Offset = 1000}}}
    local stage = setmetatable({}, {__index = values, __newindex = function(_, key, value)
        values[key] = value
        if key == "CanvasPosition" and node then node.AbsolutePosition.Y = (panel.Visible and 282 or 452) - value.Y end
    end})
    function stage:GetPropertyChangedSignal(name)
        assert(name == "AbsoluteSize") return {Connect = function(_, fn) callback = fn end}
    end
    node = {Visible = true, Active = true, Selectable = true, Parent = stage, AbsoluteSize = {Y = 72},
        AbsolutePosition = {Y = (panel.Visible and 282 or 452) - stage.CanvasPosition.Y},
        IsDescendantOf = function(_, parent) return parent == stage end}
    local outside = {IsDescendantOf = function() return false end}
    local gui = {SelectedObject = node}
    local positions = {actionsTop = panel.Visible and 282 or 452, actionsHeight = 72, previewTop = 48,
        previewBottom = 128, previewFirst = true, speechTop = 600, canvasHeight = 1000}
    local forceResizeMove = change == "auto-signal" or change == "auto-signal-manual" or change == "auto-signal-resize"
    local resizing = false
    local env = {stage = stage, GuiService = gui, state = {phase = "inspect", itemId = item, disclosed = {mark = false, repair = false}},
        Layout = layout, positions = positions, selectedClue = clue, lastViewportHeight = 196, viewScrollRevision = forceResizeMove and 7 or 0,
        selectionRevision = 1, sizeRevision = 1, focusContextRevision = 0, baselineGeneration = 0, helpRefocusGeneration = 0, scrollRevision = 7, viewEpoch = 1,
        helpPanel = panel, helpPanelText = {}, help = {FindFirstChild = function() return nil end}, Rules = rules,
        Vector2 = {zero = {X = 0, Y = 0}, new = function(x, y) return {X = x, Y = y} end},
        TextService = {GetTextSize = function() return {Y = 20} end}, speech = {TextSize = 16, Font = "font"},
        task = {defer = function(fn) table.insert(jobs, fn) end}, updateHeaderNotice = function() end}
    env.reflow = function()
        positions.actionsTop = (resizing and forceResizeMove) and (panel.Visible and 452 or 282) or (panel.Visible and 282 or 452)
        node.AbsolutePosition.Y = positions.actionsTop - stage.CanvasPosition.Y
    end
    local api = luau.load(source:sub(first, last - 1) .. "\n" .. source:sub(helpFirst, helpLast - 1) .. "\n" .. source:sub(resizeFirst, resizeLast - 1) .. [[
        return {record = recordSelectionScroll, capture = captureHelpFocus, toggle = showHelp,
            help = function(v) helpReading = v end, scroll = function() scrollRevision += 1 end,
            selection = function() selectionRevision += 1 end, view = function() viewEpoch += 1 end,
            phase = function(v) state.phase = v end, replace = function() state = {phase = "inspect"} end,
            context = function() focusContextRevision += 1 end,
            busy = function(p, r) pending, recovering = p, r end}
    ]], {environment = env})()
    local function flush() local n = 0 while #jobs > 0 do n += 1 assert(n < 100) table.remove(jobs, 1)() end end
    api.help(panel.Visible)
    api.record(node) flush()
    stage.AbsoluteSize = {X = 568, Y = 196}
    resizing = true
    callback()
    resizing = false
    if change == "manual-before" then stage.CanvasPosition = {X = 0, Y = 100} api.scroll() end
    api.toggle()
    if change == "double" or change == "triple" then api.toggle() end
    if change == "triple" then api.toggle() end
    if change == "record-race" or change == "record-race-manual" or change == "record-race-pending" then
        api.record(node, true, true)
    end
    if change == "interleave" or change == "interleave-triple" then
        assert(#jobs >= 2)
        table.remove(jobs, 1)()
        table.remove(jobs, 1)()
        api.toggle()
        if change == "interleave-triple" then
            assert(#jobs >= 2)
            table.remove(jobs, 1)()
            table.remove(jobs, 1)()
            api.toggle()
        end
    end
    if change == "resize-after" then
        stage.AbsoluteSize = {X = 500, Y = 196} callback()
        stage.AbsoluteSize = {X = 568, Y = 196} callback()
    elseif change == "auto-signal" then api.scroll()
    elseif change == "auto-signal-manual" then api.scroll() api.scroll() api.scroll()
    elseif change == "auto-signal-resize" then
        api.scroll()
        stage.AbsoluteSize = {X = 500, Y = 196} callback()
        stage.AbsoluteSize = {X = 568, Y = 196} callback()
    elseif change == "scroll" or change == "record-race-manual" then stage.CanvasPosition = {X = 0, Y = 100} api.scroll()
    elseif change == "scroll-back" then api.scroll() api.scroll()
    elseif change == "external" then gui.SelectedObject = outside api.selection()
    elseif change == "external-back" then gui.SelectedObject = outside api.selection() gui.SelectedObject = node api.selection()
    elseif change == "phase" then api.phase("negotiate")
    elseif change == "state" then api.replace()
    elseif change == "view" then stage.Visible = false api.view() stage.Visible = true api.view()
    elseif change == "pending" or change == "record-race-pending" then api.context() api.busy(true, false) api.busy(false, false)
    elseif change == "recovering" then api.context() api.busy(false, true) api.busy(false, false)
    elseif change == "closed" then stage.Visible = false api.view()
    elseif change == "disabled" then node.Selectable = false
    elseif change == "detached" then node.Parent = nil end
    local before = stage.CanvasPosition.Y
    flush()
    if change == "single" or change == "double" or change == "triple" or change == "interleave" or change == "interleave-triple" or change == "record-race" or change == "resize-after" or change == "auto-signal" or change == "auto-signal-resize" then
        assert(node.AbsolutePosition.Y >= 0 and node.AbsolutePosition.Y + 72 <= stage.AbsoluteSize.Y,
            item .. "/" .. clue .. "/" .. transition .. "/" .. change .. " must keep the selected answer visible")
        assert(gui.SelectedObject == node and api.capture(), "the stable current selection must have a fresh baseline")
    else
        assert(stage.CanvasPosition.Y == before, change .. " must not override user or newer state")
        if change == "external" then assert(gui.SelectedObject == outside) end
    end
end
for _, item in {"musicBox", "pocketWatch"} do
    for _, clue in {"mark", "repair"} do
        for _, transition in {"open", "close"} do
            for _, change in {"single", "double", "triple", "interleave", "interleave-triple", "record-race", "record-race-manual", "record-race-pending", "resize-after", "auto-signal", "auto-signal-manual", "auto-signal-resize", "manual-before", "scroll", "scroll-back", "external", "external-back", "phase", "state", "view", "pending", "recovering", "closed", "disabled", "detached"} do
                scenario(item, clue, transition, change)
            end
        end
    end
end
print("CurioHelpResizeToggle: latest help state and selection survive resize races with doubles")
