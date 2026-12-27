-- Exercise the actual header and interactivity functions with GUI doubles.
local fs=require('@lune/fs')
local luau=require('@lune/luau')
local source=fs.readFile('src/client/CurioClient.client.luau')
local headerStart=assert(source:find('local function compactClueHeader()',1,true))
local headerEnd=assert(source:find('\nlocal purse =',headerStart,true))
local interactiveStart=assert(source:find('setInteractive = function()',1,true))
local interactiveEnd=assert(source:find('\nlocal offer = 320',interactiveStart,true))
local function dim(xs,x,ys,y) return {X={Scale=xs,Offset=x},Y={Scale=ys,Offset=y}} end
local function button() return {IsA=function(_,kind) return kind=='TextButton' end,GetAttribute=function() return nil end} end
for _, width in {565,677,1280} do
 for _, item in {'musicBox','pocketWatch'} do
  for _, phase in {'negotiate','counter'} do
   local close,help,recovery,choice=button(),button(),button(),button()
   local actions,speech,purse={Visible=true},{Visible=true,Text='이전 희망 350'},{Visible=true,Text='이전 잔액'}
   local stage={Visible=true,CanvasPosition={X=0,Y=0},CanvasSize=dim(0,0,0,500),AbsoluteSize={Y=278}}
   local masked=false
   local env={figma={updateTradePriceMask=function(show) masked=not not show end},state={phase=phase,itemId=item},customerStory={text='기존 사연'},pending=false,recovering=false,recoveryDetail='',
    Rules={priceInfo=function(s) return {expected=s.expected or 350} end},stage=stage,viewportMeasure={AbsoluteSize={X=width,Y=width==1280 and 660 or 338}},Layout=require('../src/shared/CurioLayout'),
    close=close,help=help,recoveryNotice=recovery,actions=actions,speech=speech,purse=purse,preview={},start={},intro={},statusMessage='',
    scrollHint={Size=dim(1,-124,0,42),Position=dim(.5,48,0,12)},scrollHintLimit={MaxSize={X=10000}},scrollHintText={},keyboardGuide={},
    UserInputService={GetLastInputType=function() return 'Mouse' end},isGamepadInput=function() return false end,
    GuiService={GuiNavigationEnabled=true},gui={GetDescendants=function() return {close,help,recovery,choice} end},
    UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end},Vector2={zero={X=0,Y=0},new=function(x,y) return {X=x,Y=y} end},
    arrival={isActive=function() return false end},updateDisplay=function() end,stopDrag=function() end}
   local set=luau.load(source:sub(headerStart,headerEnd-1)..'\n'..source:sub(interactiveStart,interactiveEnd-1)..[[
    return function(p,r,detail) pending,recovering,recoveryDetail=p,r,detail setInteractive() end
   ]],{environment=env})()
   set(true,false,'')
   assert(env.scrollHint.Visible and env.scrollHintText.Text=='거래 처리 중')
   assert(not speech.Visible and not purse.Visible and not actions.Visible and not choice.Active and not help.Visible)
   set(false,true,'연결이 끊겼어요. 저장된 진행을 확인하고 있어요.')
   assert(recovery.Visible and recovery.Text=='연결 확인 중\n거래 결과 확인' and recovery.Active)
   assert(not speech.Visible and not purse.Visible and not actions.Visible and not choice.Active and not help.Visible)
   set(true,true,'연결이 끊겼어요. 저장된 진행을 확인하고 있어요.')
   assert(recovery.Visible and recovery.Text=='연결 확인 중\n거래 결과 확인' and not choice.Active)
   set(false,true,'응답이 늦어요. 게임을 나갔다 다시 접속해 주세요.')
   assert(recovery.Text=='다시 접속해 주세요' and not actions.Visible)
   set(false,false,'')
   assert(not recovery.Visible and speech.Visible and purse.Visible and actions.Visible and choice.Active and help.Visible)
   assert(not env.scrollHint.Visible and not masked, 'price is already present in the message at the top')
   for _, offset in {0,8,9,14,25,66} do
    stage.CanvasPosition.Y=offset; set(false,false,'')
    assert(env.scrollHint.Visible == (offset>8) and masked == (offset>8), 'price moves once without changing scroll')
    assert(stage.CanvasPosition.Y==offset)
   end
   stage.CanvasPosition={X=0,Y=66}; env.state.expected=370; set(false,false,'')
   assert(stage.CanvasPosition.Y==66 and env.scrollHint.Visible and env.scrollHintText.Text=='희망 370', 'updates price without changing user scroll')
   assert(env.scrollHint.Position.X.Offset == 170 and env.scrollHint.Size.X.Offset == 120, 'price avoids the right-side display badge')
   stage.CanvasPosition.Y=0; set(false,false,''); assert(not env.scrollHint.Visible, 'returning to the top removes duplicate')
   set(true,false,''); assert(env.scrollHintText.Text=='거래 처리 중' and not masked, 'pending must supersede price')
   set(false,true,'연결이 끊겼어요.'); assert(not env.scrollHint.Visible and recovery.Visible and not masked, 'recovery must supersede price')
   assert(speech.Text=='이전 희망 350' and purse.Text=='이전 잔액','presentation never changes the retained data')
  end
 end
