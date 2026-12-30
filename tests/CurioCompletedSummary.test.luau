local fs = require('@lune/fs')
local luau = require('@lune/luau')
local process = require('@lune/process')
local src = fs.readFile(process.args[1] or 'src/client/CurioClient.client.luau')
local first = assert(src:find('function figma.completedSummary', 1, true))
local last = assert(src:find('invoke = function(action, value)', first, true))
local env = {figma = {}}
luau.load(src:sub(first, last - 1), {environment = env})()
local summary = env.figma.completedSummary
for _, item in {'musicBox', 'pocketWatch'} do
 for _, count in {0, 1, 1000000000, 'unknown'} do
  local state = {phase = 'closed', itemId = item, money = 0, displayed = count == 'unknown' and nil or count}
  if count == 'unknown' then state.displayed = nil end
  local text = assert(summary(state, {status = 'complete'}))
  assert(text:find('다시 시작해도 유지', 1, true) and text:find('잔액 0코인', 1, true))
  assert(text:find(count == 'unknown' and '전시 확인 안 됨' or ('전시 ' .. count), 1, true))
  assert(not text:find('수익', 1, true))
 end
end
assert(summary({phase = 'closed', money = 8}, {status = 'active'}) == nil)
assert(summary({phase = 'waiting', money = 8}, {status = 'complete'}) == nil)
assert(summary({phase = 'closed'}, {status = 'complete'}) == nil)
assert(summary(nil, nil) == nil)
local instance = (process.args[1] or ""):find("CurioInstanceClient", 1, true)
if instance then
 local text=assert(summary({phase="closed",money=0,displayed=nil},{status="complete"}))
 assert(text:find("보관 물건도 유지", 1, true))
 assert(src:find('button("RestartCarry", "다음 3일 시작", function() invoke("restart") end', 1, true))
 assert(src:find('button("Restart", "다음 3일 시작", function() invoke("restart") end', 1, true))
 assert(not src:find('button("Continue"', 1, true) and not src:find('button("ContinueCarry"', 1, true))
else
 assert(src:find('button("Restart", "다시 시작", function() invoke("restart") end', 1, true))
end
local use = assert(src:find('if result.ok then\n\t\tlocal summary = figma.completedSummary(state, trial)', 1, true))
assert(use)
print('CurioCompletedSummary: confirmed completion, both items, zero balance and unknown count passed')
-- Deterministic layout model with a conservative four-line message height; engine font/layout still needs Studio QA.
local Layout = require('../src/shared/CurioLayout')
for _, viewport in {{565, 318}, {677, 338}, {1280, 720}} do
    local width, height = viewport[1], viewport[2]
    local speechHeight = 96
    local p = Layout.vertical(height, 42, speechHeight, false, false, false, 40, false, width, false, false, false, false)
    assert(p.speechTop >= (p.purseTop or 12) + 42 and p.actionsTop >= p.speechTop + speechHeight)
    local maxScroll = math.max(0, p.canvasHeight - height)
    local messageScroll = Layout.ensureMessageStartVisible(p, height, maxScroll)
    assert(p.speechTop >= messageScroll and p.speechTop + speechHeight <= messageScroll + height)
    local actionScroll = Layout.ensureActionsVisible(p, height, 0, false)
    assert(p.actionsTop >= actionScroll and p.actionsTop + (p.actionsHeight or 72) <= actionScroll + height)
end
print('CurioCompletedSummary: model layout and action reachability passed at 565, 677 and PC')
