-- Logical safe-area geometry and actual input handlers with engine doubles.
local fs,luau,roblox=require('@lune/fs'),require('@lune/luau'),require('@lune/roblox')
local Layout=require('../review/sprint6-cup/CupLayout')
local Drag=require('../src/shared/CurioPreviewDrag')
local args=require('@lune/process').args
local s=fs.readFile(args[1] or 'review/sprint6-modal-product/Cup.client.luau')
assert(luau.load(s),'modal cup client must compile')
local a=assert(s:find('local function resizePreview()',1,true))
local b=assert(s:find('panel:GetPropertyChangedSignal("AbsoluteSize")',a,true))
local function dims(x,_,y,h) return {x=x,y=y,height=h} end
local panel={AbsoluteSize={Y=0}} local preview={}
local resize=luau.load(s:sub(a,b-1)..'\nreturn resizePreview',{environment={panel=panel,preview=preview,UDim2={new=dims}}})()
local q={} local selected={} local left={Parent=true} local modal=false
local env={inputRevision=0,handedOff=false,Sync={isModalOpen=function() return modal end},GuiService={SelectedObject=selected},leftTurn=left,
 task={defer=function(fn) table.insert(q,fn) end,wait=function() end},Vector2={new=function(x,y) return {X=x,Y=y} end}}
local start=assert(s:find('local function revealInspection(origin)',1,true))
local finish=assert(s:find('\nlocal prompt',start,true))
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
 local w,h=size[1],size[2] local leftX,width=Layout.panel(w,h)
 local panelY=h*.05+28 local panelH=h*.9-28
 assert(leftX>=0 and leftX+width<=w and panelY>=0 and panelY+panelH<=h)
 panel={Parent=true,AbsolutePosition={X=leftX,Y=panelY},AbsoluteSize={X=width,Y=panelH},AbsoluteCanvasSize={Y=1500},CanvasPosition={X=0,Y=300}}
 preview={} env.panel=panel
 resize=luau.load(s:sub(a,b-1)..'\nreturn resizePreview',{environment={panel=panel,preview=preview,UDim2={new=dims}}})() resize()
 local blockH=44+4+preview.Size.height assert(blockH<=panelH-16 and preview.Size.height>0)
 env.inspection={Parent=true,AbsolutePosition={Y=panelY+150},AbsoluteSize={Y=blockH}}
 local reveal,setRevision=luau.load(s:sub(start,finish-1)..'\nreturn revealInspection,function(v) inputRevision=v end',{environment=env})()
 env.GuiService.SelectedObject=selected reveal(selected) table.remove(q,1)() table.remove(q,1)()
 assert(math.abs(panel.CanvasPosition.Y-450)<.001 and env.GuiService.SelectedObject==left)
 -- After the jump the entire inspection block lies inside the panel and safe root.
 local top=panelY+450-panel.CanvasPosition.Y assert(top>=panelY-.001 and top+blockH<=panelY+panelH+.001 and top+blockH<=h+.001)
 panel.CanvasPosition={X=0,Y=300} setRevision(1) reveal(nil) setRevision(2) table.remove(q,1)() assert(panel.CanvasPosition.Y==300)
 modal=true reveal(nil) table.remove(q,1)() assert(panel.CanvasPosition.Y==300) modal=false
 env.GuiService.SelectedObject=selected setRevision(3) reveal(selected) table.remove(q,1)() setRevision(4) table.remove(q,1)() assert(env.GuiService.SelectedObject==selected)
 env.GuiService.SelectedObject=selected reveal(selected) table.remove(q,1)() local outside={} env.GuiService.SelectedObject=outside table.remove(q,1)() assert(env.GuiService.SelectedObject==outside)
