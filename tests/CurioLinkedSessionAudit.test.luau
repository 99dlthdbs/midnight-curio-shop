-- Actual candidate servers, isolated in-memory store and two-user event projections.
local fs, luau, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/serde")
local BaseRules = require("../src/shared/CurioRules")
local Rules = luau.load(fs.readFile("src/server/CurioPendingRules.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "rules" end} end}, require=function() return BaseRules end}})()
local Base = require("../src/server/CurioProgressEnvelope")
local Recovery = require("../src/server/CurioRecoveryProgress")
local PendingActions = require("../src/server/CurioPendingActions")
local Persistent = luau.load(fs.readFile("src/server/CurioPersistentEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "base" end} end}, require=function() return Base end}})()
local function clone(v) if type(v) ~= "table" then return v end local x={} for k,y in v do x[k]=clone(y) end return x end
local function sell(item)
 local s=Rules.newState() s.itemId=item s.displayed=nil s.future={nested={keep="trade"}}
 assert(Rules.apply(s,"negotiate")) assert(Rules.apply(s,"offer",350)) assert(Rules.apply(s,"observe")) assert(Rules.apply(s,"store")) return s
end
local records, mode, now, writes, during = {}, "normal", 0, 0, nil
local store={GetAsync=function(_, key) return clone(records[key]) end}
function store:UpdateAsync(key, callback)
 writes+=1
 if mode == "before" then error("before commit") end
 if mode == "during" then during() end
 local out=callback(clone(records[key]))
 if mode == "size" and out and #serde.encode("json",out) > 500 then error("synthetic capacity") end
 if mode == "retry" then out=callback(clone(records[key])) end
 if out then records[key]=clone(out) end
 if mode == "lost" then error("lost response") end
 return clone(records[key])
end
local function server(path, codec)
 local added, removed, remote, handler, messages = nil, nil, nil, nil, {}
 local players={PlayerAdded={Connect=function(_, f) added=f end},PlayerRemoving={Connect=function(_,f) removed=f end},GetPlayers=function() return {} end}
 local guid = 0
 local services={Players=players,DataStoreService={GetDataStore=function() return store end},RunService={IsStudio=function() return false end},ReplicatedStorage={WaitForChild=function(_, n) return n end},HttpService={GenerateGUID=function() guid += 1 return tostring(guid) .. "-" .. tostring(now) end}}
 local position=setmetatable({}, {__sub=function() return {Magnitude=0} end})
 local part={Position=position,IsA=function(_,kind) return kind=="BasePart" end}
 local workspace={FindFirstChild=function() return {FindFirstChild=function() return part end} end}
 local env={game={GetService=function(_, n) return services[n] end},workspace=workspace,os={clock=function() return now end},task={spawn=function(f,...) f(...) end},require=function(name) return (name == "CurioIssuedEnvelope" or name == "CurioDeletionEnvelope" or name == "CurioLosslessEnvelope" or name == "CurioStoryEnvelope" or name == "CurioRetainedEnvelope" or name == "CurioEarlyCloseEnvelope" or name == "CurioCarryEnvelope" or name == "CurioPendingEnvelope" or name == "CurioInstanceEnvelope" or name == "CurioPersistentEnvelope") and codec or (name == "CurioPendingActions" and PendingActions) or (name == "CurioProgressEnvelope" and Base or (name == "CurioRecoveryProgress" and Recovery or Rules)) end,Instance={new=function(kind)
  if kind == "RemoteFunction" then remote={} return remote end
  return {OnServerEvent={Connect=function(_, f) handler=f end},FireClient=function(_, p, items, own, unknown, mine) messages[p]={items=clone(items),own=own,unknown=unknown,mine=clone(mine)} end}
 end}}
 luau.load(fs.readFile(path),{environment=env})()
 return {join=function(id) local p={UserId=id,DisplayName="P"..id,Character={FindFirstChild=function() return part end,FindFirstChildOfClass=function() return {Health=100} end}} added(p) return p end,leave=function(p) removed(p) end,
  call=function(p,a,v,version) now+=3 return remote.OnServerInvoke(p,a,v,version) end,
  send=function(p,a,version) now+=2 handler(p,a,version) end, messages=messages}
end
local InstanceCodec = luau.load(fs.readFile("src/server/CurioInstanceEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "persistent" end} end}, require=function() return Persistent end}})()
local V5Codec = luau.load(fs.readFile("src/server/CurioPendingEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "instance" end} end}, require=function() return InstanceCodec end}})()
local V6Codec = luau.load(fs.readFile("src/server/CurioCarryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v5" end} end}, require=function() return V5Codec end}})()
local V7Codec = luau.load(fs.readFile("src/server/CurioEarlyCloseEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v6" end} end}, require=function() return V6Codec end}})()
local V8Codec = luau.load(fs.readFile("src/server/CurioRetainedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v7" end} end}, require=function() return V7Codec end}})()
local V9Codec = luau.load(fs.readFile("src/server/CurioStoryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v8" end} end}, require=function() return V8Codec end}})()
local V10Codec = luau.load(fs.readFile("src/server/CurioLosslessEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v9" end} end}, require=function() return V9Codec end}})()
local V11Codec = luau.load(fs.readFile("src/server/CurioDeletionEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v10" end} end}, require=function() return V10Codec end}})()
local Codec = luau.load(fs.readFile("src/server/CurioIssuedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v11" end} end}, require=function() return V11Codec end}})()
local a=server("src/server/CurioInstanceActive.server.luau",Codec)
local r=server("src/server/CurioInstanceRecovery.server.luau",Codec)

