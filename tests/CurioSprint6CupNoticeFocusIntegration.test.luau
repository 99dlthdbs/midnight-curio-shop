-- Execute the actual cup product callbacks against both synthetic candidate servers.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
local body=[==[
local active=server('review/sprint6-cup-server/generated/VersionedActive.server.luau',Codec)
local recovery=server('review/sprint6-cup-server/generated/VersionedRecovery.server.luau',Codec)
local id=913001 local key='player_'..id local initial=Rules.newState(true)
records[key]=assert(PreviousCodec.encode(initial,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
local owner=active.join(id) local r=active.call(owner,'get')
local function step(a,v) r=active.call(owner,a,v,r.state.version); assert(r.ok,a..': '..tostring(r.message)) end
step('start') step('decline') selected='teaCup' step('next') selected=nil
assert(r.state.itemId=='teaCup')
local playerServer=active local state={open=nil,water=false,found={seam=false,shade=false}}
local Candidate=require('../review/sprint6-cup-3d/Candidate') local sent=0 local handoffs=0 local destroyed=0
local client=fs.readFile('review/sprint6-cup-notice-focus/Cup.client.luau')
local a=assert(client:find('local trade, pendingRecords, pending, locked, handedOff',1,true))
local b=assert(client:find('gui = Instance.new("ScreenGui")',a,true))
local env={state=state,Candidate=Candidate,PriceView=PriceView,script={},handoff={Fire=function() handoffs+=1 end},
 remote={InvokeServer=function(_,action,value,version) sent+=1 return playerServer.call(owner,action,value,version) end}}
local api=luau.load(client:sub(a,b-1)..'\nreturn {invoke=invoke,setStatus=function(x) status=x end,setGui=function(x) gui=x end}',{environment=env})()
api.setStatus({Text='',Parent=true}) api.setGui({Destroy=function() destroyed+=1 end})
assert(api.invoke('get') and api.invoke('start') and api.invoke('answer',{clue='mark',answer='crack'}))
assert(state.found.seam and not api.invoke('answer',{clue='repair',answer='holds'}))
assert(api.invoke('cupPour') and state.water)
assert(api.invoke('answer',{clue='repair',answer='leaks'}) and not state.found.shade)
assert(api.invoke('answer',{clue='repair',answer='holds'}) and state.found.shade)
assert(api.invoke('negotiate') and api.invoke('offer',350) and api.invoke('observe') and api.invoke('store') and api.invoke('display'))
active.leave(owner) owner=recovery.join(id) playerServer=recovery
assert(api.invoke('get') and state.found.seam and state.found.shade and state.water)
local book=assert(PriceSession.open(records[key],versions,Rules,PriceFactory,true))
local saved,_,ledger=Codec.decode(book.source,book.rules)
assert(saved and saved.result=='display' and ledger.instances.records[1].item=='teaCup')
assert(not api.invoke('next') and handoffs==1 and destroyed==1)
local before=sent assert(not api.invoke('get') and sent==before)
print('Cup product callbacks: server discovery, trade, exhibition, recovery and handoff passed')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
