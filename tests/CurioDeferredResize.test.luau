local fs = require("@lune/fs")
local luau = require("@lune/luau")
local layout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local resizeStart = assert(source:find('stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()', 1, true))
local resizeEnd = assert(source:find('\nstage:GetPropertyChangedSignal("CanvasPosition")', resizeStart, true))
local invokeStart = assert(source:find("local offer = 320", 1, true))
local invokeEnd = assert(source:find("decline.Activated:Connect", invokeStart, true))
local noticeStart = assert(source:find("updateHeaderNotice = function()", 1, true))
local noticeEnd = assert(source:find("\nlocal purse =", noticeStart, true))
local sizingStart = assert(source:find("resizeFeedback = function()", 1, true))
local sizingEnd = assert(source:find('\nfeedback:GetPropertyChangedSignal("AbsoluteSize")', sizingStart, true))
local code = "local state, invoke, displayConfirmed, deferredResize, resizeFeedback\n" .. source:sub(noticeStart, noticeEnd - 1)
    .. "\n" .. source:sub(sizingStart, sizingEnd - 1)
    .. "\n" .. source:sub(resizeStart, resizeEnd - 1)
    .. "\n" .. source:sub(invokeStart, invokeEnd - 1)
local function scenario(kind, change)
local callbacks, calls, focusCount, failFirst = {}, 0, 0, kind == "recover"
local longError = string.rep("대역 오류 안내 ", 30)
local resizeCallback
local stage = {Visible = true, CanvasPosition = {Y = 74}, AbsoluteSize = {Y = 278}, CanvasSize = {Y = {Offset = 600}},
    Position = {Y = {Offset = 60}}, Size = {Y = {Offset = -60}}}
function stage:GetPropertyChangedSignal(name)
    assert(name == "AbsoluteSize")
    return {Connect = function(_, fn) resizeCallback = fn end}