local rules = require("../src/shared/CurioRules")
local source = fs.readFile("src/client/CurioInstanceClient.client.luau")
local first = assert(string.find(source, "local offer = 320", 1, true))
local last = assert(string.find(source, "decline.Activated:Connect", first, true))
local snippet = "local state, invoke, displayConfirmed\n" .. string.sub(source, first, last - 1)
local restoreStart = assert(source:find("restoredAction = function(", 1, true))
local restoreEnd = assert(source:find("\nrender = function()", restoreStart, true))
local testedRestoreAction = luau.load(source:sub(restoreStart, restoreEnd - 1) .. "\nreturn restoredAction")()

local function scenario(mode, checks, prelude)
    local now, queue, count = 0, {}, 0
    local initialFocusCount, contentFocusCount, previewFocusCount, messageFocusCount, arrivalCount = 0, 0, 0, 0, 0
    local env = {
        task = { delay = function(delay, fn) table.insert(queue, { at = now + delay, fn = fn }) end },
        figma = {}, speech = { Text = "" }, stage = {}, Vector2 = { zero = 0 }, GuiService = {}, testedRestoreAction = testedRestoreAction,
        setInteractive = function() end, setOpen = function() end, quotaBlocked = function() return false end, quotaReason = function() return "" end,
        updateHeaderNotice = function() end, trialText = function() return "progress" end, os = { clock = function() return now end },
        focusInitial = function() initialFocusCount += 1 end,
        focusContent = function() contentFocusCount += 1 end,
        focusPreview = function() previewFocusCount += 1 end,
        focusMessage = function() messageFocusCount += 1 end,
        initialFocusCalls = function() return initialFocusCount end,
        contentFocusCalls = function() return contentFocusCount end,
        previewFocusCalls = function() return previewFocusCount end,
        messageFocusCalls = function() return messageFocusCount end,
        pending = false, recovering = false, scrollRevision = 0, selectionRevision = 0, viewEpoch = 0,
        arrival = {start = function() arrivalCount += 1 end},
        arrivalCalls = function() return arrivalCount end,
        statusMessage = "", recoveryDetail = "", retainedSpeech = nil,
        Rules = { priceInfo = function(s) return { mark = 20, repair = -20, expected = 350 + (s.disclosed.mark and 20 or 0) - (s.disclosed.repair and 20 or 0) } end, saleSummary = rules.saleSummary },
        feedback = {}, feedbackText = {}, feedbackNumber = 0, feedbackPersistent = false, palette = { teal = 1, gold = 2 },
        calls = function() return count end,
    }
    env.remote = { InvokeServer = function(_, action, value, version)
        count += 1
        return mode(action, count, value, version)
    end }
    env.advance = function(delta)
        local finish = now + delta
        while true do
            local index, earliest
            for i, item in queue do
                if item.at <= finish and (not earliest or item.at < earliest) then index, earliest = i, item.at end
            end
            if not index then break end
            now = earliest
            local item = table.remove(queue, index)
            item.fn()
        end
        now = finish
    end
    if prelude then
        env.help = {FindFirstChild = function() return nil end}
        env.helpPanel = {Visible = false}
        env.helpPanelText = {}
        env.stage.Visible = true
        env.stage.CanvasPosition = {X = 0, Y = 0}
        env.stage.AbsoluteSize = {X = 320, Y = 200}
        env.stage.CanvasSize = {Y = {Offset = 500}}
        env.stage.GetPropertyChangedSignal = function() return {Connect = function() return {Disconnect = function() end} end} end
        env.GuiService.GetPropertyChangedSignal = env.stage.GetPropertyChangedSignal
        env.Vector2.new = function(x, y) return {X = x, Y = y} end
    end
    local program = prelude and ("local state, invoke, displayConfirmed\n" .. prelude .. "\n" .. string.sub(source, first, last - 1)) or snippet
    luau.load(program .. "\nrender = function() end\n" .. checks, { environment = env })()
