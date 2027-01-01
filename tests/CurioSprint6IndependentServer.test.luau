-- Actual closed v20 servers with in-memory policy, store and player doubles only.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local harness=fs.readFile('tests/CurioSprint6FollowupServer.test.luau')
local at=assert(harness:find('\nlocal body=[==[\n',1,true))
local setup=luau.load(harness:sub(1,at-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
local function once(old,new)
 local i=assert(setup:find(old,1,true),old)
 setup=setup:sub(1,i-1)..new..setup:sub(i+#old)
end
once(' local generated="review/sprint6-followup-server/generated/"..path:match("([^/]+)$")', ' if path:find("CurioIssuedEnvelope.luau",1,true) then return (fs.readFile("review/sprint6-independent-server/CurioIssuedEnvelope.luau"):gsub(\':WaitForChild%("Sprint6Modules"%)\', "")) end\n local generated="review/sprint6-followup-server/generated/"..path:match("([^/]+)$")')
once('local function server(path, codec)', "local StoryBook=require('../review/sprint6-independent/StoryBook')\nlocal storyOverride\nlocal function server(path, codec)")
once('require=function(name) return name=="PriceSession"', 'require=function(name) return name=="StoryBook" and StoryBook or name=="PriceSession"')
once('nextItem=function() return selected end', [[nextItem=function() return selected end,nextStory=function(item,history)
 if storyOverride~=nil then return storyOverride end
 local seen=0 for _,r in ipairs(history.records) do if r.item==item then seen+=1 end end
 return item..(seen%2==0 and ':first' or ':followup')
end]])
local body=[==[
local active=server('review/sprint6-independent-server/VersionedActive.server.luau',Codec)
local recovery=server('review/sprint6-independent-server/VersionedRecovery.server.luau',Codec)
local oldActive=server('review/sprint6-followup-server/generated/VersionedActive.server.luau',Codec)
local oldRecovery=server('review/sprint6-followup-server/generated/VersionedRecovery.server.luau',Codec)
local cases={
 musicBox={first={{'answer',{clue='mark',answer='dot-diamond-dot'}},{'disclose','mark'}},steps={'viewRepair','repair3'},wrongAt='repair3',wrong='repair1',choice='share'},
 pocketWatch={first={{'answer',{clue='mark',answer='star'}},{'disclose','mark'}},steps={'viewMark','markStar'},wrongAt='markStar',wrong='markCircle',choice='markOnly'},
 paperLantern={first={{'answer',{clue='mark',answer='overlap'}},{'disclose','mark'}},steps={'seam','seamRight'},wrongAt='seamRight',wrong='seamWrong',choice='seamOnly'},
 teaCup={first={{'answer',{clue='mark',answer='crack'}},{'disclose','mark'}},steps={'pour','right'},wrongAt='right',wrong='wrong',choice='empty'},
 deskPhone={first={{'phoneDisconnect'},{'answer',{clue='repair',answer='rings'}},{'phoneChoice','record'},{'disclose','repair'}},steps={'unplug','right'},wrongAt='right',wrong='wrong',choice='disconnected'},
 compass={first={{'compassOpen'},{'compassInspect','lid'},{'compassInspect','needle'},{'answer',{clue='mark',answer='different'}},{'compassChoice','tell'},{'disclose','mark'}},steps={'open','lid','needle','right','turn','turnRight'},wrongAt='turnRight',wrong='turnWrong',choice='keep'},
}
for index,item in {'musicBox','pocketWatch','paperLantern','teaCup','deskPhone','compass'} do
 for direction,first in {active,recovery} do
  local second=first==active and recovery or active local id=983000+index*10+direction local key='player_'..id
  local initial=Rules.newState(true) initial.itemId=item initial.future={keep='opaque'}
  local book=assert(PriceSession.open(nil,versions,Rules,PriceFactory,true))
  records[key]=assert(book.wrap(assert(Codec.encode(initial,{status='active',day=1,customers=0,sales=0},book.rules,nil,Codec.freshLedger()))))
  records[key].futureEnvelope={keep='opaque'}
  local p=first.join(id) local r=first.call(p,'get') assert(r.ok and r.story==nil)
  r=first.call(p,'start',nil,r.state.version) assert(r.ok and r.story.id==item..':first')
  local firstToken=r.story.token assert(not first.call(p,'followup',{token=firstToken,step='start'},r.state.version).ok)
  for _,step in cases[item].first do r=first.call(p,step[1],step[2],r.state.version) assert(r.ok,step[1]..':'..tostring(r.message)) end
  assert(r.state.disclosed[item=='deskPhone' and 'repair' or 'mark'])
  r=first.call(p,'decline',nil,r.state.version) assert(r.ok and r.story.finished)
  selected=item r=first.call(p,'next',nil,r.state.version) selected=nil assert(r.ok and r.state.itemId==item)
  r=first.call(p,'start',nil,r.state.version) assert(r.ok and r.story.id==item..':followup' and r.story.token~=firstToken)
  local token=r.story.token
  assert(not first.call(p,'followup',{token=firstToken,step='start'},r.state.version).ok)
  assert(not first.call(p,'negotiate',nil,r.state.version).ok)
  local competing=second.join(id) local stale=second.call(competing,'get') assert(stale.ok)
  r=first.call(p,'followup',{token=token,step='start'},r.state.version) assert(r.ok)
  assert(not first.call(p,'followup',{token=token,step=cases[item].choice},r.state.version).ok)
  assert(not second.call(competing,'followup',{token=token,step='start'},stale.state.version).ok)
  second.leave(competing)
  for _,step in cases[item].steps do
   if step==cases[item].wrongAt then assert(not first.call(p,'followup',{token=token,step=cases[item].wrong},r.state.version).ok) end
   r=first.call(p,'followup',{token=token,step=step},r.state.version) assert(r.ok,step..':'..tostring(r.message))
  end
  r=first.call(p,'followup',{token=token,step=cases[item].choice},r.state.version) assert(r.ok)
  first.leave(p) p=second.join(id) r=second.call(p,'get')
  assert(r.ok and r.story.id==item..':followup' and r.story.token==token and r.state.future.keep=='opaque')
  assert(r.state.curioFollowup.choice==cases[item].choice)
  r=second.call(p,'negotiate',nil,r.state.version) assert(r.ok,'negotiate '..tostring(r.message))
  r=second.call(p,'offer',r.prices.current.expected,r.state.version) assert(r.ok,'offer '..tostring(r.message))
  r=second.call(p,'hold',nil,r.state.version) assert(r.ok and r.story and r.story.finished and r.pending[1],'hold '..tostring(r.message))
  local stories=assert(StoryBook.open(records[key])) local history=stories.history()
  assert(history.priorUnknown and #history.records==2 and history.records[1].finished and history.records[2].finished)
  assert(records[key].source.futureEnvelope.keep=='opaque' and history.records[1].state.future.keep=='opaque')
  assert(history.records[1].state.disclosed[item=='deskPhone' and 'repair' or 'mark'])
  assert(history.records[2].state.curioFollowup.choice==cases[item].choice)
  assert(not PriceSession.open(records[key],versions,Rules,PriceFactory,true),'v19 must not open v20')
  second.leave(p) p=first.join(id) r=first.call(p,'get')
  assert(r.ok and r.story and r.story.finished and r.pending[1] and r.pending[1].trade.curioFollowup.choice==cases[item].choice,'held recovery '..tostring(r.message))
  first.leave(p)
  local encoded=serde.encode('json',records[key])
  for _,old in {oldActive,oldRecovery} do
   local legacy=old.join(id) assert(not old.call(legacy,'get').ok)
   assert(not old.call(legacy,'start',nil,0).ok) old.leave(legacy)
   assert(serde.encode('json',records[key])==encoded,'known v19 reader must not overwrite v20')
  end
 end
end
local requested={musicBox='repair',pocketWatch='mark',paperLantern='mark',teaCup='repair',deskPhone='repair',compass='mark'}
for index,item in {'musicBox','pocketWatch','paperLantern','teaCup','deskPhone','compass'} do
 for _,day in {2,3} do
  local id=984100+index*10+day local key='player_'..id local initial=Rules.newState(true) initial.itemId=item
  local book=assert(PriceSession.open(nil,versions,Rules,PriceFactory,true))
  records[key]=assert(book.wrap(assert(Codec.encode(initial,{status='active',day=day,customers=0,sales=0},book.rules,nil,Codec.freshLedger()))))
  local p=active.join(id) local r=active.call(p,'get') storyOverride=item..':followup'
  r=active.call(p,'start',nil,r.state.version) storyOverride=nil
  assert(r.ok and r.trial.request.clue==requested[item] and not r.trial.request.done)
  local token=r.story.token
  r=active.call(p,'followup',{token=token,step='start'},r.state.version) assert(r.ok)
  for _,step in cases[item].steps do r=active.call(p,'followup',{token=token,step=step},r.state.version) assert(r.ok,step..':'..tostring(r.message)) end
  assert(r.trial.request.done,'the issued request must match the selected story observation')
  r=active.call(p,'followup',{token=token,step=cases[item].choice},r.state.version) assert(r.ok)
  r=active.call(p,'decline',nil,r.state.version) assert(r.ok)
  local history=assert(StoryBook.open(records[key])).history()
  assert(history.records[1].lastRequest.clue==requested[item] and history.records[1].lastRequest.done)
  active.leave(p) p=recovery.join(id) r=recovery.call(p,'get') assert(r.ok and r.story.id==item..':followup' and r.story.finished)
  recovery.leave(p)
 end
end
do
 local id=984001 local key='player_'..id local initial=Rules.newState(true)
 local book=assert(PriceSession.open(nil,versions,Rules,PriceFactory,true))
 records[key]=assert(book.wrap(assert(Codec.encode(initial,{status='active',day=1,customers=0,sales=0},book.rules,nil,Codec.freshLedger()))))
 local before=serde.encode('json',records[key]) local p=active.join(id) local r=active.call(p,'get') assert(r.ok)
 storyOverride='not-a-story' assert(not active.call(p,'start',nil,r.state.version).ok) storyOverride=nil
 assert(serde.encode('json',records[key])==before,'invalid server selection must not write')
 mode='before' assert(not active.call(p,'start',nil,r.state.version).ok) mode='normal'
 assert(serde.encode('json',records[key])==before,'failed save must preserve legacy record')
 active.leave(p) p=recovery.join(id) r=recovery.call(p,'get') assert(r.ok and not r.story)
 mode='lost' assert(not recovery.call(p,'start',nil,r.state.version).ok) mode='normal'
 recovery.leave(p) p=active.join(id) r=active.call(p,'get') assert(r.ok and r.story.id=='musicBox:first')
 local lostToken=r.story.token
 local otherId=984002 local otherKey='player_'..otherId
 local otherBook=assert(PriceSession.open(nil,versions,Rules,PriceFactory,true))
 records[otherKey]=assert(otherBook.wrap(assert(Codec.encode(Rules.newState(true),{status='active',day=1,customers=0,sales=0},otherBook.rules,nil,Codec.freshLedger()))))
 local other=recovery.join(otherId) local otherState=recovery.call(other,'get') otherState=recovery.call(other,'start',nil,otherState.state.version) assert(otherState.ok)
 otherState=recovery.call(other,'decline',nil,otherState.state.version) assert(otherState.ok)
 selected='musicBox' otherState=recovery.call(other,'next',nil,otherState.state.version) selected=nil assert(otherState.ok)
 otherState=recovery.call(other,'start',nil,otherState.state.version) assert(otherState.ok and otherState.story.id=='musicBox:followup')
 assert(not recovery.call(other,'followup',{token=lostToken,step='start'},otherState.state.version).ok)
 recovery.leave(other) active.leave(p)
end
do
 local old={format='legacy',future={value='curio-independent-stories-v20'}}
 assert(not StoryBook.open(old) and old.future.value=='curio-independent-stories-v20')
 local empty=assert(StoryBook.open(nil)) assert(not empty.history().priorUnknown)
end
print('Twelve synthetic server-issued story paths retain transaction results across both servers')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
