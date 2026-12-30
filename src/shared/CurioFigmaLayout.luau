-- Layout for Figma nodes 1:126, 1:276, 1:428 and 1:583.
-- Coordinates do not prove that the 3D scene or static assets match the design.
local Layout = {}

local function rect(x, y, width, height)
	return {x = x, y = y, width = width, height = height}
end

local function validHeight(value)
	return type(value) == "number" and value == value and value >= 0 and value < math.huge
end

local function overlaps(a, b)
	return a.x < b.x + b.width and b.x < a.x + a.width
		and a.y < b.y + b.height and b.y < a.y + a.height
end

-- Decorations are optional and must never sit behind active controls or text.
-- Pass the adjusted plan after accounting for the stage's actual clip edge.
function Layout.decorations(plan, choosing)
	local occupied = {plan.clueBoard, plan.clueTitle, plan.bubble, plan.balance, plan.itemReference, plan.customerReference, plan.priceHit, plan.scrollCue}
	if choosing then
		table.insert(occupied, plan.priceHit)
		table.insert(occupied, rect(plan.answerPanel.x, plan.answerPanel.y, plan.answerPanel.width,
			math.max(plan.answerPanel.height, plan.answerContentHeight)))
	else
		for _, tool in plan.tools do table.insert(occupied, tool) end
	end
	local visible = {}
	for key, decoration in {window = plan.decorWindow, shelf = plan.decorShelf, lamp = plan.decorLamp, side = plan.decorSide} do
		visible[key] = true
		for _, area in occupied do
			if overlaps(decoration, area) then visible[key] = false break end
		end
	end
	-- Keep the small shelf in preference to the lamp if the two share the only
	-- available corner; they must not visually overlap each other either.
	if visible.shelf and visible.lamp and overlaps(plan.decorShelf, plan.decorLamp) then visible.lamp = false end
	if plan.decorSide.width < 28 then visible.side = false end
	return visible
end

-- Fit the existing Figma controls inside a reserved exhibition sidebar.
-- Each call receives a fresh plan; reject widths that cannot keep a 44px preview.
function Layout.narrow(plan, width, choosing)
    if type(width) ~= "number" or width ~= width or width == math.huge then return false end
    local right = width - (choosing and 141 or 66)
    local left = plan.clueBoard.x + plan.clueBoard.width + 8
    if right - left < 44 then return false end
    for _, tool in plan.tools do tool.x = width - 58 end
    plan.answerPanel.x = width - 133
    plan.itemReference.x = left
    plan.itemReference.width = math.min(298, right - left)
    plan.decorShelf.x = math.max(0, width - 126)
    plan.decorLamp.x = math.max(0, width - 76)
    return true
end

-- Dimensions are the actual GUI safe area, not the physical device resolution.
-- Heights must come from measuring the current question and answer text at the
-- displayed width, including any symbol space and padding. No answer or game
-- state is encoded here. Unsupported sizes return nil; a future integration
-- must keep the existing game layout as its fallback.
function Layout.plan(width, height, measurements)
	if type(width) ~= "number" or type(height) ~= "number" or width ~= width or height ~= height
		or width == math.huge or height == math.huge or width < 565 or width > 677 or height < 260 or height > 338 then
		return nil, "unsupported safe area"
	end
	if type(measurements) ~= "table" or not validHeight(measurements.questionHeight)
		or type(measurements.answerHeights) ~= "table" or #measurements.answerHeights ~= 3 then
		return nil, "measure current text first"
	end
	for _, measured in measurements.answerHeights do
		if not validHeight(measured) then return nil, "measure current text first" end
	end

	local panel = rect(width - 133, 67, 119, 179)
	local questionHeight = math.ceil(measurements.questionHeight)
	local question = rect(10, 10, 99, questionHeight) -- panel-local coordinates
	local nextY = math.max(34, question.y + question.height + 10)
	local answers = {}
	for _, measured in measurements.answerHeights do
		local rowHeight = math.max(44, math.ceil(measured))
		table.insert(answers, rect(9, nextY, 101, rowHeight))
		nextY += rowHeight + 2
	end
	local contentHeight = nextY - 2 + 9
	local toolX = width - 58
	local sceneScale = height / 338
	return {
		clueBoard = rect(14, 70, 99, 122),
		clueTitle = rect(27, 58, 72, 27),
		scrollCue = rect(14, 201, 99, math.min(44, math.max(0, height - 55 - 201))),
		bubble = rect(width / 2 + 70, 14, 110, 30),
		balance = rect(width - 79, 12, 65, 27),
		priceFace = rect(14, height - 51, 86, 36),
		priceHit = rect(14, height - 55, 86, 44),
		tools = {rect(toolX, 72, 44, 44), rect(toolX, 123, 44, 44), rect(toolX, 174, 44, 44)},
		answerPanel = panel, question = question, answers = answers,
		answerContentHeight = contentHeight,
		answerMaxScroll = math.max(0, contentHeight - panel.height),
		-- Native approximations remain outside the interactive item region.
		-- Header gap between the back control and the customer is also clear
		-- when the information pane opens below the header.
		decorWindow = rect(120, 10, 84, 42),
		decorShelf = rect(width - 126, height - 32, 118, 24),
		decorLamp = rect(width - 76, height - 62, 50, 52),
		-- The narrow strip lies between the clue board and the item viewport.
		decorSide = rect(116, 80, math.max(0, math.min(52, math.floor(width / 2 - 149 - 119))), 68),
		-- Reference regions only: actual 3D projection must be checked in Studio.
		customerReference = rect(width / 2 - 45, 20 * sceneScale, 90, 105 * sceneScale),
		itemReference = rect(width / 2 - 149, 130 * sceneScale, 298, 208 * sceneScale),
	}
end

return Layout
