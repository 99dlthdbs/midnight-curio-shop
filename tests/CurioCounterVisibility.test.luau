local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(string.find(source, "local function updateCounter(watch, hideForPreview)", 1, true))
local last = assert(string.find(source, "\nlocal previewCamera =", first, true))
local body = {LocalTransparencyModifier = 0, IsA = function(_, name) return name == "BasePart" end}
local latch = {LocalTransparencyModifier = 0, IsA = body.IsA}
local other = {IsA = function() return false end}
local original = {GetDescendants = function() return {body, latch, other} end}
local env = {counterWatch = {}, workspace = {FindFirstChild = function(_, name)
	assert(name == "MusicBox")
	return original
end}}
local update = luau.load(string.sub(source, first, last - 1) .. "\nreturn updateCounter", {environment = env})()

update(false, false)
assert(body.LocalTransparencyModifier == 0 and latch.LocalTransparencyModifier == 0 and env.counterWatch.Parent == nil)
update(false, true)
assert(body.LocalTransparencyModifier == 1 and latch.LocalTransparencyModifier == 1 and env.counterWatch.Parent == nil)
update(false, false)
assert(body.LocalTransparencyModifier == 0 and env.counterWatch.Parent == nil)
update(true, false)
assert(body.LocalTransparencyModifier == 1 and env.counterWatch.Parent == env.workspace)
update(true, true)
assert(body.LocalTransparencyModifier == 1 and env.counterWatch.Parent == nil)
update(true, false)
assert(body.LocalTransparencyModifier == 1 and env.counterWatch.Parent == env.workspace)
update(false, false)
assert(body.LocalTransparencyModifier == 0 and env.counterWatch.Parent == nil)

assert(string.find(source, 'updateCounter(isWatch(state), open and state and state.phase == "inspect")', 1, true))
assert(string.find(source, 'updateCounter(watch, stage.Visible and state.phase == "inspect")', 1, true))
print("CurioCounter: local visibility during preview and restoration passed")
