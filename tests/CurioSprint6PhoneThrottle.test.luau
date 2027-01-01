-- Reproduce one possible fast-request rejection without claiming it caused Studio QA.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
setup=setup:gsub('review/sprint6%-cup%-server/generated/', 'review/sprint6-phone-server/generated/')
local old='now+=3 return callback(p,a,v,version)'
local at=assert(setup:find(old,1,true))
setup=setup:sub(1,at-1)..'now+=0 return callback(p,a,v,version)'..setup:sub(at+#old)
local body=[==[
for index,path in {'review/sprint6-phone-server/generated/VersionedActive.server.luau','review/sprint6-phone-server/generated/VersionedRecovery.server.luau'} do
 local serverUnderTest=server(path,Codec)
 local id=950000+index local key='player_'..id
 local initial=Rules.newState(true) initial.itemId='deskPhone'
 local raw=assert(PreviousCodec.encode(initial,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
 local book=assert(PriceSession.open(nil,versions,Rules,PriceFactory,true))
 records[key]=assert(book.wrap(raw))
 local p=serverUnderTest.join(id)
 local r=serverUnderTest.call(p,'get') assert(r.ok)
 r=serverUnderTest.call(p,'start',nil,r.state.version) assert(r.ok)
 r=serverUnderTest.call(p,'phoneDisconnect',nil,r.state.version) assert(r.ok)
 r=serverUnderTest.call(p,'answer',{clue='repair',answer='rings'},r.state.version) assert(r.ok)
 r=serverUnderTest.call(p,'phoneChoice','record',r.state.version) assert(r.ok and r.state.phoneChoice=='record')
 local before=serde.encode('json',records[key]) local previousWrites=writes local previousVersion=r.state.version
 local rejected=serverUnderTest.call(p,'phoneChoice','wait',previousVersion)
 assert(not rejected.ok and rejected.reason=='throttled' and rejected.state==nil)
 assert(writes==previousWrites and serde.encode('json',records[key])==before)
 now+=2
 r=serverUnderTest.call(p,'get') assert(r.ok and r.state.version==previousVersion and r.state.phoneChoice=='record')
 now+=2
 r=serverUnderTest.call(p,'phoneChoice','wait',r.state.version) assert(r.ok and r.state.phoneChoice=='wait')
 serverUnderTest.leave(p)
end
print('Rapid requests can receive a known pre-write throttle rejection; later get and retry succeed')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
