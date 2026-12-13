local Layout = {}

-- Heights here are measured text boxes, including padding.
function Layout.vertical(viewportHeight, purseHeight, speechHeight, showPreview, showControls, showingClue)
	local speechTop = 12 + purseHeight + 8
	local controlsTop = speechTop + speechHeight + 8
	local contentTop = controlsTop + (showControls and 54 or 0)
	-- Keep the action row in the initial viewport on short landscape screens.
	if showPreview and viewportHeight <= 500 and not showingClue then
		local actionsTop = contentTop + 8
		local tipTop = actionsTop + 76
		local previewTop = tipTop + 44
		local previewBottom = previewTop + 160
		return {
			speechTop = speechTop, controlsTop = controlsTop,
			previewTop = previewTop, previewBottom = previewBottom,
			tipTop = tipTop, actionsTop = actionsTop,
			canvasHeight = math.max(viewportHeight, previewBottom + 12),
		}
	end
	local previewTop = contentTop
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

function Layout.scrollOffset(positions, viewportHeight, showingClue)
	local maxScroll = math.max(0, positions.canvasHeight - viewportHeight)
	if showingClue then
		if positions.actionsTop + 72 <= viewportHeight then return 0 end
		return math.clamp(positions.previewTop, 0, maxScroll)
	end
	return math.clamp(positions.actionsTop + 84 - viewportHeight, 0, maxScroll)
end

return Layout
