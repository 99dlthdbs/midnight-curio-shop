-- Execute the serialized Studio-only memory fixture, never a live store.
local fs,luau,process=require('@lune/fs'),require('@lune/luau'),require('@lune/process')
local serverPath=assert(process.args[1])
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
setup=setup:gsub('review/sprint6%-cup%-server/generated/', 'review/sprint6-phone-server/generated/')
local function once(old,new)
 local at=assert(setup:find(old,1,true),old)
 setup=setup:sub(1,at-1)..new..setup:sub(at+#old)
end
once('RunService={IsStudio=function() return false end}', 'RunService={IsStudio=function() return true end}')
once('local candidate=replace(fs.readFile(path), "local HISTORICAL_PRICE_CONTRACT_READY = false", "local HISTORICAL_PRICE_CONTRACT_READY = true")', 'local candidate=fs.readFile(path)')
local body=[==[
local app=server(serverPath,Codec)
local first=app.join(971001) local second=app.join(971002)
local a=app.call(first,'get') local b=app.call(second,'get')
assert(a.ok and b.ok and a.state.itemId=='deskPhone' and a.state.phase=='waiting')
local function step(action,value)
 local r=app.call(first,action,value,a.state.version)
 assert(r.ok,action..': '..tostring(r.message)) a=r
end
step('start')
assert(not app.call(first,'answer',{clue='repair',answer='rings'},a.state.version).ok)
step('phoneDisconnect') step('answer',{clue='repair',answer='silent'}) assert(not a.state.discovered.repair)
step('answer',{clue='repair',answer='rings'}) step('phoneChoice','record') step('phoneChoice','wait')
step('negotiate') step('offer',350) step('observe') step('store') step('display')
assert(a.state.phase=='closed' and app.call(second,'get').state.phase=='waiting')
app.leave(first) first=app.join(971001) a=app.call(first,'get')
assert(a.ok and a.state.phoneChoice=='wait')
app.leave(first) app.leave(second)
print('Serialized phone fixture: observation, choice, display, isolation, reconnect passed')
]==]
luau.load(setup..body,{environment={serverPath=serverPath,require=function(n) return require(n) end}})()
