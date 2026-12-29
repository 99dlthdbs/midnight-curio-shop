-- Exercise the actual client request logic with deterministic RemoteFunction and timer doubles.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rules = require("../src/shared/CurioRules")
local process = require("@lune/process")
local source = fs.readFile(process.args[1] or "src/client/CurioClient.client.luau")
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

local waitingState = {phase = "waiting", itemId = "musicBox", discovered = {mark = false, repair = false}}
local inspectState = {phase = "inspect", itemId = "musicBox", discovered = {mark = false, repair = false}}

-- Both required instructions precede the story after a confirmed start.
for _, item in {"musicBox", "pocketWatch"} do
    local waiting = rules.newState(true)
    waiting.itemId = item
    local started = rules.newState(true)
    started.itemId = item
    local ok, message = rules.apply(started, "start")
    assert(ok)
    scenario(function(action)
        if action == "get" then return {ok = true, state = waiting} end
        return {ok = true, state = started, message = message}
    end, [[
        invoke("get")
        invoke("start")
        local item = ]] .. string.format("%q", item) .. [[
        local instruction = item == "musicBox" and "손님의 오르골을 살펴보세요." or "손님의 오래된 회중시계를 살펴보세요."
        local disclosure = "찾은 단서를 손님에게 알려주면 원하는 가격이 달라질 수 있어요."
        local story = item == "musicBox" and "이 오르골 소리를 들으며 잠들곤 했어요." or "소중한 약속이 떠올라요."
        assert(speech.Text == instruction .. "\n" .. disclosure .. "\n" .. story)
    ]])
end

-- Customer stories are transient client text tied to a confirmed start snapshot.
for _, item in {"musicBox", "pocketWatch", "legacy", "unknown"} do
    local id = item == "legacy" and nil or item
    if item == "legacy" then id = nil end
    local waiting = {phase = "waiting", itemId = id, discovered = {mark = false, repair = false}}
    local inspect = {phase = "inspect", itemId = id, discovered = {mark = false, repair = false}}
    scenario(function(action)
        return {ok = true, state = action == "get" and waiting or inspect, message = "손님의 물건을 살펴보세요."}
    end, [[
        invoke("get")
        invoke("start")
        local item = ]] .. string.format("%q", item) .. [[
        local music = "이 오르골 소리를 들으며 잠들곤 했어요."
        local watch = "소중한 약속이 떠올라요."
        assert((string.find(speech.Text, music, 1, true) ~= nil) == (item == "musicBox" or item == "legacy"))
        assert((string.find(speech.Text, watch, 1, true) ~= nil) == (item == "pocketWatch"))
        assert(string.find(speech.Text, "손님의 물건을 살펴보세요.", 1, true))
        assert(string.find(speech.Text, "찾은 단서를 손님에게 알려주면", 1, true))
    ]])
end

