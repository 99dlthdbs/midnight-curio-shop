local fs,luau,roblox = require('@lune/fs'),require('@lune/luau'),require('@lune/roblox')
local src=fs.readFile('src/client/CurioInstanceClient.client.luau')
local Drag=require('../src/shared/CurioPreviewDrag')
local V,C=roblox.Vector3,roblox.CFrame
local function extract(name)
 local start=assert(src:find('figma.'..name..' = function(position)',1,true))
 local stop=assert(src:find('\nend',start,true))
 return src:sub(start,stop+3)
end
local rendered,focused,requests=0,0,0
local surface={}
local targets={mark={Position=V.new(0,0,0),CFrame=C.Angles(math.rad(90),0,0)},repair={Position=V.new(0,0,0),CFrame=C.new()}}
local allowTarget=nil
local allowAll=false
local stage={Visible=true,AbsolutePosition={X=0,Y=0},AbsoluteSize={X=200,Y=200}}
local preview={Visible=true,AbsolutePosition={X=20,Y=20},AbsoluteSize={X=160,Y=160}}
local state={phase='inspect',itemId='musicBox',discovered={mark=false,repair=false},money=1000,version=0}
local env={stage=stage,preview=preview,state=state,trial={status='active',day=2},
 isWatch=function(s) return s.itemId=='pocketWatch' end,
 figma={musicMarkTarget=targets.mark,watchMarkTarget=targets.mark,musicRepairTarget=targets.repair,watchRepairTarget=targets.repair,previewWorld={}},
 model={FindFirstChild=function() return surface end},previewCamera={},
 PreviewDrag={contains=function(_,_,_,target,_,_,_,_,clip) assert(clip.left==-20 and clip.right==180) return allowAll or target==allowTarget end},
 render=function() rendered+=1 end,focusContent=function() focused+=1 end,invoke=function() requests+=1 end}
local setter,get=luau.load(extract('openMarkFromPreview')..'\n'..extract('openRepairFromPreview')..'\n'..[[
return function(p,r,h,c) pending,recovering,helpReading,selectedClue=p,r,h,c end, function() return selectedClue end
]],{environment=env})()
for _,item in {'musicBox','pocketWatch'} do
 state.itemId=item
 for _,requested in {'mark','repair'} do
  env.trial.day=requested=='mark' and 2 or 3
  for _,chosen in {'mark','repair'} do
   setter(false,false,false,nil) allowTarget=targets[chosen]
   env.figma.openMarkFromPreview({X=100,Y=100}) env.figma.openRepairFromPreview({X=100,Y=100})
   assert(get()==chosen and state.money==1000 and state.version==0 and not state.discovered.mark and not state.discovered.repair)
   assert(requests==0, 'opening an area is not a stored discovery, fulfilment or price change')
  end
  setter(false,false,false,nil) allowAll=true
  local oldRender=rendered
  env.figma.openMarkFromPreview({X=100,Y=100}) env.figma.openRepairFromPreview({X=100,Y=100})
  assert(get()==nil and rendered==oldRender,'ambiguous overlap must not select either region')
  allowAll=false
  for _,blocked in {'pending','recovering','help','selected','found','miss'} do
   state.discovered[requested]=(blocked=='found')
   setter(blocked=='pending',blocked=='recovering',blocked=='help',blocked=='selected' and 'other' or nil)
   allowTarget=targets[requested] if blocked=='miss' then allowTarget=nil end
   local old=rendered
   if requested=='mark' then env.figma.openMarkFromPreview({X=100,Y=100}) else env.figma.openRepairFromPreview({X=100,Y=100}) end
   assert(rendered==old,'guarded or hidden targets must not select')
   state.discovered[requested]=false
  end
 end
end
assert(rendered==focused)
-- Direct hit geometry must reject wrong-facing, occluded and clipped targets for either region.
local cam={CFrame=C.new(0,0,10),FieldOfView=50} local size={X=320,Y=200}
for _,which in {'mark','repair'} do
 local t={Position=V.new(0,0,0)} local face={} local blocker={} local firstHit,secondHit=t,face local calls=0
 local world={Raycast=function() calls+=1 return {Instance=(calls%2==1 and firstHit or secondHit)} end}
 local function hit(normal,clip) calls=0 return Drag.contains(cam,size,world,t,face,normal,160,100,clip) end
 assert(hit(V.new(0,0,1)))
 assert(not hit(V.new(0,0,-1)))
 firstHit=blocker assert(not hit(V.new(0,0,1))) firstHit=t
 secondHit=blocker assert(not hit(V.new(0,0,1))) secondHit=face
 assert(not hit(V.new(0,0,1),{left=161,right=320,top=0,bottom=200}))
