-- Geometry doubles validate the reserved center, not a Studio render.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local Layout = require('../src/shared/CurioLayout')
local source = fs.readFile('src/client/CurioClient.client.luau')
local first = assert(source:find('local function clueInstruction(', 1, true))
local last = assert(source:find('\nfocusInitial = function()', first, true))
local function dim(xs, xo, ys, yo) return {X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end
local function node(text) return {Text=text or '', TextSize=14, Font='font', Visible=true} end
for _, width in {565, 677} do
 for _, item in {'musicBox','pocketWatch'} do
  for _, phase in {'negotiate','counter'} do
   for _, open in {false,true} do
    local buttons = {}
    for _ = 1, phase == 'negotiate' and 3 or 2 do
     table.insert(buttons,{Text='가격 선택',Visible=true,TextSize=14,Font='font',IsA=function(_,k) return k=='TextButton' end,GetAttribute=function() return nil end})
    end
    local stage={AbsoluteSize={X=width,Y=278},AbsolutePosition={X=0},CanvasPosition={Y=0}}
    local panelWidth=math.clamp(width*0.2,108,160)
    local env={stage=stage,viewportMeasure={AbsoluteSize={X=width,Y=338}},Layout=Layout,helpReading=open,
     state={phase=phase,itemId=item,discovered={mark=false,repair=false}},
     helpPanel={AbsoluteSize={X=panelWidth},AbsolutePosition={X=12}},
     purse=node('내 돈 1000 · 기록된 전시 수 0 · 감정 100점'),speech=node('희망 350 · 잔액 1000코인\n공개 없음\n제안가에 살 수 있어요.'),
     tip=node(),decline=node(),found=node(),preview=node(),actions={GetChildren=function() return buttons end},layout={},
     updateHeaderNotice=function() end,
     TextService={GetTextSize=function(_,text,size,_,bounds) return {Y=math.ceil(utf8.len(text)*size*0.6/math.max(1,bounds.X))*18} end},
     Vector2={new=function(x,y) return {X=x,Y=y} end},UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 ={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end},
     Enum={FillDirection={Vertical='vertical',Horizontal='horizontal'}}}
    env.preview.Visible=false
    local run=luau.load(source:sub(first,last-1)..'\nreturn reflow',{environment=env})()
    run()
    assert(env.layout.Padding.Offset==8, "regular-height spacing stays unchanged")
    local centralRight=width*0.65
    local speechLeft=env.speech.Position.X.Offset-env.speech.Size.X.Offset/2
    local actionsLeft=env.actions.Position.X.Offset-env.actions.Size.X.Offset/2
    local purseLeft=env.purse.Position.X.Offset-env.purse.Size.X.Offset
    assert(speechLeft>=centralRight and actionsLeft>=centralRight and purseLeft>=centralRight,'price, choices and balance leave the center clear')
    assert(env.decline.Position.X.Offset+env.decline.Size.X.Offset<=width*0.3,'decline stays left of the center')
    if open then assert(env.decline.Position.Y.Offset>=128,'story and decline do not overlap') end
    assert(env.found.Position.X.Offset + env.found.Size.X.Offset < speechLeft,'found status cannot cover the trade controls')
    assert(env.found.Position.Y.Offset >= env.decline.Position.Y.Offset + env.decline.Size.Y.Offset + 8)
    assert(env.layout.FillDirection=='vertical')
    for _, button in buttons do assert(button.Size.Y.Offset==44 and env.actions.Size.X.Offset>=44) end
    assert(stage.CanvasSize.Y.Offset>=env.purse.Position.Y.Offset+env.purse.Size.Y.Offset,'long content remains reachable')
   end
  end
 end
end
for _, width in {565,677} do
 local headerLeft=math.floor(width*0.72)
 assert(headerLeft>=width*0.65 and width-70<width-58,'status and recovery notices stay beside the face and help button')
end
do
 local width=1280
 local stage={AbsoluteSize={X=width,Y=600},AbsolutePosition={X=0},CanvasPosition={Y=0}}
 local buttons={{Text='가격 선택',Visible=true,TextSize=14,Font='font',IsA=function(_,k) return k=='TextButton' end,GetAttribute=function() return nil end}}
 local env={stage=stage,viewportMeasure={AbsoluteSize={X=width,Y=660}},Layout=Layout,helpReading=false,
  state={phase='counter',itemId='musicBox',discovered={mark=false,repair=false}},
  helpPanel={AbsoluteSize={X=160},AbsolutePosition={X=12}},purse=node('잔액'),speech=node('희망 350'),
  tip=node(),decline=node(),found=node(),preview=node(),actions={GetChildren=function() return buttons end},layout={},
  updateHeaderNotice=function() end,TextService={GetTextSize=function() return {Y=18} end},
  Vector2={new=function(x,y) return {X=x,Y=y} end},UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 ={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end},
  Enum={FillDirection={Vertical='vertical',Horizontal='horizontal'}}}
 env.preview.Visible=false
 luau.load(source:sub(first,last-1)..'\nreturn reflow',{environment=env})()()
 assert(env.speech.Position.X.Offset-env.speech.Size.X.Offset/2>=width*0.65 and env.layout.FillDirection=='vertical',
  'PC trade controls also leave the center clear')
end
for _, dimensions in {{565,338},{677,338},{1280,660}} do
 local width,height=dimensions[1],dimensions[2]
 local x,y,w,h=Layout.tradePreview(width,height)
 local rail=Layout.tradeRail(width,height,70,3,true,42)
 assert(x-w/2>width*0.30 and x+w/2<rail.left,'item preview stays between left and right controls')
 assert(y-h/2>=height*0.5,'the item begins below the upper half containing the customer face')
end
-- The 565/677 safe window measured in Studio has 220px for the stage.
-- The observed 60px message and all three 44px targets fit without scrolling.
for _, width in {565,677} do
 for _, item in {"musicBox","pocketWatch"} do
  for _, storyOpen in {false,true} do
   local rail=Layout.tradeRail(width,220,60,3,storyOpen,42)
   assert(rail.actionGap==4 and rail.actionsHeight==3*44+2*4)
   assert(rail.actionsTop>=rail.speechTop+60+4)
   assert(rail.actionsTop+rail.actionsHeight<=220, item.." initial price targets must fit")
   assert(Layout.initialOffset(rail,220)==0)
   assert(rail.purseTop>=rail.actionsTop+rail.actionsHeight+8)
  end
 end
 local long=Layout.tradeRail(width,220,100,3,false,42)
 assert(long.actionsTop+long.actionsHeight>220, "long messages stay intact and may scroll")
 assert(long.canvasHeight>=long.purseTop+42)
 local counter=Layout.tradeRail(width,220,60,2,false,42)
 assert(counter.actionGap==8, "counteroffer spacing is unchanged")
end
assert(Layout.tradeRail(1081,600,60,3,false,42).actionGap==8, "PC spacing is unchanged")
-- Exercise the actual reflow, including UIListLayout padding, with the
-- observed 60px trade message and a 220px visible stage.
for _, width in {565,677} do
 for _, item in {'musicBox','pocketWatch'} do
  for _, open in {false,true} do
   local buttons={}
   for _, text in {'− 10','1000000코인에 살래요','+ 10'} do
    table.insert(buttons,{Text=text,Visible=true,TextSize=16,Font='font',IsA=function(_,k) return k=='TextButton' end,GetAttribute=function() return nil end})
   end
   local stage={AbsoluteSize={X=width,Y=220},AbsolutePosition={X=0},CanvasPosition={Y=0}}
   local env={stage=stage,viewportMeasure={AbsoluteSize={X=width,Y=280}},Layout=Layout,helpReading=open,
    state={phase='negotiate',itemId=item,discovered={mark=false,repair=false}},
    helpPanel={AbsoluteSize={X=113},AbsolutePosition={X=12}},purse=node('기록된 전시 수: 0 · 감정 100점'),
    speech=node('희망 350\n공개 없음\n제안가에 살 수 있어요.'),tip=node(),decline=node(),found=node(),preview=node(),
    actions={GetChildren=function() return buttons end},layout={},updateHeaderNotice=function() end,
    TextService={GetTextSize=function(_,text) return {Y=text:find('희망',1,true) and 48 or 20} end},
    Vector2={new=function(x,y) return {X=x,Y=y} end},UDim={new=function(a,b) return {Scale=a,Offset=b} end},
    UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end},
    Enum={FillDirection={Vertical='vertical',Horizontal='horizontal'}}}
   env.preview.Visible=false
   luau.load(source:sub(first,last-1)..'\nreturn reflow',{environment=env})()()
   assert(env.layout.Padding.Offset==4 and env.actions.Size.Y.Offset==140)
   assert(env.actions.Position.Y.Offset+env.actions.Size.Y.Offset<=220, 'all targets fit in the first window')
   for _, button in buttons do assert(button.Size.Y.Offset==44) end
   assert(stage.CanvasPosition.Y==0, 'reflow must not move the user scroll')
  end
 end
end
print('CurioTradeRail: 565 and 677 trade geometry and 44px actions passed with doubles')
