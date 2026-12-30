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

local helpStart = assert(source:find("local helpText\n", 1, true))
local helpEnd = assert(source:find("\npreview =", helpStart, true))
for _,item in {"musicBox","pocketWatch"} do
 for _,day in {1,2,3} do
  for _,failure in {"lost","conflict","unknown","late"} do
   local waiting={phase="waiting",itemId=item,day=day,version=10,discovered={mark=false,repair=false},disclosed={mark=false,repair=false}}
   local inspect={phase="inspect",itemId=item,day=day,version=11,discovered={mark=false,repair=false},disclosed={mark=false,repair=false}}
   local confirmedTrial={status="active",day=day,customers=1,sales=1}
   scenario(function(action,count)
    if count==1 then return {ok=true,state=waiting,trial=confirmedTrial} end
    if action=="start" then return {ok=true,state=inspect,trial=confirmedTrial,pending={{id="confirmed"}},storyToken="session",message="살펴보세요."} end
    if failure=="lost" then error("lost response") end
    if failure=="late" then coroutine.yield() return {ok=true,state={phase="closed",itemId=item,day=day,version=12,discovered={mark=true,repair=false}}} end
    return {ok=false,trial={status="complete",day=3,customers=3,completedTotal=9},pending={{id="unconfirmed"}},message="마지막 확인 상태예요. 방금 거래 결과는 알 수 없어요. 다시 접속해 확인해 주세요."}
   end, [[
    invoke("get") invoke("start")
    assert(customerStory and trial.day==]]..day..[[ and trial.customers==1)
    local story=customerStory.text
    stage.CanvasPosition={X=0,Y=123}
    showHelp() assert(helpPanel.Visible and helpPanelText.Text:find(story,1,true) and stage.CanvasPosition.Y==123)
    selectedClue="mark"
    local request=coroutine.create(function() invoke("answer",{clue="mark",answer="star"}) end)
    assert(coroutine.resume(request))
    if ]]..string.format('%q',failure)..[[=="late" then advance(15.1) end
    assert(recovering and waitingExpired and not helpPanel.Visible and customerStory==nil)
    assert(trial and trial.day==]]..day..[[ and trial.customers==1, "preserve last confirmed trial")
    assert(figma.pendingRecords[1].id=="confirmed", "ignore unpaired pending records")
    assert(state.version==11 and not state.discovered.mark and stage.CanvasPosition.Y==123)
    assert(not feedback.Visible and not speech.Text:find(story,1,true))
    local sentinel={} GuiService.SelectedObject=sentinel
    if ]]..string.format('%q',failure)..[[=="late" then assert(coroutine.resume(request)) end
    local n=calls() advance(30) invoke("get") invoke("answer",{clue="mark",answer="star"})
    assert(calls()==n and state.version==11 and not state.discovered.mark and GuiService.SelectedObject==sentinel)
    assert(not feedback.Visible and not helpPanel.Visible and stage.CanvasPosition.Y==123)
   ]],source:sub(helpStart,helpEnd-1))
  end
 end
end
-- A fresh client session reads whichever server snapshot was committed; no old story is reused.
for _,item in {"musicBox","pocketWatch"} do
 for _,day in {1,2,3} do
  for _,committed in {false,true} do
   local last={phase="inspect",itemId=item,day=day,version=11,discovered={mark=false,repair=false},disclosed={mark=false,repair=false}}
   local saved=table.clone(last) saved.version=committed and 12 or 11 saved.discovered={mark=committed,repair=false}
   scenario(function(action,count)
    if count==1 then return {ok=true,state=last,trial={status="active",day=day,customers=1,sales=1}} end
    error("unknown mutation result")
   end, [[
    invoke("get") invoke("answer",{clue="mark",answer="star"})
    assert(recovering and waitingExpired and state.version==11 and not state.discovered.mark)
    local n=calls() advance(30) invoke("get") assert(calls()==n)
   ]])
   scenario(function(action)
    return {ok=true,state=saved,trial={status="active",day=day,customers=1,sales=1},storyToken="new-session"}
   end, [[
    invoke("get")
    assert(not recovering and state.version==]]..(committed and '12' or '11')..[[ and state.discovered.mark==]]..tostring(committed)..[[)
    assert(trial.day==]]..day..[[ and customerStory==nil and not feedback.Visible)
   ]])
  end
 end