-- The customer line survives local clue selection and confirmed answers, but not recovery or a different transaction.
for _, item in {"musicBox", "pocketWatch"} do
    local waiting = {phase = "waiting", itemId = item, day = 4, version = 1, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    local inspect = {phase = "inspect", itemId = item, day = 4, version = 2, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    local other = {phase = "inspect", itemId = item == "musicBox" and "pocketWatch" or "musicBox", day = 4, version = 4, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    scenario(function(action, count)
        if count == 1 then return {ok = true, state = waiting} end
        if count == 2 then return {ok = true, state = inspect, message = "물건을 살펴보세요."} end
        if count == 3 then
            local answered = table.clone(inspect) answered.version = 3
            return {ok = true, state = answered, message = "다시 살펴봐요."}
        end
        return {ok = true, state = other, message = "새 물건"}
    end, [[
        invoke("get") invoke("start")
        local story = customerStory.text
        assert(story and customerStory.itemId == ]] .. string.format("%q", item) .. [[)
        selectedClue = "mark" -- local tool selection sends no request
        assert(calls() == 2 and customerStory.text == story)
        invoke("answer", {clue = "mark", answer = "star"})
        assert(calls() == 3 and customerStory.text == story and not speech.Text:find(story, 1, true))
        invoke("answer", {clue = "mark", answer = "star"})
        assert(customerStory == nil)
    ]])
end

scenario(function(action, count)
    if count == 1 then return {ok = true, state = waitingState, message = "기다려요."} end
    if count == 2 then return {ok = true, state = inspectState, message = "살펴보세요."} end
    if count == 3 then error("response lost") end
    return {ok = true, state = inspectState, message = "살펴보세요."}
end, [[
    invoke("get")
    invoke("start")
    assert(string.find(speech.Text, "잠들곤 했어요.", 1, true))
    invoke("answer", {clue = "mark", answer = "diamond"})
    assert(recovering and customerStory == nil and not string.find(speech.Text, "잠들곤 했어요.", 1, true))
    advance(2)
    assert(not recovering and not string.find(speech.Text, "잠들곤 했어요.", 1, true))
]])

for _, outcome in {"rejected", "lost", "late"} do
    scenario(function(action, count)
        if count == 1 then return {ok = true, state = waitingState, message = "기다려요."} end
        if count == 2 and outcome == "rejected" then return {ok = false, state = waitingState, message = "가까이 가세요."} end
        if count == 2 and outcome == "lost" then error("start response lost") end
        if count == 2 and outcome == "late" then coroutine.yield() end
        return {ok = true, state = inspectState, message = "살펴보세요."}
    end, [[
        invoke("get")
        local outcome = ]] .. string.format("%q", outcome) .. [[
        if outcome == "late" then
            local request = coroutine.create(function() invoke("start") end)
            assert(coroutine.resume(request) and pending)
            invoke("start")
            assert(calls() == 2)
            advance(15)
            assert(coroutine.resume(request))
        else
            invoke("start")
            if outcome == "lost" then advance(2) end
        end
        assert(not string.find(speech.Text, "잠들곤 했어요.", 1, true))
        assert(not string.find(speech.Text, "소중한 약속이 떠올라요.", 1, true))
    ]])
end

scenario(function() return {ok = true, state = inspectState, message = "살펴보세요."} end, [[
    invoke("get")
    assert(not string.find(speech.Text, "잠들곤 했어요.", 1, true))
]])

for _, action in {"get", "answer", "decline"} do
    scenario(function(request, count)
        if count == 1 then return {ok = true, state = waitingState, message = "기다려요."} end
        if count == 2 then return {ok = true, state = inspectState, message = "살펴보세요."} end
        if request == "answer" then return {ok = false, state = inspectState, message = "다시 살펴봐요."} end
        if request == "decline" then return {ok = true, state = {phase = "closed", result = "declined"}, message = "거절했어요."} end
        return {ok = true, state = inspectState, message = "살펴보세요."}
    end, [[
        invoke("get")
        invoke("start")
        assert(string.find(speech.Text, "잠들곤 했어요.", 1, true))
        local action = ]] .. string.format("%q", action) .. [[
        invoke(action, action == "answer" and {clue = "mark", answer = "diamond"} or nil)
        assert(not string.find(speech.Text, "잠들곤 했어요.", 1, true))
        if action == "answer" then assert(statusMessage == "다시 살펴봐요.") end
        if action == "decline" then assert(speech.Text == "거절했어요.") end
    ]])
end

scenario(function(action, count)
    if action == "get" then return {ok = true, state = waitingState, message = "기다려요."} end
    if action == "start" then
        return {ok = true, state = count == 2 and inspectState or {phase = "inspect", itemId = "pocketWatch", discovered = {mark = false, repair = false}}, message = "살펴보세요."}
    end
    if action == "decline" then return {ok = true, state = {phase = "closed", itemId = "musicBox", result = "declined"}, message = "거절했어요."} end
    if action == "next" then
        coroutine.yield()
        return {ok = true, state = {phase = "waiting", itemId = "pocketWatch", discovered = {mark = false, repair = false}}, message = "새 손님이 기다려요."}
    end
end, [[
    invoke("get")
    invoke("start")
    invoke("decline")
    local nextRequest = coroutine.create(function() invoke("next") end)
    assert(coroutine.resume(nextRequest) and pending)
    assert(state.itemId == "musicBox" and not string.find(speech.Text, "소중한 약속이 떠올라요.", 1, true))
    assert(coroutine.resume(nextRequest))
    assert(state.itemId == "pocketWatch" and not string.find(speech.Text, "소중한 약속이 떠올라요.", 1, true))
    invoke("start")
    assert(string.find(speech.Text, "소중한 약속이 떠올라요.", 1, true))
    assert(not string.find(speech.Text, "잠들곤 했어요.", 1, true))
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = inspectState} end
    if action ~= "get" then error("response lost") end
    return {ok = true, state = inspectState}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "diamond"})
    assert(recovering)
    recoveryNotice = {IsDescendantOf = function() return false end}
    close = {Visible = true, Active = true, Selectable = true}
    GuiService.SelectedObject = recoveryNotice
    local transfers = 0
    keyboardEntry = {transfer = function(_, from, to) assert(from == recoveryNotice and to == close) transfers += 1 end}
    advance(2)
    assert(not recovering and GuiService.SelectedObject == close and transfers == 1)
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = inspectState} end
    coroutine.yield()
    return {ok = true, state = inspectState}
end, [[
    invoke("get")
    stage.Visible = true
    local request = coroutine.create(function() invoke("answer", {clue = "mark", answer = "diamond"}) end)
    assert(coroutine.resume(request) and pending)
    advance(15)
    assert(recovering and waitingExpired)
    recoveryNotice = {IsDescendantOf = function() return false end}
    close = {Visible = true, Active = true, Selectable = true}
    GuiService.SelectedObject = recoveryNotice
    local transfers = 0
    keyboardEntry = {transfer = function() transfers += 1 end}
    assert(coroutine.resume(request))
    assert(GuiService.SelectedObject == recoveryNotice and transfers == 0, "late responses must not steal safe recovery focus")
]])
for _, change in {"none", "moved", "moved-back", "scroll", "reopen", "phase", "item", "day", "clue", "resolved", "disabled", "reject", "lost", "timeout"} do
    scenario(function(action, count)
        if count == 1 then return {ok = true, state = {phase = "inspect", itemId = "musicBox", day = 1, discovered = {mark = false, repair = false}}} end
        coroutine.yield()
        if change == "lost" then error("response lost") end
        return {ok = change ~= "reject", state = {phase = change == "phase" and "negotiate" or "inspect", itemId = change == "item" and "pocketWatch" or "musicBox", day = change == "day" and 2 or 1, discovered = {mark = change == "resolved", repair = false}, disclosed = {mark = false, repair = false}, money = 1000}, message = "다시 살펴봐요."}
    end, [[
        invoke("get")
        stage.Visible = true
        selectedClue = "mark"
        local changed = ]] .. string.format("%q", change) .. [[
        local listener, connected
        local original = {Name = "Answer2", Active = true, Selectable = true, IsDescendantOf = function() return true end, GetAttribute = function() return "mark" end}
        local replacement = {Name = "Answer2", Active = true, Selectable = changed ~= "disabled", GetAttribute = function() return false end}
        actions = {FindFirstChild = function(_, name) return name == "Answer2" and replacement or nil end}
        close = {}
        GuiService = {SelectedObject = original, GuiNavigationEnabled = true, MenuIsOpen = false, GetPropertyChangedSignal = function()
            return {Connect = function(_, fn) listener = fn connected = true return {Disconnect = function() connected = false end} end}
        end}
        local transfers = 0
        preview = {Visible = true, Active = true, Selectable = true, Parent = stage}
        windowFocused = true
        UserInputService = {GetFocusedTextBox = function() return nil end}
        keyboardEntry = {transfer = function(_, from, to) assert(from == close and to == (changed == "resolved" and preview or replacement)) transfers += 1 end}
        restoredAction = testedRestoreAction
        render = function() end
        setInteractive = function() if pending then GuiService.SelectedObject = close end end
        if changed == "resolved" then focusPreview = function() scrollRevision += 1 end end
        local request = coroutine.create(function() invoke("answer", {clue = "mark", answer = "diamond"}) end)
        assert(coroutine.resume(request) and pending and GuiService.SelectedObject == close and connected)
        if changed == "moved" or changed == "moved-back" then
            GuiService.SelectedObject = {} listener()
            if changed == "moved-back" then GuiService.SelectedObject = close listener() end
        elseif changed == "scroll" then scrollRevision += 1
        elseif changed == "reopen" then
            stage.Visible = false viewEpoch += 1 stage.Visible = true viewEpoch += 1 GuiService.SelectedObject = close
        elseif changed == "clue" then selectedClue = "repair"
        elseif changed == "timeout" then advance(15) assert(not connected) end
        assert(coroutine.resume(request))
        assert(not connected)
        if changed == "none" then assert(GuiService.SelectedObject == replacement and transfers == 1)
        elseif changed == "resolved" then assert(GuiService.SelectedObject == preview and transfers == 1, "confirmed answer restores the preview even after automatic scrolling")
        else assert(GuiService.SelectedObject ~= replacement and transfers == 0) end
    ]])
end
-- Confirmed answers restore the app-owned target only while the request context survives.
for _, item in {"musicBox", "pocketWatch"} do
    for _, clue in {"mark", "repair"} do
        for _, change in {"none", "autoscroll", "moved", "moved-back", "scroll", "reopen", "item", "day", "phase", "reject", "lost", "timeout", "menu", "textbox", "nav", "window", "window-back", "disabled", "unparented"} do
            scenario(function(action, count)
                if count == 1 then return {ok = true, state = {phase = "inspect", itemId = item, day = 1, discovered = {mark = false, repair = false}}} end
                coroutine.yield()
                if change == "lost" then error("response lost") end
                local found = {mark = false, repair = false}
                found[clue] = change ~= "reject"
                return {ok = change ~= "reject", state = {phase = change == "phase" and "closed" or "inspect",
                    itemId = change == "item" and (item == "musicBox" and "pocketWatch" or "musicBox") or item,
                    day = change == "day" and 2 or 1, discovered = found}}
            end, [[
                invoke("get")
                stage.Visible = true
                selectedClue = ]] .. string.format("%q", clue) .. [[
                local change = ]] .. string.format("%q", change) .. [[
                local listener, connected
                local original = {Name = "Answer2", Active = true, Selectable = true,
                    IsDescendantOf = function() return true end, GetAttribute = function() return selectedClue end}
                local external = {}
                actions = {FindFirstChild = function() return nil end}
                close = {}
                preview = {Visible = true, Active = true, Selectable = true, Parent = stage}
                GuiService = {SelectedObject = original, GuiNavigationEnabled = true, MenuIsOpen = false,
                    GetPropertyChangedSignal = function() return {Connect = function(_, fn)
                        listener = fn connected = true return {Disconnect = function() connected = false end}
                    end} end}
                local textFocus
                UserInputService = {GetFocusedTextBox = function() return textFocus end}
                windowFocused = true windowFocusRevision = 0
                local transfers = 0
                keyboardEntry = {transfer = function(_, from, to) assert(from == close and to == preview) transfers += 1 end}
                render = function() end
                setInteractive = function() if pending then GuiService.SelectedObject = close end end
                if change == "autoscroll" then focusPreview = function() scrollRevision += 1 end end
                local request = coroutine.create(function() invoke("answer", {clue = selectedClue}) end)
                assert(coroutine.resume(request) and pending and GuiService.SelectedObject == close and connected)
                if change == "moved" or change == "moved-back" then
                    GuiService.SelectedObject = external listener()
                    if change == "moved-back" then GuiService.SelectedObject = close listener() end
                elseif change == "scroll" then scrollRevision += 1
                elseif change == "reopen" then viewEpoch += 1
                elseif change == "menu" then GuiService.MenuIsOpen = true
                elseif change == "textbox" then textFocus = external
                elseif change == "nav" then GuiService.GuiNavigationEnabled = false
                elseif change == "window" then windowFocused = false
                elseif change == "window-back" then windowFocusRevision += 1
                elseif change == "disabled" then preview.Selectable = false
                elseif change == "unparented" then preview.Parent = nil
                elseif change == "timeout" then advance(15) end
                assert(coroutine.resume(request))
                if change == "none" or change == "autoscroll" then
                    assert(GuiService.SelectedObject == preview and transfers == 1, "confirmed answer returns to preview")
                else
                    assert(GuiService.SelectedObject ~= preview and transfers == 0, "a changed context must not be taken over")
                end
            ]])
        end
    end
end
scenario(function(action, count)
    return {ok = true, state = {phase = "inspect", itemId = "musicBox", day = 1,
        discovered = {mark = count > 1, repair = false}}}
end, [[
    invoke("get")
    stage.Visible = true
    selectedClue = "mark"
    gui = {}
    local external = {IsDescendantOf = function() return false end}
    GuiService.SelectedObject = external
    invoke("answer", {clue = "mark"})
    assert(GuiService.SelectedObject == external and previewFocusCalls() == 0,
        "an existing external selection must not be displaced or auto-scrolled")
]])
scenario(function(action)
    return {ok = true, state = action == "start" and inspectState or waitingState}
end, [[
    invoke("get")
    assert(arrivalCalls() == 1)
    invoke("get")
    assert(arrivalCalls() == 1)
    invoke("start")
    invoke("get")
    assert(arrivalCalls() == 1)
]])
scenario(function() return {ok = true, state = inspectState} end, [[
    invoke("get")
    assert(arrivalCalls() == 0)
]])
for _, result in {"general", "collector", "display", "declined"} do
    scenario(function(action, count)
        if count == 1 then return {ok = true, state = {phase = "closed", result = result, discovered = {mark = false, repair = false}}} end
        return {ok = true, state = waitingState}
    end, [[
        invoke("get")
        assert(arrivalCalls() == 0)
        invoke("next")
        assert(arrivalCalls() == 1)
        invoke("get")
        assert(arrivalCalls() == 1)
    ]])
end
scenario(function(action, count)
    if count == 1 then return {ok = true, state = {phase = "closed", result = "declined", discovered = {mark = false, repair = false}}} end
    if action == "next" then error("lost response") end
    return {ok = true, state = waitingState}
end, [[
    invoke("get")
    invoke("next")
    assert(recovering and arrivalCalls() == 0)
    advance(2)
    assert(not recovering and state.phase == "waiting" and arrivalCalls() == 1)
    invoke("get")
    assert(arrivalCalls() == 1)
]])
local busy = { ok = false, message = "잠시 후 다시 시도하세요." }
local ready = { ok = true, state = { phase = "inspect" } }
local sold = { phase = "closed", result = "collector", purchasePrice = 350, salePrice = 500 }
scenario(function(action, count)
    if count == 1 then return {ok = true, state = {phase = "sell"}, message = "팔거나 전시해요."} end
    if count == 2 then error("response lost") end
    return {ok = true, state = sold, message = "오르골을 팔았어요!"}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("sell", "collector")
    assert(recovering and not string.find(speech.Text, "번 돈", 1, true))
    advance(2)
    assert(not recovering and speech.Text == "오르골을 팔았어요!\n산 가격: 350코인\n판 가격: 500코인\n번 돈: 150코인")
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = {phase = "sell"}, message = "팔거나 전시해요."} end
    return {ok = false, message = "저장 결과를 확인할 수 없어요. 다시 접속해 확인해 주세요."}
end, [[
    invoke("get")
    invoke("sell", "collector")
    assert(recovering and state.phase == "sell" and not string.find(speech.Text, "번 돈", 1, true))
]])
scenario(function() return busy end, [[
    invoke("get")
    advance(14.9)
    assert(not waitingExpired and recovering)
    advance(0.2)
    assert(waitingExpired and recovering and not pending)
    assert(string.find(speech.Text, "진행을 불러오는", 1, true))
    local count = calls()
    advance(20)
    invoke("get")
    assert(calls() == count)
]])
scenario(function() coroutine.yield() return ready end, [[
    local request = coroutine.create(function() invoke("get") end)
    assert(coroutine.resume(request))
    advance(15.1)
    assert(waitingExpired and not pending)
    local message = speech.Text
    assert(coroutine.resume(request))
    assert(speech.Text == message and state == nil and recovering)
]])
for _, failureMode in { "busy", "error" } do
    scenario(function(action, count)
        if count == 1 then return ready end
        if action ~= "get" or failureMode == "error" then error("network") end
        return busy
    end, [[
        invoke("get")
        invoke("offer", 320)
        advance(14.9)
        assert(recovering and not waitingExpired)
        advance(0.2)
        assert(waitingExpired and recovering and not pending)
        assert(string.find(recoveryDetail, "거래 결과를 확인할 수 없어요", 1, true))
        local count = calls()
        advance(20)
        invoke("get")
        assert(calls() == count)
    ]])
end
local longMessage = string.rep("손님이 바라는 가격을 살펴보세요. ", 24)
local negotiating = { phase = "negotiate", disclosed = {mark = false, repair = false}, version = 3 }
for _, clue in { "mark", "repair" } do
    for _, committed in { false, true } do
        for _, changed in { "none", "scroll", "focus" } do
            scenario(function(action, count)
                if count == 1 then return {ok = true, state = {phase = "inspect", discovered = {mark = false, repair = false}}, message = "살펴보세요."} end
                if count == 2 then error("response lost") end
                local discovered = {mark = false, repair = false}
                discovered[clue] = committed
                return {ok = true, state = {phase = "inspect", discovered = discovered}, message = "살펴보세요."}
            end, [[
                invoke("get")
                stage.Visible = true
                selectedClue = "]] .. clue .. [["
                invoke("answer", {clue = "]] .. clue .. [["})
            ]] .. (changed == "scroll" and "scrollRevision += 1\n" or changed == "focus" and "selectionRevision += 1\n" or "") .. [[
                advance(2)
                assert(state.discovered["]] .. clue .. [["] == ]] .. tostring(committed) .. [[)
                assert(selectedClue == ]] .. (committed and "nil" or ('"' .. clue .. '"')) .. [[)
                assert(previewFocusCalls() == ]] .. (committed and changed == "none" and "1" or "0") .. [[)
                assert(not feedback.Visible)
            ]])
        end
    end
end
for _, priceCase in { false, true } do
    for _, scrolled in { false, true } do
        scenario(function(action, count)
            if count == 1 then
                return priceCase and {ok = true, state = {phase = "counter", counter = 333, money = 1000, disclosed = {mark = false, repair = false}}, message = "역제안"}
                    or {ok = true, state = {phase = "night", observed = false}, message = "오르골을 열어보세요."}
            end
            if count == 2 then error("network") end
            return priceCase and {ok = true, state = {phase = "counter", counter = 352, money = 1000, disclosed = {mark = true, repair = false}}, message = "손님의 오르골을 살펴보세요."}
                or {ok = true, state = {phase = "night", observed = true}, message = "오르골을 진열장에 넣어보세요."}
        end, [[
            invoke("get")
            stage.Visible = true
            invoke("observe")
        ]] .. (scrolled and "scrollRevision += 1\n" or "") .. [[
            advance(2)
            assert(messageFocusCalls() == ]] .. (scrolled and "0" or "1") .. [[)
        ]])
    end
