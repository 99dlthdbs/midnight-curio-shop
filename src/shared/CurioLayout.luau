local Layout = {}
Layout.headerHeight = 60

function Layout.useSideBySide(width, height, showPreview, showingClue)
	return showPreview and width >= 700 and height <= 500 and showingClue
end

function Layout.columns(sideBySide)
	if sideBySide then return 0.25, 0.44, 0.75, 0.44 end
	return 0.5, 0.7, 0.5, 0.96
end

-- Keep all rotation controls next to the model, including on short screens.
function Layout.rotationPlacement(positions, sideBySide, tipHeight, viewportWidth)
	local controlHeight = positions.rotationHeight or 200
	local extra = math.max(0, positions.previewTop + controlHeight - positions.previewBottom)
	if not sideBySide and not positions.previewFirst and positions.tipTop >= positions.previewBottom then
		positions.tipTop += extra
		positions.actionsTop += extra
	end
	positions.canvasHeight = math.max(positions.canvasHeight, positions.previewTop + controlHeight + 12,
		positions.actionsTop + 84, positions.tipTop + tipHeight + 12)
	if positions.previewFirst then
		local width = viewportWidth or 320
		local controlWidth = positions.rotationGrid and math.clamp(96 / width, 0.16, 0.32) or 0.32
		local previewWidth = 0.90 - controlWidth
		return 0.04 + previewWidth / 2, previewWidth, 0.96 - controlWidth / 2, controlWidth
	end
	if sideBySide then return 0.16, 0.26, 0.39, 0.16 end
	return 0.34, 0.60, 0.82, 0.32
end

function Layout.rotationButton(index, grid)
	if grid then
		local column = (index - 1) % 2
		return column * 0.5, column * 4, math.floor((index - 1) / 2) * 52, 0.5, -4
	end
	return 0, 0, (index - 1) * 52, 1, 0
end

function Layout.ensureRotationVisible(positions, viewportHeight, currentScroll, buttonOffset, buttonHeight)
	local maxScroll = math.max(0, positions.canvasHeight - viewportHeight)
	local current = math.clamp(currentScroll, 0, maxScroll)
	local buttonTop = positions.previewTop + buttonOffset
	local buttonBottom = buttonTop + buttonHeight
	if buttonTop >= current and buttonBottom <= current + viewportHeight then return current end
	local groupBottom = math.max(positions.previewBottom, positions.previewTop + (positions.rotationHeight or 200))
	if groupBottom - positions.previewTop <= viewportHeight then
		if positions.previewTop < current then return math.clamp(positions.previewTop, 0, maxScroll) end
		return math.clamp(groupBottom - viewportHeight, 0, maxScroll)
	end
	if buttonTop < current then return math.clamp(buttonTop, 0, maxScroll) end
	return math.clamp(buttonBottom - viewportHeight, 0, maxScroll)
end

