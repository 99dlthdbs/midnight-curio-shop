local layout = require("../src/shared/CurioLayout")

for _, size in { { 320, 42, 80 }, { 320, 70, 180 }, { 402, 42, 46 }, { 402, 42, 80 }, { 568, 42, 80 }, { 900, 42, 46 } } do
	local height, purse, speech = size[1], size[2], size[3]
	local p = layout.vertical(height, purse, speech, true, true)
	assert(p.speechTop >= 12 + purse)
	assert(p.controlsTop >= p.speechTop + speech)
	assert(p.previewTop >= p.controlsTop + 50)
	assert(p.previewBottom - p.previewTop >= 160)
	if height <= 500 then
		assert(p.actionsTop >= p.controlsTop + 54)
		assert(p.tipTop >= p.actionsTop + 72 and p.previewTop >= p.tipTop + 40)
		assert(p.canvasHeight >= p.previewBottom)
	else
		assert(p.tipTop >= p.previewBottom and p.actionsTop >= p.tipTop + 40)
		assert(p.actionsTop >= p.canvasHeight - height and p.actionsTop + 72 <= p.canvasHeight)
	end
	assert(p.canvasHeight >= p.actionsTop + 72)
	assert(p.canvasHeight >= height)
	if height == 402 then
		-- iPhone landscape: the action row must be visible before scrolling.
		assert(p.actionsTop >= 0 and p.actionsTop + 72 <= height)
	end
	for _, showControls in { false, true } do
		local compact = layout.vertical(height, purse, speech, false, showControls)
		assert(compact.previewBottom == compact.previewTop)
		assert(compact.actionsTop == compact.controlsTop + (showControls and 54 or 0) + 8)
		assert(compact.canvasHeight >= height and compact.canvasHeight >= compact.actionsTop + 84)
		assert(compact.actionsTop >= compact.canvasHeight - height)
	end
end
print("CurioLayout: vertical layout scenarios passed")
