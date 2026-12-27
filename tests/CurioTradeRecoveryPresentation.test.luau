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
   local env={state={phase=phase,itemId=item},customerStory={text='기존 사연'},pending=false,recovering=false,recoveryDetail='',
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
   assert(not env.scrollHint.Visible, 'price is already present in the message at the top')
   stage.CanvasPosition={X=0,Y=66}; env.state.expected=370; set(false,false,'')
   assert(stage.CanvasPosition.Y==66 and env.scrollHint.Visible and env.scrollHintText.Text=='희망 370', 'updates price without changing user scroll')
   assert(env.scrollHint.Position.X.Offset == 170 and env.scrollHint.Size.X.Offset == 120, 'price avoids the right-side display badge')
   stage.CanvasPosition.Y=0; set(false,false,''); assert(not env.scrollHint.Visible, 'returning to the top removes duplicate')
   set(true,false,''); assert(env.scrollHintText.Text=='거래 처리 중', 'pending must supersede price')
   set(false,true,'연결이 끊겼어요.'); assert(not env.scrollHint.Visible and recovery.Visible, 'recovery must supersede price')
   assert(speech.Text=='이전 희망 350' and purse.Text=='이전 잔액','presentation never changes the retained data')
  end
 end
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
