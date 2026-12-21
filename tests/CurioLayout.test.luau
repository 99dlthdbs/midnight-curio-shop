local layout = require("../src/shared/CurioLayout")

for _, width in {320, 568, 874} do
	for _, clue in {false, true} do
		local height = 260
		local side = layout.useSideBySide(width, height, true, clue)
		local p = layout.vertical(height, 42, 46, true, true, clue, 40, side)
		local previewX, previewWidth, controlsX, controlsWidth = layout.rotationPlacement(p, side, 40)
		assert(previewX + previewWidth / 2 < controlsX - controlsWidth / 2)
		local rotationHeight = p.rotationHeight or 200
		assert(controlsWidth * width >= 44 and p.canvasHeight >= p.previewTop + rotationHeight)
		assert(math.max(p.previewBottom, p.previewTop + rotationHeight) - p.previewTop <= height)
		if not side and p.tipTop >= p.previewBottom then assert(p.tipTop >= p.previewTop + rotationHeight) end
	end
end

for _, size in { { 260, 70, 180 }, { 320, 42, 80 }, { 320, 70, 180 }, { 342, 42, 46 }, { 402, 42, 46 }, { 402, 42, 80 }, { 568, 42, 80 }, { 900, 42, 46 } } do
	local height, purse, speech = size[1], size[2], size[3]
	local p = layout.vertical(height, purse, speech, true, true)
	assert(p.speechTop >= 12 + purse)
	assert(p.controlsTop >= p.speechTop + speech)
	assert(p.previewBottom - p.previewTop >= 160)
	if p.previewFirst then
		assert(p.speechTop >= p.purseTop + purse and p.purseTop >= math.max(p.previewBottom, p.previewTop + p.rotationHeight))
		assert(p.tipTop >= p.controlsTop + 54 and p.actionsTop >= p.tipTop + 40)
	elseif height <= 500 then
		assert(p.previewTop >= p.controlsTop + 50)
		assert(p.actionsTop >= p.controlsTop + 54)
		assert(p.tipTop >= p.actionsTop + 72 and p.previewTop >= p.tipTop + 40)
		assert(p.canvasHeight >= p.previewBottom)
	else
		assert(p.previewTop >= p.controlsTop + 50)
		assert(p.tipTop >= p.previewBottom and p.actionsTop >= p.tipTop + 40)
		assert(p.actionsTop >= p.canvasHeight - height and p.actionsTop + 72 <= p.canvasHeight)
	end
	assert(p.canvasHeight >= p.actionsTop + 72)
	assert(p.canvasHeight >= height)
	local actionScroll = layout.scrollOffset(p, height, false)
	assert(actionScroll >= 0 and actionScroll <= p.canvasHeight - height)
	assert(p.actionsTop >= actionScroll and p.actionsTop + 72 <= actionScroll + height)
	local clue = layout.vertical(height, purse, speech, true, true, true)
	local clueScroll = layout.scrollOffset(clue, height, true)
	assert(clue.previewTop >= clueScroll and clue.previewBottom <= clueScroll + height)
	assert(clue.actionsTop >= clue.previewBottom + 48)
	if height >= 292 then assert(clue.actionsTop + 72 <= clueScroll + height) end
	-- The bottom scroll position reaches the answer row even on a shorter viewport.
	local bottomScroll = clue.canvasHeight - height
	assert(clue.actionsTop >= bottomScroll and clue.actionsTop + 72 <= bottomScroll + height)
	if height == 402 then
		assert(p.previewTop >= 0 and p.previewBottom <= height)
	end
	for _, showControls in { false, true } do
		local compact = layout.vertical(height, purse, speech, false, showControls)
		assert(compact.previewBottom == compact.previewTop)
		assert(compact.actionsTop == compact.controlsTop + (showControls and 54 or 0) + 8)
		assert(compact.canvasHeight >= height and compact.canvasHeight >= compact.actionsTop + 84)
		assert(compact.actionsTop >= compact.canvasHeight - height)
	end