end
scenario(function(action, count)
    if count == 1 then return {ok = true, state = {phase = "night", observed = false}, message = "350코인에 산 오르골을 열어보세요."} end
    if count == 2 then error("network") end
    return {ok = true, state = {phase = "night", observed = true}, message = "350코인에 산 오르골을 진열장에 넣어보세요."}
end, [[
    invoke("get")
    invoke("observe")
    advance(2)
    assert(speech.Text == "350코인에 산 오르골을 진열장에 넣어보세요.")
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = negotiating, message = "가격을 살펴보세요."} end
    return {ok = false, state = {phase = "counter", counter = 333, money = 1000, disclosed = {mark = false, repair = false}}, message = "상태가 변경되어 화면을 새로 고쳤습니다."}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("offer", 320)
    assert(messageFocusCalls() == 1)
    assert(string.find(speech.Text, "상태가 변경되어", 1, true))
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = negotiating, message = "가격을 살펴보세요."} end
    coroutine.yield()
    return {ok = false, state = {phase = "counter", counter = 333, money = 1000, disclosed = {mark = false, repair = false}}, message = "상태가 변경되어 화면을 새로 고쳤습니다."}
end, [[
    invoke("get")
    stage.Visible = true
    local request = coroutine.create(function() invoke("offer", 320) end)
    assert(coroutine.resume(request))
    scrollRevision += 1
    assert(coroutine.resume(request))
    assert(messageFocusCalls() == 0)
]])
scenario(function(action)
    if action == "get" then return {ok = true, state = {phase = "counter", counter = 333, money = 320, disclosed = {mark = false, repair = false}}, message = "손님의 오르골을 살펴보세요."} end
    return {ok = false, state = {phase = "counter", counter = 333, money = 320, disclosed = {mark = false, repair = false}}, message = "가진 돈이 부족해요."}
end, [[
    invoke("get")
    assert(string.find(speech.Text, "역제안 333코인 · 잔액 부족", 1, true))
    invoke("counterAccept")
    assert(statusMessage == "가진 돈이 부족해요.")
    assert(string.find(speech.Text, "잔액 부족", 1, true))
]])
scenario(function()
    return {ok = true, state = negotiating, message = "손님의 오르골을 살펴보세요."}
end, [[
    invoke("get")
    assert(string.find(speech.Text, "제안가에 살 수 있어요", 1, true))
    assert(string.find(speech.Text, "희망 350", 1, true))
    assert(not string.find(speech.Text, "오르골을 살펴보세요", 1, true))
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = negotiating, message = "손님은 350코인을 원해요."} end
    if count == 2 then return {ok = false, state = {phase = "counter", counter = 333, money = 1000, disclosed = {mark = false, repair = false}}, message = "상태가 변경되어 화면을 새로 고쳤습니다."} end
    if count == 3 then error("network") end
    return {ok = true, state = {phase = "counter", counter = 352, money = 1000, disclosed = {mark = true, repair = false}}, message = "손님의 오르골을 살펴보세요."}
end, [[
    invoke("get")
    invoke("offer", 320)
    assert(string.find(speech.Text, "상태가 변경되어", 1, true))
    assert(string.find(speech.Text, "역제안 333코인", 1, true))
    invoke("counterAccept")
    advance(2)
    assert(not recovering and string.find(speech.Text, "희망 370", 1, true))
    assert(string.find(speech.Text, "역제안 352코인", 1, true))
    assert(not string.find(speech.Text, "333코인", 1, true))
]])
scenario(function(action)
    if action == "get" then return {ok = true, state = {phase = "inspect"}, message = "살펴보세요."} end
    if action == "negotiate" then return {ok = true, state = negotiating, message = "손님은 350코인을 원해요."} end
    if action == "offer" then return {ok = true, state = {phase = "counter", counter = 333, money = 1000, disclosed = {mark = false, repair = false}}, message = "손님이 333코인은 어떠냐고 물어봐요."} end
    if action == "counterAccept" then return {ok = true, state = {phase = "night"}, message = "333코인에 오르골을 샀어요!"} end
end, [[
    invoke("get")
    assert(string.find(speech.Text, "찾은 단서를 손님에게 알려주면", 1, true))
    invoke("negotiate")
    assert(string.find(speech.Text, "희망 350", 1, true))
    assert(string.find(speech.Text, "제안가에 살 수 있어요", 1, true))
    invoke("offer", 320)
    assert(string.find(speech.Text, "역제안 333코인", 1, true))
    invoke("counterAccept")
    assert(speech.Text == "333코인에 오르골을 샀어요!")
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = negotiating, message = longMessage} end
    if count == 2 then coroutine.yield() return nil end -- delayed malformed response
    return {ok = true, state = negotiating, message = longMessage}
end, [[
    invoke("get")
    local original = speech.Text
    stage.Visible = true
    stage.CanvasPosition = 225
    local request = coroutine.create(function() invoke("offer", 320) end)
    assert(coroutine.resume(request))
    assert(pending and speech.Text == original and stage.CanvasPosition == 225)
    advance(6)
    assert(coroutine.resume(request))
    assert(recovering and speech.Text == original and stage.CanvasPosition == 225)
    advance(2)
    assert(not recovering and speech.Text == original and stage.CanvasPosition == 225)
    assert(statusMessage == "진행을 확인했어요.")
    assert(messageFocusCalls() == 0)
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = negotiating, message = longMessage} end
    coroutine.yield()
    return {ok = true, state = negotiating, message = "다시 제안해 봐요."}
end, [[
    invoke("get")
    local original = speech.Text
    stage.Visible = true
    stage.CanvasPosition = 225
    local request = coroutine.create(function() invoke("offer", 1) end)
    assert(coroutine.resume(request))
    stage.CanvasPosition = 180
    scrollRevision += 1
    assert(coroutine.resume(request))
    assert(speech.Text == original and statusMessage == "다시 제안해 봐요.")
    assert(stage.CanvasPosition == 180 and messageFocusCalls() == 0)
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = negotiating, message = longMessage} end
    coroutine.yield()
    return {ok = false, state = negotiating, message = "가진 돈이 부족해요."}
end, [[
    invoke("get")
    local original = speech.Text
    stage.Visible = true
    local request = coroutine.create(function() invoke("offer", 1000000) end)
    assert(coroutine.resume(request))
    stage.Visible = false
    viewEpoch += 1 -- close the panel while waiting
    stage.Visible = true
    viewEpoch += 1 -- reopen it before the reply
    assert(coroutine.resume(request))
    assert(speech.Text == original and statusMessage == "가진 돈이 부족해요.")
    assert(messageFocusCalls() == 0 and contentFocusCalls() == 0)
]])
scenario(function(action, count)
    if count == 2 then error("network") end
    return ready
end, [[
    invoke("get")
    invoke("offer", 320)
    advance(3)
    assert(not recovering and not waitingExpired)
    advance(20)
    assert(not recovering and not waitingExpired)
]])
scenario(function(action, count)
    if count == 2 then coroutine.yield() end
    return ready
end, [[
    invoke("get")
    stage.CanvasPosition = 150
    local request = coroutine.create(function() invoke("disclose", "mark") end)
    assert(coroutine.resume(request))
    assert(stage.CanvasPosition == 150)
    stage.CanvasPosition = 220 -- the player scrolls while the request is pending
    assert(coroutine.resume(request))
    assert(stage.CanvasPosition == 220)
    assert(messageFocusCalls() == 0)
]])
scenario(function(action, count)
    if count == 1 then return ready end
    coroutine.yield()
    return {ok = true, state = {phase = "negotiate", disclosed = {mark = false, repair = false}}}
end, [[
    invoke("get")
    stage.Visible = true
    stage.CanvasPosition = 244
    local request = coroutine.create(function() invoke("negotiate") end)
    assert(coroutine.resume(request))
    stage.CanvasPosition = 136 -- the player scrolls during the pending request
    scrollRevision += 1
    assert(coroutine.resume(request))
    assert(messageFocusCalls() == 0)
]])
scenario(function(action, count)
    if count == 1 then return ready end
    return {ok = true, state = {phase = "negotiate", disclosed = {mark = false, repair = false}}}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("negotiate")
    assert(messageFocusCalls() == 1)
]])
for _, scrolled in { false, true } do
    scenario(function() coroutine.yield() return ready end, [[
        local request = coroutine.create(function() invoke("get") end)
        assert(coroutine.resume(request))
        stage.Visible = true
        viewEpoch = 1 -- the player opens the panel while the initial request is pending
        initialScrollRevision = scrollRevision
    ]] .. (scrolled and 'scrollRevision += 1\n' or '') .. [[
        assert(coroutine.resume(request))
        assert(initialFocusCalls() == ]] .. (scrolled and '0' or '1') .. [[)
    ]])
end
for _, scrolled in { false, true } do
    scenario(function(action, count)
        if count == 1 then return {ok = true, state = {phase = "inspect", discovered = {mark = false}}} end
        coroutine.yield()
        return {ok = true, state = {phase = "inspect", discovered = {mark = true}}}
    end, [[
        invoke("get")
        stage.Visible = true
        selectedClue = "mark"
        local request = coroutine.create(function() invoke("answer", {clue = "mark"}) end)
        assert(coroutine.resume(request))
    ]] .. (scrolled and 'scrollRevision += 1\n' or '') .. [[
        assert(coroutine.resume(request))
        assert(previewFocusCalls() == ]] .. (scrolled and '0' or '1') .. [[)
    ]])
end
-- A late confirmed answer must not move a newly chosen focus or reading position.
for _, item in {"musicBox", "pocketWatch"} do
    for _, clue in {"mark", "repair"} do
        for _, changed in {"none", "scroll", "focus"} do
            scenario(function(action, count)
                if count == 1 then return {ok = true, state = {phase = "inspect", itemId = item, discovered = {mark = false, repair = false}}} end
                coroutine.yield()
                local found = {mark = false, repair = false}
                found[clue] = true
                return {ok = true, state = {phase = "inspect", itemId = item, discovered = found}}
            end, [[
                invoke("get")
                stage.Visible = true
                selectedClue = "]] .. clue .. [["
                local request = coroutine.create(function() invoke("answer", {clue = "]] .. clue .. [["}) end)
                assert(coroutine.resume(request))
            ]] .. (changed == "scroll" and 'scrollRevision += 1\n' or changed == "focus" and 'selectionRevision += 1\ndeferredResize = {view = viewEpoch, revision = scrollRevision}\n' or '') .. [[
                assert(coroutine.resume(request))
                assert(state.discovered["]] .. clue .. [["] and selectedClue == nil)
                assert(previewFocusCalls() == ]] .. (changed == "none" and '1' or '0') .. [[)
                assert(contentFocusCalls() == 0, "a deferred resize must not override a new focus")
            ]])
        end
    end
end
-- Only a successful server snapshot may make the display count definite.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = {phase = "sell", displayed = 0}} end
    if count == 2 then error("response lost after display") end
    if count == 3 then return {ok = true, state = {phase = "closed", result = "display", displayed = 1}} end
    if count == 4 then return {ok = true, state = {phase = "waiting", displayed = 1}} end
    return {ok = false, state = {phase = "waiting", displayed = 1}, message = "실패"}
end, [[
    invoke("get")
    assert(displayConfirmed and state.displayed == 0)
    invoke("display")
    assert(recovering)
    advance(2)
    assert(displayConfirmed and not recovering and state.displayed == 1)
    invoke("next")
    assert(displayConfirmed and state.displayed == 1)
    invoke("start")
    assert(not displayConfirmed)
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = {phase = "sell", displayed = 0}} end
    coroutine.yield()
    return {ok = true, state = {phase = "closed", result = "display", displayed = 1}}
end, [[
    invoke("get")
    local request = coroutine.create(function() invoke("display") end)
    assert(coroutine.resume(request))
    advance(15.1)
    assert(recovering and waitingExpired)
    assert(coroutine.resume(request))
    assert(state.displayed == 0 and recovering)
]])

-- Exercise the actual display rendering decision with local instance doubles.
local displayStart = assert(string.find(source, "local function displayCount()", 1, true))
local displayEnd = assert(string.find(source, "\nlocal displayRefreshQueued =", displayStart, true))
local displayCode = string.sub(source, displayStart, displayEnd - 1)
local displayEnv = {
    displayLabel = {Font = "font"}, displayBillboard = {}, displayModel = {}, displayFolder = {}, purse = {}, stage = {Visible = false},
    UDim2 = {fromOffset = function(x, y) return {x = x, y = y} end},
    Vector2 = {new = function(x, y) return {X = x, Y = y} end},
    TextService = {GetTextSize = function(_, text) return {X = string.find(text, "1000000000", 1, true) and 152 or 79} end},
}
luau.load(displayCode .. [[
    pending, recovering, displayConfirmed = false, false, false
    updateDisplay()
    assert(displayLabel.Text == "전시 기록 확인 안 됨" and displayModel.Parent == nil and displayBillboard.Enabled)
    assert(displayBillboard.Size.y == 36)
    state = {money = 900, displayed = 0}
    displayConfirmed = true
    updateDisplay()
    assert(displayLabel.Text == "기록된 전시 수: 0" and displayModel.Parent == nil)
    assert(displayBillboard.Size.y == 36 and purse.Text == "내 돈 900  ·  기록된 전시 수: 0  ·  감정 100점")
    state.displayed = 1
    updateDisplay()
    assert(displayLabel.Text == "전시 수: 1 · 예시품" and displayModel.Parent == displayFolder and not displayBillboard.Enabled)
    assert(displayBillboard.Size.x == 100 and displayBillboard.Size.y == 24 and purse.Text == "내 돈 900  ·  기록된 전시 수: 1  ·  감정 100점")
    state.displayed = 2
    updateDisplay()
    assert(displayLabel.Text == "전시 수: 2 · 예시품" and displayModel.Parent == displayFolder)
    state.displayed = 1000000000
    updateDisplay()
    assert(displayLabel.Text == "전시 수: 1000000000 · 예시품" and displayModel.Parent == displayFolder)
    assert(displayBillboard.Size.x == 160 and displayBillboard.Size.y == 24)
    pending = true
    updateDisplay()
    assert(displayLabel.Text == "전시 기록 확인 안 됨" and displayModel.Parent == nil and displayBillboard.Enabled)
    assert(displayBillboard.Size.y == 36)
    pending, recovering = false, true
    updateDisplay()
    assert(displayLabel.Text == "전시 기록 확인 안 됨" and displayModel.Parent == nil)
    recovering, displayConfirmed = false, false
    updateDisplay()
    assert(displayLabel.Text == "전시 기록 확인 안 됨" and displayModel.Parent == nil)
    displayConfirmed, state.displayed = true, nil
    state.phase, state.result = "closed", "display"
    updateDisplay()
    assert(displayLabel.Text == "전시 기록 확인 안 됨" and displayModel.Parent == nil)
    -- The world label must not project into trade controls, regardless of item,
    -- customer, viewport, count, or the current pending/recovery state.
    for _, item in {"musicBox", "pocketWatch"} do
      for _, width in {565, 677, 1081} do
       for _, customer in {1, 2} do
        for _, phase in {"inspect", "negotiate", "counter"} do
         for _, count in {-1, 0, 1, 1000000000} do
          for _, status in {"ready", "pending", "recovering"} do
            local recorded = count
            if count == -1 then recorded = nil end
            state = {money = 900, itemId = item, day = customer, phase = phase, displayed = recorded}
            local uncertain = status ~= "ready"
            pending, recovering, displayConfirmed = status == "pending", status == "recovering", true
            stage.Visible = true
            updateDisplay()
            assert(not displayBillboard.Enabled, "appraisal must hide the world label")
            assert((displayModel.Parent == displayFolder) == (not uncertain and count > 0))
            if uncertain or count == -1 then assert(displayLabel.Text == "전시 기록 확인 안 됨" and purse.Text:find("전시 기록 확인 안 됨", 1, true))
            elseif count == 0 then assert(displayLabel.Text == "기록된 전시 수: 0" and purse.Text:find("기록된 전시 수: 0", 1, true))
            else assert(displayLabel.Text == "전시 수: " .. count .. " · 예시품" and purse.Text:find("기록된 전시 수: " .. count, 1, true)) end
            stage.Visible = false
            updateDisplay()
            assert(displayBillboard.Enabled == (uncertain or count <= 0), "shop visibility must be restored")
            assert((displayModel.Parent == displayFolder) == (not uncertain and count > 0))
            assert(width >= 565)
          end
         end
        end
       end
      end
    end
]], { environment = displayEnv })()

local interactiveStart = assert(string.find(source, "setInteractive = function()", 1, true))
local interactiveEnd = assert(string.find(source, "\nlocal offer = 320", interactiveStart, true))
local unavailable = {IsA = function() return true end, GetAttribute = function(_, name) return name == "Unavailable" end}
local available = {IsA = function() return true end, GetAttribute = function() return false end}
local interactiveEnv = {
    pending = false, recovering = false, intro = {}, preview = {}, stage = {}, start = {}, close = {}, GuiService = {},
    arrival = {isActive = function() return false end},
    gui = {GetDescendants = function() return {unavailable, available} end},
    updateHeaderNotice = function() end, updateDisplay = function() end,
}
luau.load(string.sub(source, interactiveStart, interactiveEnd - 1) .. "\nsetInteractive()", {environment = interactiveEnv})()
assert(not unavailable.Active and not unavailable.Selectable and unavailable.TextTransparency == 0.45)
assert(available.Active and available.Selectable)
local selectedClose = {}
local selectedButton = {IsA = function() return true end, GetAttribute = function() return false end, IsDescendantOf = function() return true end}
local selectionService = {SelectedObject = selectedButton}
local busySelectionEnv = {
    pending = true, recovering = false, intro = {}, preview = {}, stage = {Visible = true}, start = {}, close = selectedClose,
    GuiService = selectionService, arrival = {isActive = function() return false end},
    gui = {GetDescendants = function() return {selectedButton} end},
    stopDrag = function() end, updateHeaderNotice = function() end, updateDisplay = function() end,
}
luau.load(string.sub(source, interactiveStart, interactiveEnd - 1) .. "\nsetInteractive()", {environment = busySelectionEnv})()
assert(not selectedButton.Active and not selectedButton.Selectable and selectionService.SelectedObject == selectedClose)
local safeClose = {Visible = true, IsA = function() return true end, GetAttribute = function() return false end}
local recoveryChoice = {Visible = true, IsA = function() return true end, GetAttribute = function() return false end, IsDescendantOf = function() return true end}
local recoveredService = {SelectedObject = recoveryChoice}
local transferCount = 0
local recoveredEnv = {
    pending = false, recovering = false, intro = {}, preview = {}, stage = {Visible = true}, start = {}, close = safeClose, recoveryNotice = recoveryChoice,
    GuiService = recoveredService, arrival = {isActive = function() return false end},
    gui = {GetDescendants = function() return {safeClose, recoveryChoice} end},
    keyboardEntry = {transfer = function(_, from, to) assert(from == recoveryChoice and to == safeClose) transferCount += 1 end},
    updateHeaderNotice = function() recoveryChoice.Visible = false end, updateDisplay = function() end,
}
luau.load(string.sub(source, interactiveStart, interactiveEnd - 1) .. "\nsetInteractive()", {environment = recoveredEnv})()
assert(not recoveryChoice.Visible and recoveredService.SelectedObject == safeClose and transferCount == 1)
local helpChoice = {Visible = true, IsA = function() return true end, GetAttribute = function() return false end, IsDescendantOf = function() return true end}
local helpService = {SelectedObject = helpChoice}
local helpTransfers = 0
local helpSelectionEnv = {
    pending = false, recovering = false, intro = {}, preview = {}, stage = {Visible = true}, start = {}, close = safeClose, help = helpChoice,
    GuiService = helpService, arrival = {isActive = function() return false end},
    gui = {GetDescendants = function() return {safeClose, helpChoice} end},
    keyboardEntry = {transfer = function(_, from, to) assert(from == helpChoice and to == safeClose) helpTransfers += 1 end},
    updateHeaderNotice = function() helpChoice.Visible = false end, updateDisplay = function() end,
}
luau.load(string.sub(source, interactiveStart, interactiveEnd - 1) .. "\nsetInteractive()", {environment = helpSelectionEnv})()
assert(helpService.SelectedObject == safeClose and helpTransfers == 1)
assert(string.find(source, 'accept:SetAttribute("Unavailable", state.money < state.counter or quotaBlocked())', 1, true))
local activeArrival = true
local startButton = {IsA = function(_, name) return name == "TextButton" end, GetAttribute = function() return false end}
local arrivalEnv = {
    pending = false, recovering = false, state = {phase = "waiting"}, arrivalMessage = "도착 인사", GuiService = {},
    recoveryDetail = "연결 복구", intro = {}, preview = {}, stage = {Visible = false}, start = startButton, close = {},
    inspectPrompt = {}, gui = {GetDescendants = function() return {startButton} end},
    arrival = {isActive = function() return activeArrival end, finish = function() activeArrival = false end},
    stopDrag = function() end, updateHeaderNotice = function() end, updateDisplay = function() end,
}
luau.load(string.sub(source, interactiveStart, interactiveEnd - 1) .. [[
    setInteractive()
    assert(start.Text == "바로 도착" and intro.Text == "손님이 들어오고 있어요." and not inspectPrompt.Enabled)
    pending = true
    setInteractive()
    assert(start.Text == "물건 살펴보기" and intro.Text == "처리하고 있어요. 잠시 기다려 주세요." and not inspectPrompt.Enabled)
    assert(not start.Active and not start.Selectable)
    pending, recovering = false, true
    setInteractive()
    assert(intro.Text == "연결 복구" and not inspectPrompt.Enabled)
    assert(not start.Active and not start.Selectable)
    recovering = false
    setInteractive()
    assert(intro.Text == "도착 인사" and inspectPrompt.Enabled and start.Active and start.Selectable)
]], {environment = arrivalEnv})()
local noticeStart = assert(string.find(source, "updateHeaderNotice = function()", 1, true))
local noticeEnd = assert(string.find(source, "local purse =", noticeStart, true))
local noticeCode = string.sub(source, noticeStart, noticeEnd - 1)
local noticeEnv = {
    stage = { Visible = true, CanvasSize = { Y = { Offset = 600 } }, AbsoluteSize = { Y = 260 } },
    recovering = false, pending = false, statusMessage = "", recoveryNotice = {}, help = {FindFirstChild = function() return nil end}, scrollHint = {Position = {X = {Scale = 0.5, Offset = 48}}, Size = {X = {Scale = 1, Offset = -124}, Y = {Offset = 42}}}, scrollHintLimit = {MaxSize = {X = 10000}}, scrollHintText = {}, feedback = {Size = {X = {Offset = -124}, Y = {Offset = 42}}}, keyboardGuide = {}, GuiService = {GuiNavigationEnabled = true},
    UDim2 = {new = function(xs, x, ys, y) return {X = {Scale = xs, Offset = x}, Y = {Scale = ys, Offset = y}} end},
    Vector2 = {zero = 0, new = function(x, y) return {X = x, Y = y} end},
    UserInputService = {GetLastInputType = function() return "Keyboard" end},
    isGamepadInput = function(input) return input == "Gamepad1" end,
    Rules = rules,
}
luau.load(noticeCode .. [[
    updateHeaderNotice()
    assert(scrollHint.Visible and not recoveryNotice.Visible)
    state = {phase = "inspect"}
    updateHeaderNotice()
    assert(scrollHintText.Text == "이거 봐 주실래요?" and help.Visible)
    -- The short greeting leaves the confirmed story accessible in information.
    for _, story in {"이 오르골 소리를 들으며 잠들곤 했어요.", "소중한 약속이 떠올라요."} do
        customerStory = {text = story}
        updateHeaderNotice()
        assert(scrollHint.Visible and scrollHintText.Text == "이거 봐 주실래요?")
        statusMessage = "다시 살펴봐요."
        updateHeaderNotice()
        assert(scrollHintText.Text == statusMessage)
        pending = true updateHeaderNotice()
        assert(not scrollHintText.Text:find(story, 1, true))
        pending = false statusMessage = ""
    end
    customerStory = nil
    updateHeaderNotice()
    assert(scrollHintLimit.MaxSize.X == 360 and scrollHint.Position.X.Offset == 21)
    for _, width in {320, 360, 772, 1200} do
        local center = width * scrollHint.Position.X.Scale + scrollHint.Position.X.Offset
        local bubbleWidth = math.min(scrollHintLimit.MaxSize.X, width * scrollHint.Size.X.Scale + scrollHint.Size.X.Offset)
        assert(center - bubbleWidth / 2 >= 102 and center + bubbleWidth / 2 <= width - 58)
        assert(bubbleWidth <= 360)
    end
    assert(feedback.Size.X.Offset == -178 and scrollHint.Size.X.Offset == -178)
    assert(110 + 320 + feedback.Size.X.Offset <= 320 - 58, "discovery feedback must not overlap help")
    assert(not keyboardGuide.Visible)
    preview = {} GuiService.SelectedObject = preview
    updateHeaderNotice()
    assert(keyboardGuide.Visible and keyboardGuide.Text == "Enter: 돌리기")
    rotationMode = {isActive = function() return true end}
    updateHeaderNotice()
    assert(keyboardGuide.Text == "IJKL · Esc")
    UserInputService.GetLastInputType = function() return "Touch" end
    updateHeaderNotice()
    assert(not keyboardGuide.Visible, "touch does not show PC key guidance")
    UserInputService.GetLastInputType = function() return "Gamepad1" end
    updateHeaderNotice()
    assert(keyboardGuide.Text == "A/B: 끝내기")
    rotationMode = nil
    updateHeaderNotice()
    assert(keyboardGuide.Text == "A: 돌리기")
    preview = nil GuiService.SelectedObject = nil
    UserInputService.GetLastInputType = function() return "Keyboard" end
    GuiService.GuiNavigationEnabled = false
    updateHeaderNotice()
    assert(not keyboardGuide.Visible)
    GuiService.GuiNavigationEnabled = true
    pending = true
    feedback.Visible = true
    updateHeaderNotice()
    assert(not feedback.Visible and scrollHint.Visible and string.find(scrollHintText.Text, "처리하고 있어요", 1, true))
    assert(not help.Visible and feedback.Size.X.Offset == -124)
    assert(not keyboardGuide.Visible)
    GuiService.GuiNavigationEnabled = false
    updateHeaderNotice()
    assert(not keyboardGuide.Visible and string.find(scrollHintText.Text, "처리하고 있어요", 1, true))
    GuiService.GuiNavigationEnabled = true
    pending = false
    statusMessage = "다시 제안해 봐요."
    updateHeaderNotice()
    assert(scrollHint.Visible and scrollHintText.Text == statusMessage and scrollHint.CanvasPosition == 0)
    scrollHint.CanvasPosition = 20
    updateHeaderNotice()
    assert(scrollHint.CanvasPosition == 20)
    statusMessage = "진행을 확인했어요."
    updateHeaderNotice()
    assert(scrollHintText.Text == statusMessage and scrollHint.CanvasPosition == 0)
    feedback.Visible = true
    updateHeaderNotice()
    assert(feedback.Visible and not scrollHint.Visible and not keyboardGuide.Visible)
    assert(scrollHintLimit.MaxSize.X == 10000, "status messages must not be width limited")
    -- A short stage can show the disclosure row with the tip above the viewport.
    -- The fixed price help remains available even while discovery feedback is shown.
    stage.AbsoluteSize.Y = 96
    stage.CanvasPosition = {Y = 482}
    state.discovered = {mark = true, repair = true}
    updateHeaderNotice()
    assert(help.Visible and feedback.Visible and feedback.Size.X.Offset == -178)
    assert(stage.CanvasPosition.Y == 482, "the price help must not move a user scroll")
    state.disclosed = {mark = false, repair = false}
    helpReading = true
    updateHeaderNotice()
    assert(not keyboardGuide.Visible, "the side panel must not add a wide price banner")
    assert(stage.CanvasPosition.Y == 482, "the fixed price guidance must not change the scroll")
    local helpSelection = {IsDescendantOf = function() return false end}
    GuiService.SelectedObject = helpSelection
    stage.AbsoluteSize.Y = 140
    updateHeaderNotice()
    assert(GuiService.SelectedObject == helpSelection and not keyboardGuide.Visible)
    assert(stage.CanvasPosition.Y == 482, "resizing with help open must preserve the reading position")
    pending = true
    updateHeaderNotice()
    assert(keyboardGuide.Text ~= "공개: 표시 +20, 자국 -20코인", "pending guidance takes priority")
    pending = false
    helpReading = false
    GuiService.SelectedObject = nil
    feedback.Visible = true
    updateHeaderNotice()
    GuiService.GuiNavigationEnabled = false
    updateHeaderNotice()
    assert(feedback.Visible and not keyboardGuide.Visible)
    recovering = true
    feedback.Visible = true
    updateHeaderNotice()
    assert(not feedback.Visible and recoveryNotice.Visible and not scrollHint.Visible)
    assert(not keyboardGuide.Visible)
    GuiService.GuiNavigationEnabled = true
    updateHeaderNotice()
    assert(not keyboardGuide.Visible)
    stage.Visible = false
    updateHeaderNotice()
    assert(not recoveryNotice.Visible and not scrollHint.Visible and not keyboardGuide.Visible)
]], {environment = noticeEnv})()
local clickStart = assert(string.find(source, "recoveryNotice.Activated:Connect(function()", 1, true))
local clickEnd = assert(string.find(source, "\npreview =", clickStart, true))
local clickCode = string.sub(source, clickStart, clickEnd - 1)
local clickHandler
local clickEnv = {
    recovering = true, recoveryDetail = "다시 접속해 주세요.", speech = {Text = "기존 안내"},
    stage = {Visible = true, CanvasPosition = 225}, Vector2 = {zero = 0},
    recoveryNotice = {Activated = {Connect = function(_, fn) clickHandler = fn end}},
}
clickEnv.focusMessage = function() clickEnv.stage.CanvasPosition = 270 end
local setClickRecovering = luau.load(clickCode .. "\nreturn function(value) recovering = value end", {environment = clickEnv})()
assert(clickEnv.speech.Text == "기존 안내" and clickEnv.stage.CanvasPosition == 225)
clickHandler()
assert(clickEnv.speech.Text == "다시 접속해 주세요." and clickEnv.stage.CanvasPosition == 270)
setClickRecovering(false)
clickEnv.stage.CanvasPosition = 100
clickHandler()
assert(clickEnv.stage.CanvasPosition == 100)
do
    local recoveryEnd = assert(source:find("\nlocal helpText", clickStart, true))
    local handler, setReading
    local notice = {Activated = {Connect = function(_, fn) handler = fn end}}
    local pane = {Visible = false, Selectable = true, CanvasPosition = {Y = 80}}
    local stage = {Visible = true, CanvasPosition = {Y = 250}}
    local selected = {SelectedObject = notice}
    local transfers = 0
    local env = {recoveryNotice = notice, recovering = true, recoveryDetail = "연결을 확인해 주세요.",
        speech = {Text = "기존 사연"}, stage = stage, figma = {mode = true}, helpPanel = pane, helpPanelText = {},
        GuiService = selected, Vector2 = {zero = {X = 0, Y = 0}},
        keyboardEntry = {transfer = function(_, from, to) assert(from == notice and to == pane) transfers += 1 end},
        dismissHelp = function() if setReading then setReading(false) end pane.Visible = false end,
        reflow = function() end, updateHeaderNotice = function() end}
    local reading
    reading, setReading = luau.load(source:sub(clickStart, recoveryEnd - 1) .. [[
        return function() return helpReading end, function(value) helpReading = value end
    ]], {environment = env})()
    handler()
    assert(pane.Visible and reading() and env.helpPanelText.Text:find(env.recoveryDetail, 1, true)
        and env.helpPanelText.Text:find("아래로 밀어 더 보기", 1, true))
    assert(stage.CanvasPosition.Y == 250 and selected.SelectedObject == pane and transfers == 1)
    handler()
    assert(not pane.Visible and not reading() and stage.CanvasPosition.Y == 250, "recovery detail toggles without moving the scene")
end

-- Trade recovery details remain available even while stale price text is hidden.
for _, phase in {"negotiate", "counter"} do
    local recoveryEnd = assert(source:find("\nlocal helpText", clickStart, true))
    local handler, setReading
    local notice = {Activated = {Connect = function(_, fn) handler = fn end}}
    local pane = {Visible = false, Selectable = true}
    local stage = {Visible = true, CanvasPosition = {Y = 17}}
    local selected = {SelectedObject = notice}
    local env = {state = {phase = phase}, recoveryNotice = notice, recovering = true,
        recoveryDetail = "응답이 늦어요. 다시 접속해 주세요.", speech = {Visible = false}, stage = stage,
        figma = {mode = false}, helpPanel = pane, helpPanelText = {}, GuiService = selected,
        Vector2 = {zero = {X = 0, Y = 0}}, keyboardEntry = {transfer = function(_, from, to) assert(from == notice and to == pane) end},
        dismissHelp = function() if setReading then setReading(false) end pane.Visible = false end,
        reflow = function() end, updateHeaderNotice = function() end}
    local reading
    reading, setReading = luau.load(source:sub(clickStart, recoveryEnd - 1) .. [[
        return function() return helpReading end, function(value) helpReading = value end
    ]], {environment = env})()
    handler()
    assert(pane.Visible and reading() and env.helpPanelText.Text:find(env.recoveryDetail, 1, true))
    assert(selected.SelectedObject == pane and stage.CanvasPosition.Y == 17 and not env.speech.Visible)
    handler()
    assert(not pane.Visible and not reading())
end

local helpStart = assert(source:find("local helpText\n", 1, true))
local helpEnd = assert(source:find("\npreview =", helpStart, true))
-- Integration: closing help precedes transient story removal and recovery capture.
for _, item in {"musicBox", "pocketWatch"} do
    local waiting = {phase = "waiting", itemId = item, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    local inspect = {phase = "inspect", itemId = item, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    scenario(function(action, count)
        if count == 1 then return {ok = true, state = waiting} end
        if action == "start" then return {ok = true, state = inspect, message = "물건을 살펴보세요."} end
        if action == "get" then return {ok = true, state = inspect} end
        error("response lost")
    end, [[
        invoke("get")
        invoke("start")
        local story = ]] .. string.format("%q", item == "musicBox" and "이 오르골 소리를 들으며 잠들곤 했어요." or "소중한 약속이 떠올라요.") .. [[
        assert(speech.Text:find(story, 1, true))
        stage.CanvasPosition = {X = 0, Y = 123}
        showHelp()
        assert(helpPanel.Visible and speech.Text:find(story, 1, true))
        assert(helpPanelText.Text:find(story, 1, true), "help retains a readable story path")
        assert(stage.CanvasPosition.Y == 123)
        invoke("answer", {clue = "mark", answer = "star"})
        assert(recovering and not helpPanel.Visible)
        assert(retainedSpeech and not retainedSpeech:find(story, 1, true))
        assert(not retainedSpeech:find("표시 공개 +20코인", 1, true))
        local previousCalls = calls()
        invoke("answer", {clue = "mark", answer = "star"})
        assert(calls() == previousCalls)
        advance(2)
        assert(not recovering and not helpPanel.Visible and not speech.Text:find(story, 1, true))
        assert(speech.Text:find("물건을 살펴보세요.", 1, true))
    ]], source:sub(helpStart, helpEnd - 1))
end
-- A lost answer never restores a story merely because item, day and revision resemble the old customer.
for _, item in {"musicBox", "pocketWatch"} do
    local waiting = {phase = "waiting", itemId = item, day = 3, version = 10, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    local inspect = {phase = "inspect", itemId = item, day = 3, version = 11, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    local recovered = {phase = "inspect", itemId = item, day = 3, version = 12, discovered = {mark = true, repair = false}, disclosed = {mark = false, repair = false}}
    scenario(function(action, count)
        if count == 1 then return {ok = true, state = waiting} end
        if action == "start" then return {ok = true, state = inspect, message = "살펴보세요."} end
        if action == "answer" then error("lost response after server commit") end
        return {ok = true, state = recovered}
    end, [[
        invoke("get") invoke("start")
        local story = customerStory.text
        selectedClue = "mark"
        invoke("answer", {clue = "mark", answer = "star"})
        assert(recovering and customerStory == nil and not retainedSpeech:find(story, 1, true))
        showHelp() assert(not helpPanel.Visible)
        advance(2)
        assert(not recovering and state.version == 12 and customerStory == nil)
        showHelp() assert(helpPanel.Visible and not helpPanelText.Text:find(story, 1, true))
    ]], source:sub(helpStart, helpEnd - 1))
end

-- Even the same item and day do not establish that a rejected or discontinuous response belongs to the same customer.
for _, item in {"musicBox", "pocketWatch"} do
    for _, mode in {"conflict", "jump", "missing", "day"} do
        local waiting = {phase = "waiting", itemId = item, day = 3, version = 10, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
        local inspect = {phase = "inspect", itemId = item, day = 3, version = 11, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
        local changed = table.clone(inspect)
        changed.version = mode == "conflict" and 12 or mode == "jump" and 15 or mode == "day" and 12 or nil
        if mode == "day" then changed.day = 4 end
        scenario(function(action, count)
            if count == 1 then return {ok = true, state = waiting} end
            if count == 2 then return {ok = true, state = inspect, message = "살펴보세요."} end
            return {ok = mode ~= "conflict", state = changed, message = "상태가 바뀌었어요."}
        end, [[
            invoke("get") invoke("start") assert(customerStory)
            invoke("answer", {clue = "mark", answer = "star"})
            assert(customerStory == nil, "uncertain continuity must fail closed")
        ]])
    end
end

-- A response arriving after the deadline cannot resurrect an earlier story.
for _, item in {"musicBox", "pocketWatch"} do
    local waiting = {phase = "waiting", itemId = item, day = 3, version = 10, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    local inspect = {phase = "inspect", itemId = item, day = 3, version = 11, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    scenario(function(action, count)
        if count == 1 then return {ok = true, state = waiting} end
        if count == 2 then return {ok = true, state = inspect, message = "살펴보세요."} end
        coroutine.yield()
        local late = table.clone(inspect) late.version = 12
        return {ok = true, state = late}
    end, [[
        invoke("get") invoke("start") assert(customerStory)
        local request = coroutine.create(function() invoke("answer", {clue = "mark", answer = "star"}) end)
        assert(coroutine.resume(request) and pending)
        advance(15)
        assert(waitingExpired and recovering and customerStory == nil)
        assert(coroutine.resume(request))
        assert(waitingExpired and recovering and customerStory == nil and state.version == 11)
    ]])
end

-- Restore only a live session token after confirmed recovery.
for _, item in {"musicBox", "pocketWatch"} do
    for _, mode in {"match", "mismatch", "missing", "oldserver", "phase", "version", "item", "day", "getfailure"} do
        local waiting = {phase = "waiting", itemId = item, day = 3, version = 10, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
        local inspect = {phase = "inspect", itemId = item, day = 3, version = 11, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
        local recovered = table.clone(inspect)
        recovered.version = mode == "version" and 10 or 12
        recovered.phase = mode == "phase" and "closed" or "inspect"
        recovered.itemId = mode == "item" and (item == "musicBox" and "pocketWatch" or "musicBox") or item
        recovered.day = mode == "day" and 4 or 3
        scenario(function(action, count)
            if count == 1 then return {ok = true, state = waiting} end
            if action == "start" then return {ok = true, state = inspect, storyToken = mode ~= "oldserver" and "session-A" or nil, message = "살펴보세요."} end
            if action == "answer" then error("response lost") end
            if mode == "getfailure" then return {ok = false, message = "다시 접속해 주세요."} end
            local token = mode == "mismatch" and "session-B" or "session-A"
            if mode == "missing" then token = nil end
            return {ok = true, state = recovered, storyToken = token}
        end, [[
            invoke("get") invoke("start")
            local story = customerStory.text
            invoke("answer", {clue = "mark", answer = "star"})
            assert(recovering and customerStory == nil and not retainedSpeech:find(story, 1, true))
            showHelp() assert(not helpPanel.Visible)
            invoke("answer", {clue = "mark", answer = "star"}) assert(calls() == 3)
            advance(2)
            local mode = ]] .. string.format("%q", mode) .. [[
            if mode == "match" then
                assert(not recovering and customerStory and customerStory.text == story)
                showHelp() assert(helpPanel.Visible and helpPanelText.Text:find(story, 1, true))
            else assert(customerStory == nil, mode) end
        ]], source:sub(helpStart, helpEnd - 1))
    end
end

-- Correct, incorrect and disclosure writes can lose their replies without losing a confirmed story.
for _, item in {"musicBox", "pocketWatch"} do
    for _, kind in {"correct", "incorrect", "disclose"} do
        local waiting = {phase = "waiting", itemId = item, day = 3, version = 10, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
        local before = {phase = "inspect", itemId = item, day = 3, version = 11, discovered = {mark = kind == "disclose", repair = false}, disclosed = {mark = false, repair = false}}
        local after = {phase = "inspect", itemId = item, day = 3, version = 12, discovered = {mark = kind ~= "incorrect", repair = false}, disclosed = {mark = kind == "disclose", repair = false}}
        scenario(function(action, count)
            if count == 1 then return {ok = true, state = waiting} end
            if count == 2 then return {ok = true, state = before, storyToken = "same-session", message = "살펴보세요."} end
            if action == "get" then return {ok = true, state = after, storyToken = "same-session"} end
            error("reply lost after commit")
        end, [[
            invoke("get") invoke("start")
            local story = customerStory.text
            local kind = ]] .. string.format("%q", kind) .. [[
            if kind == "disclose" then invoke("disclose", "mark")
            else invoke("answer", {clue = "mark", answer = kind == "correct" and "star" or "circle"}) end
            assert(recovering and customerStory == nil and not retainedSpeech:find(story, 1, true))
            advance(2)
            assert(not recovering and customerStory and customerStory.text == story and state.version == 12)
            showHelp()
            assert(helpPanelText.Text:find(story, 1, true) and helpPanelText.Text:find("표시 공개 +20코인", 1, true))
        ]], source:sub(helpStart, helpEnd - 1))
    end
end

-- A stale delayed get cannot restore a token after the recovery deadline.
scenario(function(action, count)
    local waiting = {phase = "waiting", itemId = "musicBox", day = 3, version = 10, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    local inspect = {phase = "inspect", itemId = "musicBox", day = 3, version = 11, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    if count == 1 then return {ok = true, state = waiting} end
    if count == 2 then return {ok = true, state = inspect, storyToken = "session-A", message = "살펴보세요."} end
    if action == "answer" then error("lost answer") end
    coroutine.yield()
    return {ok = true, state = inspect, storyToken = "session-A"}
end, [[
    invoke("get") invoke("start")
    invoke("answer", {clue = "mark", answer = "star"})
    local retry = coroutine.create(function() invoke("get") end)
    assert(coroutine.resume(retry) and pending and recovering)
    advance(15)
    assert(waitingExpired and customerStory == nil)
    assert(coroutine.resume(retry) and customerStory == nil and waitingExpired)
]])
-- A start whose response was lost never manufactures a story from the recovery token.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = {phase = "waiting", itemId = "musicBox", day = 3, version = 10, discovered = {mark = false, repair = false}}} end
    if action == "start" then error("lost start response") end
    return {ok = true, storyToken = "session-A", state = {phase = "inspect", itemId = "musicBox", day = 3, version = 11, discovered = {mark = false, repair = false}}}
end, [[
    invoke("get") invoke("start") assert(recovering and customerStory == nil)
    advance(2) assert(not recovering and customerStory == nil)
]])

-- Reading again remains local after an answer, including while result feedback is visible.
for _, item in {"musicBox", "pocketWatch"} do
    local waiting = {phase = "waiting", itemId = item, day = 3, version = 1, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    local inspect = {phase = "inspect", itemId = item, day = 3, version = 2, discovered = {mark = false, repair = false}, disclosed = {mark = false, repair = false}}
    scenario(function(action, count)
        if count == 1 then return {ok = true, state = waiting} end
        if action == "start" then return {ok = true, state = inspect, message = "살펴보세요."} end
        local answered = table.clone(inspect) answered.version = 3
        return {ok = true, state = answered, message = "다시 살펴봐요."}
    end, [[
        invoke("get") invoke("start")
        local story = customerStory.text
        selectedClue = "mark"
        invoke("answer", {clue = "mark", answer = "star"})
        assert(customerStory.text == story and not speech.Text:find(story, 1, true))
        local before, mainScroll = calls(), stage.CanvasPosition.Y
        feedback.Visible = true
        showHelp()
        assert(helpPanel.Visible and helpPanelText.Text:find(story, 1, true))
        assert(helpPanelText.Text:find("표시 공개 +20코인", 1, true) and calls() == before)
        assert(stage.CanvasPosition.Y == mainScroll)
        showHelp()
        assert(not helpPanel.Visible and customerStory.text == story and calls() == before)
    ]], source:sub(helpStart, helpEnd - 1))
end

scenario(function(action, count)
    if count == 1 or action == "get" then return {ok = true, state = {phase = "inspect", itemId = "musicBox", discovered = {mark = true, repair = false}, disclosed = {mark = false, repair = false}}} end
    error("response lost")
end, [[
    invoke("get")
    stage.Visible = true
    speech.Text = "거래 대사"
    showHelp()
    assert(speech.Text == "거래 대사" and helpPanel.Visible and helpPanelText.Text:find("+20", 1, true))
    invoke("disclose", "mark")
    assert(recovering and not helpPanel.Visible and retainedSpeech == "거래 대사" and speech.Text == "거래 대사")
    advance(2)
    assert(not recovering and speech.Text == "거래 대사")
]], source:sub(helpStart, helpEnd - 1))

-- The confirmed story follows only the same live trade through negotiation.
for _, item in {"musicBox", "pocketWatch"} do
    for _, recoveryToken in {"same", "different", "missing"} do
        local current = rules.newState(true)
        current.itemId = item
        scenario(function(action)
            if action == "get" then return {ok = true, state = table.clone(current), storyToken = recoveryToken == "same" and "session-A" or recoveryToken == "different" and "session-B" or nil} end
            if action == "offer" then error("lost response") end
            local ok, message = rules.apply(current, action)
            if ok then current.version += 1 end
            return {ok = ok, state = table.clone(current), message = message, storyToken = action == "start" and "session-A" or nil}
        end, [[
            invoke("get") invoke("start")
            local story = customerStory.text
            invoke("negotiate")
            assert(state.phase == "negotiate" and customerStory.text == story)
            local before = calls()
            showHelp()
            assert(helpPanel.Visible and helpPanelText.Text == "손님: " .. story and calls() == before)
            showHelp() assert(not helpPanel.Visible)
            invoke("offer", 310)
            assert(recovering and customerStory == nil and not helpPanel.Visible)
            advance(2)
            if ]] .. string.format("%q", recoveryToken) .. [[ == "same" then
                assert(customerStory and customerStory.text == story)
            else assert(customerStory == nil) end
            invoke("decline")
            assert(customerStory == nil and state.phase == "closed")
        ]], source:sub(helpStart, helpEnd - 1))
    end
end


for _, item in {"musicBox", "pocketWatch"} do
    local current = rules.newState(true)
    current.itemId = item
    scenario(function(action)
        if action == "get" then return {ok = true, state = table.clone(current)} end
        local ok, message = rules.apply(current, action, action == "offer" and 310 or nil)
        if ok then current.version += 1 end
        return {ok = ok, state = table.clone(current), message = message, storyToken = action == "start" and "token" or nil}
    end, [[
        invoke("get") invoke("start") invoke("negotiate") invoke("offer", 310)
        assert(state.phase == "counter" and customerStory)
        local story = customerStory.text
        showHelp() assert(helpPanel.Visible and helpPanelText.Text:find(story, 1, true))
        showHelp() invoke("counterReject")
        assert(state.phase == "negotiate" and customerStory.text == story)
        invoke("decline") assert(not customerStory and state.phase == "closed")
    ]], source:sub(helpStart, helpEnd - 1))
end

local helpFocus = 0
local helpIcon = {}
local helpCloseIcon = {}
local helpFace = {FindFirstChild = function(_, name) if name == "NativeIcon" then return helpIcon elseif name == "CloseIcon" then return helpCloseIcon end end}
local signal = function() return {Connect = function() return {Disconnect = function() end} end} end
local helpEnv = {stage = {Visible = true, CanvasPosition = {X = 0, Y = 0}, AbsoluteSize = {X = 320, Y = 200}, CanvasSize = {Y = {Offset = 500}}, GetPropertyChangedSignal = signal}, state = {phase = "inspect", disclosed = {mark = false, repair = false}}, speech = {Text = "원래 대사"}, Rules = rules,
    help = {FindFirstChild = function() return helpFace end}, helpPanel = {}, helpPanelText = {},
    GuiService = {GetPropertyChangedSignal = signal}, Vector2 = {new = function(x, y) return {X = x, Y = y} end},
    UDim2 = {new = function(xs, xo, ys, yo) return {xs=xs, xo=xo, ys=ys, yo=yo} end},
    focusMessage = function() helpFocus += 1 end}
local showHelp, dismissHelp, setHelpBusy = luau.load(source:sub(helpStart, helpEnd - 1)
    .. "\nreturn showHelp, dismissHelp, function(value) pending = value end", {environment = helpEnv})()
showHelp()
assert(helpEnv.speech.Text == "원래 대사" and helpEnv.helpPanel.Visible)
assert(helpEnv.helpPanelText.Text:find("표시 공개 +20코인", 1, true))
assert(helpEnv.helpPanelText.Text:find("자국 공개 -20코인", 1, true))
assert(helpEnv.helpPanelText.Text:find("취소", 1, true) and helpEnv.helpPanelText.Text:find("진행을 확인", 1, true))
assert(not helpEnv.helpPanelText.Text:find("F6", 1, true))
assert(helpFocus == 0)
assert(helpFace.Text == "닫기")
assert(not helpIcon.Visible and helpCloseIcon.Visible, "close uses a distinct icon")
showHelp()
assert(helpEnv.speech.Text == "원래 대사" and helpFace.Text == "" and helpEnv.help.Text == "가격과 손님 이야기")
assert(helpIcon.Position.ys == 0.5 and helpIcon.Position.yo == -9, "the help icon is centered when closed")
assert(helpIcon.Visible and not helpCloseIcon.Visible, "book icon returns after closing")
showHelp()
helpEnv.speech.Text = "새 오류 안내"
dismissHelp()
assert(helpEnv.speech.Text == "새 오류 안내", "closing help must not overwrite newer messages")
setHelpBusy(true)
showHelp()
assert(helpFocus == 0 and helpEnv.speech.Text == "새 오류 안내")
print("CurioClient: initial and recovery deadlines passed")

-- A watch reaction follows only the confirmed first answer, never a recovery snapshot.
local watchBefore = {phase = "inspect", itemId = "pocketWatch", discovered = {mark = false, repair = false}}
local watchAfter = {phase = "inspect", itemId = "pocketWatch", discovered = {mark = true, repair = false}}
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    return {ok = true, state = watchAfter, message = "발견!"}
end, [[
    invoke("get")
    stage.Visible = true
    stage.CanvasPosition = 225
    selectedClue = "mark"
    invoke("answer", {clue = "mark", answer = "star"})
    assert(feedback.Visible and feedbackText.Text == "★ 별 표시 발견!\n손님: 별 모양을 찾았네요!")
    assert(previewFocusCalls() == 1 and stage.CanvasPosition == 225)
    advance(2.5)
    assert(feedback.Visible)
    advance(2.5)
    assert(not feedback.Visible)
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then error("answer committed but response lost") end
    return {ok = true, state = watchAfter}
end, [[
    invoke("get")
    invoke("answer", {clue = "mark", answer = "star"})
    advance(2)
    assert(state.discovered.mark and not recovering)
    assert(not string.find(speech.Text, "별 모양을 찾았네요", 1, true))
    assert(not feedback.Visible)
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchAfter} end
    return {ok = false, state = watchAfter, message = "이미 찾은 단서예요."}
end, [[
    invoke("get")
    invoke("answer", {clue = "mark", answer = "star"})
    assert(not feedback.Visible and not string.find(speech.Text, "별 모양을 찾았네요", 1, true))
]])

-- The scrollable notice stays in the header, separate from the main action panel.
assert(string.find(source, 'feedback = Instance.new("ScrollingFrame")', 1, true))
assert(string.find(source, 'feedback.Position = UDim2.fromOffset(110, 12)', 1, true))
assert(string.find(source, 'feedback.Parent = gui', 1, true))

scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter, message = "발견!"} end
    return {ok = false, state = watchAfter, message = "저장에 실패했어요."}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    assert(feedback.Visible)
    invoke("disclose", "mark")
    assert(not feedback.Visible and statusMessage == "저장에 실패했어요.")
    advance(5)
    assert(not feedback.Visible and statusMessage == "저장에 실패했어요.")
]])

scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    coroutine.yield()
    return {ok = true, state = watchAfter, message = "발견!"}
end, [[
    invoke("get")
    stage.Visible = true
    stage.CanvasPosition = 225
    selectedClue = "mark"
    local request = coroutine.create(function() invoke("answer", {clue = "mark", answer = "star"}) end)
    assert(coroutine.resume(request))
    stage.CanvasPosition = 300
    scrollRevision += 1
    assert(coroutine.resume(request))
    assert(stage.CanvasPosition == 300 and contentFocusCalls() == 0)
    assert(feedback.Visible and string.find(feedbackText.Text, "별 모양을 찾았네요", 1, true))
]])
assert(string.find(source, "시계의 표시를 살펴보고 같은 모양을 골라 주세요", 1, true))
assert(not string.find(source, "시계의 별 표시와 같은 모양", 1, true))
assert(string.find(source, "item.LocalTransparencyModifier = 0", 1, true))

-- A confirmed response while closed keeps its full viewing time until reopening.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    coroutine.yield()
    return {ok = true, state = watchAfter, message = "발견!"}
end, [[
    invoke("get")
    stage.Visible = true
    selectedClue = "mark"
    local request = coroutine.create(function() invoke("answer", {clue = "mark", answer = "star"}) end)
    assert(coroutine.resume(request))
    stage.Visible = false
    syncFeedbackVisibility()
    assert(coroutine.resume(request))
    assert(not feedback.Visible and state.discovered.mark)
    advance(10)
    assert(not feedback.Visible)
    stage.Visible = true
    syncFeedbackVisibility()
    assert(feedback.Visible and string.find(feedbackText.Text, "별 모양을 찾았네요", 1, true))
    advance(2)
    stage.Visible = false
    syncFeedbackVisibility()
    advance(10)
    stage.Visible = true
    syncFeedbackVisibility()
    advance(2.9)
    assert(feedback.Visible)
    advance(0.1)
    assert(not feedback.Visible)
]])
-- Recovery and a new request cannot replay a deferred reaction.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then coroutine.yield(); return {ok = true, state = watchAfter} end
    return {ok = true, state = watchAfter}
end, [[
    invoke("get")
    stage.Visible = true
    local request = coroutine.create(function() invoke("answer", {clue = "mark", answer = "star"}) end)
    assert(coroutine.resume(request))
    stage.Visible = false
    syncFeedbackVisibility()
    assert(coroutine.resume(request))
    invoke("get")
    stage.Visible = true
    syncFeedbackVisibility()
    assert(not feedback.Visible)
]])

assert(string.find(source, "stage.Visible = open\n\tif syncFeedbackVisibility then syncFeedbackVisibility() end", 1, true))
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then coroutine.yield(); return {ok = true, state = watchAfter} end
    return {ok = true, state = {phase = "waiting", itemId = "musicBox", discovered = {mark = false, repair = false}}}
end, [[
    invoke("get")
    stage.Visible = true
    local request = coroutine.create(function() invoke("answer", {clue = "mark", answer = "star"}) end)
    assert(coroutine.resume(request))
    stage.Visible = false
    syncFeedbackVisibility()
    assert(coroutine.resume(request))
    invoke("next")
    stage.Visible = true
    syncFeedbackVisibility()
    assert(not feedback.Visible and state.itemId == "musicBox")
]])

-- Overflow keeps a confirmed reaction available until the next action.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter, message = "발견!"} end
    return {ok = false, state = watchAfter, message = "오류"}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    feedbackPersistent = true
    feedbackNumber += 1
    advance(10)
    assert(feedback.Visible)
    stage.Visible = false
    syncFeedbackVisibility()
    advance(10)
    stage.Visible = true
    syncFeedbackVisibility()
    advance(10)
    assert(feedback.Visible)
    invoke("disclose", "mark")
    assert(not feedback.Visible and statusMessage == "오류")
]])

-- Confirmed reaction survives another successful action within the same trade.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter, message = "발견!"} end
    if count == 3 then coroutine.yield(); return {ok = true, state = watchAfter, message = "손님에게 알려줬어요."} end
    return {ok = true, state = {phase = "waiting", itemId = "musicBox", discovered = {mark = false, repair = false}}}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    feedbackPersistent = true
    feedbackNumber += 1
    feedback.CanvasPosition = 35
    local request = coroutine.create(function() invoke("disclose", "mark") end)
    assert(coroutine.resume(request))
    assert(not feedback.Visible)
    advance(8)
    assert(coroutine.resume(request))
    assert(feedback.Visible and feedback.CanvasPosition == 35)
    assert(string.find(feedbackText.Text, "별 모양을 찾았네요", 1, true))
    assert(speech.Text == "손님에게 알려줬어요.")
    invoke("next")
    assert(not feedback.Visible)
]])
-- A lost response clears the previous reaction and recovery does not replay it.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter, message = "발견!"} end
    if count == 3 then error("response lost") end
    return {ok = true, state = watchAfter}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    feedbackPersistent = true
    feedbackNumber += 1
    invoke("disclose", "mark")
    assert(recovering and not feedback.Visible)
    advance(2)
    assert(not recovering and not feedback.Visible and state.discovered.mark)
]])

