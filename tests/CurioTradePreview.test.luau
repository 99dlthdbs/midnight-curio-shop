-- Check local preview lifecycle with isolated model and GUI doubles.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local rbx = require('@lune/roblox')
local source = fs.readFile('src/client/CurioClient.client.luau')
local first = assert(source:find('-- A local, noninteractive trade view',1,true))
local last = assert(source:find('\nlocal requestDisplayRefresh',first,true))
local function model(name)
 return {Clone=function()
  local marks={}
  marks.MarkTarget={Destroy=function() marks.MarkTarget=nil end}
  for i=1,5 do marks[(name=='watch' and 'Star' or 'Mark')..i]={Transparency=1} end
  for i=1,3 do marks['RepairMark'..i]={Transparency=1} end
  return {Name=name,marks=marks,FindFirstChild=function(_,key) return marks[key] end,GetBoundingBox=function() return rbx.CFrame.new() end}
 end}
end
local stage = {Visible=true}
local state = {phase='inspect',itemId='musicBox',discovered={mark=false,repair=false}}
local f = {}
local env = {figma=f,stage=stage,state=state,viewportMeasure={AbsoluteSize={X=565,Y=338}},gui={},musicModel=model('music'),watchModel=model('watch'),
 isWatch=function(s) return s and s.itemId=='pocketWatch' end,
 Instance={new=function(class) return {ClassName=class} end},Vector2=rbx.Vector2,Vector3=rbx.Vector3,CFrame=rbx.CFrame}
luau.load(source:sub(first,last-1),{environment=env})()
assert(not f.tradePreview.Active and not f.tradePreview.Selectable and not f.tradePreview.Visible)
assert(f.tradeCamera.FieldOfView==48)
f.updateTradePreview()
assert(not f.tradePreview.Visible and not f.tradeMusic.Parent and not f.tradeWatch.Parent)
for _, item in {'musicBox','pocketWatch'} do
 for _, phase in {'negotiate','counter'} do
  state.itemId, state.phase = item, phase
  f.updateTradePreview()
  assert(f.tradePreview.Visible and f.tradeCamera.CFrame)
  assert((f.tradeMusic.Parent==f.tradePreview)==(item=='musicBox'))
  assert((f.tradeWatch.Parent==f.tradePreview)==(item=='pocketWatch'))
  local selected=item=='musicBox' and f.tradeMusic or f.tradeWatch
  local key=item=='musicBox' and 'Mark1' or 'Star1'
  assert(selected.marks[key].Transparency==1 and selected.marks.RepairMark1.Transparency==1,'undiscovered details remain hidden')
  state.discovered.mark,state.discovered.repair=true,true
  f.updateTradePreview()
  assert(selected.marks[key].Transparency==0 and selected.marks.RepairMark1.Transparency==0,'confirmed details are visible')
  state.discovered.mark,state.discovered.repair=false,false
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
-- Conservative projected bounding boxes at the configured camera pose; Studio rendering is separate.
local Layout=require('../src/shared/CurioLayout')
local direction=rbx.Vector3.new(0,4.5,7).Unit
local up=rbx.Vector3.new(0,direction.Z,-direction.Y)
local tangent=math.tan(math.rad(24))
for _, viewport in {{565,338},{677,338},{1280,660}} do
 local _,_,width,height=Layout.tradePreview(viewport[1],viewport[2])
 for _, box in {{4.2,2.7,2.7},{3.3,3.8,0.7}} do
  local minX,maxX=math.huge,-math.huge
  for _,x in {-box[1]/2,box[1]/2} do for _,y in {-box[2]/2,box[2]/2} do for _,z in {-box[3]/2,box[3]/2} do
   local point=rbx.Vector3.new(x,y,z)
   local depth=6.3-point:Dot(direction)
   local px=x/(depth*tangent*(width/height))
   local py=point:Dot(up)/(depth*tangent)
   assert(math.abs(px)<0.95 and math.abs(py)<0.95,'item fits within the enlarged viewport')
   minX,maxX=math.min(minX,px),math.max(maxX,px)
  end end end
  assert((maxX-minX)*width/2>=60,'both items project to at least 60px at tested sizes')
 end
end
print('CurioTradePreview: local two-item, open, close and phase lifecycle passed with doubles')
