local fs = require("@lune/fs")
local luau = require("@lune/luau")
local layout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function recordSelectionScroll(", 1, true))
local last = assert(source:find("\nlocal function rounded(", first, true))
local opened = layout.vertical(196, 42, 80, true, true, true, 80, false, 568, true, true)
layout.helpControls(568, 12 + 568 * 0.2, opened, true, true)
local closed = layout.vertical(196, 42, 80, true, true, true, 80, false, 568, true, false)
assert(opened.actionsTop == 282 and closed.actionsTop == 452, "reproduce the reviewed layout transition")
local function scenario(item, clue, transition, change)
    local jobs = {}
    local stage = {Visible = true, AbsolutePosition = {Y = 0}, AbsoluteSize = {X = 568, Y = 196},
        CanvasPosition = {X = 0, Y = transition == "close" and 158 or 328}, CanvasSize = {Y = {Offset = 1000}}}
    local oldTop, newTop = transition == "close" and opened.actionsTop or closed.actionsTop,
        transition == "close" and closed.actionsTop or opened.actionsTop
    local node = {Visible = true, Active = true, Selectable = true, Parent = stage, AbsoluteSize = {Y = 72},
        AbsolutePosition = {Y = oldTop - stage.CanvasPosition.Y}, IsDescendantOf = function(_, parent) return parent == stage end}
    local outside = {IsDescendantOf = function() return false end}
    local gui = {SelectedObject = node}
    local env = {stage = stage, GuiService = gui, state = {phase = "inspect", itemId = item}, selectedClue = clue,
        selectionRevision = 1, sizeRevision = 1, helpRefocusGeneration = 0, scrollRevision = 7, viewEpoch = 1,
        Vector2 = {new = function(x, y) return {X = x, Y = y} end},
        task = {defer = function(fn) table.insert(jobs, fn) end}}
    local api = luau.load(source:sub(first, last - 1) .. [[
        return {record = recordSelectionScroll, capture = captureHelpFocus, queue = queueHelpFocus,
            setHelp = function(v) helpReading = v end, scroll = function() scrollRevision += 1 end,
            selection = function() selectionRevision += 1 end, size = function() sizeRevision += 1 end,
            phase = function(v) state.phase = v end, replace = function() state = {phase = "inspect"} end,
            view = function() viewEpoch += 1 end, busy = function(p, r) pending, recovering = p, r end}
    ]], {environment = env})()
    local function flush() while #jobs > 0 do table.remove(jobs, 1)() end end
    api.record(node) flush()
    if change == "manual-before" then api.scroll() end
    local ticket = api.capture()
    if change == "manual-before" then assert(ticket == nil) return end
    assert(ticket, item .. " " .. clue .. " selection should be eligible")
    local expectedHelp = transition == "open"
    api.setHelp(expectedHelp)
    node.AbsolutePosition.Y = newTop - stage.CanvasPosition.Y
    api.queue(ticket, expectedHelp)
    if change == "scroll" then stage.CanvasPosition = {X = 0, Y = 100} api.scroll()
    elseif change == "scroll-back" then api.scroll() api.scroll()
    elseif change == "external" then gui.SelectedObject = outside api.selection()
    elseif change == "external-back" then gui.SelectedObject = outside api.selection() gui.SelectedObject = node api.selection()
    elseif change == "resize" then stage.AbsoluteSize = {X = 320, Y = 196} api.size()
    elseif change == "resize-back" then api.size() api.size()
    elseif change == "phase" then api.phase("negotiate")
    elseif change == "state" then api.replace()
    elseif change == "view" then api.view()
    elseif change == "pending" then api.busy(true, false)
    elseif change == "recovering" then api.busy(false, true)
    elseif change == "closed" then stage.Visible = false
    elseif change == "disabled" then node.Selectable = false
    elseif change == "detached" then node.Parent = nil
    elseif change == "toggle" then api.setHelp(not expectedHelp) end
    local before = stage.CanvasPosition.Y
    flush()
    if change == "none" then
        local top = node.AbsolutePosition.Y + before
        assert(stage.CanvasPosition.Y <= top and stage.CanvasPosition.Y + 196 >= top + 72, "the same selected answer must be visible")
        assert(gui.SelectedObject == node)
    else
        assert(stage.CanvasPosition.Y == before, change .. " must not override the latest scroll")
        if change == "external" then assert(gui.SelectedObject == outside) end
    end
end
for _, item in {"musicBox", "pocketWatch"} do
    for _, clue in {"mark", "repair"} do
        for _, transition in {"open", "close"} do
            for _, change in {"none", "manual-before", "scroll", "scroll-back", "external", "external-back", "resize", "resize-back", "phase", "state", "view", "pending", "recovering", "closed", "disabled", "detached", "toggle"} do
                scenario(item, clue, transition, change)
            end
        end
    end
end
print("CurioHelpFocus: guarded selected answer visibility during help reflow passed with doubles")
-- Exercise the actual help toggle and focus helpers together around the 568×196 case.
do
    local rules = require("../src/shared/CurioRules")
    local helpFirst = assert(source:find("local helpText\n", 1, true))
    local helpLast = assert(source:find("\npreview =", helpFirst, true))
    local stage = {Visible = true, AbsolutePosition = {Y = 0}, AbsoluteSize = {X = 568, Y = 196},
        CanvasPosition = {X = 0, Y = 328}, CanvasSize = {Y = {Offset = 1000}}}
    local node = {Visible = true, Active = true, Selectable = true, Parent = stage, AbsoluteSize = {Y = 72},
        AbsolutePosition = {Y = 124}, IsDescendantOf = function(_, parent) return parent == stage end}
    local panel = {Visible = false}
    local jobs = {}
    local env = {stage = stage, GuiService = {SelectedObject = node}, state = {phase = "inspect", itemId = "musicBox", disclosed = {mark = false, repair = false}},
        selectionRevision = 1, sizeRevision = 1, helpRefocusGeneration = 0, scrollRevision = 7, viewEpoch = 1,
        helpPanel = panel, helpPanelText = {}, help = {FindFirstChild = function() return nil end},
        Rules = rules, Vector2 = {zero = {X = 0, Y = 0}, new = function(x, y) return {X = x, Y = y} end},
        task = {defer = function(fn) table.insert(jobs, fn) end}, updateHeaderNotice = function() end}
    env.reflow = function() node.AbsolutePosition.Y = (panel.Visible and 282 or 452) - stage.CanvasPosition.Y end
    local api = luau.load(source:sub(first, last - 1) .. "\n" .. source:sub(helpFirst, helpLast - 1) .. [[
        return {record = recordSelectionScroll, open = showHelp, close = function() dismissHelp(true) end}
    ]], {environment = env})()
    local function flush() while #jobs > 0 do table.remove(jobs, 1)() end end
    api.record(node) flush()
    api.open() flush()
    assert(panel.Visible and stage.CanvasPosition.Y == 282 and env.GuiService.SelectedObject == node)
    api.close() flush()
    assert(not panel.Visible and stage.CanvasPosition.Y == 328 and env.GuiService.SelectedObject == node)
end