-- Other clue feedback remains readable while the earlier reaction is retained.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter, message = "발견!"} end
    return {ok = true, state = watchAfter, message = "다시 살펴봐요!"}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    feedbackPersistent = true
    feedbackNumber += 1
    invoke("answer", {clue = "repair", answer = "1"})
    assert(feedback.Visible and string.find(feedbackText.Text, "별 모양을 찾았네요", 1, true))
    assert(speech.Text == "다시 살펴봐요!")
]])
-- Closing while a later action is pending retains the notice scroll in the double.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter} end
    coroutine.yield()
    return {ok = true, state = watchAfter, message = "알려줬어요."}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    feedbackPersistent = true
    feedbackNumber += 1
    feedback.CanvasPosition = 31
    local request = coroutine.create(function() invoke("disclose", "mark") end)
    assert(coroutine.resume(request))
    stage.Visible = false
    syncFeedbackVisibility()
    assert(coroutine.resume(request) and not feedback.Visible)
    stage.Visible = true
    syncFeedbackVisibility()
    assert(feedback.Visible and feedback.CanvasPosition == 31)
]])

-- The latest watch answer is first in the notice, with the confirmed reaction retained.
local watchRepair = {phase = "inspect", itemId = "pocketWatch", discovered = {mark = true, repair = true}}
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter, message = "발견!"} end
    if count == 3 then return {ok = true, state = watchAfter, message = "다시 살펴봐요!"} end
    if count == 4 then return {ok = true, state = watchRepair, message = "자국 발견!"} end
    return {ok = false, state = watchRepair, message = "이미 찾은 단서예요."}
