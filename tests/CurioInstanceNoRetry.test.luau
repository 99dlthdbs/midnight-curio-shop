-- Exercise the actual client request logic with deterministic RemoteFunction and timer doubles.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rules = require("../src/shared/CurioRules")
local process = require("@lune/process")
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
        updateHeaderNotice = function() end, os = { clock = function() return now end },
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
    env.remote = { InvokeServer = function(_, action)
        count += 1
        return mode(action, count)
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


local snapshot={phase="sell",itemId="musicBox",money=650,version=7,displayed=3,discovered={mark=false,repair=false}}
for _,action in {"pendingDisplay","sell","carryDay"} do
 for _,failure in {"lost","malformed","conflict","unknown"} do
  scenario(function(request,count)
   if count==1 then return {ok=true,state=snapshot} end
   if failure=="lost" then error("lost response") end
   if failure=="malformed" then return nil end
   if failure=="conflict" then return {ok=false,message="마지막 확인 상태예요. 저장 데이터가 바뀌었어요. 다시 접속해 확인해 주세요."} end
   return {ok=false,message="마지막 확인 상태예요. 방금 거래의 저장 결과는 알 수 없어요. 다시 접속해 확인해 주세요."}
  end, [[
    invoke("get")
    local before=state
    invoke(]]..string.format("%q",action)..[[, "chosen")
    assert(recovering and waitingExpired and state==before and state.money==650 and state.version==7)
    assert(string.find(recoveryDetail,"마지막 확인 상태",1,true) and string.find(recoveryDetail,"다시 접속",1,true))
    local count=calls()
    advance(30)
    invoke("get") invoke("sell","general")
    assert(calls()==count and state==before, "no automatic read, write or manual retry before reconnect")
  ]])
 end
end
-- Ordinary confirmed responses continue without recovery.
scenario(function(action,count)
 if count==1 then return {ok=true,state=snapshot} end
 return {ok=true,state={phase="closed",result="display",displayed=4,version=8}}
end, [[
 invoke("get") invoke("display")
 assert(not recovering and not waitingExpired and state.version==8 and state.displayed==4)
]])
-- The unrelated initial read may still recover from a transient busy response.
scenario(function(action,count)
 if count==1 then return {ok=false,message="잠시 후 다시 시도하세요."} end
 return {ok=true,state=snapshot}
end, [[
 invoke("get") assert(recovering and calls()==1)
 advance(3) assert(not recovering and state.version==7 and calls()==2)
]])
-- Ordinary validation rejection returns the unchanged confirmed state without a reconnect lock.
scenario(function(action,count)
 if count==1 then return {ok=true,state=snapshot} end
 return {ok=false,state=snapshot,message="지금은 할 수 없어요."}
end, [[
 invoke("get") invoke("sell","general")
 assert(not recovering and not waitingExpired and state.version==7)
]])
print("Instance recovery: 12 lost/malformed/conflict/unknown cases, no retries and confirmed response passed")