end

local helpStart = assert(source:find("local helpText\n",1,true))
local helpEnd = assert(source:find("\npreview =",helpStart,true))
local help=source:sub(helpStart,helpEnd-1)
local tests=0
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for _,day in {1,2,3} do
   for k,outcome in {"before","committed","late"} do
    for q,route in {"same","other"} do
    tests+=1
    local id=17000+i*1000+j*100+day*10+k*2+q
    local trade=Rules.newState(true) trade.itemId=item trade.day=day
    records["player_"..id]=assert(Codec.encode(trade,{status="active",day=day,customers=0,sales=0},Rules,nil,Codec.freshLedger()))
    local p=current.join(id)
    local originalToken, serverResult
    local correct=item=="pocketWatch" and "star" or "dot-diamond-dot"
    scenario(function(action,count,value,version)
     if action=="answer" and outcome=="before" then error("synthetic loss before commit") end
     local result=current.call(p,action,value,version)
     if action=="start" then originalToken=result.storyToken end
     if action=="answer" then
      serverResult=result
      if outcome=="late" then coroutine.yield() return result end
      error("synthetic loss after commit")
     end
     return result
    end, [[
     invoke("get") invoke("start")
     assert(state.phase=="inspect" and customerStory and customerStory.token)
     local story=customerStory.text
     stage.CanvasPosition={X=0,Y=123} showHelp()
     assert(helpPanel.Visible and helpPanelText.Text:find(story,1,true) and stage.CanvasPosition.Y==123)
     local request=coroutine.create(function() invoke("answer",{clue="mark",answer=]]..string.format('%q',correct)..[[}) end)
     assert(coroutine.resume(request))
     if ]]..string.format('%q',outcome)..[[ == "late" then advance(15.1) end
     assert(recovering and waitingExpired and not helpPanel.Visible and customerStory==nil and state.phase=="inspect")
     assert(not feedback.Visible and stage.CanvasPosition.Y==123)
     local focus={} GuiService.SelectedObject=focus
     if ]]..string.format('%q',outcome)..[[ == "late" then assert(coroutine.resume(request)) end
     local n=calls() advance(30) invoke("get") invoke("decline")
     assert(calls()==n and not feedback.Visible and GuiService.SelectedObject==focus and stage.CanvasPosition.Y==123)
    ]],help)
    assert(type(originalToken)=="string")
    if outcome~="before" then assert(serverResult and serverResult.ok) end
    current.leave(p)
    local restored=route=="same" and current or (current==a and r or a)
    p=restored.join(id)
    local getResponse, nextToken
    scenario(function(action,count,value,version)
     local result=restored.call(p,action,value,version)
     if count==1 then getResponse=result end
     if action=="start" then nextToken=result.storyToken end
     return result
    end, [[
     assert(stage.CanvasPosition.Y==0 and GuiService.SelectedObject==nil)
     invoke("get")
     assert(state.phase=="inspect" and state.itemId==]]..string.format('%q',item)..[[ and state.day==]]..day..[[)
     assert(state.discovered.mark==]]..tostring(outcome~="before")..[[ and customerStory and not feedback.Visible)
     stage.CanvasPosition={X=0,Y=123} showHelp()
     assert(helpPanel.Visible and stage.CanvasPosition.Y==123)
     assert(helpPanelText.Text:find("손님:",1,true))
     showHelp()
     invoke("answer",{clue="mark",answer=]]..string.format('%q',correct)..[[})
     if ]]..tostring(outcome=="before")..[[ then
      assert(state.discovered.mark and feedback.Visible)
     else
      assert(state.discovered.mark and not feedback.Visible)
     end
     invoke("decline")
     assert(state.phase=="closed")
     invoke("next") assert(state.phase=="waiting")
     invoke("start") assert(state.phase=="inspect" and customerStory)
     assert(state.itemId~=]]..string.format('%q',item)..[[ and customerStory.itemId==state.itemId)
    ]],help)
    assert(getResponse and getResponse.ok and getResponse.storyPersisted and getResponse.storyToken==originalToken, "same trade keeps its stored token")
    assert(type(nextToken)=="string" and nextToken~=originalToken, "new trade token must differ")
    restored.leave(p)
    end
   end
  end
 end
end