end, [[
    invoke("get")
    stage.Visible, stage.CanvasPosition = true, 488
    stage.AbsoluteSize = {Y = 96}
    invoke("answer", {clue = "mark", answer = "star"})
    feedbackPersistent = true
    feedbackNumber += 1
    feedback.CanvasPosition = 31
    local focusBefore = contentFocusCalls()
    invoke("answer", {clue = "repair", answer = "1"})
    assert(feedback.Visible and feedback.CanvasPosition == 0 and stage.CanvasPosition == 488)
    assert(contentFocusCalls() == focusBefore)
    assert(feedbackText.Text == "자국, 다시 살펴보고 골라요!\n★ 별 표시 발견!\n손님: 별 모양을 찾았네요!")
    assert(feedback.BackgroundColor3 == palette.gold)
    feedback.CanvasPosition = 23
    invoke("answer", {clue = "repair", answer = "3"})
    assert(feedback.Visible and feedback.CanvasPosition == 0 and state.discovered.repair)
    assert(feedbackText.Text == "★ 자국 발견!\n★ 별 표시 발견!\n손님: 별 모양을 찾았네요!")
    assert(feedback.BackgroundColor3 == palette.teal)
    invoke("answer", {clue = "repair", answer = "3"})
    assert(not feedback.Visible and statusMessage == "이미 찾은 단서예요.")
]])
-- Both items and clues keep the answer choices after repeated misses and show
-- a distinct discovery only after the server confirms the correct retry.
for _, newer in {false, true} do
    scenario(function(action, count)
        local discovered = {mark = count > 1, repair = false}
        return {ok = true, state = {phase = "inspect", itemId = "musicBox", discovered = discovered},
            message = count > 1 and "표시를 찾았어요." or "살펴보세요."}
    end, [[
        figma = {mode = true, completedSummary = figma.completedSummary}
        invoke("get")
        stage.Visible = true
        selectedClue = "mark"
        invoke("answer", {clue = "mark"})
        assert(feedback.Visible and statusMessage == "표시를 찾았어요.")
    ]] .. (newer and 'statusMessage = "새 오류 안내"\n' or '') .. [[
        advance(5)
        assert(not feedback.Visible and statusMessage == ]] .. (newer and '"새 오류 안내"' or '""') .. [[)
    ]])
