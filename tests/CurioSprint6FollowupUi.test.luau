-- UI doubles verify routing, stable scroll and lost-response locking, not real rendering.
local fs,luau=require('@lune/fs'),require('@lune/luau')
for _,item in {'musicBox','pocketWatch','paperLantern','teaCup','deskPhone','compass'} do
 for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
  local all={} local function signal() return {Connect=function(self,fn) self.fn=fn end} end
  local function make(kind)
   local d={ClassName=kind,children={},AbsoluteSize={X=size[1],Y=size[2]},CanvasPosition={X=0,Y=0},Activated=signal()}
   function d:GetPropertyChangedSignal() return signal() end
   local o=setmetatable({}, {__index=d,__newindex=function(_,k,v) d[k]=v if k=='Parent' and type(v)=='table' and v.children then table.insert(v.children,o) end end})
   table.insert(all,o) return o
  end
  local events={} local lost=false local version=1
  local remote={InvokeServer=function(_,action,value,seen)
   if lost then error('lost') end
   table.insert(events,{action=action,value=value,seen=seen})
   if action=='followup' then version+=1 end
   return {ok=true,state={itemId=item,phase='inspect',version=version,curioPriceRef='token'},storyToken='token',message='결과'}
  end}
  local playerGui=make('PlayerGui')
  local env={game={GetService=function(_,name) if name=='Players' then return {LocalPlayer={WaitForChild=function() return playerGui end}} end return {WaitForChild=function() return remote end} end},
   Instance={new=make},UDim2={new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end,fromScale=function(x,y) return {x=x,y=y} end,fromOffset=function(x,y) return {xo=x,yo=y} end},
   UDim={new=function(_,v) return v end},Color3={fromRGB=function(...) return {...} end},Enum={ScreenInsets={CoreUISafeInsets='safe'},AutomaticSize={Y='Y'},SortOrder={LayoutOrder='order'}}}
  luau.load(fs.readFile('review/sprint6-followup-product/Followup.client.luau'),{environment=env})()
  local function find(text) for _,x in all do if x.ClassName=='TextButton' and x.Text==text then return x end end error('missing '..text) end
  local panel for _,x in all do if x.ClassName=='ScrollingFrame' then panel=x end end
  find('후속 부탁 검토').Activated.fn() assert(events[1].action=='get')
  panel.CanvasPosition={X=0,Y=43}
  find('후속 부탁 시작').Activated.fn() assert(events[2].value.token=='token' and events[2].value.step=='start' and events[2].seen==1)
  local label=({musicBox='수선 살펴보기',pocketWatch='표시 살펴보기',paperLantern='이음새 살펴보기',teaCup='물을 부어 보기',deskPhone='전원 분리 비교',compass='덮개 열기'})[item]
  local button=find(label) assert(button.Visible) button.Activated.fn()
  assert(events[3].action=='followup' and events[3].seen==2 and panel.CanvasPosition.Y==43)
  lost=true button.Activated.fn() lost=false local before=#events button.Activated.fn() assert(#events==before)
  find('현재 상태 다시 확인').Activated.fn() assert(events[#events].action=='get' and panel.CanvasPosition.Y==43)
  assert(panel.Size.yo==-148 and size[2]-148>0)
 end
end
print('Followup UI routes six items and preserves scroll and lost-response lock in doubles')
