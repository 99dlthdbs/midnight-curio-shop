-- Geometry and injected text-height checks, not engine font or Studio evidence.
local Layout = require("../src/shared/CurioFigmaLayout")

local function inside(r, width, height)
	return r.x >= 0 and r.y >= 0 and r.x + r.width <= width and r.y + r.height <= height
end
local function overlap(a, b)
	return a.x < b.x + b.width and b.x < a.x + a.width and a.y < b.y + b.height and b.y < a.y + a.height
end
local function onScreen(panel, child)
	return {x = panel.x + child.x, y = panel.y + child.y, width = child.width, height = child.height}
end

for _, dimensions in {{565, 338}, {677, 338}, {565, 280}, {677, 280}, {565, 260}} do
	local width, height = dimensions[1], dimensions[2]
	local expectedRight = width == 565 and 432 or 544
	for _, item in {"musicBox", "pocketWatch"} do
		for _, clue in {"mark", "repair"} do
			-- Test labels are deliberately external; the layout never chooses answers.
			for _, heights in {{44, 44, 44}, {44, 100, 54}} do
				local plan = assert(Layout.plan(width, height, {questionHeight = 14, answerHeights = heights}))
				assert(plan.clueBoard.x == 14 and plan.clueBoard.y == 70 and plan.clueBoard.width == 99)
				assert(plan.answerPanel.x == expectedRight and plan.answerPanel.y == 67 and plan.answerPanel.height == 179)
				assert(inside(plan.clueBoard, width, height) and inside(plan.answerPanel, width, height))
				assert(inside(plan.priceHit, width, height) and plan.priceHit.width >= 44 and plan.priceHit.height >= 44)
				assert(plan.priceFace.width >= 26 and plan.priceFace.height >= 26, "the enlarged coin remains inside the price surface")
				assert(not overlap(plan.clueBoard, plan.itemReference) and not overlap(plan.answerPanel, plan.itemReference))
				assert(inside(plan.itemReference, width, height) and not overlap(plan.customerReference, plan.itemReference))
				assert(math.abs(plan.itemReference.y - (plan.customerReference.y + plan.customerReference.height) - 5 * height / 338) < 0.001,
					"item moves closer while staying below the customer reference")
				assert(plan.itemReference.width > plan.customerReference.width, "item has the larger foreground region")
				for _, decoration in {plan.decorWindow, plan.decorShelf, plan.decorLamp, plan.decorSide} do
					assert(inside(decoration, width, height), "decoration stays inside the GUI safe area")
					assert(not overlap(decoration, plan.itemReference), "decoration cannot cover the item")
				end
				for _, choosing in {false, true} do
					local visible = Layout.decorations(plan, choosing)
					local help = {x = 12, y = 64, width = math.clamp(width * 0.2, 108, 160), height = height - 64}
					local back = {x = 14, y = 12, width = 88, height = 44}
					assert(visible.window and plan.decorWindow.width >= 84 and plan.decorWindow.height >= 40 and not overlap(plan.decorWindow, help), "a framed night window stays outside the information pane")
					assert(not overlap(plan.decorWindow, back), "the night window stays outside the back control")
					if height == 338 and heights[2] == 44 then assert(visible.window and visible.shelf, "compact decor fits at normal height") end
					if height == 280 and heights[2] == 44 then assert(visible.shelf, "the shelf has a separate corner in the measured safe area") end
					assert(visible.side == (plan.decorSide.width >= 28), "an unrecognizably narrow side strip stays hidden")
					assert(not (visible.shelf and visible.lamp and overlap(plan.decorShelf, plan.decorLamp)), "decorations do not overlap")
					local occupied = {plan.clueBoard, plan.clueTitle, plan.bubble, plan.balance, plan.itemReference, plan.customerReference, plan.priceHit, plan.scrollCue}
					if choosing then
						table.insert(occupied, plan.priceHit)
						table.insert(occupied, {x = plan.answerPanel.x, y = plan.answerPanel.y, width = plan.answerPanel.width, height = math.max(plan.answerPanel.height, plan.answerContentHeight)})
					else
						for _, tool in plan.tools do table.insert(occupied, tool) end
					end
					for key, decoration in {window = plan.decorWindow, shelf = plan.decorShelf, lamp = plan.decorLamp, side = plan.decorSide} do
						if visible[key] then for _, area in occupied do assert(not overlap(decoration, area), item .. " " .. clue .. " " .. key) end end
					end
				end
				assert(not overlap(plan.bubble, plan.customerReference) and not overlap(plan.balance, plan.bubble))
				for index, button in plan.tools do
					assert(inside(button, width, height) and button.width >= 44 and button.height >= 44)
					if index > 1 then assert(not overlap(button, plan.tools[index - 1])) end
					if index > 1 then
						local hint = {x = button.x - 72, y = button.y + 4, width = 68, height = 36}
						assert(inside(hint, width, height) and not overlap(hint, plan.itemReference) and not overlap(hint, plan.customerReference), "tool explanation stays outside the scene")
						for _, target in plan.tools do assert(not overlap(hint, target), "tool explanation stays outside hit targets") end
						for key, decoration in {window = plan.decorWindow, shelf = plan.decorShelf, lamp = plan.decorLamp, side = plan.decorSide} do
							if Layout.decorations(plan, false)[key] then assert(not overlap(hint, decoration), "tool explanation stays outside visible decor") end
						end
					end
				end
				local maxScroll = plan.answerMaxScroll
				for index, answer in plan.answers do
					assert(answer.width >= 44 and answer.height >= 44 and answer.height >= heights[index])
					if index > 1 then assert(not overlap(answer, plan.answers[index - 1])) end
					local scrollAtStart = math.clamp(answer.y, 0, maxScroll)
					local scrollAtEnd = math.clamp(answer.y + answer.height - plan.answerPanel.height, 0, maxScroll)
					assert(answer.y >= scrollAtStart and answer.y < scrollAtStart + plan.answerPanel.height)
					assert(answer.y + answer.height <= scrollAtEnd + plan.answerPanel.height)
				end
				if heights[2] == 44 then
					assert(maxScroll == 0 and onScreen(plan.answerPanel, plan.answers[1]).y == 101)
				else
					assert(maxScroll > 0, item .. " " .. clue .. " long text remains scrollable")
				end
			end
		end
	end
end

-- Oversized question and answer remain readable through the panel's scroll range.
local long = assert(Layout.plan(565, 338, {questionHeight = 180, answerHeights = {250, 44, 44}}))
assert(long.answerMaxScroll > 0 and long.question.y + long.question.height <= long.answerContentHeight)
assert(long.answers[1].y >= long.question.y + long.question.height)
for _, answer in long.answers do
	local start = math.clamp(answer.y, 0, long.answerMaxScroll)
	local finish = math.clamp(answer.y + answer.height - long.answerPanel.height, 0, long.answerMaxScroll)
	assert(answer.y >= start and answer.y < start + long.answerPanel.height)
	assert(answer.y + answer.height <= finish + long.answerPanel.height)
end

for _, size in {{560, 338}, {678, 338}, {640, 339}, {640, 259}, {640, 96}, {640, 120}, {320, 568}} do
	assert(Layout.plan(size[1], size[2], {questionHeight = 14, answerHeights = {44, 44, 44}}) == nil)
end
for _, invalid in {{}, {questionHeight = 0 / 0, answerHeights = {44, 44, 44}}, {questionHeight = 14, answerHeights = {44, -1, 44}}} do
	assert(Layout.plan(565, 338, invalid) == nil)
end
print("CurioFigmaLayout: reference geometry, touch boundaries and measured overflow passed with doubles")
