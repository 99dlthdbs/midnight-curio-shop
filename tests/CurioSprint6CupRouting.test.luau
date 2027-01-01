local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('review/sprint6-cup-product/Launcher.client.luau')
local objects={}
local function signal()
 local s={} function s:Connect(f) self.fn=f end function s:Fire(...) if self.fn then self.fn(...) end end return s
end
local templates={}
for _,name in {'Sprint6LanternTemplate','Sprint6LegacyTemplate','Sprint6CupTemplate'} do
 templates[name]={Clone=function()
  local clone={name=name,destroyed=false}
  function clone:Destroy() self.destroyed=true end
  table.insert(objects,clone) return clone
 end}
end
local state='teaCup' local remoteFail=false
local remote={InvokeServer=function()
 if remoteFail then error('lost') end
 return {ok=true,state={itemId=state}}
end}
local replicated={WaitForChild=function(_,key) assert(key=='CurioAction'); return remote end,FindFirstChild=function(_,key) return templates[key] end}
local players={LocalPlayer={WaitForChild=function() return {} end}}
local instances={}
local env={game={GetService=function(_,key) return key=='Players' and players or replicated end},script={Parent={}},
 Instance={new=function(kind)
  local obj={ClassName=kind}
  if kind=='TextButton' then obj.Activated=signal() end
  if kind=='BindableEvent' then obj.Event=signal(); function obj:Fire(...) self.Event:Fire(...) end end
  table.insert(instances,obj) return obj
 end},
 UDim2={new=function(...) return {...} end},Enum={ScreenInsets={CoreUISafeInsets='safe'}},Color3={fromRGB=function(...) return {...} end}}
luau.load(source,{environment=env})()
local event,retry
for _,x in instances do if x.ClassName=='BindableEvent' then event=x elseif x.ClassName=='TextButton' then retry=x end end
assert(#objects==1 and objects[1].name=='Sprint6CupTemplate')
state='paperLantern' event:Fire({}) assert(#objects==1,'stale sender must not route')
event:Fire(objects[1]) assert(#objects==2 and objects[1].destroyed and objects[2].name=='Sprint6LanternTemplate')
state='musicBox' event:Fire(objects[2]) assert(#objects==3 and objects[2].destroyed and objects[3].name=='Sprint6LegacyTemplate')
state='pocketWatch' retry.Activated:Fire() assert(#objects==3 and not objects[3].destroyed)
state='teaCup' remoteFail=true event:Fire(objects[3]) assert(retry.Visible and #objects==3 and not objects[3].destroyed)
remoteFail=false retry.Activated:Fire() assert(#objects==4 and objects[3].destroyed and objects[4].name=='Sprint6CupTemplate')
state='unknown' event:Fire(objects[4]) assert(retry.Visible and #objects==4 and not objects[4].destroyed)
state='teaCup' retry.Activated:Fire() assert(#objects==5 and objects[4].destroyed and objects[5].name=='Sprint6CupTemplate')
print('Cup launcher routes four items, retries failed reads and ignores stale handoffs')

local legacy=fs.readFile('review/sprint6-cup-product/Legacy.client.luau')
assert(luau.load(legacy),'legacy candidate must compile')
local a=assert(legacy:find('if result.ok and type(result.state)=="table" and (result.state.itemId=="paperLantern"',1,true))
local b=assert(legacy:find('local wasFound =',a,true))
for _,item in {'paperLantern','teaCup'} do
 local called={} local function mark(x) table.insert(called,x) end
 local e={result={ok=true,state={itemId=item}},stage={Visible=true},setOpen=function(v) assert(not v);mark('camera') end,
 rotationMode={blur=function() mark('rotation') end},keyboardEntry={windowLost=function() mark('keyboard') end},
 stopDrag=function() mark('drag') end,inspectPrompt={Enabled=true},promptBinding={destroy=function() mark('prompt') end},
 displayFolder={Destroy=function() mark('display') end},gui={Destroy=function() mark('gui') end},
 script={Parent={WaitForChild=function(_,name) assert(name=='Sprint6Handoff');return {Fire=function() mark('handoff') end} end}}}
 luau.load(legacy:sub(a,b-1),{environment=e})()
 assert(table.concat(called,',')=='camera,rotation,keyboard,drag,prompt,display,gui,handoff' and not e.inspectPrompt.Enabled)
end
print('Existing-item handoff releases camera, controls, prompt and local display')