end
-- Execute the actual header and text synchronization together for both
-- objects, phases and supported widths, including an overlong measurement.
for _, width in {565, 677, 1081} do
 for _, item in {'musicBox', 'pocketWatch'} do
  for _, phase in {'negotiate', 'counter'} do
   for _, money in {0, 667, 1000, 1000000000} do
    local stage={Visible=true,CanvasPosition={X=0,Y=0},CanvasSize=dim(0,0,0,500),AbsoluteSize={Y=278}}
    local speech={Text='희망 350 · 잔액 '..money..'코인\n공개 없음'}
    local purse={Text='내 돈 '..money..'  ·  기록된 전시 수: 0  ·  감정 100점'}
    local fallbackShown, fallbackDigits, fallbackWidth
    local env={figma={updateTradeFallback=function(show,digits,w) fallbackShown, fallbackDigits, fallbackWidth=show,digits,w end},state={phase=phase,itemId=item,money=money},customerStory={text='기존 사연'},pending=false,recovering=false,recoveryDetail='',
     Rules={priceInfo=function() return {expected=350} end},stage=stage,speech=speech,purse=purse,
     viewportMeasure={AbsoluteSize={X=width,Y=width==1081 and 660 or 338}},Layout=require('../src/shared/CurioLayout'),
     close=button(),help=button(),recoveryNotice=button(),statusMessage='',
     scrollHint={Size=dim(1,-124,0,42),Position=dim(.5,48,0,12)},scrollHintLimit={MaxSize={X=10000}},
     scrollHintText={TextSize=14,Font='font'},keyboardGuide={},
     TextService={GetTextSize=function(_,text) return {X=#tostring(money)*8,Y=42} end},
     UserInputService={GetLastInputType=function() return 'Touch' end},isGamepadInput=function() return false end,
     GuiService={},UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end},
     Vector2={zero={X=0,Y=0},new=function(x,y) return {X=x,Y=y} end}}
    local syncStart=assert(source:find('do\n\tlocal syncing = false',1,true))
    local syncEnd=assert(source:find('\n-- Keep the source message intact',syncStart,true))
    luau.load(source:sub(syncStart,syncEnd-1),{environment=env})()
    local update, setStatus=luau.load(source:sub(headerStart,headerEnd-1)..'\nreturn updateHeaderNotice, function(s,p,r) statusMessage,pending,recovering=s,p,r end',{environment=env})()
    update()
    assert(env.scrollHint.Visible and env.scrollHintText.Text=='잔액(코인)\n'..money and not fallbackShown)
    assert(not speech.Text:find('잔액 ',1,true) and not purse.Text:find('내 돈 ',1,true))
    for _, offset in {0,8,9,14,66} do
     stage.CanvasPosition.Y=offset; update()
     local expected=(offset>8 and '희망 350\n' or '')..'잔액(코인)\n'..money
     assert(env.scrollHintText.Text==expected and stage.CanvasPosition.Y==offset)
    end
    setStatus('오류 안내',false,false); update()
    assert(env.scrollHintText.Text=='오류 안내' and speech.Text:find('잔액 '..money,1,true) and purse.Text:find('내 돈 '..money,1,true))
    setStatus('',false,false); update(); assert(not speech.Text:find('잔액 ',1,true))
    setStatus('',true,false); update(); assert(env.scrollHintText.Text=='거래 처리 중')
    setStatus('',false,true); update(); assert(not env.scrollHint.Visible and env.recoveryNotice.Visible)
    setStatus('',false,false); env.TextService.GetTextSize=function() return {X=200,Y=100} end; update()
    assert(fallbackShown and fallbackDigits==tostring(money) and fallbackWidth==width, 'unfitting values use the fixed scrollable fallback')
    assert(not speech.Text:find('잔액 ',1,true) and not purse.Text:find('내 돈 ',1,true), 'fallback has only one balance')
    setStatus('',true,false); update(); assert(not fallbackShown and env.scrollHintText.Text=='거래 처리 중')
    setStatus('',false,true); update(); assert(not fallbackShown and env.recoveryNotice.Visible)
    setStatus('',false,false); update(); assert(fallbackShown)
    env.viewportMeasure.AbsoluteSize.X=400; update()
    assert(not fallbackShown)
    assert(speech.Text:find('잔액 '..money,1,true) and purse.Text:find('내 돈 '..money,1,true))
   end
  end
 end
end
do
 -- Execute the real fallback widget with layout and focus doubles. The wide
 -- text case verifies a scrollable canvas retains the entire number.
 local first=assert(source:find('do\n\tlocal fallback = Instance.new("ScrollingFrame")',1,true))
 local last=assert(source:find('\nrecoveryNotice = makeButton',first,true))
 local frame, label, measured, transferred = nil, nil, {X=78,Y=28}, 0
 local close={Visible=true,Active=true,Selectable=true}
 local env={figma={},close=close,stage={Visible=true},GuiService={},palette={cream='cream'},
  keyboardEntry={transfer=function(_,from,to) assert(from==frame and to==close); transferred+=1 end},
  Instance={new=function() frame={} return frame end},
  textLabel=function() label={Font='font'} return label end,rounded=function() end,gui={},
  TextService={GetTextSize=function() return measured end},
  Vector2={zero={X=0,Y=0},new=function(x,y) return {X=x,Y=y} end},
  UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end},
  Enum={ScrollingDirection={XY='XY'},TextXAlignment={Left='Left'},TextYAlignment={Top='Top'}}}
 luau.load(source:sub(first,last-1),{environment=env})()
 for _, width in {565,677,1081} do
  env.figma.updateTradeFallback(true,'1000000000',width)
  assert(frame.Visible and frame.Size.X.Offset==120 and frame.Size.Y.Offset==44)
  assert(frame.Position.X.Scale==1 and frame.Position.X.Offset==-70 and label.Text=='잔액(코인)\n1000000000')
  assert(width-70-frame.Size.X.Offset>=width*.3, 'fallback stays outside the left control rail')
 end
 measured.X, measured.Y=300,60
 env.figma.updateTradeFallback(true,'1000000000',565)
 assert(frame.Size.X.Offset==169 and frame.CanvasSize.X.Offset==312 and frame.CanvasSize.Y.Offset==68)
 assert(frame.Active and frame.Selectable and frame.ScrollingDirection=='XY', 'overflow remains scrollable')
 env.GuiService.SelectedObject=frame; env.figma.updateTradeFallback(false,'',565)
 assert(not frame.Visible and env.GuiService.SelectedObject==close and transferred==1)
 env.figma.updateTradeFallback(true,'1000000000',565); env.GuiService.SelectedObject=frame
 env.stage.Visible=false; env.figma.updateTradeFallback(false,'',565)
 assert(env.GuiService.SelectedObject==nil and transferred==1, 'closed stage does not focus hidden close')
