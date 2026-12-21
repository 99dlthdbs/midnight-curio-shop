local fs = require("@lune/fs")
local luau = require("@lune/luau")
local layout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function recordSelectionScroll(", 1, true))
local last = assert(source:find("\nlocal function rounded(", first, true))
local resizeFirst = assert(source:find('stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()', 1, true))
local resizeLast = assert(source:find('\nstage:GetPropertyChangedSignal("CanvasPosition")', resizeFirst, true))
local function scenario(item, clue, transition, change)
    local jobs, resizeCallback = {}, nil
    local stage = {Visible = true, AbsolutePosition = {Y = 0}, AbsoluteSize = {X = 600, Y = 196},
        CanvasPosition = {X = 0, Y = transition == "close" and 158 or 328}, CanvasSize = {Y = {Offset = 1000}}}
    function stage:GetPropertyChangedSignal(name)
        assert(name == "AbsoluteSize")
        return {Connect = function(_, fn) resizeCallback = fn end}
    end
    local oldTop, newTop = transition == "close" and 282 or 452, transition == "close" and 452 or 282
    local node = {Visible = true, Active = true, Selectable = true, Parent = stage, AbsoluteSize = {Y = 72},
        AbsolutePosition = {Y = oldTop - stage.CanvasPosition.Y}, IsDescendantOf = function(_, parent) return parent == stage end}
    local outside = {IsDescendantOf = function() return false end}
    local gui = {SelectedObject = node}
    local positions = {actionsTop = oldTop,
        actionsHeight = 72, previewTop = 48, previewBottom = 128, previewFirst = true,
        speechTop = 600, canvasHeight = 1000}
    if change == "auto-move" or change == "auto-manual-back" or change == "auto-repeat" or change == "auto-repeat-manual" then positions.actionsTop = newTop end
    local env = {stage = stage, GuiService = gui, state = {phase = "inspect", itemId = item}, selectedClue = clue,
        Layout = layout, positions = positions, lastViewportHeight = 196, viewScrollRevision = (change == "auto-move" or change == "auto-manual-back" or change == "auto-repeat" or change == "auto-repeat-manual") and 7 or 0,
        selectionRevision = 1, sizeRevision = 1, focusContextRevision = 0, baselineGeneration = 0, helpRefocusGeneration = 0, scrollRevision = 7, viewEpoch = 1,
        Vector2 = {new = function(x, y) return {X = x, Y = y} end},
        TextService = {GetTextSize = function() return {Y = 20} end}, speech = {TextSize = 16, Font = "font"},
        reflow = function() end, task = {defer = function(fn) table.insert(jobs, fn) end}}
    local api = luau.load(source:sub(first, last - 1) .. "\n" .. source:sub(resizeFirst, resizeLast - 1) .. [[
        return {record = recordSelectionScroll, capture = captureHelpFocus, queue = queueHelpFocus,
            help = function(v) helpReading = v end, scroll = function() scrollRevision += 1 end,
            selection = function() selectionRevision += 1 end, view = function() viewEpoch += 1 end,
            phase = function(v) state.phase = v end, replace = function() state = {phase = "inspect"} end,
            context = function() focusContextRevision += 1 end,
            busy = function(p, r) pending, recovering = p, r end, nextHelp = function() helpRefocusGeneration += 1 end}
    ]], {environment = env})()
    local function flush() while #jobs > 0 do table.remove(jobs, 1)() end end
    api.record(node) flush()
    if change == "manual-before" then api.scroll() end
    stage.AbsoluteSize = {X = 568, Y = 196}
    resizeCallback()
    if change == "repeat" then
        stage.AbsoluteSize = {X = 500, Y = 196} resizeCallback()
        stage.AbsoluteSize = {X = 568, Y = 196} resizeCallback()
    elseif change == "auto-repeat" then
        api.scroll()
        stage.AbsoluteSize = {X = 500, Y = 196} resizeCallback()
        stage.AbsoluteSize = {X = 568, Y = 196} resizeCallback()
    elseif change == "auto-repeat-manual" then
        api.scroll()
        stage.CanvasPosition = {X = 0, Y = 100} api.scroll()
        stage.AbsoluteSize = {X = 500, Y = 196} resizeCallback()
    elseif change == "scroll" then stage.CanvasPosition = {X = 0, Y = 100} api.scroll()
    elseif change == "scroll-back" then api.scroll() api.scroll()
    elseif change == "external" then gui.SelectedObject = outside api.selection()
    elseif change == "external-back" then gui.SelectedObject = outside api.selection() gui.SelectedObject = node api.selection()
    elseif change == "phase" then api.phase("negotiate")
    elseif change == "state" then api.replace()
    elseif change == "view" then stage.Visible = false api.view() stage.Visible = true api.view()
    elseif change == "pending" then api.context() api.busy(true, false) api.busy(false, false)
    elseif change == "recovering" then api.context() api.busy(false, true) api.busy(false, false)
    elseif change == "closed" then stage.Visible = false api.view()
    elseif change == "disabled" then node.Selectable = false
    elseif change == "detached" then node.Parent = nil
    elseif change == "help-change" then api.nextHelp()
    elseif change == "new-record" then api.record(node)
    elseif change == "auto-move" then api.scroll()
    elseif change == "auto-manual-back" then api.scroll() api.scroll() api.scroll() end
    local before = stage.CanvasPosition.Y
    flush()
    local ticket = api.capture()
    if change == "stable" or change == "repeat" or change == "auto-move" or change == "auto-repeat" or change == "new-record" then
        assert(ticket, item .. "/" .. clue .. " should rebase after " .. change)
        local helpOpen = transition == "open"
        api.help(helpOpen)
        node.AbsolutePosition.Y = newTop - stage.CanvasPosition.Y
        api.queue(ticket, helpOpen) flush()
        assert(stage.CanvasPosition.Y == (helpOpen and 282 or 328) and gui.SelectedObject == node,
            "the selected answer must become visible after help transitions")
    elseif change == "help-change" then
        assert(stage.CanvasPosition.Y == before, "an old resize job must not move the current help state")
    else
        assert(not ticket, change .. " must invalidate the old resize baseline")
        assert(stage.CanvasPosition.Y == before, change .. " must not alter a later scroll")
        if change == "external" then assert(gui.SelectedObject == outside) end
    end
end
for _, item in {"musicBox", "pocketWatch"} do
    for _, clue in {"mark", "repair"} do
        for _, transition in {"open", "close"} do
            for _, change in {"stable", "repeat", "auto-move", "auto-repeat", "auto-repeat-manual", "new-record", "manual-before", "scroll", "scroll-back", "external", "external-back", "phase", "state", "view", "pending", "recovering", "closed", "disabled", "detached", "help-change", "auto-manual-back"} do
                scenario(item, clue, transition, change)
            end
        end
    end
end
print("CurioHelpResizeFocus: stable resize rebases only an unchanged selection")
