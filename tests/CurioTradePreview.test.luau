-- Check local preview lifecycle with isolated model and GUI doubles.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local rbx = require('@lune/roblox')
local source = fs.readFile('src/client/CurioClient.client.luau')
local first = assert(source:find('-- A local, noninteractive trade view',1,true))
local last = assert(source:find('\nlocal requestDisplayRefresh',first,true))
local function model(name)
 return {Clone=function() return {Name=name,GetBoundingBox=function() return rbx.CFrame.new() end} end}
end
local stage = {Visible=true}
local state = {phase='inspect',itemId='musicBox'}
local f = {}
local env = {figma=f,stage=stage,state=state,viewportMeasure={AbsoluteSize={X=565,Y=338}},gui={},musicModel=model('music'),watchModel=model('watch'),
 isWatch=function(s) return s and s.itemId=='pocketWatch' end,
 Instance={new=function(class) return {ClassName=class} end},Vector2=rbx.Vector2,Vector3=rbx.Vector3,CFrame=rbx.CFrame}
luau.load(source:sub(first,last-1),{environment=env})()
assert(not f.tradePreview.Active and not f.tradePreview.Selectable and not f.tradePreview.Visible)
f.updateTradePreview()
assert(not f.tradePreview.Visible and not f.tradeMusic.Parent and not f.tradeWatch.Parent)
for _, item in {'musicBox','pocketWatch'} do
 for _, phase in {'negotiate','counter'} do
  state.itemId, state.phase = item, phase
  f.updateTradePreview()
  assert(f.tradePreview.Visible and f.tradeCamera.CFrame)
  assert((f.tradeMusic.Parent==f.tradePreview)==(item=='musicBox'))
  assert((f.tradeWatch.Parent==f.tradePreview)==(item=='pocketWatch'))
 end
end
stage.Visible=false
f.updateTradePreview()
assert(not f.tradePreview.Visible and not f.tradeMusic.Parent and not f.tradeWatch.Parent)
stage.Visible=true state.phase='counter' env.viewportMeasure.AbsoluteSize={X=390,Y=844}
f.updateTradePreview()
assert(not f.tradePreview.Visible and not f.tradeMusic.Parent and not f.tradeWatch.Parent,'unsupported portrait retains the original world presentation')
stage.Visible=true state.phase='closed'
f.updateTradePreview()
assert(not f.tradePreview.Visible and not f.tradeMusic.Parent and not f.tradeWatch.Parent)
print('CurioTradePreview: local two-item, open, close and phase lifecycle passed with doubles')