end
do
 local maskStart=assert(source:find('do\n\tlocal mask = Instance.new("Frame")',1,true))
 local maskEnd=assert(source:find('\nrecoveryNotice.Activated:Connect',maskStart,true))
 local frame
 local env={figma={},palette={cream='cream'},Layout=require('../src/shared/CurioLayout'),
  speech={Text='희망 350 · 잔액 1000코인\n공개 없음',TextSize=16,Font='font',ZIndex=1,
   AbsoluteSize={X=169,Y=60},TextBounds={Y=42},GetPropertyChangedSignal=function() return {Connect=function() end} end},
  Instance={new=function() frame={} return frame end},
  Vector2={new=function(x,y) return {X=x,Y=y} end},
  UDim2={fromOffset=function(x,y) return {X=x,Y=y} end},
  TextService={GetTextSize=function(_,t)
   if t=='희망 350 · ' or t=='희망 350' then return {X=60,Y=14} end
   return {X=140,Y=42}
  end}}
 luau.load(source:sub(maskStart,maskEnd-1),{environment=env})()
 env.figma.updateTradePriceMask(true)
 assert(frame.Visible and frame.Position.X==13.5 and frame.Position.Y==9 and frame.Size.X==62 and frame.Size.Y==14)
 assert(env.speech.Text=='희망 350 · 잔액 1000코인\n공개 없음', 'mask does not alter price or balance source')
 env.figma.updateTradePriceMask(false); assert(not frame.Visible)
 env.speech.Text='희망 350\n공개 없음'; env.figma.updateTradePriceMask(true)
 assert(frame.Visible and frame.Size.X==62 and frame.Size.Y==14, 'price-only first line is masked')
 env.speech.Text='오류 안내'; env.figma.updateTradePriceMask(true); assert(not frame.Visible)
end
do
 local close=button()
 local selected=button()
 selected.IsDescendantOf=function() return true end
 local service={SelectedObject=selected}
 local row=setmetatable({}, {__newindex=function(t,key,value)
  if key=='Visible' and value==false then assert(service.SelectedObject==close,'focus must transfer before the row is hidden') end
  rawset(t,key,value)
 end})
 local transferred=0
 local env={state={phase='negotiate'},pending=true,recovering=false,stage={Visible=true},actions=row,speech={},purse={},preview={},start={},intro={},close=close,
  GuiService=service,gui={GetDescendants=function() return {selected,close} end},
  arrival={isActive=function() return false end},updateDisplay=function() end,updateHeaderNotice=function() end,stopDrag=function() end,
  keyboardEntry={transfer=function(_,from,to) assert(from==selected and to==close) transferred+=1 end}}
 luau.load(source:sub(interactiveStart,interactiveEnd-1)..'\nsetInteractive()',{environment=env})()
 assert(transferred==1 and service.SelectedObject==close and not selected.Active and not row.Visible)
end
print('CurioTradeRecoveryPresentation: immediate notice and hidden uncertain prices passed with GUI doubles')