end
for _, item in {"musicBox", "pocketWatch"} do
    for _, clue in {"mark", "repair"} do
        local before = {phase = "inspect", itemId = item, discovered = {mark = false, repair = false}}
        local after = {phase = "inspect", itemId = item, discovered = {mark = clue == "mark", repair = clue == "repair"}}
        scenario(function(_, count)
            return {ok = true, state = count < 4 and before or after}
        end, [[
            invoke("get")
            stage.Visible = true
            selectedClue = ]] .. string.format("%q", clue) .. [[
            invoke("answer", {clue = selectedClue, answer = "wrong"})
            assert(selectedClue and feedback.Visible and feedbackText.Text == "다시 살펴보고 골라요!")
            advance(4.9)
            assert(feedback.Visible)
            invoke("answer", {clue = selectedClue, answer = "wrong"})
            advance(4.9)
            assert(feedback.Visible and selectedClue)
            invoke("answer", {clue = selectedClue, answer = "correct"})
            assert(selectedClue == nil and state.discovered[]] .. string.format("%q", clue) .. [[])
            assert(feedback.Visible and string.find(feedbackText.Text, "발견!", 1, true))
            assert(not string.find(feedbackText.Text, "다시", 1, true))
            advance(4.9)
            assert(feedback.Visible)
            advance(0.1)
            assert(not feedback.Visible and state.discovered[]] .. string.format("%q", clue) .. [[])
        ]])
    end
