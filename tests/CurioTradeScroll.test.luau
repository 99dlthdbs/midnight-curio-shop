-- Simulated selection and scroll math; no Studio input is claimed.
local fs=require('@lune/fs')
local luau=require('@lune/luau')
local Layout=require('../src/shared/CurioLayout')
local source=fs.readFile('src/client/CurioClient.client.luau')
local first=assert(source:find('local function makeButton(',1,true))
local last=assert(source:find('\n-- Small native shapes',first,true))
local function signal()
 local callback
 return {Connect=function(_,fn) callback=fn end,fire=function(_,...) assert(callback) callback(...) end}
end
for _, width in {565,677,1280} do
 for _, item in {'musicBox','pocketWatch'} do
  for _, open in {false,true} do
   for _, height in {196,220,278} do
    local rail=Layout.tradeRail(width,height,80,3,open,60)
    local canvas=math.max(rail.canvasHeight,rail.declineTop+114)
    local stage={Visible=true,AbsolutePosition={Y=60},AbsoluteSize={Y=height},CanvasSize={Y={Offset=canvas}},CanvasPosition={Y=0}}
    local targetTop=rail.actionsTop+2*(44+rail.actionGap)
    local node=setmetatable({Activated=signal(),SelectionGained=signal(),AbsoluteSize={Y=44},
      IsDescendantOf=function(_,parent) return parent==stage end},
     {__index=function(_,key) if key=='AbsolutePosition' then return {Y=stage.AbsolutePosition.Y+targetTop-stage.CanvasPosition.Y} end end})
    local env={stage=stage,Instance={new=function(class) assert(class=='TextButton') return node end},
     palette={cream=1,ink=2},Enum={Font={GothamBold=1},GuiNavigationDirection={None=0}},rounded=function() end,
     Vector2={new=function(x,y) return {X=x,Y=y} end}}
    local make,setBusy=luau.load(source:sub(first,last-1)..[[
     return makeButton,function(p,r) pending,recovering=p,r end
    ]],{environment=env})()
    local activations=0
    make(stage,'OfferUp','+ 10',function() activations+=1 end)
    node.Active=true
    node.SelectionGained:fire()
    assert(targetTop>=stage.CanvasPosition.Y and targetTop+44<=stage.CanvasPosition.Y+height,
     item..' keyboard selection must reveal the complete +10 target')
    node.Activated:fire({UserInputType='Touch'})
    assert(activations==1,'a simulated activation reaches the action after scrolling')
    setBusy(true,false)
    node.Activated:fire({UserInputType='Touch'})
    assert(activations==1,'pending blocks simulated activation')
    assert(stage.CanvasPosition.Y<=canvas-height)
    local foundTop=rail.declineTop+52
    local desired=math.clamp(foundTop+50-height,0,math.max(0,canvas-height))
    stage.CanvasPosition={Y=desired} -- stand-in for a manual scroll, not a touch event
    assert(foundTop>=stage.CanvasPosition.Y and foundTop+50<=stage.CanvasPosition.Y+height,
     item..' found status must be scroll-reachable with story open or closed')
    local positions={actionsTop=rail.actionsTop,actionsHeight=rail.actionsHeight,canvasHeight=canvas}
    local actionScroll=Layout.ensureActionsVisible(positions,height,0,false)
    assert(rail.actionsTop>=actionScroll and rail.actionsTop+rail.actionsHeight<=actionScroll+height,
     item..' action row can be fully revealed')
   end
  end
 end
end
print('CurioTradeScroll: +10 selection and status scroll reachability passed with GUI doubles')
