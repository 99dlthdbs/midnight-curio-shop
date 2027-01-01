-- Actual serialized isolated server, with synthetic policy and process memory.
local fs,luau,process=require('@lune/fs'),require('@lune/luau'),require('@lune/process')
local serverPath,item,story,seed=assert(process.args[1]),assert(process.args[2]),assert(process.args[3]),process.args[4]
local harness=fs.readFile('tests/CurioSprint6FollowupGuard.test.luau')
local at=assert(harness:find('\nlocal body=[==[\n',1,true))
local prefix=harness:sub(1,at-1)
prefix=prefix:gsub("local serverPath,item=assert%(process.args%[1%]%),assert%(process.args%[2%]%)", "local serverPath,item,story=assert(process.args[1]),assert(process.args[2]),assert(process.args[3])")
local code=prefix..[[
once(' local generated="review/sprint6-followup-server/generated/"..path:match("([^/]+)$")', ' if path:find("CurioIssuedEnvelope.luau",1,true) then return (fs.readFile("review/sprint6-independent-server/CurioIssuedEnvelope.luau"):gsub(\':WaitForChild%("Sprint6Modules"%)\', "")) end\n local generated="review/sprint6-followup-server/generated/"..path:match("([^/]+)$")')
once(' local generated="review/sprint6-followup-server/generated/"..path:match("([^/]+)$")', ' if path:find("CurioRules.luau",1,true) then return fs.readFile("review/sprint6-independent-server/CurioRules.luau") end\n local generated="review/sprint6-followup-server/generated/"..path:match("([^/]+)$")')
once("review/sprint6-followup-server/generated/PriceRulesFactory.luau", "review/sprint6-independent-server/PriceRulesFactory.luau")
once('local function server(path, codec)', "local StoryBook=require('../review/sprint6-independent/StoryBook')\nlocal function server(path, codec)")
once('require=function(name) return name=="PriceSession"', 'require=function(name) return name=="StoryBook" and StoryBook or name=="PriceSession"')
return setup
]]
local setup=luau.load(code,{environment={require=function(n) return require(n) end}})()
local body=[==[
local app=server(serverPath,Codec) local p=app.join(972001) local other=app.join(972002)
local r=app.call(p,'get') assert(r.ok and r.state.itemId==item)
local function act(action,value) r=app.call(p,action,value,r.state.version) assert(r.ok,action..':'..tostring(r.message)) end
if seed=='reconfirm' then
 local req=assert(r.trial.request) assert(not req.done and r.state.discovered[req.clue] and r.story==nil)
 act('reconfirmRequest',{clue=req.clue,token=req.token}) assert(r.trial.request.done and not r.message:find('손님:',1,true))
 app.leave(p) p=app.join(972001) r=app.call(p,'get') assert(r.ok and r.trial.request.done and not r.story)
 act('decline') act('next') act('start') assert(r.story.id==item..':'..story)
 app.leave(p) app.leave(other)
 print('Serialized reconfirm fixture: '..item..' legacy request, reconnect and new issuance passed')
 return
end
act('start') local token=r.state.curioPriceRef assert(r.story.id==item..':'..story and r.story.token==token)
if story=='followup' then
 local steps={musicBox={'viewRepair','repair3','share'},pocketWatch={'viewMark','markStar','markOnly'},paperLantern={'seam','seamRight','seamOnly'},teaCup={'pour','right','empty'},deskPhone={'unplug','right','disconnected'},compass={'open','lid','needle','right','turn','turnRight','keep'}}
 act('followup',{token=token,step='start'})
 for _,step in steps[item] do act('followup',{token=token,step=step}) end
 assert(r.state.curioFollowup and r.state.curioFollowup.choice)
else
 assert(not app.call(p,'followup',{token=token,step='start'},r.state.version).ok)
end
assert(app.call(other,'get').state.curioFollowup==nil)
app.leave(p) p=app.join(972001) r=app.call(p,'get') assert(r.ok and r.story.id==item..':'..story and r.story.token==token)
act('decline') act('next') act('start')
assert(r.story.id==item..':'..(story=='first' and 'followup' or 'first') and r.story.token~=token)
app.leave(p) app.leave(other)
print('Serialized independent fixture: '..item..' '..story..' isolation, reconnect and repeated issuance passed')
]==]
luau.load(setup..body,{environment={serverPath=serverPath,item=item,story=story,seed=seed,require=function(n) return require(n) end}})()