end
print('Requested observation: both items, requested and other region, no fulfilment, selection guards and hit geometry passed')
-- Both markers must reflect discovery and local selection; opening an already
-- found or unrelated clue must not leave a misleading clickable repair marker.
do
 local a=assert(src:find('\tlocal target = watch and figma.watchMarkTarget or figma.musicMarkTarget\n\tlocal showTarget',1,true))
 local b=assert(src:find('\n\tfound.Visible',a,true))
 local e={figma={musicMarkTarget={},musicRepairTarget={},watchMarkTarget={},watchRepairTarget={}}}
 local update=luau.load('return function(watch,state,selectedClue)\n'..src:sub(a,b-1)..'\nend',{environment=e})()
 for _,watch in {false,true} do
  local mark=watch and e.figma.watchMarkTarget or e.figma.musicMarkTarget
  local repair=watch and e.figma.watchRepairTarget or e.figma.musicRepairTarget
  for _,phase in {'inspect','negotiate'} do
   for _,selected in {'none','mark','repair'} do
    for _,foundMark in {false,true} do for _,foundRepair in {false,true} do
     local s={phase=phase,discovered={mark=foundMark,repair=foundRepair},money=350,version=1}
     local clue=selected~='none' and selected or nil
     update(watch,s,clue)
     local showMark=phase=='inspect' and not clue and not foundMark
     local showRepair=phase=='inspect' and not clue and not foundRepair
     assert(mark.CanQuery==showMark and mark.Transparency==(showMark and 0 or 1))
     assert(repair.CanQuery==showRepair and repair.Transparency==(showRepair and 0 or 1))
     assert(s.money==350 and s.version==1 and s.discovered.mark==foundMark and s.discovered.repair==foundRepair)
    end end
   end
  end
 end
end
print('Requested observation: both target visibility and raycast state follow selection and discovery')
-- The actual instance pointer handler only tries either region after an uncancelled tap.
do
 local first=assert(src:find('local drag = PreviewDrag.new()',1,true))
 local last=assert(src:find('\nlocal rotationEntryName',first,true))
 local function signal() return {Connect=function(self,fn) self.fn=fn end,fire=function(self,...) self.fn(...) end} end
 local began,changed,ended,lost=signal(),signal(),signal(),signal()
 local stage2={Visible=true,ScrollingEnabled=true,AbsolutePosition={X=0,Y=0},AbsoluteSize={X=200,Y=200}}
 local preview2={Visible=true,InputBegan=began,AbsolutePosition={X=20,Y=20},AbsoluteSize={X=160,Y=160}}
 local markCalls,repairCalls=0,0
 local e={PreviewDrag=Drag,stage=stage2,preview=preview2,UserInputService={InputChanged=changed,InputEnded=ended,WindowFocusReleased=lost},
  Enum={UserInputType={MouseButton1='mouse',MouseMovement='move',Touch='touch'},UserInputState={Cancel='cancel'}},
  model={GetPivot=function() return C.new() end,PivotTo=function() end},previewCamera={CFrame=C.new()},CFrame=C,fitPreviewCamera=function() end,
  figma={openMarkFromPreview=function() markCalls+=1 end,openRepairFromPreview=function() repairCalls+=1 end}}
 luau.load(src:sub(first,last-1),{environment=e})()
 local function gesture(x1,x2,cancel)
  local i={UserInputType='touch',Position={X=x1,Y=30}} began:fire(i) i.Position={X=x2,Y=30}
  if cancel then i.UserInputState='cancel' changed:fire(i) end ended:fire(i)
 end
 gesture(30,30,false) assert(markCalls==1 and repairCalls==1)
 gesture(30,39,false) gesture(30,30,true) gesture(21,19,false)
 assert(markCalls==1 and repairCalls==1 and stage2.ScrollingEnabled)
 local i={UserInputType='touch',Position={X=30,Y=30}} began:fire(i) lost:fire() ended:fire(i)
 assert(markCalls==1 and repairCalls==1)
end
print('Requested observation: actual tap, drag, cancel and clipped gesture wiring passed')
-- Inspect the actual model construction, not a hand-built substitute.
do
 local a=assert(src:find('local model = Instance.new("Model")',1,true))
 local b=assert(src:find('\nlocal function isWatch',a,true))
 local parts={}
 local m={preview={},figma={previewWorld={}},Vector3=roblox.Vector3,Color3={fromRGB=function(...) return {...} end},
  Enum={Material={Wood=1,Metal=2,Neon=3,SmoothPlastic=4},PartType={Ball=1,Cylinder=2}},
  Instance={new=function(class) local x={} if class=='Part' then table.insert(parts,x) end return x end}}
 local music,watch=luau.load(src:sub(a,b-1)..'\nreturn musicModel,watchModel',{environment=m})()
 for _,model in {music,watch} do
  local named={} for _,part in parts do if part.Parent==model then named[part.Name]=part end end
  local target=assert(named.RepairTarget) local body=assert(named[model==music and 'MusicBox' or 'WatchFace'])
  assert(target.Shape==m.Enum.PartType.Ball and target.CanQuery~=false and target.CanCollide==false)
  local front=body.Position.Z+(model==music and body.Size.Z/2 or body.Size.X/2)
  assert(target.Position.Z-target.Size.Z/2>front, 'target must sit in front of the inspected surface')
 end
 assert(src:find('figma.tradeMusic:FindFirstChild("RepairTarget"):Destroy()',1,true))
 assert(src:find('figma.tradeWatch:FindFirstChild("RepairTarget"):Destroy()',1,true))
 assert(src:find('local repairTarget = item:FindFirstChild("RepairTarget")',1,true))
end
print('Requested observation: built model target placement and trade preview isolation passed')