end
local tiny = layout.vertical(260, 42, 80, true, true, true)
local tinyScroll = layout.scrollOffset(tiny, 260, true)
assert(tiny.previewTop >= tinyScroll and tiny.previewBottom <= tinyScroll + 260)
assert(tiny.actionsTop + 72 <= tiny.canvasHeight)
local long = layout.vertical(320, 70, 180, true, true, false)
local scrolled = layout.ensureActionsVisible(long, 320, 0, false)
assert(long.actionsTop >= scrolled and long.actionsTop + 72 <= scrolled + 320)
assert(layout.ensureActionsVisible(long, 320, scrolled, false) == scrolled)
local portrait = layout.vertical(568, 42, 80, true, true, true)
assert(portrait.actionsTop + 72 <= 568)
local rotated = layout.vertical(320, 42, 80, true, true, true)
local afterRotation = layout.ensureActionsVisible(rotated, 320, 0, true)
assert(rotated.previewTop >= afterRotation and rotated.previewBottom <= afterRotation + 320)
assert(rotated.actionsTop >= afterRotation and rotated.actionsTop + 72 <= afterRotation + 320)
assert(layout.ensureActionsVisible(rotated, 320, afterRotation, true) == afterRotation)
-- The fixed return button ends at y=54; scrolled content begins below it.
assert(layout.headerHeight >= 12 + 42)
local innerHeight = 320 - layout.headerHeight
local initial = layout.vertical(innerHeight, 42, 80, true, true, false)
local initialScroll = layout.initialOffset(initial, innerHeight)
assert(initialScroll == 0 and initial.previewTop >= initialScroll and initial.previewBottom <= initialScroll + innerHeight)
local tallMessage = layout.vertical(innerHeight, 70, 180, true, true, false)
assert(layout.initialOffset(tallMessage, innerHeight) == 0) -- do not skip a long message
local firstScreen = layout.vertical(260, 42, 80, true, true, false)
local oldBottom = firstScreen.canvasHeight - 260
assert(oldBottom >= 136)
local nextScreen = layout.vertical(260, 42, 180, false, true, false)
local clamped = math.min(oldBottom, nextScreen.canvasHeight - 260)
assert(clamped == 136 and nextScreen.speechTop == 62)
local messageScroll = layout.ensureMessageStartVisible(nextScreen, 260, clamped)
assert(messageScroll <= nextScreen.speechTop and nextScreen.speechTop < messageScroll + 260)
assert(layout.ensureMessageStartVisible(nextScreen, 260, messageScroll) == messageScroll)
local endScroll = tallMessage.canvasHeight - innerHeight
assert(layout.headerHeight + math.max(0, tallMessage.actionsTop - endScroll) >= 12 + 42)
local partialBefore = layout.vertical(568, 70, 180, true, true, true)
assert(layout.actionsIntersectViewport(partialBefore, 568, 0))
assert(partialBefore.actionsTop + 72 > 568)
local partialAfter = layout.vertical(260, 70, 180, true, true, true)
local adjusted = layout.ensureActionsVisible(partialAfter, 260, 0, true)
assert(partialAfter.actionsTop >= adjusted and partialAfter.actionsTop + 72 <= adjusted + 260)
assert(not layout.actionsIntersectViewport(partialBefore, 320, 0))
-- Even if an answer row was entirely off-screen, an active clue is refocused on rotation.
assert(layout.shouldRefocusOnResize(false, true))
assert(not layout.shouldRefocusOnResize(false, false))
assert(not layout.shouldRefocusOnResize(true, true, true)) -- preserve a manually scrolled view
local hiddenBefore = layout.vertical(320, 70, 180, true, true, true)
assert(not layout.actionsIntersectViewport(hiddenBefore, 320, 0))
local hiddenAfter = layout.vertical(260, 70, 180, true, true, true)
local hiddenAdjusted = layout.ensureActionsVisible(hiddenAfter, 260, 0, true)
assert(hiddenAfter.actionsTop >= hiddenAdjusted and hiddenAfter.actionsTop + 72 <= hiddenAdjusted + 260)
print("CurioLayout: vertical layout scenarios passed")

for _, height in {200, 260, 508, 568} do
	for _, tipHeight in {40, 90, 170, 230} do
		local clue = layout.vertical(height, 42, 80, true, true, true, tipHeight)
		assert(clue.actionsTop >= clue.tipTop + tipHeight + 4)
		assert(clue.canvasHeight >= clue.actionsTop + 72)
		local bottom = clue.canvasHeight - height
		assert(clue.actionsTop >= bottom and clue.actionsTop + 72 <= bottom + height)
		local normal = layout.vertical(height, 42, 80, true, true, false, tipHeight)
		if normal.previewFirst then assert(normal.actionsTop >= normal.tipTop + tipHeight)
		elseif height <= 500 then assert(normal.previewTop >= normal.tipTop + tipHeight) end
	end
end

