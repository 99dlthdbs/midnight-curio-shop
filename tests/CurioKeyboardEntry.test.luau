local KeyboardEntry = require("../src/shared/CurioKeyboardEntry")

-- Exercise the client’s actual ownership predicate for the exhibition controls.
do
    local fs, luau = require("@lune/fs"), require("@lune/luau")
    local source = fs.readFile("src/client/CurioClient.client.luau")
    local a = assert(source:find("isOwn = function(node)", 1, true))
    local b = assert(source:find("\n\tcanInteract =", a, true))
    local stage, helpPanel, panel = {}, {}, {}
    local tool = {IsDescendantOf=function(_, parent) return parent == stage end}
    local opener = {IsDescendantOf=function() return false end}
    local share = {IsDescendantOf=function(_, parent) return parent == panel end}
    local external = {IsDescendantOf=function() return false end}
    local e = {stage=stage, helpPanel=helpPanel, figma={exhibitionOpen=opener,exhibitionPanel=panel}, close={}, help={}, recoveryNotice={}, preview={}}
    local isOwn = luau.load("return {" .. source:sub(a, b-1) .. "}", {environment=e})().isOwn
    assert(isOwn(tool) and isOwn(opener) and isOwn(share) and not isOwn(external))
    local selected
    local entry = KeyboardEntry.new({getSelected=function() return selected end, setSelected=function(x) selected=x end,
        isOwn=isOwn, canInteract=function() return true end, canEnter=function() return true end,
        canRestore=function() return true end, getTarget=function() return tool end, canSelect=function() return true end})
    entry:begin(false) entry:release() assert(selected == tool)
    entry:transfer(tool,opener) selected=opener entry:selectionChanged()
    selected=share entry:selectionChanged() entry:selectionGained(share,true)
    entry:begin(false) assert(selected == nil, "keyboard exit retains ownership through exhibition navigation")
end


-- Run the actual link assignments for enabled and unavailable previews.
do
	local fs = require("@lune/fs")
	local luau = require("@lune/luau")
	local source = fs.readFile("src/client/CurioClient.client.luau")
	local first = assert(source:find("close.NextSelectionDown =", 1, true))
	local last = assert(source:find("\n\tlocal selected =", first, true))
	local close, preview = {}, {Selectable = true}
	local link = luau.load(source:sub(first, last - 1), {environment = {close = close, preview = preview}})
	link()
	assert(close.NextSelectionDown == preview and preview.NextSelectionUp == close)
	preview.Selectable = false
	link()
	assert(close.NextSelectionDown == nil and preview.NextSelectionUp == nil)
end

local function scenario()
	local selected, allowed, enterable, restorable, selectable = nil, true, true, true, true
	local writes = {}
	local close, notice, stage, decline, mark, repair, negotiate, rotate, external = {}, {}, {}, {}, {}, {}, {}, {}, {}
	local own = {[close] = true, [notice] = true, [stage] = true, [decline] = true, [mark] = true, [repair] = true, [negotiate] = true, [rotate] = true}
	local entry = KeyboardEntry.new({
		getSelected = function() return selected end,
		setSelected = function(node) selected = node table.insert(writes, node or "nil") end,
		isOwn = function(node) return own[node] == true end,
		canInteract = function() return allowed end,
		canEnter = function() return enterable end,
		canRestore = function() return restorable end,
		getTarget = function() return close end,
		canSelect = function(node) return (node == close or node == rotate) and selectable end,
	})
	return {
		entry = entry, close = close, notice = notice, stage = stage, decline = decline, mark = mark, repair = repair, negotiate = negotiate, rotate = rotate, external = external, writes = writes,
		selected = function() return selected end,
		select = function(node) selected = node end,
		allow = function(value) allowed = value end,
		enterable = function(value) enterable = value end,
		restorable = function(value) restorable = value end,
		selectable = function(value) selectable = value end,
	}
end