end
local function signal() return {Connect=function(self,fn) self.fn=fn end,fire=function(self,...) self.fn(...) end} end
local began,changed,ended,lost=signal(),signal(),signal(),signal()
panel={AbsolutePosition={X=340,Y=40},AbsoluteSize={X=240,Y=224},ScrollingEnabled=true}
preview={AbsolutePosition={X=340,Y=88},AbsoluteSize={X=240,Y=160},InputBegan=began}
local C,V=roblox.CFrame,roblox.Vector3
local camera={CFrame=C.new(0,0,10),FieldOfView=50}
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
 local _,width=Layout.panel(size[1],size[2]) local height=math.min(230,size[2]*.9-28-64)
 local cam={CFrame=C.new(0,0,7),FieldOfView=50}
 for _,pos in {V.new(-.65,.1,.96),V.new(.65,0,.96)} do
  local target={Position=pos,CFrame=C.new(pos)} local object={} local occluder={}
  local relative=cam.CFrame:PointToObjectSpace(pos) local focal=height/(2*math.tan(math.rad(50)/2))
  local x,y=width/2+focal*relative.X/-relative.Z,height/2-focal*relative.Y/-relative.Z
  assert(x>=22 and x<=width-22 and y>=22 and y<=height-22,'entire marker touch target must fit')
  assert(Drag.contains(cam,{X=width,Y=height},{Raycast=function() return {Instance=target} end},target,object,-target.CFrame.LookVector,x,y,{left=0,top=0,right=width,bottom=height}))
  assert(not Drag.contains(cam,{X=width,Y=height},{Raycast=function() return {Instance=occluder} end},target,object,-target.CFrame.LookVector,x,y,{left=0,top=0,right=width,bottom=height}))
 end
end
local leftSignal,rightSignal=signal(),signal() local pivot=C.new() local turns=0
local turnStart=assert(s:find('local function rotateModel(dx,dy)',1,true))
local turnEnd=assert(s:find('local function revealInspection(origin)',turnStart,true))
local turnEnv={camera=camera,model={GetPivot=function() return pivot end,PivotTo=function(_,value) pivot=value turns+=1 end},
 CFrame=C,leftTurn={Activated=leftSignal},rightTurn={Activated=rightSignal}}
luau.load(s:sub(turnStart,turnEnd-1),{environment=turnEnv})()
leftSignal:fire() assert(turns==1 and math.abs(pivot.LookVector.X)>.1)
rightSignal:fire() assert(turns==2 and math.abs(pivot.LookVector.X)<.001)
local body,seam,light={}, {Position=V.new(0,0,0),CFrame=C.new()}, {Position=V.new(100,0,0),CFrame=C.new(100,0,0)}
local hit=seam local blocker={} local world={Raycast=function() return {Instance=hit} end}
local selections,rotations=0,0 local modalWatcher
local inputEnv={PreviewDrag=Drag,panel=panel,preview=preview,camera=camera,body=body,seam=seam,light=light,world=world,
 state={open=nil},Candidate={open=function(st,v) st.open=v selections+=1 return true end},refresh=function() end,
 Sync={watchModal=function(_,fn) modalWatcher=fn end,isModalOpen=function() return modal end},script={},
 GuiService={GetGuiInset=function() error('InputObject.Position must not subtract the inset') end},Vector2={new=function(x,y) return {X=x,Y=y} end},
 UserInputService={InputChanged=changed,InputEnded=ended,WindowFocusReleased=lost},
 Enum={UserInputType={MouseButton1='mouse',MouseMovement='move',Touch='touch'},UserInputState={Cancel='cancel'}},
 rotateModel=function() rotations+=1 end}
local tail=assert(s:find('local drag = PreviewDrag.new()',1,true)) luau.load(s:sub(tail),{environment=inputEnv})()
local function touch(x,y) return {UserInputType='touch',Position={X=x,Y=y}} end
local p=touch(460,168) began:fire(p) ended:fire(p) assert(selections==1 and inputEnv.state.open=='seam' and panel.ScrollingEnabled)
-- Rotation remains possible after choosing a clue, without producing a second selection.
p=touch(460,168) began:fire(p) p.Position={X=472,Y=168} changed:fire(p) ended:fire(p) assert(rotations==1 and selections==1 and panel.ScrollingEnabled)
inputEnv.state.open=nil hit=blocker p=touch(460,168) began:fire(p) ended:fire(p) assert(selections==1)
-- The visible part of a clipped viewport cannot select a marker hidden above the panel.
hit=seam preview.AbsolutePosition={X=340,Y=-50} p=touch(460,40) began:fire(p) ended:fire(p) assert(selections==1)
preview.AbsolutePosition={X=340,Y=88} p=touch(460,168) began:fire(p) assert(not panel.ScrollingEnabled)
modal=true modalWatcher(true) assert(panel.ScrollingEnabled) ended:fire(p) assert(selections==1)
p=touch(460,168) began:fire(p) assert(panel.ScrollingEnabled) modal=false
print('Cup viewport, focus, safe coordinates, occlusion, rotation and modal cancellation passed in doubles')
