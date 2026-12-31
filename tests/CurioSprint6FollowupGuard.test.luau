-- Exercise serialized Studio-only in-memory server with no live store.
local fs,luau,process=require('@lune/fs'),require('@lune/luau'),require('@lune/process')
local serverPath,item=assert(process.args[1]),assert(process.args[2])
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
setup=setup:gsub('review/sprint6%-cup%-server/generated/','review/sprint6-followup-server/generated/')
local function once(a,b) local i=assert(setup:find(a,1,true),a); setup=setup:sub(1,i-1)..b..setup:sub(i+#a) end
once('RunService={IsStudio=function() return false end}','RunService={IsStudio=function() return true end}')
once('local candidate=replace(fs.readFile(path), "local HISTORICAL_PRICE_CONTRACT_READY = false", "local HISTORICAL_PRICE_CONTRACT_READY = true")','local candidate=fs.readFile(path)')
local body=[==[
local app=server(serverPath,Codec) local p=app.join(972001) local other=app.join(972002)
local r=app.call(p,'get') assert(r.ok and r.state.itemId==item)
local function act(action,value) r=app.call(p,action,value,r.state.version) assert(r.ok,action..':'..tostring(r.message)) end
act('start') local token=r.state.curioPriceRef
local steps={musicBox={'viewRepair','repair3','share'},pocketWatch={'viewMark','markStar','markOnly'},paperLantern={'seam','seamRight','seamOnly'},teaCup={'pour','right','empty'},deskPhone={'unplug','right','connected'},compass={'open','lid','needle','right','turn','turnRight','reset'}}
act('followup',{token=token,step='start'})
for _,step in steps[item] do act('followup',{token=token,step=step}) end
assert(app.call(other,'get').state.curioFollowup==nil)
app.leave(p) p=app.join(972001) r=app.call(p,'get')
assert(r.ok and r.state.curioFollowup and r.state.curioFollowup.item==item and r.state.curioFollowup.choice)
app.leave(p) app.leave(other)
print('Serialized followup fixture: '..item..' choice, isolation and reconnect passed')
]==]
luau.load(setup..body,{environment={serverPath=serverPath,item=item,require=function(n) return require(n) end}})()