end
-- Other items keep their ordinary clue feedback.
scenario(function(action, count)
    local before = {phase = "inspect", itemId = "musicBox", discovered = {mark = false, repair = false}}
    local after = {phase = "inspect", itemId = "musicBox", discovered = {mark = true, repair = false}}
    return count == 1 and {ok = true, state = before} or {ok = true, state = after}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "dot-diamond-dot"})
    assert(feedback.Visible and feedbackText.Text == "★ 표시 발견!")
]])
-- A later answer confirmed while closed appears after reopening without replay on recovery.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter} end
    coroutine.yield()
    return {ok = true, state = watchAfter, message = "다시 살펴봐요!"}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    local request = coroutine.create(function() invoke("answer", {clue = "repair", answer = "1"}) end)
    assert(coroutine.resume(request))
    stage.Visible = false
    syncFeedbackVisibility()
    assert(coroutine.resume(request) and not feedback.Visible)
    advance(10)
    stage.Visible = true
    syncFeedbackVisibility()
    assert(feedback.Visible and string.find(feedbackText.Text, "자국, 다시 살펴보고 골라요!", 1, true))
]])
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter} end
    if count == 3 then error("lost answer response") end
    return {ok = true, state = watchAfter}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    invoke("answer", {clue = "repair", answer = "1"})
    assert(recovering and not feedback.Visible)
    advance(2)
    assert(not recovering and not feedback.Visible)
]])

