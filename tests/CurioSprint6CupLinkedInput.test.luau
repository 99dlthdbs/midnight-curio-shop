local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local Drag = require("../src/shared/CurioPreviewDrag")
local function signal() return {Connect=function(self,fn) self.fn=fn end,fire=function(self,...) self.fn(...) end} end
local began,changed,ended,lost=signal(),signal(),signal(),signal()
local panel={AbsolutePosition={X=0,Y=0},AbsoluteSize={X=320,Y=300},ScrollingEnabled=true}
local preview={AbsolutePosition={X=0,Y=0},AbsoluteSize={X=320,Y=200},InputBegan=began}
local C,V=roblox.CFrame,roblox.Vector3
local camera={CFrame=C.new(0,0,10),FieldOfView=50}
local body, seam, light={}, {Position=V.new(0,0,0),CFrame=C.new()}, {Position=V.new(100,0,0),CFrame=C.new(100,0,0)}
local blocker, hit = {}, seam
local world={Raycast=function() return {Instance=hit} end}
local selections=0
local env={PreviewDrag=Drag,panel=panel,preview=preview,camera=camera,body=body,seam=seam,light=light,world=world,
 state={open=nil},Candidate={open=function(s,v) s.open=v selections+=1 return true end},refresh=function() end,
 GuiService={GetGuiInset=function() return {X=0,Y=58} end},Vector2={new=function(x,y) return {X=x,Y=y} end},
 UserInputService={InputChanged=changed,InputEnded=ended,WindowFocusReleased=lost},
 Enum={UserInputType={MouseButton1='mouse',MouseMovement='move',Touch='touch'},UserInputState={Cancel='cancel'}},
 model={GetPivot=function() return C.new() end,PivotTo=function() end},CFrame=C}
local source=fs.readFile('review/sprint6-cup-server/Cup3D.client.luau')
assert(luau.load(source), 'candidate client must compile')
local start=assert(source:find('local drag = PreviewDrag.new()',1,true))
luau.load(source:sub(start),{environment=env})()
local function gesture(x1,x2,cancel,move)
 local input={UserInputType='touch',Position={X=x1,Y=158}}
 began:fire(input) input.Position={X=x2,Y=158}
 if move then changed:fire(input) end
 if cancel then input.UserInputState='cancel' changed:fire(input) end
 ended:fire(input)
end
gesture(160,160) assert(selections==1 and env.state.open=='seam' and panel.ScrollingEnabled)
env.state.open=nil
gesture(160,169) gesture(160,160,true) assert(selections==1 and panel.ScrollingEnabled)
gesture(160,169,false,true) assert(selections==1 and panel.ScrollingEnabled)
local moving={UserInputType='touch',Position={X=160,Y=158}}
began:fire(moving) moving.Position={X=170,Y=158} changed:fire(moving) moving.Position={X=160,Y=158} changed:fire(moving) ended:fire(moving) assert(selections==1)
hit=blocker gesture(160,160) assert(selections==1)
hit=seam local input={UserInputType='touch',Position={X=160,Y=158}} began:fire(input) lost:fire() ended:fire(input) assert(selections==1 and panel.ScrollingEnabled)
print('Linked cup 3D gesture, inset and occlusion harness passed')
