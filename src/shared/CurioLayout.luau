local Layout = {}

-- Heights here are measured text boxes, including padding.
function Layout.vertical(viewportHeight, purseHeight, speechHeight)
	local speechTop = 12 + purseHeight + 8
	local controlsTop = speechTop + speechHeight + 8
	local previewTop = controlsTop + 54
	local previewBottom = math.max(previewTop + 160, viewportHeight - 132)
	return {
		speechTop = speechTop, controlsTop = controlsTop,
		previewTop = previewTop, previewBottom = previewBottom,
		tipTop = previewBottom + 4, actionsTop = previewBottom + 48,
		canvasHeight = previewBottom + 132,
	}
end

return Layout