-- An apparent success without a confirmed snapshot cannot create a clue result.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    if count == 2 then return {ok = true, state = watchAfter} end
    if count == 3 then return {ok = true, message = "발견!"} end
    return {ok = true, state = watchAfter}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    invoke("answer", {clue = "repair", answer = "3"})
    assert(recovering and not feedback.Visible)
    advance(2)
    assert(not recovering and not feedback.Visible and not state.discovered.repair)
]])

-- A new result receives its own reading time even near the earlier deadline.
scenario(function(action, count)
    if count == 1 then return {ok = true, state = watchBefore} end
    return {ok = true, state = watchAfter, message = "다시 살펴봐요!"}
end, [[
    invoke("get")
    stage.Visible = true
    invoke("answer", {clue = "mark", answer = "star"})
    advance(4.9)
    invoke("answer", {clue = "repair", answer = "1"})
    advance(4.9)
    assert(feedback.Visible and string.find(feedbackText.Text, "자국, 다시 살펴보고 골라요!", 1, true))
    advance(0.1)
    assert(not feedback.Visible)
]])

-- Confirmed result is repeatable after reconnect and an uncertain restart never invents a summary.
for _, item in {"musicBox", "pocketWatch"} do
    local complete = rules.newState()
    complete.itemId, complete.phase, complete.money, complete.displayed = item, "closed", 0, nil
    local waiting = rules.newState()
    waiting.itemId, waiting.phase, waiting.money, waiting.displayed, waiting.version = item, "waiting", 0, nil, 1
    scenario(function(action, count)
        if action == "restart" then error("lost response") end
        if count >= 4 then return {ok = true, state = waiting, trial = {status = "active", day = 1, customers = 0, sales = 0}, message = "새 손님"} end
        return {ok = true, state = complete, trial = {status = "complete", day = 3, customers = 3, sales = 2}, message = "완료"}
    end, [[
        trialText = function() return "3일 끝 · 손님 9명" end
        invoke("get")
        assert(speech.Text:find("잔액 0코인 · 전시 확인 안 됨", 1, true))
        invoke("get")
        assert(speech.Text:find("다시 시작해도 유지", 1, true))
        invoke("restart")
        assert(recovering)
        advance(2)
        assert(not recovering and state.phase == "waiting" and state.money == 0, "recovery state " .. tostring(recovering) .. " " .. tostring(state.phase))
        assert(not speech.Text:find("다시 시작해도 유지", 1, true), "stale speech " .. speech.Text)
    ]])
end
print("CurioClient: completed result reconnect and uncertain restart passed")
