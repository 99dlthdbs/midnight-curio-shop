local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local mode = require("../src/shared/CurioRotationMode")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local rotationEntryName", 1, true))
local last = assert(source:find("\nlocal tip =", first, true))
local function signal()
    local s = {}
    function s:Connect(fn) self.fn = fn end
    function s:fire(...) if self.fn then self.fn(...) end end
    return s
end
local focused, blurred = signal(), signal()
local lost, regained, textFocus, device, menu = signal(), signal(), signal(), signal(), signal()
local preview = {Visible = true, Selectable = true, SelectionGained = focused, SelectionLost = blurred,
    AbsolutePosition = {Y = 20}, AbsoluteSize = {Y = 120}}
local stage = {Visible = true, AbsolutePosition = {Y = 0}, AbsoluteSize = {Y = 196},
    CanvasPosition = {Y = 0}, CanvasSize = {Y = {Offset = 400}}}
local service = {WindowFocusReleased = lost, WindowFocused = regained, TextBoxFocused = textFocus,
    LastInputTypeChanged = device, GetFocusedTextBox = function(self) return self.textbox end}
local guiService = {SelectedObject = preview, GuiNavigationEnabled = true, MenuIsOpen = false, MenuOpened = menu}
local names = {"Return", "KeypadEnter", "Space", "ButtonA", "Escape", "ButtonB", "Up", "Down", "Left", "Right", "DPadUp", "DPadDown", "DPadLeft", "DPadRight", "I", "J", "K", "L"}
local keys = {} for _, key in names do keys[key] = key end
local bindings = {}
local cas = {
    BindActionAtPriority = function(_, name, fn, touch, priority, ...)
        assert(not touch and priority == 3000) bindings[name] = {fn = fn, keys = {...}}
    end,
    UnbindAction = function(_, name) bindings[name] = nil end,
}
local pivot = roblox.CFrame.new()
local env = {RotationMode = mode, ContextActionService = cas, preview = preview, stage = stage, rotationBackHandled = {},
    state = {phase = "inspect"}, GuiService = guiService, UserInputService = service,
    keyboardEntry = {selectionGained = function() end}, keyboardModifierDown = function() return false end,
    previewCamera = {CFrame = roblox.CFrame.new()}, model = {GetPivot = function() return pivot end, PivotTo = function(_, value) pivot = value end}, fitPreviewCamera = function() end,
    CFrame = roblox.CFrame, Vector2 = {new = function(x, y) return {X = x, Y = y} end},
    gui = {Destroying = signal()}, script = {Destroying = signal()}, updateHeaderNotice = function() end,
    Enum = {ContextActionPriority = {High = {Value = 3000}}, ContextActionResult = {Sink = "sink", Pass = "pass"},
        UserInputState = {Begin = "begin"}, KeyCode = keys, GuiNavigationDirection = {None = "none"}}}
local setBusy = luau.load(source:sub(first, last - 1) .. "\nreturn function(p, r) pending = p recovering = r end", {environment = env})()
focused:fire("down")
assert(bindings.CurioPreviewEnter and not bindings.CurioPreviewMove)
preview.Parent = env.gui
stage.CanvasPosition = {Y = 80}
focused:fire("down")
assert(stage.CanvasPosition.Y == 80, "focusing the fixed preview must preserve manual stage scroll")
preview.Parent = nil
stage.CanvasPosition = {Y = 0}
assert(bindings.CurioPreviewEnter.fn("", "begin") == "sink")
assert(bindings.CurioPreviewMove and bindings.CurioPreviewExit)
local before = pivot
assert(bindings.CurioPreviewMove.fn("", "begin", {KeyCode = keys.DPadUp}) == "sink" and pivot ~= before)
for _, key in {keys.I, keys.J, keys.K, keys.L} do
    assert(table.find(bindings.CurioPreviewMove.keys, key))
    before = pivot
    assert(bindings.CurioPreviewMove.fn("", "begin", {KeyCode = key}) == "sink" and pivot ~= before)
    assert(guiService.SelectedObject == preview)
end
assert(bindings.CurioPreviewExit.fn("", "begin", {KeyCode = keys.Escape}) == "sink")
assert(env.rotationBackHandled[keys.Escape], "the same keypress cannot also dismiss help")
assert(not bindings.CurioPreviewMove and bindings.CurioPreviewEnter and guiService.SelectedObject == preview)
bindings.CurioPreviewEnter.fn("", "begin")
device:fire()
assert(not bindings.CurioPreviewMove and bindings.CurioPreviewEnter)
bindings.CurioPreviewEnter.fn("", "begin")
menu:fire()
assert(not bindings.CurioPreviewMove and bindings.CurioPreviewEnter)
bindings.CurioPreviewEnter.fn("", "begin")
setBusy(true, false)
assert(bindings.CurioPreviewMove.fn("", "begin", {KeyCode = keys.Up}) == "pass")
assert(not bindings.CurioPreviewMove and bindings.CurioPreviewEnter)
setBusy(false, false)
bindings.CurioPreviewEnter.fn("", "begin")
blurred:fire()
assert(not bindings.CurioPreviewEnter and not bindings.CurioPreviewMove)
focused:fire("down")
lost:fire()
assert(not bindings.CurioPreviewEnter)
regained:fire()
assert(bindings.CurioPreviewEnter)
textFocus:fire()
assert(not bindings.CurioPreviewMove)
print("CurioRotationWiring: focused entry, rotation and safe exits passed with doubles")
