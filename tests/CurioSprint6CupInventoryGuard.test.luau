-- Exercise the exact serialized memory-only server with two pending records.
local fs,luau,process=require('@lune/fs'),require('@lune/luau'),require('@lune/process')
local serverPath=assert(process.args[1])
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
local function once(old,new)
 local at=assert(setup:find(old,1,true),old)
 setup=setup:sub(1,at-1)..new..setup:sub(at+#old)
end
once('RunService={IsStudio=function() return false end}', 'RunService={IsStudio=function() return true end}')
once('local candidate=replace(fs.readFile(path), "local HISTORICAL_PRICE_CONTRACT_READY = false", "local HISTORICAL_PRICE_CONTRACT_READY = true")', 'local candidate=fs.readFile(path)')
once('HttpService={GenerateGUID=function()', 'HttpService={JSONDecode=function(_,s) return serde.decode("json",s) end,GenerateGUID=function()')
local body=[==[
local app=server(serverPath,Codec)
local owner=app.join(970001) local other=app.join(970002)
local r=app.call(owner,'get') local o=app.call(other,'get')
assert(r.ok and o.ok and r.state.itemId=='teaCup' and #r.pending==2)
local a,b=r.pending[1].id,r.pending[2].id assert(a~=b and r.pending[1].ready and r.pending[2].ready)
local _,prices=PriceView.read(r) assert(prices[a].general==350 and prices[b].general==420)
local function step(p,prior,action,value)
 local result=app.call(p,action,value,prior.state.version)
 assert(result.ok,action..': '..tostring(result.message));return result
end
-- Both users receive independent copies even though fixture IDs coincide.
o=step(other,o,'pendingPrepare',a)
assert(app.call(owner,'get').pending[1].trade.phase=='night')
r=step(owner,r,'pendingPrepare',b) assert(r.pending[2].trade.phase=='sell')
r=step(owner,r,'pendingDisplay',b) assert(#r.pending==1 and r.pending[1].id==a)
app.send(owner,'show',r.state.version)
local seen=app.messages[other] assert(seen and type(seen.items)=='table')
local cups=0 for _,entry in ipairs(seen.items) do if entry.item=='teaCup' then cups+=1 end end
assert(cups==2,'fixture already contained one displayed cup')
assert(not app.call(owner,'pendingDisplay',b,r.state.version).ok)
app.leave(owner) owner=app.join(970001) r=app.call(owner,'get')
assert(r.ok and #r.pending==1 and r.pending[1].id==a)
local _,after=PriceView.read(r) assert(after[a].general==350)
print('Serialized inventory guard: separate users, both IDs, confirmed prices, cup exhibitions and reconnect passed')
]==]
luau.load(setup..body,{environment={serverPath=serverPath,require=function(n) return require(n) end}})()