-- A wide, short view keeps the rotating model beside the selected tools.
assert(layout.useSideBySide(874, 342, true, true))
assert(not layout.useSideBySide(699, 342, true))
assert(not layout.useSideBySide(874, 501, true))
assert(not layout.useSideBySide(874, 342, false))
local previewX, previewWidth, actionsX, actionsWidth = layout.columns(true)
assert(previewX - previewWidth / 2 >= 0)
assert(previewX + previewWidth / 2 < actionsX - actionsWidth / 2)
assert(actionsX + actionsWidth / 2 <= 1)
for _, clue in { false, true } do
	local p = layout.vertical(342, 42, 46, true, true, clue, 80, true)
	local scroll = layout.initialOffset(p, 342)
	assert(p.speechTop >= scroll and p.speechTop + 46 <= scroll + 342)
	assert(p.previewTop >= scroll and p.previewBottom <= scroll + 342)
	assert(p.actionsTop >= scroll and p.actionsTop + 72 <= scroll + 342)
	assert(p.tipTop >= p.actionsTop + 72 and p.canvasHeight >= p.tipTop + 80)
	local afterScroll = layout.ensureActionsVisible(p, 342, p.canvasHeight - 342, clue)
	assert(p.previewTop >= afterScroll and p.previewBottom <= afterScroll + 342)
end
for _, height in { 200, 260, 342 } do
	local p = layout.vertical(height, 70, 180, true, true, true, 170, true)
	assert(p.canvasHeight >= p.previewBottom and p.canvasHeight >= p.tipTop + 170)
	local offset = layout.ensureActionsVisible(p, height, 0, true)
	assert(p.previewTop >= offset and p.previewBottom <= offset + height)
	assert(p.actionsTop >= offset and p.actionsTop + 72 <= offset + height)
end

-- Preserve the start of the message while revealing as much of the preview as possible.
local clippedPreview = layout.vertical(342, 42, 100, true, true, false, 80, true)
assert(clippedPreview.previewTop == 232 and clippedPreview.previewBottom == 392)
local corrected = layout.initialOffset(clippedPreview, 342)
assert(corrected == 50 and clippedPreview.speechTop >= corrected)
assert(clippedPreview.previewBottom <= corrected + 342)
local longSpeech = layout.vertical(342, 42, 180, true, true, false, 80, true)
local longOffset = layout.initialOffset(longSpeech, 342)
assert(longOffset == longSpeech.speechTop and longSpeech.previewBottom > longOffset + 342)
assert(longSpeech.canvasHeight > 342)
local rotatedLong = layout.vertical(260, 42, 180, true, true, true, 80, true)
local focusedLong = layout.ensureActionsVisible(rotatedLong, 260, longOffset, true)
assert(rotatedLong.previewTop >= focusedLong and rotatedLong.previewBottom <= focusedLong + 260)
assert(not layout.shouldRefocusOnResize(true, true, true))

-- Users can scroll to the whole model and action row when both cannot fit initially.
for _, dimensions in { {874, 342, 180}, {699, 342, 100}, {390, 700, 100} } do
	local width, height, speechHeight = dimensions[1], dimensions[2], dimensions[3]
	local side = layout.useSideBySide(width, height, true)
	for _, clue in {false, true} do
		local p = layout.vertical(height, 42, speechHeight, true, true, clue, 80, side)
		local initial = layout.initialOffset(p, height)
		assert(initial <= p.speechTop)
		local maxScroll = math.max(0, p.canvasHeight - height)
		local previewScroll = math.clamp(p.previewBottom - height, 0, maxScroll)
		assert(p.previewTop >= previewScroll and p.previewBottom <= previewScroll + height)
		local actionScroll = layout.ensureActionsVisible(p, height, previewScroll, clue)
		assert(p.actionsTop >= actionScroll and p.actionsTop + 72 <= actionScroll + height)
		assert(not layout.shouldRefocusOnResize(true, clue, true))
	end
end

