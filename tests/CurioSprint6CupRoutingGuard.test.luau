-- Execute the serialized protected server with write-only callback doubles.
local fs,luau,process=require('@lune/fs'),require('@lune/luau'),require('@lune/process')
local serverPath=assert(process.args[1],'serialized fixture server required')
local base=assert(tonumber(process.args[2]),'synthetic base required')
local item=assert(process.args[3],'synthetic item required')
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
local function once(old,new)
 local at=assert(setup:find(old,1,true),old)
 setup=setup:sub(1,at-1)..new..setup:sub(at+#old)
end
once('RunService={IsStudio=function() return false end}', 'RunService={IsStudio=function() return true end}')
once('local candidate=replace(fs.readFile(path), "local HISTORICAL_PRICE_CONTRACT_READY = false", "local HISTORICAL_PRICE_CONTRACT_READY = true")', 'local candidate=fs.readFile(path)')
local body=[==[
local app=server(serverPath,Codec)
local first=app.join(771001) local second=app.join(771002)
local a=app.call(first,'get') local b=app.call(second,'get')
assert(a.ok and b.ok and a.state.itemId==item and a.state.phase=='waiting')
local function step(player,action,value,prior)
 local r=app.call(player,action,value,prior.state.version)
 assert(r.ok,action..': '..tostring(r.message)) return r
end
a=step(first,'start',nil,a)
local sale=base==350 and 350 or 420
local current=PriceView.read(a) assert(current and current.expected==base and current.general==sale)
local mark=item=='teaCup' and 'crack' or item=='pocketWatch' and 'star' or 'dot-diamond-dot'
a=step(first,'answer',{clue='mark',answer=mark},a)
if item=='teaCup' then
 assert(not app.call(first,'answer',{clue='repair',answer='holds'},a.state.version).ok)
 a=step(first,'cupPour',nil,a)
 a=step(first,'answer',{clue='repair',answer='leaks'},a)
 assert(not a.state.discovered.repair)
 a=step(first,'answer',{clue='repair',answer='holds'},a)
 assert(a.state.discovered.repair and a.state.cupWater)
end
a=step(first,'disclose','mark',a)
current=PriceView.read(a) assert(current and current.expected==base+20)
a=step(first,'disclose','mark',a)
a=step(first,'negotiate',nil,a)
a=step(first,'offer',math.floor(base*0.9+0.5),a)
assert(a.state.phase=='counter')
a=step(first,'counterAccept',nil,a)
local purchase=math.floor(base*0.95+0.5)
assert(a.state.purchasePrice==purchase)
a=step(first,'observe',nil,a) a=step(first,'store',nil,a)
a=step(first,'sell','general',a)
assert(a.state.money==1000-purchase+sale and a.state.salePrice==sale)
assert(app.call(second,'get').state.phase=='waiting')
app.leave(first) first=app.join(771001) a=app.call(first,'get')
assert(a.ok and a.state.phase=='closed' and a.state.purchasePrice==purchase)
assert(PriceView.read(a).base==base)
a=step(first,'next',nil,a)
local expected=item=='musicBox' and 'paperLantern' or item=='paperLantern' and 'teaCup' or 'musicBox'
assert(a.state.itemId==expected)
print('Serialized routing server passed:',item,'to',expected,'synthetic price',base)
]==]
luau.load(setup..body,{environment={serverPath=serverPath,base=base,item=item,require=function(n) return require(n) end}})()