-- Heights here are measured text boxes, including padding.
function Layout.vertical(viewportHeight, purseHeight, speechHeight, showPreview, showControls, showingClue, tipHeight, sideBySide, viewportWidth)
	tipHeight = tipHeight or 40
	local speechTop = 12 + purseHeight + 8
	local controlsTop = speechTop + speechHeight + 8
	local contentTop = controlsTop + (showControls and 54 or 0)
	if showPreview and sideBySide then
		local previewTop = contentTop + 8
		local previewBottom = previewTop + 160
		local actionsTop = previewTop
		local tipTop = actionsTop + 76
		return {
			speechTop = speechTop, controlsTop = controlsTop,
			previewTop = previewTop, previewBottom = previewBottom,
			tipTop = tipTop, actionsTop = actionsTop, sideBySide = true,
			canvasHeight = math.max(viewportHeight, previewBottom + 12, tipTop + tipHeight + 12),
		}
	end
	-- Keep the item in view first when a short screen cannot fit the full panel.
	if showPreview and not showingClue and (viewportHeight <= 500 or (viewportWidth and viewportWidth <= 500)) then
		local previewTop = 8
		local previewBottom = previewTop + math.min(260, math.max(80, viewportHeight - 16), math.max(80, (viewportWidth or 320) * 0.58))
		local rotationGrid = (viewportWidth or 320) >= 300
		local rotationHeight = rotationGrid and 96 or 200
		local purseTop = math.max(previewBottom, previewTop + rotationHeight) + 8
		speechTop = purseTop + purseHeight + 8
		controlsTop = speechTop + speechHeight + 8
		local tipTop = controlsTop + (showControls and 54 or 0) + 8
		local actionsTop = tipTop + tipHeight + 8
		return {
			speechTop = speechTop, controlsTop = controlsTop,
			previewTop = previewTop, previewBottom = previewBottom,
			tipTop = tipTop, actionsTop = actionsTop, previewFirst = true,
			purseTop = purseTop, rotationGrid = rotationGrid, rotationHeight = rotationHeight,
			canvasHeight = math.max(viewportHeight, actionsTop + 84),
		}
	end
	-- Keep the action row in the initial viewport on short landscape screens.
	if showPreview and viewportHeight <= 500 and not showingClue then
		local actionsTop = contentTop + 8
		local tipTop = actionsTop + 76
		local previewTop = tipTop + tipHeight + 4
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
	local actionsTop = showPreview and previewBottom + tipHeight + 8 or previewBottom + 8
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

function Layout.actionsIntersectViewport(positions, viewportHeight, scroll)
	return positions.actionsTop < scroll + viewportHeight and positions.actionsTop + 72 > scroll
end

function Layout.initialOffset(positions, viewportHeight)
	if positions.previewFirst then return 0 end
	local clipped = (positions.sideBySide and positions.previewBottom or positions.actionsTop + 72) - viewportHeight
	if positions.sideBySide then
		return math.clamp(clipped, 0, math.min(positions.speechTop, math.max(0, positions.canvasHeight - viewportHeight)))
	end
	-- A small correction reveals the row without skipping a long introduction.
	if clipped > 0 and clipped <= 48 then
		return math.clamp(clipped, 0, math.max(0, positions.canvasHeight - viewportHeight))
	end
	return 0
end

function Layout.shouldRefocusOnResize(rowWasVisible, showingClue, userScrolled)
	return not userScrolled and (rowWasVisible or showingClue)
end

function Layout.ensureMessageStartVisible(positions, viewportHeight, currentScroll)
	local maxScroll = math.max(0, positions.canvasHeight - viewportHeight)
	local current = math.clamp(currentScroll, 0, maxScroll)
	if positions.speechTop >= current and positions.speechTop < current + viewportHeight then return current end
	return math.clamp(positions.speechTop, 0, maxScroll)
end

function Layout.revealClippedFirstLine(positions, currentScroll, lineHeight)
	local firstLineTop = positions.speechTop + 8
	if currentScroll > firstLineTop and currentScroll < firstLineTop + lineHeight then
		return positions.speechTop
	end
	return currentScroll
end

-- Preserve the reading position unless the action row became clipped on resize.
function Layout.ensureActionsVisible(positions, viewportHeight, currentScroll, showingClue)
	local maxScroll = math.max(0, positions.canvasHeight - viewportHeight)
	local current = math.clamp(currentScroll, 0, maxScroll)
	if positions.sideBySide and viewportHeight >= positions.previewBottom - positions.previewTop then
		if positions.previewTop >= current and positions.previewBottom <= current + viewportHeight then return current end
		if positions.previewTop < current then return math.clamp(positions.previewTop, 0, maxScroll) end
		return math.clamp(positions.previewBottom - viewportHeight, 0, maxScroll)
	end
	if positions.actionsTop >= current and positions.actionsTop + 72 <= current + viewportHeight then return current end
	if showingClue and positions.actionsTop + 72 - positions.previewTop <= viewportHeight then
		return math.clamp(positions.previewTop, 0, maxScroll)
	end
	if positions.actionsTop < current then return math.clamp(positions.actionsTop, 0, maxScroll) end
	return math.clamp(positions.actionsTop + 72 - viewportHeight, 0, maxScroll)
end

return Layout
