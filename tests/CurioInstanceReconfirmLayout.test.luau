-- Exercises the real reflow with UI and font doubles; this is not a Studio render.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Layout = require("../src/shared/CurioLayout")
local FigmaLayout = require("../src/shared/CurioFigmaLayout")
local source = fs.readFile("src/client/CurioInstanceClient.client.luau")
local first = assert(source:find("local function clueInstruction(", 1, true))
local last = assert(source:find("\nfocusInitial = function()", first, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local function textNode(value) return {Text = value or "", TextSize = 17, Font = "font", Visible = true} end
local function button(name, clue, symbols, order, text)
	local face = {}
	return {Name = name, Text = text or name, TextSize = 14, Font = "font", Visible = true, LayoutOrder = order or 0,
		face = face, IsA = function(_, kind) return kind == "TextButton" end,
		GetAttribute = function(_, key) if key == "AnswerClue" then return clue elseif key == "HasSymbols" then return symbols end end,
		FindFirstChild = function(_, key) return key == "CompactFace" and face or nil end}
end
for _, dimensions in {{565, 338, 60}, {677, 338, 60}, {565, 280, 60}, {677, 280, 60}, {565, 280, 104}, {677, 280, 146}} do
	local width, safeHeight, stageTop = dimensions[1], dimensions[2], dimensions[3]
	for _, item in {"musicBox", "pocketWatch"} do
		for _, clue in {"mark", "repair"} do
			local inspect = button("InspectTool")
			local mark, repair, price = button("MarkTool"), button("RepairTool"), button("Negotiate")
			local confirm = button("ReconfirmRequest")
			local children = {inspect, mark, repair, confirm, price}
			local actions = {GetChildren = function() return children end}
			local stage = {Visible = true, AbsoluteSize = {X = width, Y = safeHeight - stageTop}, AbsolutePosition = {X = 0, Y = stageTop}, CanvasPosition = {Y = 37}}
			local figma = {layout = FigmaLayout, inspectTool = inspect, answerPanel = {}, price = button("FigmaPrice"),
				decor = {root = {}, window = {}, shelf = {}, lamp = {}, side = {}}}
			local quotaFull = false
			local e = {quotaBanner = {}, quotaBlocked = function() return quotaFull end, stage = stage, gui = {}, helpPanel = {}, viewportMeasure = {AbsoluteSize = {X = width, Y = safeHeight}, AbsolutePosition = {Y = 0}},
				Layout = Layout, figma = figma, selectedClue = nil, helpReading = false,
				state = {phase = "inspect", itemId = item, discovered = {mark = false, repair = false}},
				purse = textNode("잔액"), speech = textNode("사연"), tip = textNode("안내"), decline = textNode(), found = textNode(), preview = textNode(),
				actions = actions, layout = {Parent = actions}, palette = {ink = "ink", cream = "cream"},
				GuiService = {}, isWatch = function(s) return s.itemId == "pocketWatch" end, updateHeaderNotice = function() end, resizeHelpPanel = function() end,
				TextService = {GetTextSize = function(_, text) return {Y = (text == "어떤 표시일까요?" or text == "자국은 몇 줄일까요?") and 14 or 32} end},
				Vector2 = {zero = {X = 0, Y = 0}, new = function(x, y) return {X = x, Y = y} end},
				UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end, fromScale = function(x, y) return dim(x, 0, y, 0) end},
				Enum = {FillDirection = {Vertical = "vertical", Horizontal = "horizontal"}}}
			e.found.Visible = false
			figma.decline = e.decline
			figma.detailsNodes = {e.purse, e.speech, e.decline, e.found, e.tip}
			local run, setClue, getPositions, setHelp = luau.load(source:sub(first, last - 1)
				.. "\nreturn reflow, function(value) selectedClue = value end, function() return positions end, function(value) helpReading = value end", {environment = e})()
			run()
			assert(figma.mode and inspect.Visible and not figma.answerPanel.Visible and not figma.price.Visible and e.layout.Parent == nil and actions.ZIndex == 2)
			assert(e.tip.TextColor3 == "ink" and e.tip.BackgroundColor3 == "cream" and e.tip.BackgroundTransparency == 0, "details remain legible over the 3D scene")
			assert(stage.CanvasPosition.Y == 37, "reflow keeps a manually chosen scroll")
			local plan = assert(FigmaLayout.plan(width, safeHeight, {questionHeight = 14, answerHeights = {44, 44, 44}}))
			assert(figma.decor.window.Position.X.Offset == plan.decorWindow.x and figma.decor.shelf.Position.X.Offset == plan.decorShelf.x)
			assert(figma.decor.lamp.Position.Y.Offset == plan.decorLamp.y, "decor uses the safe area without changing user scroll")
			assert(figma.decor.side.Visible == (plan.decorSide.width >= 28) and figma.decor.side.Position.Y.Offset == math.max(plan.decorSide.y, stageTop), "side window avoids the header and item")
			if safeHeight == 338 then assert(figma.decor.window.Visible and figma.decor.shelf.Visible, "small decor appears outside controls") end
			assert(e.preview.Parent == e.gui and e.preview.Position.X.Offset == width / 2 and math.abs(e.preview.Position.Y.Offset - math.max(plan.itemReference.y, stageTop)) < 0.001)
			for _, node in figma.detailsNodes do assert(node.Parent == e.helpPanel, "details use the independent pane") end
			quotaFull = true run()
			assert(e.decline.Parent == stage and e.decline.Position.X.Offset == plan.priceHit.x and e.decline.Size.Y.Offset == 44, "decline is present before opening information")
			assert(e.purse.Parent == e.helpPanel and e.speech.Parent == e.helpPanel, "information remains available")
			quotaFull = false run()
			assert(e.preview.Size.X.Offset == plan.itemReference.width and math.abs(e.preview.Size.Y.Offset - plan.itemReference.height) < 0.001)
			assert(inspect.Position.X.Offset == width - 58 and inspect.Size.Y.Offset == 44)
			assert(inspect.Position.Y.Offset + stageTop >= 112, "inspection tools clear the 60–104px exhibition opener")
			local shift = math.max(0, stageTop - 72, 40)
			assert(inspect.Position.Y.Offset >= 0 and mark.Position.Y.Offset == 123 + shift - stageTop and repair.Position.Y.Offset == 174 + shift - stageTop)
			assert(confirm.Position.X.Offset == repair.Position.X.Offset and confirm.Position.Y.Offset >= repair.Position.Y.Offset + repair.Size.Y.Offset + 7)
			assert(confirm.Size.X.Offset >= 44 and confirm.Size.Y.Offset >= 44 and stage.CanvasSize.Y.Offset >= confirm.Position.Y.Offset + confirm.Size.Y.Offset)
			-- Reserve the right pane without changing the GUI viewport: real Figma controls must reflow.
			stage.AbsoluteSize.X = width - 220
			e.GuiService.SelectedObject = inspect
			run()
			local narrowWidth = width - 220
			assert(figma.mode and inspect.Visible and mark.Visible and repair.Visible)
			for _, tool in {inspect, mark, repair, confirm} do
				assert(tool.Position.X.Offset >= 0 and tool.Position.X.Offset + tool.Size.X.Offset <= narrowWidth)
				assert(tool.Size.X.Offset >= 44 and tool.Size.Y.Offset >= 44)
			end
			assert(e.GuiService.SelectedObject == inspect, "a focused tool stays inside the reflowed stage")
			assert(e.preview.Size.X.Offset >= 44 and e.preview.Position.X.Offset - e.preview.Size.X.Offset / 2 >= 121)
			assert(e.preview.Position.X.Offset + e.preview.Size.X.Offset / 2 <= inspect.Position.X.Offset - 8)
			assert(stage.CanvasSize.Y.Offset >= confirm.Position.Y.Offset + confirm.Size.Y.Offset)
			stage.AbsoluteSize.X = width e.GuiService.SelectedObject = nil run()
			assert(figma.mode and inspect.Position.X.Offset == width - 58 and e.preview.Position.X.Offset == width / 2)
			assert(price.Position.X.Offset == 14 and price.Position.Y.Offset == math.max(safeHeight - 55, stageTop) - stageTop and price.Size.Y.Offset == 44)
			-- Generic fallback with four actions must keep the new button in the
			-- visible scroll extent and preserve at least a 44px hit target.
			for _, fallbackWidth in {320, 1280} do
				stage.AbsoluteSize={X=fallbackWidth,Y=fallbackWidth==320 and 280 or 662}
				e.viewportMeasure.AbsoluteSize={X=fallbackWidth,Y=fallbackWidth==320 and 280 or 662}
				run()
				assert(not figma.mode and confirm.Size.Y.Offset >= 44 or not figma.mode and confirm.Size.Y.Scale==1)
				local actionWidth=actions.Size.X.Scale*fallbackWidth+actions.Size.X.Offset
				local hitWidth=confirm.Size.X.Scale*actionWidth+confirm.Size.X.Offset
				assert(hitWidth>=44 and getPositions().canvasHeight >= getPositions().actionsTop+(getPositions().actionsHeight or 72))
			end
			stage.AbsoluteSize={X=width,Y=safeHeight-stageTop}
			e.viewportMeasure.AbsoluteSize={X=width,Y=safeHeight}
			run() assert(figma.mode)
			local symbols = item == "musicBox" and clue == "mark"
			local a, b, c = button("Answer1", clue, symbols, 1, "보기 1"), button("Answer2", clue, symbols, 2, "보기 2"), button("Answer3", clue, symbols, 3, "보기 3")
			setClue(clue)
			children = {inspect, a}
			run()
			assert(figma.mode and figma.layoutPending and stage.CanvasPosition.Y == 37, "a partially rebuilt answer list must not switch layouts")
			children = {inspect, a, b, c}
			run()
			assert(figma.mode and not figma.layoutPending and not inspect.Visible and figma.answerPanel.Visible and figma.price.Visible and stage.CanvasPosition.Y == 37)
			stage.AbsoluteSize.X = width - 220 run()
			assert(figma.mode and a.Position.X.Offset >= 0 and a.Position.X.Offset + a.Size.X.Offset <= stage.AbsoluteSize.X)
			assert(e.preview.Size.X.Offset >= 44 and e.preview.Position.X.Offset + e.preview.Size.X.Offset / 2 <= figma.answerPanel.Position.X.Offset - 8)
			stage.AbsoluteSize.X = width run()
			quotaFull = true run()
			assert(not figma.price.Visible and not figma.decor.window.Visible, "price and header decoration must clear for the limit notice")
			assert(e.decline.Parent == stage and e.decline.Position.X.Offset == plan.priceHit.x and e.decline.Size.Y.Offset == 44, "decline stays directly available while choosing a clue")
			setHelp(true) run()
			assert(e.decline.Parent == e.helpPanel, "decline remains available when details are open")
			setHelp(false) run()
			assert(e.decline.Parent == stage)
			quotaFull = false run()
			assert(figma.price.Visible)
			setHelp(true)
			run()
			assert(figma.decor.window.Visible and not figma.decor.side.Visible and stage.CanvasPosition.Y == 37,
				"information keeps the header window but clears the reading area without scrolling")
			setHelp(false)
			run()
			if safeHeight == 338 and stageTop == 60 then
				assert(figma.decor.window.Visible and figma.decor.shelf.Visible, "compact decor fits beside the measured answers")
			end
			assert(e.tip.Parent == stage and e.preview.Parent == e.gui and e.speech.Parent == e.helpPanel, "question stays accessible and scene remains fixed")
			assert(e.tip.BackgroundTransparency == 1 and e.tip.TextColor3 == "ink", "question uses its answer-panel background")
			assert(figma.price.Position.X.Offset == 14 and figma.price.Position.Y.Offset == math.max(safeHeight - 55, stageTop) - stageTop and figma.price.Size.Y.Offset == 44)
			assert(a.Position.X.Offset == width - 124 and a.Size.X.Offset == 101)
			assert(a.Position.Y.Offset >= 0, "answer targets start below a tall header")
			assert(a.Size.Y.Offset >= 44 and b.Position.Y.Offset >= a.Position.Y.Offset + a.Size.Y.Offset)
			assert(c.Position.Y.Offset >= b.Position.Y.Offset + b.Size.Y.Offset)
			assert(getPositions().canvasHeight >= c.Position.Y.Offset + c.Size.Y.Offset)
			stage.AbsoluteSize.X = 559
			e.viewportMeasure.AbsoluteSize.X = 559
			run()
			assert(not figma.mode and not figma.answerPanel.Visible and not figma.price.Visible and e.layout.Parent == actions and actions.ZIndex == 1, "unsupported sizes retain the existing layout")
			assert(e.preview.Parent == stage and e.speech.Parent == stage and e.decline.Parent == stage, "fallback restores original parents")
			assert(e.tip.BackgroundTransparency == 0 and e.tip.TextColor3 == "ink" and e.tip.BackgroundColor3 == "cream", "fallback restores a contrasting question surface")
		end
	end
end
do
	local a = assert(source:find('stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()', 1, true))
	local b = assert(source:find('\nstage:GetPropertyChangedSignal("CanvasPosition")', a, true))
	for _, item in {"musicBox", "pocketWatch"} do
		for _, clue in {"mark", "repair"} do
			for _, mode in {"manual", "focused", "pending", "recovering"} do
				local changed
				local stage = {Visible = true, AbsoluteSize = {X = 677, Y = 278}, CanvasPosition = {X = 0, Y = 12}}
				function stage:GetPropertyChangedSignal() return {Connect = function(_, callback) changed = callback end} end
				local helpPanel = {CanvasPosition = {X = 0, Y = 200}}
				local selected = mode == "focused" and {IsDescendantOf = function() return false end} or nil
				local figma = {mode = true, layoutPending = false}
				local e = {stage = stage, figma = figma, Layout = Layout, selectedClue = clue, GuiService = {SelectedObject = selected},
					state = {phase = "inspect", itemId = item}, pending = mode == "pending", recovering = mode == "recovering",
					positions = {actionsTop = 20, actionsHeight = 100, speechTop = 0}, lastViewportHeight = 278,
					scrollRevision = 2, viewScrollRevision = 1, helpPanel = helpPanel,
					speech = {TextSize = 17, Font = "font"}, TextService = {GetTextSize = function() return {Y = 18} end},
					Vector2 = {new = function(x, y) return {X = x, Y = y} end},
					reflow = function() stage.CanvasSize = dim(0, 0, 0, math.max(278, stage.CanvasPosition.Y + 278)) end}
				luau.load(source:sub(a, b - 1), {environment = e})()
				for _, width in {565, 677} do
					stage.AbsoluteSize.X = width
					changed()
					assert(stage.CanvasPosition.Y == 12, item .. " " .. clue .. " " .. mode .. " must preserve a manual 12px scroll")
					assert(stage.CanvasSize.Y.Offset - stage.AbsoluteSize.Y >= 12, "current scroll remains inside the reflow canvas")
					assert(helpPanel.CanvasPosition.Y == 200 and e.GuiService.SelectedObject == selected, "information scroll and focus must remain")
				end
			end
		end
	end
end
do
	local a = assert(source:find('stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()', 1, true))
	local b = assert(source:find('\nstage:GetPropertyChangedSignal("CanvasPosition")', a, true))
	local changed
	local stage = {Visible = true, AbsoluteSize = {Y = 198}, CanvasPosition = {Y = 37}}
	function stage:GetPropertyChangedSignal() return {Connect = function(_, callback) changed = callback end} end
	local figma = {mode = true, layoutPending = false}
	local e = {stage = stage, figma = figma, Layout = Layout, selectedClue = "mark", GuiService = {},
		positions = {actionsTop = 20, actionsHeight = 100}, lastViewportHeight = 198, scrollRevision = 2, viewScrollRevision = 2,
		reflow = function() figma.layoutPending = true end}
	luau.load(source:sub(a, b - 1), {environment = e})()
	changed()
	assert(stage.CanvasPosition.Y == 37, "resize must not auto-scroll while the answer controls are being rebuilt")
end
do
	local a = assert(source:find("updateHeaderNotice = function()", 1, true))
	local b = assert(source:find("\nlocal purse =", a, true))
	local stage = {Visible = true, CanvasSize = dim(0, 0, 0, 700), AbsoluteSize = {Y = 278}, AbsolutePosition = {Y = 60}, CanvasPosition = {Y = 0}}
	local node = function() return {Size = dim(1, -178, 0, 42), Position = dim(0.5, 21, 0, 12)} end
	local figma = {mode = true, detailsTop = 232, board = {}, title = {}, storyButton = {}, scrollCue = {}, mark = {}, repair = {}, decor = {root = {}},
		markMissing = {}, markFound = {}, repairMissing = {}, repairFound = {}, balance = {TextSize = 12, Font = "font"}}
	local e = {stage = stage, viewportMeasure = {AbsoluteSize = {Y = 338}}, figma = figma, state = {phase = "inspect", money = 617, displayed = 0, discovered = {mark = false, repair = false}}, displayConfirmed = true,
		pending = false, recovering = false, helpReading = false, statusMessage = "", recoveryNotice = {}, help = {},
		scrollHint = node(), scrollHintText = {}, scrollHintLimit = {MaxSize = {X = 360}}, feedback = {Visible = false, Size = dim(1, -178, 0, 42)},
		keyboardGuide = {}, customerBubble = {}, GuiService = {GuiNavigationEnabled = true},
		UserInputService = {GetLastInputType = function() return "Mouse" end}, isGamepadInput = function() return false end,
		compactClueHeader = function() return 406, 89 end,
		TextService = {GetTextSize = function(_, text, size)
			local longest, lines = 0, 0
			for line in (text .. "\n"):gmatch("(.-)\n") do longest = math.max(longest, utf8.len(line) or 0); lines += 1 end
			return {X = longest * (size or 12), Y = lines * (size or 12)}
		end},
		Vector2 = {zero = {X = 0, Y = 0}, new = function(x, y) return {X = x, Y = y} end},
		UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}, UDim2 = {new = dim, fromOffset = function(x, y) return dim(0, x, 0, y) end}}
	local update, setBusy, setHelp, setConfirmed = luau.load(source:sub(a, b - 1)
		.. "\nreturn updateHeaderNotice, function(p,r) pending,recovering=p,r end, function(h) helpReading=h end, function(v) displayConfirmed=v end", {environment = e})()
	update()
	assert(figma.board.Visible and figma.storyButton.Visible and figma.balance.Visible and figma.balance.Text == "617코인\n전시 0" and figma.decor.root.Visible)
	e.state.displayed = nil update()
	assert(figma.balance.Text == "617코인\n전시 확인 안 됨")
	e.state.displayed = 0 setConfirmed(false) update()
	assert(figma.balance.Text == "617코인\n전시 확인 안 됨")
	setConfirmed(true)
	e.state.displayed = 1000000000 e.state.money = 1000000000 update()
	assert(figma.balance.Text == "1000000000코인\n전시 1000000000")
	assert(figma.balance.Size.X.Offset <= 145 and figma.balance.Size.Y.Offset <= 44)
	local maxSize = e.TextService:GetTextSize(figma.balance.Text, figma.balance.TextSize)
	assert(maxSize.X <= figma.balance.Size.X.Offset - 12 and maxSize.Y <= figma.balance.Size.Y.Offset - 8)
	e.state.displayed, e.state.money = 0, 617 update()
	assert(figma.mark.Text:find("아직 못 찾음", 1, true) and figma.repair.Text:find("아직 못 찾음", 1, true))
	assert(figma.markMissing.Visible and not figma.markFound.Visible and figma.repairMissing.Visible and not figma.repairFound.Visible)
	assert(e.customerBubble.Visible and figma.scrollCue.Visible and not e.help.Visible)
	e.state.discovered.mark = true
	update()
	assert(figma.mark.Text:find("찾음", 1, true) and e.customerBubble.Text:find("가격·사연", 1, true))
	assert(not figma.markMissing.Visible and figma.markFound.Visible and figma.repairMissing.Visible and not figma.repairFound.Visible)
	e.state.itemId, e.state.discovered.repair = "pocketWatch", true
	update()
	assert(figma.markFound.Visible and not figma.repairMissing.Visible and figma.repairFound.Visible, "both found-state shapes apply to the next item")
	stage.CanvasPosition.Y = 150
	update()
	assert(not figma.board.Visible and not figma.storyButton.Visible and not figma.decor.root.Visible and e.help.Visible and not figma.balance.Visible,
		"the board leaves the reading area while help remains accessible")
	stage.CanvasPosition.Y = 0
	setHelp(true) update()
	assert(not figma.board.Visible and not figma.storyButton.Visible and figma.decor.root.Visible and e.help.Visible and not figma.balance.Visible,
		"the header window remains while the information pane is open")
	setHelp(false) setBusy(true, false) update()
	assert(not figma.board.Visible and not figma.storyButton.Visible and not figma.balance.Visible)
	setBusy(false, true) update()
	assert(e.recoveryNotice.Visible and not figma.board.Visible, "recovery takes priority")
end
do
	local a = assert(source:find('figma.inspectTool = makeButton(actions, "InspectTool"', 1, true))
	local b = assert(source:find('\nfigma.inspectTool.Visible = false', a, true))
	local delayed, clicked
	local figma = {}
	local e = {figma = figma, actions = {}, viewEpoch = 4, statusMessage = "", pending = false, recovering = false,
		makeButton = function(_, _, _, callback) clicked = callback return {} end,
		updateHeaderNotice = function() end, task = {delay = function(_, callback) delayed = callback end}}
	local getStatus, setStatus, changeView = luau.load(source:sub(a, b - 1)
		.. '\nreturn function() return statusMessage end, function(value) statusMessage = value end, function() viewEpoch += 1 end', {environment = e})()
	clicked() assert(getStatus() == "물건을 밀어 돌려봐요.")
	delayed() assert(getStatus() == "", "the short inspection hint must not hide the balance indefinitely")
	clicked() setStatus("새 오류") delayed() assert(getStatus() == "새 오류", "a later error keeps priority")
	clicked() changeView() delayed() assert(getStatus() == "물건을 밀어 돌려봐요.", "a stale timer does not alter another view")
end
print("Instance reconfirm: actual compact reflow and scroll bounds passed with doubles")