for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for k,phase in {"negotiate","counter"} do
   for l,outcome in {"before","committed","late"} do
    for q,route in {"same","other"} do
     tests+=1
     local id=22000+i*1000+j*100+k*10+l*2+q
     local trade=Rules.newState(true) trade.itemId=item trade.day=3
     records["player_"..id]=assert(Codec.encode(trade,{status="active",day=3,customers=0,sales=0},Rules,nil,Codec.freshLedger()))
     local p=current.join(id)
     local originalToken, mutation= nil, phase=="counter" and "counterReject" or "offer"
     local startValue=phase=="counter" and "yes" or "no"
     scenario(function(action,count,value,version)
      if action==mutation and outcome=="before" then error("synthetic precommit loss") end
      local result=current.call(p,action,value,version)
      if action=="start" then originalToken=result.storyToken end
      if action==mutation then
       assert(result.ok)
       if outcome=="late" then coroutine.yield() return result end
       error("synthetic committed loss")
      end
      return result
     end, [[
      invoke("get") invoke("start") invoke("negotiate")
      if ]]..string.format('%q',startValue)..[[=="yes" then invoke("offer",320) end
      assert(state.phase==]]..string.format('%q',phase)..[[ and customerStory)
      local story=customerStory.text
      stage.CanvasPosition={X=0,Y=123} showHelp()
      assert(helpPanel.Visible and helpPanelText.Text:find(story,1,true))
      local request=coroutine.create(function() invoke(]]..string.format('%q',mutation)..[[,]]..(phase=="counter" and "nil" or "100")..[[) end)
      assert(coroutine.resume(request))
      if ]]..string.format('%q',outcome)..[[=="late" then advance(15.1) end
      assert(recovering and waitingExpired and not helpPanel.Visible and customerStory==nil)
      local sentinel={} GuiService.SelectedObject=sentinel
      if ]]..string.format('%q',outcome)..[[=="late" then assert(coroutine.resume(request)) end
      local n=calls() advance(30) invoke("get") invoke("decline")
      assert(calls()==n and stage.CanvasPosition.Y==123 and GuiService.SelectedObject==sentinel)
     ]],help)
     assert(type(originalToken)=="string")
     current.leave(p)
     local restored=route=="same" and current or (current==a and r or a)
     p=restored.join(id) local savedResponse, nextToken
     local expected=phase=="counter" and outcome=="before" and "counter" or "negotiate"
     scenario(function(action,count,value,version)
      local result=restored.call(p,action,value,version)
      if count==1 then savedResponse=result end
      if action=="start" then nextToken=result.storyToken end
      return result
     end, [[
      assert(stage.CanvasPosition.Y==0 and GuiService.SelectedObject==nil)
      invoke("get") assert(state.phase==]]..string.format('%q',expected)..[[ and customerStory)
      showHelp() assert(helpPanel.Visible and helpPanelText.Text:find(customerStory.text,1,true))
      showHelp()
      invoke("decline") assert(state.phase=="closed")
      invoke("next") assert(state.phase=="waiting")
      invoke("start") assert(state.phase=="inspect" and customerStory)
     ]],help)
     assert(savedResponse.ok and savedResponse.storyPersisted and savedResponse.storyToken==originalToken)
     assert(type(nextToken)=="string" and nextToken~=originalToken)
     restored.leave(p)
    end
   end
  end
 end
end
-- Legacy v8 has no durable identity: it must not manufacture a story on reconnect.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for k,phase in {"inspect","waiting","closed","night","sell"} do
   local id=26000+i*100+j*10+k
   local state=Rules.newState(phase=="waiting") state.itemId=item
   if phase=="closed" then assert(Rules.apply(state,"decline")) end
   if phase=="night" or phase=="sell" then
    assert(Rules.apply(state,"negotiate")) assert(Rules.apply(state,"offer",350))
    if phase=="sell" then assert(Rules.apply(state,"observe")) assert(Rules.apply(state,"store")) end
   end
   records["player_"..id]=assert(V8Codec.encode(state,{status="active",day=1,customers=0,sales=0},Rules,nil,V8Codec.freshLedger()))
   local p=current.join(id) local saved
   scenario(function(action,count,value,version)
    local result=current.call(p,action,value,version) if count==1 then saved=result end return result
   end, [[
    invoke("get") assert(state.phase==]]..string.format('%q',phase)..[[ and customerStory==nil and not feedback.Visible)
    showHelp()
    if state.phase=="inspect" then assert(helpPanel.Visible and not helpPanelText.Text:find("손님:",1,true))
    else assert(not helpPanel.Visible) end
   ]],help)
   assert(saved.ok and not saved.storyPersisted and saved.storyToken==nil)
   current.leave(p)
  end
 end
end
print("Linked real client/server: "..tests.." cases passed; confirmed same trade retains its story across sessions")