end
-- A previously confirmed watch reaction must disappear, not replay, after uncertainty.
local before={phase="inspect",itemId="pocketWatch",day=3,version=11,discovered={mark=false,repair=false},disclosed={mark=false,repair=false}}
local after={phase="inspect",itemId="pocketWatch",day=3,version=12,discovered={mark=true,repair=false},disclosed={mark=false,repair=false}}
scenario(function(action,count)
 if count==1 then return {ok=true,state=before,trial={status="active",day=3,customers=1,sales=1}} end
 if count==2 then return {ok=true,state=after,trial={status="active",day=3,customers=1,sales=1},message="발견!"} end
 error("lost next response")
end, [[
 invoke("get") stage.Visible=true
 invoke("answer",{clue="mark",answer="star"})
 assert(feedback.Visible and feedbackText.Text:find("별 표시 발견",1,true))
 invoke("disclose","mark")
 assert(recovering and waitingExpired and not feedback.Visible and state.version==12)
 local n=calls() advance(30) invoke("get")
 assert(calls()==n and not feedback.Visible and state.version==12 and trial.day==3)
]])

-- The confirmed three-day result stays visible as the last snapshot if restart is uncertain.
for _,item in {"musicBox","pocketWatch"} do
 local complete=rules.newState() complete.itemId=item complete.phase="closed" complete.money=0
 scenario(function(action,count)
  if action=="get" then return {ok=true,state=complete,trial={status="complete",day=3,customers=2,sales=2,completedTotal=8}} end
  return {ok=false,message="마지막 확인 상태예요. 방금 거래 결과는 알 수 없어요. 다시 접속해 확인해 주세요."}
 end, [[
  trialText=function() return "3일 끝" end
  invoke("get") assert(trial.completedTotal==8 and speech.Text:find("완료 손님 8명",1,true))
  invoke("restart") assert(recovering and waitingExpired and trial.completedTotal==8 and state.phase=="closed")
  local n=calls() advance(30) invoke("get") invoke("restart")
  assert(calls()==n and trial.completedTotal==8 and state.phase=="closed")
 ]])
end
print("Instance recovery: 12 lost/malformed/conflict/unknown cases, no retries and confirmed response passed")
-- A selected display disappears locally only after a confirmed deletion snapshot.
for _,outcome in {"success","lost","unknown"} do
 scenario(function(action,count)
  if count==1 then return {ok=true,state=snapshot,deleted={}} end
  if outcome=="lost" then error("synthetic lost response") end
  if outcome=="unknown" then return {ok=false,message="마지막 확인 상태예요. 방금 거래 결과는 알 수 없어요. 다시 접속해 확인해 주세요."} end
  local nextState=table.clone(snapshot) nextState.version=8
  return {ok=true,state=nextState,message="선택한 전시 기록을 영구 삭제했어요."}
 end, [[
  invoke("get") figma.deleteRecords={{id="chosen"},{id="other"}} figma.deleteProposal={id="chosen"}
  invoke("deleteConfirm",{id="chosen",nonce="nonce",requestId="request"})
  if ]]..string.format('%q',outcome)..[[=="success" then
   assert(not recovering and #figma.deleteRecords==1 and figma.deleteRecords[1].id=="other")
   assert(#figma.deletedRecords==1 and figma.deletedRecords[1].id=="chosen")
  else
   assert(recovering and waitingExpired and #figma.deleteRecords==2 and #figma.deletedRecords==0)
   local n=calls() advance(30) invoke("get") assert(calls()==n)
  end
 ]])
end
print("Deletion UI state: removal only after confirmed snapshot, uncertain response stops")
