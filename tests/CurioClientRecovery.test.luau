-- Exercise the actual client request logic with deterministic RemoteFunction and timer doubles.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(string.find(source, "local state\nlocal offer = 320", 1, true))
local last = assert(string.find(source, "decline.Activated:Connect", first, true))
local snippet = string.sub(source, first, last - 1)

local function scenario(mode, checks)
    local now, queue, count = 0, {}, 0
    local initialFocusCount, contentFocusCount, messageFocusCount = 0, 0, 0
    local env = {
        task = { delay = function(delay, fn) table.insert(queue, { at = now + delay, fn = fn }) end },
        speech = { Text = "" }, stage = {}, Vector2 = { zero = 0 },
        setInteractive = function() end,
        focusInitial = function() initialFocusCount += 1 end,
        focusContent = function() contentFocusCount += 1 end,
        focusMessage = function() messageFocusCount += 1 end,
        initialFocusCalls = function() return initialFocusCount end,
        contentFocusCalls = function() return contentFocusCount end,
        messageFocusCalls = function() return messageFocusCount end,
        pending = false, recovering = false, scrollRevision = 0, viewEpoch = 0,
        Rules = { priceInfo = function() return { mark = 20, repair = -20, expected = 350 } end },
        feedback = {}, feedbackNumber = 0, palette = { teal = 1, gold = 2 },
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
    luau.load(snippet .. "\nrender = function() end\n" .. checks, { environment = env })()
end
local busy = { ok = false, message = "잠시 후 다시 시도하세요." }
local ready = { ok = true, state = { phase = "inspect" } }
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
        assert(string.find(speech.Text, "거래 결과를 확인할 수 없어요", 1, true))
        local count = calls()
        advance(20)
        invoke("get")
        assert(calls() == count)
    ]])
end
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
    stage.CanvasPosition = 136 -- simulate the engine clamping a shorter new canvas
    scrollRevision += 1
    assert(coroutine.resume(request))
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
        assert(contentFocusCalls() == ]] .. (scrolled and '0' or '1') .. [[)
    ]])
end
local noticeStart = assert(string.find(source, "local function updateHeaderNotice()", 1, true))
local noticeEnd = assert(string.find(source, "local purse =", noticeStart, true))
local noticeCode = string.sub(source, noticeStart, noticeEnd - 1)
local noticeEnv = {
    stage = { Visible = true, CanvasSize = { Y = { Offset = 600 } }, AbsoluteSize = { Y = 260 } },
    recovering = false, recoveryNotice = {}, scrollHint = {},
}
luau.load(noticeCode .. [[
    updateHeaderNotice()
    assert(scrollHint.Visible and not recoveryNotice.Visible)
    recovering = true
    updateHeaderNotice()
    assert(recoveryNotice.Visible and not scrollHint.Visible)
    stage.Visible = false
    updateHeaderNotice()
    assert(not recoveryNotice.Visible and not scrollHint.Visible)
]], {environment = noticeEnv})()
print("CurioClient: initial and recovery deadlines passed")
