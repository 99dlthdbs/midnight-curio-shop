-- Build-only synthetic memory snapshot; never read or write a published store.
local fs,luau,serde,process=require('@lune/fs'),require('@lune/luau'),require('@lune/serde'),require('@lune/process')
local output=assert(process.args[1])
assert(not fs.isFile(output),'fixture output must be new')
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
local body=[==[
local app=server('review/sprint6-cup-server/generated/VersionedActive.server.luau',Codec)
local id=731001 local key='player_'..id local initial=Rules.newState(true)
initial.money=5000 initial.future={fixture='unknown-preserved'}
records[key]=assert(PreviousCodec.encode(initial,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
local owner=app.join(id) local r=app.call(owner,'get')
local function step(action,value)
 r=app.call(owner,action,value,r.state.version)
 assert(r.ok,action..': '..tostring(r.message))
end
current='v350' step('start') step('negotiate') step('offer',350) step('hold')
selected='teaCup' step('next') selected=nil
current='v400' step('start') step('negotiate') step('offer',400) step('hold')
selected='teaCup' step('next') selected=nil
step('start') step('negotiate') step('offer',400) step('observe') step('store') step('display')
selected='teaCup' step('next') selected=nil
assert(r.state.itemId=='teaCup' and #r.pending==2 and r.pending[1].ready and r.pending[2].ready)
local book=assert(PriceSession.open(records[key],versions,Rules,PriceFactory,true))
local _,_,ledger=Codec.decode(book.source,book.rules) assert(#ledger.instances.records==1 and ledger.instances.records[1].item=='teaCup')
fs.writeFile(output,serde.encode('json',records[key]))
]==]
luau.load(setup..body,{environment={output=output,require=function(n) return require(n) end}})()
