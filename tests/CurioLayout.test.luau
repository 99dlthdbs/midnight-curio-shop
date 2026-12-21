local layout = require("../src/shared/CurioLayout")

for _, size in { { 260, 70, 180 }, { 320, 42, 80 }, { 320, 70, 180 }, { 342, 42, 46 }, { 402, 42, 46 }, { 402, 42, 80 }, { 568, 42, 80 }, { 900, 42, 46 } } do
	local height, purse, speech = size[1], size[2], size[3]
	local p = layout.vertical(height, purse, speech, true, true)
	assert(p.speechTop >= 12 + purse)
	assert(p.controlsTop >= p.speechTop + speech)
	assert(p.previewBottom - p.previewTop >= 80)
	if p.previewFirst then
		assert(p.speechTop >= p.purseTop + purse and p.purseTop >= p.previewBottom)
		assert(p.tipTop >= p.controlsTop + 54 and p.actionsTop >= p.previewBottom)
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
	local actionHeight = p.actionsHeight or 72
	assert(p.canvasHeight >= p.actionsTop + actionHeight)
	assert(p.canvasHeight >= height)
	local actionScroll = layout.scrollOffset(p, height, false)
	assert(actionScroll >= 0 and actionScroll <= p.canvasHeight - height)
	assert(p.actionsTop >= actionScroll and p.actionsTop + actionHeight <= actionScroll + height)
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
-- Calculated stage sizes only, not a claim that these are real device sizes.
for _, height in {96, 120} do
	local sideBySide = layout.useLandscapeAnswers(640, height, true, true, false)
	local p = layout.vertical(height, 42, 46, true, true, true, 60, sideBySide, 640, false, false, true, true)
	local scroll = layout.ensureActionsVisible(p, height, 0, true)
	assert(sideBySide and p.tipTop == scroll and p.previewBottom <= scroll + height)
	assert(p.actionsTop + p.actionsHeight <= p.canvasHeight)
end
local tiny = layout.vertical(260, 42, 80, true, true, true)
local tinyScroll = layout.scrollOffset(tiny, 260, true)
assert(tiny.previewTop >= tinyScroll and tiny.previewBottom <= tinyScroll + 260)
assert(tiny.actionsTop + 72 <= tiny.canvasHeight)
local long = layout.vertical(320, 70, 180, true, true, false)
local scrolled = layout.ensureActionsVisible(long, 320, 0, false)
assert(long.actionsTop >= scrolled and long.actionsTop + long.actionsHeight <= scrolled + 320)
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

-- In a very short viewport a long price tip and action row cannot both fit.
-- Price help is fixed in the header, so the user can open it at the action row.
local extreme = layout.vertical(96, 42, 80, true, true, false, 170, false, 320, true)
local extremeScroll = layout.ensureActionsVisible(extreme, 96, 0, false)
assert(extreme.guidanceBeforeActions and extreme.tipTop < extremeScroll)
assert(extreme.actionsTop >= extremeScroll and extreme.actionsTop + extreme.actionsHeight <= extremeScroll + 96)

-- Opening uses the actual available stage, with separated, reachable tool targets.
for _, dimensions in { {772, 196}, {568, 196}, {390, 342}, {360, 520}, {320, 196} } do
	local width, height = dimensions[1], dimensions[2]
	local p = layout.vertical(height, 42, 80, true, true, false, 40, false, width, false)
	assert(p.previewFirst and p.previewTop >= 0 and p.previewBottom <= height)
	if width < 600 and height >= 320 then assert(p.previewTop >= height * 0.32) end
	assert(p.actionsTop >= 0 and p.actionsTop + p.actionsHeight <= height)
	if p.sideTools then
		assert(width * 0.2 >= 44 and p.actionsHeight >= 3 * 44 + 2 * 8)
		local center, span = layout.previewFirstColumns(true)
		assert(center == 0.5 and center + span / 2 < 0.88 - 0.2 / 2)
		assert(width * span >= p.previewBottom - p.previewTop, "the preview must not be made narrower than tall")
	else
		local center, span = layout.previewFirstColumns(false)
		assert(center == 0.5 and span == 0.9)
		assert(p.actionsTop >= p.previewBottom and width * 0.96 * 0.31 - 6 >= 44)
	end
	local explained = layout.vertical(height, 42, 80, true, true, false, 80, false, width, true)
	if width >= layout.landscapeMinWidth then
		assert(not explained.guidanceBeforeActions and explained.actionsTop >= explained.previewBottom and explained.actionsTop + explained.actionsHeight <= height)
		assert(explained.tipTop >= explained.actionsTop + explained.actionsHeight, "price and discovered clues stay reachable after the tools")
	else
		assert(explained.guidanceBeforeActions and explained.actionsTop >= explained.tipTop + 80)
	end
	local offset = layout.ensureActionsVisible(explained, height, 0, false)
	assert(explained.actionsTop >= offset and explained.actionsTop + explained.actionsHeight <= offset + height)
	if explained.guidanceBeforeActions and explained.actionsHeight + 88 <= height then assert(explained.tipTop >= offset) end
