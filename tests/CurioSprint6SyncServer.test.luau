-- Server transitions plus separate per-user synchronization state, using an in-memory store.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
setup=setup:gsub('review/sprint6%-cup%-server/generated/','review/sprint6-followup-server/generated/')
local body=[==[
local SyncState=require('../review/sprint6-sync-product/SyncState')
local active=server('review/sprint6-followup-server/generated/VersionedActive.server.luau',Codec)
local recovery=server('review/sprint6-followup-server/generated/VersionedRecovery.server.luau',Codec)
for i,first in {active,recovery} do
 local second=first==active and recovery or active
 local id=994000+i local otherId=995000+i
 for _,uid in {id,otherId} do records['player_'..uid]=assert(PreviousCodec.encode(Rules.newState(true),{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger())) end
 local p=first.join(id) local other=second.join(otherId) local sync=SyncState.new() local otherSync=SyncState.new()
 local function call(server,player,book,action,value,version)
  local ticket=assert(book.begin(action)) local r=server.call(player,action,value,version)
  local kind,actual,snapshot=book.finish(ticket,true,r) return kind,actual,snapshot
 end
 local _,r=call(first,p,sync,'get') local _,o=call(second,other,otherSync,'get')
 _,r=call(first,p,sync,'start',nil,r.state.version) _,o=call(second,other,otherSync,'start',nil,o.state.version)
 local token=r.state.curioPriceRef assert(token~=o.state.curioPriceRef)
 local kind,_,view=call(first,p,sync,'followup',{token=token,step='start'},r.state.version)
 assert(kind=='changed' and view.state.curioFollowup and not otherSync.latest().state.curioFollowup)
 r=view
 local bad=first.call(p,'followup',{token=o.state.curioPriceRef,step='viewRepair'},r.state.version) assert(not bad.ok)
 local stale=r.state.version mode='lost'
 local ticket=assert(sync.begin('followup')) local lost=first.call(p,'followup',{token=token,step='viewRepair'},stale) mode='normal'
 assert(sync.finish(ticket,true,lost)=='unknown' and sync.unknown() and not sync.begin('followup'))
 first.leave(p) p=second.join(id)
 kind,r,view=call(second,p,sync,'get') assert(kind=='changed' and view.state.curioFollowup.viewA and not sync.unknown())
 assert(not second.call(p,'followup',{token=token,step='repair3'},stale).ok)
 kind,r,view=call(second,p,sync,'followup',{token=token,step='repair3'},r.state.version)
 assert(kind=='changed' and view.state.discovered.repair and not otherSync.latest().state.discovered.repair)
 second.leave(p) second.leave(other)
end
print('Confirmed synchronization and uncertain recovery stay separate for two users across both synthetic servers')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
