local layout = require("../src/shared/CurioLayout")

for _, size in { { 320, 42, 80 }, { 320, 70, 180 }, { 568, 42, 80 }, { 900, 42, 46 } } do
	local height, purse, speech = size[1], size[2], size[3]
	local p = layout.vertical(height, purse, speech)
	assert(p.speechTop >= 12 + purse)
	assert(p.controlsTop >= p.speechTop + speech)
	assert(p.previewTop >= p.controlsTop + 50)
	assert(p.previewBottom - p.previewTop >= 160)
	assert(p.tipTop >= p.previewBottom and p.actionsTop >= p.tipTop + 40)
	assert(p.canvasHeight >= p.actionsTop + 72)
	assert(p.canvasHeight >= height)
	-- At the bottom scroll position the complete action row is in view.
	assert(p.actionsTop >= p.canvasHeight - height and p.actionsTop + 72 <= p.canvasHeight)
end
print("CurioLayout: vertical layout scenarios passed")