end

for _, height in {196, 520} do
	local clue = layout.vertical(height, 42, 100, true, true, true, 80, false, 360)
	assert(clue.controlsTop + 44 <= clue.previewTop)
	assert(clue.tipTop >= clue.previewBottom and clue.actionsTop >= clue.tipTop + 80)
	local scroll = layout.ensureActionsVisible(clue, height, 0, true)
	assert(clue.actionsTop >= scroll and clue.actionsTop + 72 <= scroll + height)
	local previewScroll = layout.ensurePreviewVisible(clue, height, scroll)
	assert(clue.previewTop >= previewScroll and clue.previewTop < previewScroll + height)
	if height == 520 then assert(clue.previewBottom <= height and clue.actionsTop + 72 <= height) end
end

for _, height in {200, 260, 508, 568} do
	for _, tipHeight in {40, 90, 170, 230} do
		local clue = layout.vertical(height, 42, 80, true, true, true, tipHeight)
		assert(clue.actionsTop >= clue.tipTop + tipHeight + 4)
		assert(clue.canvasHeight >= clue.actionsTop + 72)
		local bottom = clue.canvasHeight - height
		assert(clue.actionsTop >= bottom and clue.actionsTop + 72 <= bottom + height)
		local normal = layout.vertical(height, 42, 80, true, true, false, tipHeight)
		if normal.previewFirst then assert(normal.actionsTop >= normal.previewBottom)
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
		assert(p.actionsTop >= actionScroll and p.actionsTop + (p.actionsHeight or 72) <= actionScroll + height)
		assert(not layout.shouldRefocusOnResize(true, clue, true))
	end
end

-- A compact opening must show the item, and scrolling must still reach its guidance and actions.
for _, dimensions in { {772, 196, 80}, {772, 196, 180}, {568, 200, 80}, {568, 260, 80}, {699, 320, 120}, {320, 260, 80}, {874, 200, 180} } do
	local width, height, speechHeight = dimensions[1], dimensions[2], dimensions[3]
	local side = layout.useSideBySide(width, height, true)
	local p = layout.vertical(height, 42, speechHeight, true, true, false, 40, side)
	local scroll = layout.initialOffset(p, height)
	local visible = math.max(0, math.min(p.previewBottom, scroll + height) - math.max(p.previewTop, scroll))
	assert(visible >= 80, "compact opening must reveal the item preview")
	local messageScroll = layout.ensureMessageStartVisible(p, height, p.canvasHeight - height)
	assert(p.speechTop >= messageScroll and p.speechTop < messageScroll + height)
	local recoveryScroll = layout.ensureMessageStartVisible(p, height, 0)
	assert(p.speechTop >= recoveryScroll and p.speechTop < recoveryScroll + height)
	assert(p.controlsTop >= p.speechTop + speechHeight)
	assert(p.speechTop >= p.purseTop + 42)
	local actionScroll = layout.ensureActionsVisible(p, height, 0, false)
	assert(p.actionsTop >= actionScroll and p.actionsTop + p.actionsHeight <= actionScroll + height)
end

-- Entering each item starts at the preview; selecting a clue and rotating the device stay scrollable.
for _, item in {"musicBox", "pocketWatch"} do
	for _, dimensions in { {772, 196}, {360, 640}, {772, 196} } do
		local width, height = dimensions[1], dimensions[2]
		local side = layout.useSideBySide(width, height, true, false)
		local p = layout.vertical(height, 42, 80, true, true, false, 40, side)
		local start = layout.initialOffset(p, height)
		assert(p.previewTop < start + height and p.previewBottom > start, item .. " preview must intersect the opening")
		local clueSide = layout.useSideBySide(width, height, true, true)
		local clue = layout.vertical(height, 42, 80, true, true, true, 80, clueSide)
		local scroll = layout.ensureActionsVisible(clue, height, 0, true)
		assert(clue.actionsTop >= scroll and clue.actionsTop + 72 <= scroll + height)
		local previewScroll = layout.ensurePreviewVisible(clue, height, scroll)
		assert(clue.previewTop >= previewScroll and clue.previewTop < previewScroll + height)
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

-- Longer introductions retain a scrollable message and unobstructed controls.
for _, dimensions in { {320, 260}, {390, 640}, {874, 342} } do
	local width, height = dimensions[1], dimensions[2]
	local side = layout.useSideBySide(width, height, true)
	for _, speechHeight in {100, 180, 240} do
		local p = layout.vertical(height, 42, speechHeight, true, true, false, 80, side)
		assert(p.controlsTop >= p.speechTop + speechHeight)
		if not p.previewFirst then assert(p.actionsTop >= p.speechTop + speechHeight) end
		assert(layout.initialOffset(p, height) <= p.speechTop)
		local scroll = layout.ensureActionsVisible(p, height, 0, false)
		assert(p.actionsTop >= scroll and p.actionsTop + (p.actionsHeight or 72) <= scroll + height)
		assert(p.speechTop + speechHeight <= p.canvasHeight)
	end
end