-- A compact opening must show the item, and scrolling must still reach its guidance and actions.
for _, dimensions in { {772, 196, 80}, {772, 196, 180}, {568, 200, 80}, {568, 260, 80}, {699, 320, 120}, {320, 260, 80}, {874, 200, 180} } do
	local width, height, speechHeight = dimensions[1], dimensions[2], dimensions[3]
	local side = layout.useSideBySide(width, height, true)
	local p = layout.vertical(height, 42, speechHeight, true, true, false, 40, side)
	layout.rotationPlacement(p, side, 40)
	local scroll = layout.initialOffset(p, height)
	local visible = math.max(0, math.min(p.previewBottom, scroll + height) - math.max(p.previewTop, scroll))
	assert(visible >= 80, "compact opening must reveal the item preview")
	local messageScroll = layout.ensureMessageStartVisible(p, height, p.canvasHeight - height)
	assert(p.speechTop >= messageScroll and p.speechTop < messageScroll + height)
	local recoveryScroll = layout.ensureMessageStartVisible(p, height, 0)
	assert(p.speechTop >= recoveryScroll and p.speechTop < recoveryScroll + height)
	assert(p.controlsTop >= p.speechTop + speechHeight)
	assert(p.speechTop >= p.purseTop + 42)
	local rotationScroll = layout.ensureRotationVisible(p, height, 0, 52, 44)
	assert(p.previewTop + 52 >= rotationScroll and p.previewTop + 96 <= rotationScroll + height)
	local actionScroll = layout.ensureActionsVisible(p, height, 0, false)
	assert(p.actionsTop >= actionScroll and p.actionsTop + 72 <= actionScroll + height)
end

-- The available stage already excludes the fixed header and platform insets.
for _, width in {320, 390, 772} do
	for _, height in {96, 120, 160, 196, 260, 342, 500, 640} do
		local p = layout.vertical(height, 42, 120, true, true, false, 40, false, width)
		if not p.previewFirst then continue end
		local x, previewWidth, controlX, controlWidth = layout.rotationPlacement(p, false, 40, width)
		local start = layout.initialOffset(p, height)
		assert(p.previewTop >= start and p.previewBottom <= start + height)
		assert(x + previewWidth / 2 < controlX - controlWidth / 2)
		assert(p.purseTop >= math.max(p.previewBottom, p.previewTop + p.rotationHeight))
		for index = 1, 4 do
			local xScale, xOffset, y, widthScale, widthOffset = layout.rotationButton(index, p.rotationGrid)
			local buttonWidth = width * controlWidth * widthScale + widthOffset
			assert(buttonWidth >= 44 and xScale * controlWidth * width + xOffset + buttonWidth <= controlWidth * width + 0.001)
			local selected = layout.ensureRotationVisible(p, height, start, y, 44)
			assert(p.previewTop + y >= selected and p.previewTop + y + 44 <= selected + height)
			if height >= 112 then assert(p.previewTop + y + 44 <= start + height) end
		end
	end
end
local narrow = layout.vertical(160, 42, 80, true, true, false, 40, false, 280)
assert(not narrow.rotationGrid and narrow.rotationHeight == 200)
local lastButton = layout.ensureRotationVisible(narrow, 160, 0, 156, 44)
assert(narrow.previewTop + 156 >= lastButton and narrow.previewTop + 200 <= lastButton + 160)

-- Entering each item starts at the preview; selecting a clue and rotating the device stay scrollable.
for _, item in {"musicBox", "pocketWatch"} do
	for _, dimensions in { {772, 196}, {360, 640}, {772, 196} } do
		local width, height = dimensions[1], dimensions[2]
		local side = layout.useSideBySide(width, height, true, false)
		local p = layout.vertical(height, 42, 80, true, true, false, 40, side)
		layout.rotationPlacement(p, side, 40)
		local start = layout.initialOffset(p, height)
		assert(p.previewTop < start + height and p.previewBottom > start, item .. " preview must intersect the opening")
		local clueSide = layout.useSideBySide(width, height, true, true)
		local clue = layout.vertical(height, 42, 80, true, true, true, 80, clueSide)
		layout.rotationPlacement(clue, clueSide, 80)
		local scroll = layout.ensureActionsVisible(clue, height, 0, true)
		assert(clue.actionsTop >= scroll and clue.actionsTop + 72 <= scroll + height)
		local previewScroll = layout.ensureRotationVisible(clue, height, scroll, 0, 44)
		assert(clue.previewTop >= previewScroll and clue.previewTop + 44 <= previewScroll + height)
	end
end

-- A resize only corrects a clipped first line, never a deliberately deeper scroll.
local phone = layout.vertical(278, 42, 80, true, true, false, 40, true)
assert(phone.speechTop == 62)
assert(layout.revealClippedFirstLine(phone, 74, 20) == 62)
assert(layout.revealClippedFirstLine(phone, 69, 20) == 69)
assert(layout.revealClippedFirstLine(phone, 90, 20) == 90)
assert(layout.revealClippedFirstLine(phone, 150, 20) == 150)
assert(layout.revealClippedFirstLine(phone, 0, 20) == 0)
