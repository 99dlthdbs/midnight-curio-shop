-- Run both actual clients with a shared confirmed-response transport double.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local Layout=require('../review/sprint6-phone/PhoneLayout')
local Selection=require('../review/sprint6-cup-inventory/PendingSelection')
local args=require('@lune/process').args
local Presentation=args[5]=='independent' and require('../review/sprint6-independent-server/SyncPresentation') or args[2]=='specific' and require('../review/sprint6-specific-product/SyncPresentation') or require('../review/sprint6-sync-product/SyncPresentation')
local item=args[4] or 'deskPhone'
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720},{1365,768}} do
 local all,watchers={},{} local version=1 local events={}
 local function signal() return {Connect=function(self,fn) self.fn=fn end} end
 local function make(kind)
  local d={ClassName=kind,children={},AbsoluteSize={X=size[1],Y=size[2]},AbsolutePosition={Y=0},AbsoluteCanvasSize={Y=2000},CanvasPosition={X=0,Y=0},Activated=signal(),SelectionGained=signal(),OnClientEvent=signal()}
  function d:GetPropertyChangedSignal() return signal() end
  function d:GetChildren() return self.children end
  function d:IsA(name) return name==kind end
  function d:Destroy() self.destroyed=true end
  local x=setmetatable({}, {__index=d,__newindex=function(_,k,v) d[k]=v end}) table.insert(all,x) return x
 end
 local f=nil local disconnected=false local issuedStory=item..':followup' local phoneChoice=nil
 local function snapshot()
  return {ok=true,state={itemId=item,version=version,phase='inspect',curioPriceRef='token',curioFollowup=f,phoneDisconnected=disconnected,phoneChoice=phoneChoice},storyToken='token',story=args[5]=='independent' and {id=issuedStory,item=item,token='token',finished=false} or nil,pending={},prices={revision=version,current={expected=350,general=350,collector=500},pending={}}}
 end
 local sync={}
 function sync.client(owner)
  return {InvokeServer=function(_,action,value,seen)
   table.insert(events,{owner=owner,action=action,value=value,seen=seen})
   if action~='get' then assert(seen==version,'stale version sent'); version+=1 end
   if action=='followup' then f={item=item,token='token',a=false,b=false,viewA=false,viewB=false,water=false,rotated=false,solved=false} end
   if action=='phoneDisconnect' then disconnected=true end
   local r=snapshot()
   for other,fn in pairs(watchers) do if other~=owner then fn('changed',r) end end
   return r
  end}
 end
 function sync.watch(owner,fn) watchers[owner]=fn end
 function sync.setModal() end
 local opener
 function sync.registerFollowup(_,fn) opener=fn return true end
 function sync.openFollowup(origin) return opener and opener(origin) or false end
 local exhibition={OnClientEvent=signal(),FireServer=function() end}
 local function envFor(owner)
  local playerGui=make('PlayerGui')
  return {game={GetService=function(_,name) if name=='Players' then return {LocalPlayer={WaitForChild=function() return playerGui end}} end return {WaitForChild=function(_,name) if name=='CurioExhibition' then return exhibition end return name end} end},
   script={Parent={WaitForChild=function(_,name) return name end},Destroying=signal(),owner=owner},
   require=function(name) if name=='Sprint6SyncBroker' then return sync elseif name=='Sprint6SyncPresentation' then return Presentation elseif name=='PhoneLayout' then return Layout elseif name=='CupPendingSelection' then return Selection else return {read=function(r) return r.prices and r.prices.current or nil,{} end} end end,
   Instance={new=make},UDim2={new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end,fromScale=function(x,y) return {x=x,y=y} end,fromOffset=function(x,y) return {xo=x,yo=y} end},
   UDim={new=function(_,v) return v end},Vector2={new=function(x,y) return {X=x,Y=y} end},Color3={fromRGB=function(...) return {...} end},
   Enum={ScreenInsets={CoreUISafeInsets='safe'},SafeAreaCompatibility={None='none'},SelectionBehavior={Stop='stop'},AutomaticSize={Y='Y'},SortOrder={LayoutOrder='order'},Font={Gotham='font'},TextYAlignment={Top='top'}},task={defer=function(fn) fn() end}}
 end
 local phoneEnv=envFor('phone') luau.load(fs.readFile(args[3] or 'review/sprint6-sync-product/Phone.client.luau'),{environment=phoneEnv})()
 local phonePanel for _,x in all do if x.ClassName=='ScrollingFrame' then phonePanel=x end end
 local followEnv=envFor('followup') luau.load(fs.readFile(args[1] or 'review/sprint6-sync-product/Followup.client.luau'),{environment=followEnv})()
 local followPanel for _,x in all do if x.ClassName=='ScrollingFrame' and x~=phonePanel then followPanel=x end end
 local function find(text) for _,x in all do if x.ClassName=='TextButton' and x.Text==text then return x end end error('missing '..text) end
 local entry=find(args[3] and '후속 부탁 보기' or '후속 부탁 검토')
 if args[3] then
  assert(entry.Name=='FollowupEntry' and entry.Parent==phonePanel and entry.Visible and entry.Active and entry.Selectable)
  local customer for _,x in all do if x.ClassName=='TextLabel' and type(x.Text)=='string' and x.Text:find('손님:',1,true) then customer=x break end end
  assert(customer and customer.Parent==phonePanel and customer.LayoutOrder<entry.LayoutOrder)
 end
 entry.Activated.fn() phonePanel.CanvasPosition={X=0,Y=31} followPanel.CanvasPosition={X=0,Y=47}
 find('후속 부탁 시작').Activated.fn()
 local expected=args[2]=='specific' and (item=='compass' and '덮개 미확인' or '벨 그림 미확인') or '후속 부탁: 첫 조건 미확인'
 local found=false for _,x in all do if x.ClassName=='TextLabel' and type(x.Text)=='string' and x.Text:find(expected,1,true) then found=true end end
 assert(found and phonePanel.CanvasPosition.Y==31 and followPanel.CanvasPosition.Y==47)
 local baseAction=item=='compass' and '덮개 열기' or '전원선을 뽑아 보기'
 local followAction=item=='compass' and '덮개 화살표' or '전원 분리 비교'
 find(baseAction).Activated.fn()
 find(followAction).Activated.fn()
 assert(events[#events].action=='followup' and events[#events].seen==3 and followPanel.CanvasPosition.Y==47)
 for _,fn in pairs(watchers) do fn('unknown') end
 local before=#events find(baseAction).Activated.fn() find(followAction).Activated.fn() assert(#events==before)
 find('현재 상태 다시 확인').Activated.fn()
 find(baseAction).Activated.fn() assert(#events==before+2)
 if args[5]=='independent' then
  version+=1 issuedStory=item..':first'
  for _,fn in pairs(watchers) do fn('changed',snapshot()) end
  assert(not entry.Visible and not entry.Active and not entry.Selectable,'base story must not expose followup entry')
  if item=='deskPhone' then
   phoneChoice='record' version+=1 for _,fn in pairs(watchers) do fn('changed',snapshot()) end
   local choiceLabel for _,x in all do if x.ClassName=='TextLabel' and type(x.Text)=='string' and x.Text:find('예시 메시지',1,true) then choiceLabel=x break end end
   assert(choiceLabel and choiceLabel.Text:find('실제 음성이나 기록은 확인하지 못했어요',1,true))
   phoneChoice=nil version+=1 for _,fn in pairs(watchers) do fn('changed',snapshot()) end
   assert(choiceLabel.Text=='선택 전','new transaction must clear the old phone choice')
  end
 end
end
print('Phone and followup clients synchronize both ways without moving scroll in UI doubles')
