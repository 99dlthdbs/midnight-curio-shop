local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rules = require("../src/shared/CurioRules")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local helpPreviousSpeech, helpText", 1, true))
local last = assert(source:find("\npreview =", first, true))
local function signal()
    local handlers = {}
    return {
        Connect = function(_, fn)
            local connection = {connected = true}
            function connection:Disconnect() self.connected = false end
            table.insert(handlers, {connection, fn})
            return connection
        end,
        fire = function()
            for _, h in handlers do if h[1].connected then h[2]() end end
        end,
    }
end
local function run(change)
    local events = {CanvasPosition = signal(), AbsoluteSize = signal(), CanvasSize = signal(), SelectedObject = signal()}
    local initial = {X = 0, Y = 15}
    local panel = {Visible = true, CanvasPosition = initial, AbsoluteSize = {X = 320, Y = 196}, CanvasSize = {Y = {Offset = 500}}}
    function panel:GetPropertyChangedSignal(name) return assert(events[name]) end
    local gui = {SelectedObject = {}}
    function gui:GetPropertyChangedSignal(name) return assert(events[name]) end
    local updates = 0
    local env = {stage = panel, GuiService = gui, state = {phase = "inspect", disclosed = {mark = false, repair = false}},
        speech = {Text = "기존 대사"}, Rules = rules, viewEpoch = 2, scrollRevision = 0,
        Vector2 = {new = function(x, y) return {X = x, Y = y} end},
        help = {FindFirstChild = function() return nil end}, updateHeaderNotice = function() updates += 1 end}
    env.focusMessage = function() panel.CanvasPosition = {X = 0, Y = 246} events.CanvasPosition.fire() end
    local api = luau.load(source:sub(first, last - 1) .. [[
        return {open = showHelp, dismiss = dismissHelp, reading = function() return helpReading end, setPhase = function(v) state.phase = v end,
            setState = function(v) state = v end, setView = function(v) viewEpoch = v end,
            setBusy = function(p, r) pending, recovering = p, r end}
    ]], {environment = env})()
    api.open()
    assert(panel.CanvasPosition.Y == 246 and env.speech.Text ~= "기존 대사")
    assert(api.reading() and updates == 1)
    if change == "scroll" then panel.CanvasPosition = {X = 0, Y = 100} events.CanvasPosition.fire()
    elseif change == "scroll-back" then local pos = panel.CanvasPosition panel.CanvasPosition = {X = 0, Y = 100} events.CanvasPosition.fire() panel.CanvasPosition = pos events.CanvasPosition.fire()
    elseif change == "focus" then gui.SelectedObject = {} events.SelectedObject.fire()
    elseif change == "focus-back" then local selected = gui.SelectedObject gui.SelectedObject = {} events.SelectedObject.fire() gui.SelectedObject = selected events.SelectedObject.fire()
    elseif change == "resize" then panel.AbsoluteSize = {X = 772, Y = 196} events.AbsoluteSize.fire()
    elseif change == "canvas" then panel.CanvasSize = {Y = {Offset = 520}} events.CanvasSize.fire()
    elseif change == "phase" then api.setPhase("negotiate")
    elseif change == "state" then api.setState({phase = "inspect"})
    elseif change == "pending" then api.setBusy(true, false)
    elseif change == "recovering" then api.setBusy(false, true)
    elseif change == "close" then panel.Visible = false
    elseif change == "reopen" then api.setView(3)
    elseif change == "new-message" then env.speech.Text = "새 오류"
    end
    local before = panel.CanvasPosition.Y
    if change == "implicit" then api.dismiss() else api.dismiss(true) end
    assert(not api.reading() and updates == 2)
    if change == "none" then assert(panel.CanvasPosition.Y == 15, "unchanged help scroll should be restored")
    else assert(panel.CanvasPosition.Y == before, change .. " must retain the latest position") end
    assert(env.speech.Text == (change == "new-message" and "새 오류" or "기존 대사"))
    -- Disconnected observers cannot affect a later help session.
    if change == "none" then
        events.CanvasPosition.fire()
        api.open() api.dismiss(true)
        assert(panel.CanvasPosition.Y == 15)
    end
end
for _, change in {"none", "scroll", "scroll-back", "focus", "focus-back", "resize", "canvas", "phase", "state", "pending", "recovering", "close", "reopen", "new-message", "implicit"} do run(change) end
print("CurioHelpScroll: restore only an untouched help scroll, with lifecycle doubles")
