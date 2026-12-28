-- Real banner update and compact reflow use deterministic UI doubles, not a Studio render.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Layout = require("../src/shared/CurioFigmaLayout")
local MainLayout = require("../src/shared/CurioLayout")
local source = fs.readFile("src/client/CurioClient.client.luau")
local a = assert(source:find("local quotaBanner = textLabel", 1, true))
local b = assert(source:find("\nlocal feedback, feedbackText", a, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local node
local env = {gui = {}, palette = {cream = 1}, rounded = function() end,
    textLabel = function(_, name) node = {Name = name} return node end,
    UDim2 = {fromOffset = function(x, y) return dim(0, x, 0, y) end}}
luau.load(source:sub(a, b - 1), {environment = env})()
assert(node.Name == "QuotaBanner" and node.Position.X.Offset == 110 and node.Position.Y.Offset == 12)
assert(node.Size.X.Offset == 125 and node.Size.Y.Offset == 44 and node.TextSize == 12 and node.Visible == false)
local c = assert(source:find("\tif quotaBanner then\n", b, true))
local d = assert(source:find("\tif customerBubble then\n", c, true))
for _, item in {"musicBox", "pocketWatch"} do
  for _, size in {{565,338}, {677,338}, {1081,660}} do
    for _, sales in {2, "unknown"} do
      local e = {quotaBanner = node, compactLeft = math.floor(size[1]*0.72), stage = {Visible = true}, state = {phase = "inspect", itemId = item}, trial = {sales = sales}, pending = false, recovering = false, quotaBlocked = function() return true end}
      luau.load(source:sub(c, d-1), {environment=e})()
      assert(node.Visible and node.Text:find("살펴보고 거절해요",1,true))
      assert(node.Text:find(sales == 2 and "2회 끝" or "미확인",1,true))
      for line in node.Text:gmatch("[^\n]+") do assert(utf8.len(line)*12 <= 125, "conservative text estimate exceeds banner") end
      assert(110 >= 14 + 88 and 110 + 125 <= size[1] - 58, "banner overlaps header controls")
      if size[1] ~= 1081 then
        local plan = assert(Layout.plan(size[1], size[2], {questionHeight=14, answerHeights={44,44,44}}))
        assert(110 + 125 <= plan.customerReference.x and 12 + 44 <= plan.clueBoard.y, "banner covers customer or board")
      else assert(110 + 125 < size[1]/2-45) end
      e.pending = true luau.load(source:sub(c,d-1), {environment=e})() assert(not node.Visible)
      e.pending = false e.recovering = true luau.load(source:sub(c,d-1), {environment=e})() assert(not node.Visible)
    end
  end
end
-- At the analytical desktop size, the ordinary decline control starts in view.
local desktop = MainLayout.vertical(600, 42, 80, true, true, false, 40, false, 1081, false, false)
assert(desktop.controlsTop >= 0 and desktop.controlsTop + 44 <= 600)
assert(12 + 44 <= MainLayout.headerHeight)
-- The actual decline handler either leaves a clue or sends exactly one decline request.
local handlerStart = assert(source:find("decline.Activated:Connect(function()", 1, true))
local handlerEnd = assert(source:find("\nlocal function button(", handlerStart, true))
for _, item in {"musicBox", "pocketWatch"} do
    for _, choosing in {false, true} do
        local callback, actions, renders = nil, {}, 0
        local e = {pending = false, recovering = false, state = {itemId = item}, selectedClue = choosing and "mark" or nil,
            decline = {Activated = {Connect = function(_, fn) callback = fn end}}, dismissHelp = function() end,
            render = function() renders += 1 end, focusContent = function() end, invoke = function(action) table.insert(actions, action) end}
        luau.load(source:sub(handlerStart, handlerEnd-1), {environment=e})()
        callback()
        if choosing then assert(#actions == 0 and renders == 1); callback() end
        assert(#actions == 1 and actions[1] == "decline")
    end
end
print("CurioQuotaBanner: reason, header geometry and decline handler passed with doubles")
