local Layout = {}

-- Heights here are measured text boxes, including padding.
function Layout.vertical(viewportHeight, purseHeight, speechHeight, showPreview, showControls)
	local speechTop = 12 + purseHeight + 8
	local controlsTop = speechTop + speechHeight + 8
	local previewTop = controlsTop + (showControls and 54 or 0)
	local previewBottom = showPreview and math.max(previewTop + 160, viewportHeight - 132) or previewTop
	local tipTop = previewBottom + 4
	local actionsTop = showPreview and previewBottom + 48 or previewBottom + 8
	return {
		speechTop = speechTop, controlsTop = controlsTop,
		previewTop = previewTop, previewBottom = previewBottom,
		tipTop = tipTop, actionsTop = actionsTop,
		canvasHeight = math.max(viewportHeight, actionsTop + 84),
	}
end

return Layout