local s = scenario()
s.entry:begin(false)
assert(s.selected() == s.close and #s.writes == 1)
s.entry:begin(false)
assert(s.selected() == s.close and #s.writes == 1, "a held key must not repeat")
s.entry:release()

local route = scenario()
route.entry:begin(false) route.entry:release()
for _, node in {route.stage, route.decline, route.mark, route.repair, route.negotiate, route.rotate} do
	route.select(node)
	route.entry:selectionChanged()
	route.entry:selectionGained(node, true)
end
route.entry:begin(false)
assert(route.selected() == nil, "F6 exits after navigation through the scrolling panel")
route.entry:release()

local handoff = scenario()
handoff.entry:begin(false) handoff.entry:release()
handoff.entry:relinquish()
assert(handoff.selected() == handoff.close, "changing input must not clear the selected object")
handoff.entry:begin(false)
assert(handoff.selected() == handoff.close, "F6 must not claim a relinquished selection")
handoff.entry:release()

local noticeRoute = scenario()
noticeRoute.entry:begin(false) noticeRoute.entry:release()
noticeRoute.select(noticeRoute.notice)
noticeRoute.entry:selectionChanged()
noticeRoute.entry:selectionGained(noticeRoute.notice, true)
noticeRoute.entry:begin(false)
assert(noticeRoute.selected() == nil, "F6 exits an owned recovery notice")
noticeRoute.entry:release()
s.select(s.rotate)
s.entry:selectionGained(s.rotate, true)
s.entry:begin(false)
assert(s.selected() == nil and #s.writes == 2, "exit clears the navigated owned target")
s.entry:release()

for _, block in {"processed", "context", "target"} do
	local t = scenario()
	if block == "context" then t.allow(false) end
	if block == "target" then t.selectable(false) end
	t.entry:begin(block == "processed")
	assert(t.selected() == nil and #t.writes == 0)
	t.allow(true) t.selectable(true)
	t.entry:begin(false)
	assert(t.selected() == nil, "a blocked hold must not activate when the context changes")
	t.entry:release()
	t.entry:begin(false)
	assert(t.selected() == t.close)
end

for _, selected in {"external", "own", "notice"} do
	local t = scenario()
	t.select(selected == "external" and t.external or (selected == "notice" and t.notice or t.rotate))
	t.entry:begin(false)
	assert(#t.writes == 0, "existing selection must never be taken over")
end

for _, busy in {"pending", "recovering"} do
	local t = scenario()
	t.enterable(false)
	t.entry:begin(false)
	assert(t.selected() == nil and #t.writes == 0, busy .. " cannot enter")
	t.entry:release() t.enterable(true) t.entry:begin(false) t.entry:release()
	t.enterable(false) t.entry:begin(false)
	assert(t.selected() == nil and #t.writes == 2, busy .. " can exit an owned selection")
end

local blockedExit = scenario()
blockedExit.entry:begin(false) blockedExit.entry:release()
blockedExit.enterable(false)
blockedExit.entry:begin(true)
assert(blockedExit.selected() == blockedExit.close, "processed input must not exit")
blockedExit.entry:release() blockedExit.allow(false) blockedExit.entry:begin(false)
assert(blockedExit.selected() == blockedExit.close, "menu and text focus must not be overridden")

local staleBusy = scenario()
staleBusy.entry:begin(false) staleBusy.entry:release()
staleBusy.enterable(false)
staleBusy.select(staleBusy.external)
staleBusy.entry:begin(false)
assert(staleBusy.selected() == staleBusy.external, "stale ownership cannot clear an external selection while busy")

for _, change in {"external", "nil", "programmatic"} do
	local t = scenario()
	t.entry:begin(false) t.entry:release()
	if change == "external" then t.select(t.external) t.entry:selectionChanged()
	elseif change == "nil" then t.select(nil) t.entry:selectionChanged()
	else t.select(t.rotate) t.entry:selectionGained(t.rotate, false) end
	local before = t.selected()
	t.entry:cancel()
	assert(t.selected() == before and #t.writes == 1, "unowned selection must not be cleared")
end

local changed = scenario()
changed.entry:begin(false)
changed.entry:cancel()
assert(changed.selected() == nil)
changed.entry:begin(false)
assert(changed.selected() == nil, "device switch does not release a held key")
changed.entry:release()
changed.entry:begin(false)
changed.entry:windowLost()
assert(changed.selected() == nil)
changed.entry:begin(false)
assert(changed.selected() == changed.close, "focus loss resets a missing key release")

local race = scenario()
race.entry:begin(false)
race.select(race.external)
race.entry:cancel()
assert(race.selected() == race.external, "a late cancellation must not clear an external selection")

local transfer = scenario()
transfer.entry:begin(false) transfer.entry:release()
transfer.entry:transfer(transfer.close, transfer.rotate)
transfer.select(transfer.rotate)
transfer.entry:selectionGained(transfer.rotate, false)
transfer.entry:begin(false)
assert(transfer.selected() == nil, "an intentional internal transfer retains ownership")
transfer.entry:release()

local disabledTransfer = scenario()
disabledTransfer.entry:begin(false) disabledTransfer.entry:release()
disabledTransfer.selectable(false)
disabledTransfer.entry:transfer(disabledTransfer.close, disabledTransfer.rotate)
disabledTransfer.select(disabledTransfer.rotate)
disabledTransfer.entry:cancel()
assert(disabledTransfer.selected() == disabledTransfer.rotate, "a disabled target is not acquired")

local rebuilt = scenario()
rebuilt.entry:begin(false) rebuilt.entry:release()
local token = rebuilt.entry:suspend(rebuilt.close)
rebuilt.select(nil) rebuilt.entry:selectionChanged()
rebuilt.entry:resume(token, rebuilt.rotate)
rebuilt.select(rebuilt.rotate)
rebuilt.entry:begin(false)
assert(rebuilt.selected() == nil, "a synchronous rebuild can restore its owned target")
rebuilt.entry:release()

local stale = scenario()
stale.entry:begin(false) stale.entry:release()
local oldToken = stale.entry:suspend(stale.close)
stale.select(nil) stale.entry:selectionChanged()
stale.select(stale.external) stale.entry:selectionChanged()
stale.select(nil)
stale.entry:resume(oldToken, stale.rotate)
stale.select(stale.rotate)
stale.entry:cancel()
assert(stale.selected() == stale.rotate, "a stale rebuild must not acquire a new selection")

local busyRestore = scenario()
busyRestore.entry:begin(false) busyRestore.entry:release()
local busyToken = busyRestore.entry:suspend(busyRestore.close)
busyRestore.select(nil) busyRestore.entry:selectionChanged()
busyRestore.restorable(false)
busyRestore.entry:resume(busyToken, busyRestore.rotate)
busyRestore.select(busyRestore.rotate)
busyRestore.entry:cancel()
assert(busyRestore.selected() == busyRestore.rotate, "busy recovery cannot acquire a restored action")

-- Exercise the actual client wiring with input and GUI signal doubles.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("keyboardEntry = KeyboardEntry.new({", 1, true))
local last = assert(source:find("\nlocal scrollHint =", first, true))
local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			local connection = {connected = true}
			function connection:Disconnect() self.connected = false end
			table.insert(listeners, {fn = fn, connection = connection})
			return connection
		end,
		fire = function(_, ...)
			for _, item in listeners do if item.connection.connected then item.fn(...) end end
		end,
	}
end
local began, ended, lost, device, textFocus, menuOpen, selectedChanged, navigationChanged, stageGained = signal(), signal(), signal(), signal(), signal(), signal(), signal(), signal(), signal()
local guiDestroyed, scriptDestroyed = signal(), signal()
local close = {Visible = true, Active = true, Selectable = true, Parent = {}}
local recoveryNotice = {Visible = true, Active = true, Selectable = true, Parent = {}}
local guiService = {GuiNavigationEnabled = true, MenuIsOpen = false, SelectedObject = nil, MenuOpened = menuOpen,
	GetPropertyChangedSignal = function(_, name) return name == "SelectedObject" and selectedChanged or navigationChanged end}
local inputService = {InputBegan = began, InputEnded = ended, WindowFocusReleased = lost, LastInputTypeChanged = device, TextBoxFocused = textFocus,
	GetFocusedTextBox = function(self) return self.textbox end, IsKeyDown = function(self, keyCode) return self.modifier == keyCode end}
local key = {UserInputType = "keyboard", KeyCode = "F6"}
local keyCodes = {F6 = "F6", Escape = "Escape", ButtonB = "ButtonB"}
for _, name in {"LeftShift", "RightShift", "LeftControl", "RightControl", "LeftAlt", "RightAlt", "LeftMeta", "RightMeta", "LeftSuper", "RightSuper"} do keyCodes[name] = name end
local env = {KeyboardEntry = KeyboardEntry, GuiService = guiService, UserInputService = inputService,
	stage = {Visible = true, SelectionGained = stageGained}, state = {phase = "inspect"}, close = close, recoveryNotice = recoveryNotice, gui = {Destroying = guiDestroyed}, script = {Destroying = scriptDestroyed},
    Enum = {UserInputType = {Keyboard = "keyboard"}, KeyCode = keyCodes, GuiNavigationDirection = {None = "none"}}}
env.help, env.helpPanel = {}, {}
env.preview, env.rotationBackHandled = {}, {}
local active = false
env.rotationMode = {isActive = function() return active end, exit = function() active = false end}
local dismissed = 0
env.dismissHelp = function() dismissed += 1 end
local setBusy, wiredEntry, setHelp = luau.load(source:sub(first, last - 1) .. "\nreturn function(p, r) pending = p recovering = r end, keyboardEntry, function(v) helpReading = v end", {environment = env})()
setHelp(true)
guiService.SelectedObject = env.helpPanel
local escape = {UserInputType = "keyboard", KeyCode = "Escape"}
began:fire(escape, true)
guiService.MenuIsOpen = true began:fire(escape, false) guiService.MenuIsOpen = false
inputService.textbox = {} began:fire(escape, false) inputService.textbox = nil
inputService.modifier = "LeftShift" began:fire(escape, false) inputService.modifier = nil
guiService.SelectedObject = {IsDescendantOf = function() return false end} began:fire(escape, false)
assert(dismissed == 0, "processed, menu, text, modifier and external selection must be respected")
guiService.SelectedObject = env.helpPanel began:fire(escape, false)
assert(dismissed == 1)
guiService.SelectedObject = env.help
local backButton = {UserInputType = "Enum.UserInputType.Gamepad1", KeyCode = "ButtonB"}
began:fire(backButton, true)
guiService.SelectedObject = {IsDescendantOf = function() return false end} began:fire(backButton, false)
assert(dismissed == 1, "processed B and external selection must not dismiss the panel")
guiService.SelectedObject = env.help
began:fire(backButton, false)
assert(dismissed == 2, "unprocessed B is a candidate, not engine verification")
local stageAction = {IsDescendantOf = function(_, parent) return parent == env.stage end}
guiService.SelectedObject = stageAction
began:fire(escape, false)
assert(dismissed == 3, "own tool selections can close help")
guiService.SelectedObject = env.preview
active = true
began:fire(escape, false)
assert(dismissed == 3, "rotation must end before help can close")
active = false
env.rotationBackHandled.Escape = true
began:fire(escape, false)
assert(dismissed == 3, "a key already handled by rotation must not close help")
ended:fire(escape)
began:fire(escape, false)
assert(dismissed == 4, "a later back press can close help")
active = true
began:fire(backButton, false)
assert(dismissed == 4, "B must also leave rotation before closing help")
active = false
env.rotationBackHandled.ButtonB = true
began:fire(backButton, false)
assert(dismissed == 4, "a B press already handled by rotation must not close help")
ended:fire(backButton)
began:fire(backButton, false)
assert(dismissed == 5)
setHelp(false) guiService.SelectedObject = nil
began:fire(key, false)
assert(guiService.SelectedObject == close)
ended:fire(key)
began:fire(key, false)
assert(guiService.SelectedObject == nil)
ended:fire(key)
began:fire(key, false) ended:fire(key)
guiService.SelectedObject = env.stage
selectedChanged:fire()
stageGained:fire("down")
began:fire(key, false)
assert(guiService.SelectedObject == nil, "selection ownership follows navigation to the panel")
ended:fire(key)
began:fire(key, false) ended:fire(key)
guiService.SelectedObject = env.stage
selectedChanged:fire()
stageGained:fire("none")
began:fire(key, false)
assert(guiService.SelectedObject == env.stage, "a manual panel selection must not be claimed")
ended:fire(key)
guiService.SelectedObject = nil
selectedChanged:fire()
began:fire(key, false) ended:fire(key)
assert(guiService.SelectedObject == close)
device:fire("Enum.UserInputType.Gamepad1")
began:fire({UserInputType = "Enum.UserInputType.Gamepad1"}, false)
assert(guiService.SelectedObject == close, "gamepad input must preserve selection")
guiService.SelectedObject = nil
selectedChanged:fire()
for _, busy in {"pending", "recovering"} do
	began:fire(key, false) ended:fire(key)
	assert(guiService.SelectedObject == close)
	setBusy(busy == "pending", busy == "recovering")
	guiService.MenuIsOpen = true
	began:fire(key, false) ended:fire(key)
	assert(guiService.SelectedObject == close, "menu focus blocks F6 exit")
	guiService.MenuIsOpen = false inputService.textbox = {}
	began:fire(key, false) ended:fire(key)
	assert(guiService.SelectedObject == close, "text focus blocks F6 exit")
	inputService.textbox = nil
	began:fire(key, true) ended:fire(key)
	assert(guiService.SelectedObject == close, "processed F6 cannot exit")
	began:fire(key, false)
	assert(guiService.SelectedObject == nil, busy .. " must allow safe F6 exit")
	ended:fire(key)
	setBusy(false, false)
end
for _, busy in {"pending", "recovering", "both"} do
	setBusy(busy ~= "recovering", busy ~= "pending")
	began:fire(key, false) ended:fire(key)
	assert(guiService.SelectedObject == (busy == "pending" and close or recoveryNotice), busy .. " must select only a safe target")
	began:fire(key, false) ended:fire(key)
	assert(guiService.SelectedObject == nil, busy .. " must allow exit")
end
setBusy(false, true) recoveryNotice.Active = false
began:fire(key, false) ended:fire(key)
assert(guiService.SelectedObject == close, "an unavailable recovery notice falls back to close")
began:fire(key, false) ended:fire(key)
recoveryNotice.Active = true
setBusy(true, false)
began:fire(key, false) ended:fire(key)
assert(guiService.SelectedObject == close)
setBusy(false, true)
guiService.SelectedObject = recoveryNotice
selectedChanged:fire()
wiredEntry:selectionGained(recoveryNotice, true)
began:fire(key, false) ended:fire(key)
assert(guiService.SelectedObject == nil, "F6 must exit after navigation to recovery notice")
local outside = {IsDescendantOf = function() return false end}
guiService.SelectedObject = outside
selectedChanged:fire()
began:fire(key, false) ended:fire(key)
assert(guiService.SelectedObject == outside, "busy F6 must preserve external selection")
guiService.SelectedObject = nil selectedChanged:fire()
setBusy(false, false)
for _, condition in {"menu", "text", "hidden", "disabled", "navigation", "processed"} do
	setBusy(condition == "pending", condition == "recovering")
	guiService.GuiNavigationEnabled = condition ~= "navigation"
	guiService.MenuIsOpen = condition == "menu"
	inputService.textbox = condition == "text" and {} or nil
	env.stage.Visible = condition ~= "hidden"
	close.Active = condition ~= "disabled"
	began:fire(key, condition == "processed")
	assert(guiService.SelectedObject == nil, condition)
	ended:fire(key)
end
setBusy(false, false) guiService.GuiNavigationEnabled = true guiService.MenuIsOpen = false inputService.textbox = nil env.stage.Visible = true close.Active = true
for _, modifier in {"LeftShift", "RightShift", "LeftControl", "RightControl", "LeftAlt", "RightAlt", "LeftMeta", "RightMeta", "LeftSuper", "RightSuper"} do
	inputService.modifier = modifier
	began:fire(key, false)
	assert(guiService.SelectedObject == nil, modifier)
	ended:fire(key)
end
inputService.modifier = nil
began:fire({UserInputType = "keyboard", KeyCode = "Other"}, false)
assert(guiService.SelectedObject == nil)
began:fire(key, false) ended:fire(key)
device:fire("gamepad")
assert(guiService.SelectedObject == nil)
began:fire(key, false) ended:fire(key)
menuOpen:fire()
assert(guiService.SelectedObject == nil)
began:fire(key, false) ended:fire(key)
textFocus:fire()
assert(guiService.SelectedObject == nil)
began:fire(key, false) ended:fire(key)
lost:fire()
assert(guiService.SelectedObject == nil)
began:fire(key, false) ended:fire(key)
guiService.GuiNavigationEnabled = false
navigationChanged:fire()
assert(guiService.SelectedObject == nil)
guiService.GuiNavigationEnabled = true
guiDestroyed:fire()
scriptDestroyed:fire()
began:fire(key, false)
assert(guiService.SelectedObject == nil, "destroyed GUI must disconnect input handlers")

print("CurioKeyboardEntry: guarded entry, ownership, repeat and lifecycle passed with doubles")