end
local positions = layout.vertical(342, 42, 80, true, true, false, 40, true)
local stateSnapshot = {phase = "inspect", itemId = "musicBox", version = 1, discovered = {mark = false, repair = false}}
local env = {
    figma = {}, stage = stage, Layout = layout, positions = positions, lastViewportHeight = 342, GuiService = {GuiNavigationEnabled = true},
    UserInputService = {GetLastInputType = function() return "Keyboard" end}, isGamepadInput = function() return false end,
    keyboardGuide = {Visible = false, AbsoluteSize = {X = 196}, Size = {Y = {Offset = 24}}, TextSize = 12, Font = "GothamBold"},
    selectedClue = nil, viewScrollRevision = 0, scrollRevision = 0, viewEpoch = 1,
    pending = false, recovering = false, statusMessage = "", recoveryDetail = "", retainedSpeech = nil,
    quotaBlocked = function() return false end, quotaReason = function() return "" end,
    arrival = {start = function() end},
    speech = {Text = "원래 안내", TextSize = 16, Font = "GothamBold"},
    Vector2 = {zero = {X = 0, Y = 0}, new = function(x, y) return {X = x, Y = y} end},
    TextService = {GetTextSize = function(_, text) return {Y = (text:find("F6:", 1, true) or text:find("선택 불가", 1, true)) and 16 or (text == longError and 300 or 32)} end},
    UDim2 = {new = function(_, x, _, y) return {X = {Offset = x}, Y = {Offset = y}} end,
        fromOffset = function(_, y) return {Y = {Offset = y}} end},
    viewportMeasure = {AbsoluteSize = {Y = 360}}, noticeGuide = {},
    task = {delay = function(delay, fn) if delay == 2 then table.insert(callbacks, fn) end end},
    os = {clock = function() return 0 end}, feedback = {}, feedbackText = {}, feedbackNumber = 0,
    feedbackPersistent = false, palette = {teal = 1, gold = 2},
    Rules = {saleSummary = function() return nil end},
    setOpen = function() end, recoveryNotice = {}, help = {}, longError = longError,
    scrollHint = {AbsoluteSize = {X = 196}, Position = {X = {Offset = 48}}, Size = {X = {Offset = -124}, Y = {Offset = 42}}},
    scrollHintLimit = {MaxSize = {X = 10000}},
    scrollHintText = {TextSize = 14, Font = "GothamBold"},
    focusInitial = function() error("unexpected initial focus") end,
    focusMessage = function() error("unexpected message focus") end,
    focusContent = function() focusCount += 1 stage.CanvasPosition = {Y = 94} end,
    reflow = function() end,
}
env.remote = {InvokeServer = function(_, action)
    calls += 1
    if action ~= "get" then
        coroutine.yield()
        if failFirst then error("lost response") end
        if (kind == "error" or kind == "error-long") and calls == 1 then
            return {ok = false, state = stateSnapshot, message = kind == "error-long" and longError or "먼저 단서를 찾아봐요."}
        end
    end
    return {ok = true, state = stateSnapshot, message = "확인했어요."}
end}
env.doResize = function() resizeCallback() end
env.callbacks = callbacks
local run = luau.load(code .. [[
render = function() end
setInteractive = function() updateHeaderNotice() end
return function(kind, change)
    state = {phase = "inspect", itemId = "musicBox", version = 1, discovered = {mark = false, repair = false}}
    initializationFinished = true
    if change == "manual-before" then scrollRevision += 1 end
    local request = coroutine.create(function() invoke("disclose", "mark") end)
    assert(coroutine.resume(request))
    assert(pending)
    doResize()
    assert(stage.CanvasPosition.Y == 74)
    if change == "scroll" then scrollRevision += 1 stage.CanvasPosition.Y = 110 end
    if change == "close" then stage.Visible = false viewEpoch += 1 end
    assert(coroutine.resume(request))
    if kind == "error" or kind == "error-long" then
        assert(not recovering and statusMessage == (kind == "error-long" and longError or "먼저 단서를 찾아봐요."))
        assert(scrollHint.Visible and scrollHintText.Text == statusMessage)
        local measured = kind == "error-long" and 300 or 32
        assert(scrollHintText.Size.Y.Offset == measured)
        assert(scrollHint.CanvasSize.Y.Offset == measured + 12, "canvas=" .. tostring(scrollHint.CanvasSize.Y.Offset))
        assert(scrollHint.Size.Y.Offset == (kind == "error-long" and 224 or 44))
        assert(noticeGuide.Visible and noticeGuide.Text == (kind == "error-long" and "안내 안, 화면 옆 밀어 더 보기" or "화면 옆을 밀어 더 보기"))
        assert(stage.Position.Y.Offset >= noticeGuide.Position.Y.Offset + 20)
        local beforeRetry = stage.CanvasPosition.Y
        local retry = coroutine.create(function() invoke("disclose", "mark") end)
        assert(coroutine.resume(retry))
        assert(pending and scrollHint.Visible and scrollHintText.Text == "처리하고 있어요. 잠시 기다려 주세요.")
        assert(noticeGuide.Visible and noticeGuide.Text == "화면 옆을 밀어 더 보기")
        assert(stage.CanvasPosition.Y == beforeRetry)
        assert(coroutine.resume(retry))
        assert(not recovering)
    end
    if kind == "recover" then
        assert(recovering and #callbacks == 1)
        if change == "recovery-scroll" then scrollRevision += 1 stage.CanvasPosition.Y = 110 end
        callbacks[1]()
        assert(not recovering)
    end
end
]], {environment = env})()
run(kind, change)
if change == "scroll" or change == "recovery-scroll" then
    assert(focusCount == 0 and stage.CanvasPosition.Y == 110)
elseif change == "manual-before" or kind == "error" or kind == "error-long" then
    assert(focusCount == 0 and stage.CanvasPosition.Y == 74)
elseif change == "close" then
    assert(focusCount == 0 and not stage.Visible)
else
    assert(focusCount == 1 and stage.CanvasPosition.Y == 94)
end
end
for _, kind in {"success", "recover"} do
    for _, change in {"none", "scroll", "close", "manual-before"} do scenario(kind, change) end
end
scenario("recover", "recovery-scroll")
scenario("error", "none")
scenario("error", "manual-before")
scenario("error", "scroll")
scenario("error-long", "manual-before")
print("CurioDeferredResize: response and recovery focus without another resize passed")
