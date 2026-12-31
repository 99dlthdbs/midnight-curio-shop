-- UI engine doubles: verify initial scroll and item labels, not actual Roblox rendering.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local Layout=require('../review/sprint6-phone/PhoneLayout')
local Selection=require('../review/sprint6-cup-inventory/PendingSelection')
local itemNames={'musicBox','pocketWatch','paperLantern','teaCup','deskPhone'}
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
 local instances={}
 local function signal() return {Connect=function(self,fn) self.fn=fn end} end
 local function make(kind)
  local data={ClassName=kind,children={},AbsoluteSize={X=size[1],Y=size[2]},AbsolutePosition={Y=0},AbsoluteCanvasSize={Y=2000},CanvasPosition={X=0,Y=0}}
  data.Activated=signal() data.OnClientEvent=signal()
  function data:GetPropertyChangedSignal() return signal() end
  function data:GetChildren() return self.children end
  function data:IsA(name) return name==kind end
  function data:Destroy() self.destroyed=true end
  local x=setmetatable({}, {__index=data,__newindex=function(_,key,value)
   data[key]=value
   if key=='Parent' and type(value)=='table' and value.children then table.insert(value.children,x) end
  end})
  table.insert(instances,x) return x
 end
 local pending={}
 for i,item in itemNames do table.insert(pending,{id='id'..i,ready=true,trade={itemId=item,phase='night'}}) end
 local remote={InvokeServer=function() return {ok=true,state={itemId='deskPhone',version=1},pending=pending} end}
 local exhibition={OnClientEvent=signal(),FireServer=function() end}
 local playerGui=make('PlayerGui')
 local env={
  game={GetService=function(_,name)
   if name=='Players' then return {LocalPlayer={WaitForChild=function() return playerGui end}} end
   return {WaitForChild=function(_,child) if child=='CurioAction' then return remote end return exhibition end}
  end},
  script={Parent={WaitForChild=function(_,name) return name end}},
  require=function(name) return name=='PhoneLayout' and Layout or name=='CupPendingSelection' and Selection or {read=function() return nil,{} end} end,
  Instance={new=make},UDim2={new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end,fromScale=function(x,y) return {x=x,y=y} end},
  UDim={new=function(_,v) return v end},Vector2={new=function(x,y) return {X=x,Y=y} end},Color3={fromRGB=function(...) return {...} end},
  Enum={ScreenInsets={CoreUISafeInsets='safe'},AutomaticSize={Y='Y'},SortOrder={LayoutOrder='LayoutOrder'}},
  task={defer=function(fn) fn() end},
 }
 local args=require('@lune/process').args
 luau.load(fs.readFile(args[1] or 'review/sprint6-phone-product/Phone.client.luau'),{environment=env})()
 local panel,labels,buttons=nil,{},{}
 for _,x in instances do
  if x.ClassName=='ScrollingFrame' then panel=x end
  if x.ClassName=='TextLabel' then table.insert(labels,x) end
  if x.ClassName=='TextButton' then table.insert(buttons,x) end
 end
 assert(panel.CanvasPosition.Y==0,'initial get must not scroll title or customer text out of view')
 if #args>0 then
  for _,x in labels do assert(x.TextScaled==false and x.TextSize==18 and x.AutomaticSize=='Y','long labels must wrap and grow') end
 end
 local margin,width=Layout.panel(size[1],size[2])
 assert(panel.Position.xo==margin and panel.Size.xo==width)
 local names={['오르골']=false,['회중시계']=false,['종이 등']=false,['찻잔']=false,['탁상전화']=false}
 for _,x in buttons do
  assert(not x.Text:find('deskPhone',1,true))
  for name in names do if x.Text:find(name,1,true) then names[name]=true end end
 end
 for name,seen in names do assert(seen,'missing '..name) end
 exhibition.OnClientEvent.fn({{name='다른 손님',item='deskPhone',ordinal=1}},false,false,{{name='내 전시',item='deskPhone',ordinal=1},{name='내 전시',item='unknown'}})
 local found=false
 for _,x in labels do
  if x.Text:find('내 전시 · 탁상전화',1,true) then
   assert(not x.Text:find('deskPhone',1,true) and x.Text:find('종류 확인 안 됨',1,true)) found=true
  end
 end
 assert(found,'exhibition label missing')
end
print('Phone product initial scroll and five-item labels pass synthetic sizes')
