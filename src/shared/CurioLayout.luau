local Layout = {}
Layout.headerHeight = 60

-- Geometry for covering only the price prefix of the centered first message
-- line while its replacement is in the fixed header. A wrapped first line is
-- conservatively covered across its width; later lines remain available.
function Layout.tradePriceMask(width, height, textHeight, lineHeight, firstLineWidth, prefixWidth)
	local y = math.max(0, (height - textHeight) / 2)
	local wrapped = firstLineWidth > width
	local x = wrapped and 0 or math.max(0, (width - firstLineWidth) / 2 - 1)
	local maskWidth = wrapped and width or math.min(width - x, prefixWidth + 2)
	return x, y, math.max(0, maskWidth), math.min(lineHeight, math.max(0, height - y))
end

-- Keep the center of a landscape trade visible for the customer and item.
function Layout.tradeRail(width, height, speechHeight, buttonCount, helpOpen, purseHeight)
	local railWidth = math.clamp(math.floor(width * 0.30), 150, 190)
	local left = width - 14 - railWidth
	local speechTop = 8
	-- In the short landscape trade, recover room without shrinking targets.
	local actionGap = width < 700 and height <= 240 and buttonCount == 3 and 4 or 8
	local actionsTop = speechTop + speechHeight + actionGap
	local actionsHeight = buttonCount * 44 + math.max(0, buttonCount - 1) * actionGap
	local purseTop = actionsTop + actionsHeight + 8
	local declineTop = helpOpen and 132 or 8
	return {left = left, width = railWidth, speechTop = speechTop, actionsTop = actionsTop, actionGap = actionGap,
		actionsHeight = actionsHeight, purseTop = purseTop, declineTop = declineTop,
		canvasHeight = math.max(height, purseTop + purseHeight + 12, declineTop + 56)}
end

function Layout.tradePreview(width, height)
	return width / 2, height * 0.725, math.min(300, width * 0.32), math.min(220, height * 0.45)
end
-- At 560px, each of three 0.31-wide answer targets in the 44% column
-- remains at least 70px wide, including the music-box symbol pattern.
Layout.landscapeMinWidth = 560

function Layout.useSideBySide(width, height, showPreview, showingClue)
	return showPreview and width >= 700 and height <= 500 and showingClue
end

function Layout.useLandscapeAnswers(width, height, showPreview, showingClue, helpOpen)
	return showPreview and showingClue and width >= Layout.landscapeMinWidth and height >= 96 and height <= 500
end

function Layout.columns(sideBySide)
	if sideBySide then return 0.25, 0.44, 0.75, 0.44 end
	return 0.5, 0.7, 0.5, 0.96
end

function Layout.appraisalCompositionColumns()
	return 0.5, 0.44, 0.5, 0.96, 0.86, 0.24
end

function Layout.previewFirstColumns(sideTools)
	return 0.5, sideTools and 0.54 or 0.9
end

function Layout.avoidHelpPanel(width, center, span, panelRight)
	if width <= 0 then return center, span end
	local right = math.min(width, (center + span / 2) * width)
	local left = math.max(0, (center - span / 2) * width, panelRight + 8)
	if left >= right then return 1, 0 end
	return (left + right) / (2 * width), (right - left) / width
end

function Layout.expandHelpActions(positions, height)
	local oldHeight = positions.actionsHeight or 72
	local extra = math.max(0, height - oldHeight)
	if extra == 0 then return end
	local afterRow = positions.actionsTop + oldHeight
	for _, key in {"tipTop", "purseTop", "speechTop", "controlsTop"} do
		if positions[key] and positions[key] >= afterRow then positions[key] += extra end
	end
	positions.actionsHeight = height
	positions.canvasHeight += extra
end

function Layout.helpActionStack(width, span, sideTools, count, hasSymbols)
	local rowHeight = hasSymbols and 72 or 44
	local minimumWidth = hasSymbols and 70 or 44
	local vertical = not sideTools and count > 0 and width * span * 0.31 - 6 < minimumWidth
	return vertical, count * rowHeight + math.max(0, count - 1) * 8, rowHeight
end

function Layout.helpControls(width, panelRight, positions, foundVisible, clueBesideScene)
	local left = math.max(14, panelRight + 8)
	local available = math.max(0, width - 14 - left)
	local buttonWidth = math.min(88, available)
	if clueBesideScene then
		local foundY = positions.previewBottom + 8
		local foundWidth, foundHeight = math.min(150, available), 50
		if foundVisible then
			local afterFound = foundY + foundHeight + 8
			local extra = math.max(0, afterFound - positions.tipTop)
			local afterPreview = positions.previewBottom
			for _, key in {"tipTop", "actionsTop", "purseTop", "speechTop"} do
				if positions[key] and positions[key] >= afterPreview then positions[key] += extra end
			end
			positions.canvasHeight += extra
		end
		return width - 14 - buttonWidth, buttonWidth, foundWidth, foundY, foundHeight
	end
	local foundWidth = math.min(150, math.max(0, available - buttonWidth - 8))
	local foundY, foundHeight = positions.controlsTop, 50
	if foundVisible and foundWidth < 70 then
		foundWidth = math.min(150, available)
		foundHeight = foundWidth < 70 and 70 or 50
		foundY = positions.controlsTop + 52
		local extra = foundHeight + 8
		local afterButton = positions.controlsTop + 44
		for _, key in {"previewTop", "previewBottom", "tipTop", "actionsTop", "purseTop", "speechTop"} do
			if positions[key] and positions[key] >= afterButton then positions[key] += extra end
		end
		positions.canvasHeight += extra
	end
	return left, buttonWidth, foundWidth, foundY, foundHeight
end

-- Heights here are measured text boxes, including padding.
function Layout.vertical(viewportHeight, purseHeight, speechHeight, showPreview, showControls, showingClue, tipHeight, sideBySide, viewportWidth, needsPriceGuidance, helpOpen, landscapeAnswers, landscapeRow, landscapeAnswerHeight)
	tipHeight = tipHeight or 40
	local speechTop = 12 + purseHeight + 8
	local controlsTop = speechTop + speechHeight + 8
	local contentTop = controlsTop + (showControls and 54 or 0)
	if landscapeAnswers then
		local top = contentTop + 8
		local rowHeight = math.max(72, landscapeAnswerHeight or 72)
		local actionsHeight = landscapeRow and 48 or 3 * rowHeight + 2 * 8
		-- Leave a visible lower margin for platform insets and scaled clipping.
		local previewHeight = math.min(190, math.max(80, viewportHeight - 76))
		local previewBottom = top + previewHeight
		local tipTop = top
		local actionsTop = top + math.max(previewHeight + 8, tipHeight + 8, viewportHeight - 68)
		return {
			speechTop = speechTop, controlsTop = controlsTop,
			previewTop = top, previewBottom = previewBottom,
			tipTop = tipTop, actionsTop = actionsTop, actionsHeight = actionsHeight,
			sideBySide = true, landscapeAnswers = true, landscapeRow = landscapeRow, landscapeRowHeight = rowHeight,
			canvasHeight = math.max(viewportHeight, previewBottom + 12, tipTop + tipHeight + 12, actionsTop + actionsHeight + 24),
		}
	end
	if showPreview and showingClue and viewportWidth and (viewportWidth <= 500 or (helpOpen and viewportWidth < 700 and viewportHeight <= 260)) then
		local previewTop = math.min(56, math.max(48, viewportHeight * 0.1))
		local previewBottom = previewTop + math.min(260, math.max(80, viewportHeight - previewTop - tipHeight - 84), math.max(80, viewportWidth * 0.86))
		local tipTop = previewBottom + 4
		local actionsTop = tipTop + tipHeight + 8
		local purseTop = actionsTop + 80
		speechTop = purseTop + purseHeight + 8
		return {
			speechTop = speechTop, controlsTop = 0, purseTop = purseTop,
			previewTop = previewTop, previewBottom = previewBottom, previewFirst = true,
			tipTop = tipTop, actionsTop = actionsTop,
			canvasHeight = math.max(viewportHeight, speechTop + speechHeight + 12),
		}
	end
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
		local portrait = viewportWidth and viewportWidth < 600 and viewportHeight >= 320
		local previewTop = portrait and math.min(220, viewportHeight * 0.32) or math.min(80, math.max(8, viewportHeight * 0.25))
		previewTop = math.min(previewTop, math.max(0, viewportHeight - 80))
		local sideTools = (viewportWidth or 0) >= 600 and viewportHeight >= 160 and not needsPriceGuidance
		local reserved = sideTools and 8 or 52
		local previewBottom = previewTop + math.min(260, math.max(80, viewportHeight - previewTop - reserved), math.max(80, (viewportWidth or 320) * 0.86))
		local actionsTop = sideTools and 8 or previewBottom + 8
		local purseTop = math.max(previewBottom, actionsTop + (sideTools and 148 or 44)) + 8
		speechTop = purseTop + purseHeight + 8
		controlsTop = speechTop + speechHeight + 8
		local tipTop = controlsTop + (showControls and 54 or 0) + 8
		local guidanceBeforeActions = needsPriceGuidance and (not viewportWidth or viewportWidth < Layout.landscapeMinWidth)
		if guidanceBeforeActions then actionsTop = tipTop + tipHeight + 8 end
		return {
			speechTop = speechTop, controlsTop = controlsTop,
			previewTop = previewTop, previewBottom = previewBottom,
			tipTop = tipTop, actionsTop = actionsTop, previewFirst = true,
			purseTop = purseTop, actionsHeight = sideTools and 148 or 44, sideTools = sideTools, guidanceBeforeActions = guidanceBeforeActions,
			canvasHeight = math.max(viewportHeight, actionsTop + 56, tipTop + tipHeight + 12),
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
	local actionHeight = positions.actionsHeight or 72
	if showingClue then
		if positions.actionsTop + actionHeight <= viewportHeight then return 0 end
		return math.clamp(positions.previewTop, 0, maxScroll)
	end
	return math.clamp(positions.actionsTop + actionHeight + 12 - viewportHeight, 0, maxScroll)
end

function Layout.actionsIntersectViewport(positions, viewportHeight, scroll)
	return positions.actionsTop < scroll + viewportHeight and positions.actionsTop + (positions.actionsHeight or 72) > scroll
end

function Layout.initialOffset(positions, viewportHeight)
	if positions.previewFirst then return 0 end
	local clipped = (positions.sideBySide and positions.previewBottom or positions.actionsTop + (positions.actionsHeight or 72)) - viewportHeight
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

function Layout.ensurePreviewVisible(positions, viewportHeight, currentScroll)
	local maxScroll = math.max(0, positions.canvasHeight - viewportHeight)
	local current = math.clamp(currentScroll, 0, maxScroll)
	if positions.previewTop >= current and positions.previewBottom <= current + viewportHeight then return current end
	if positions.previewTop < current or positions.previewBottom - positions.previewTop > viewportHeight then
		return math.clamp(positions.previewTop, 0, maxScroll)
	end
	return math.clamp(positions.previewBottom - viewportHeight, 0, maxScroll)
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
	local actionHeight = positions.actionsHeight or 72
	if positions.landscapeAnswers then
		local rowEnd = positions.actionsTop + actionHeight
		local margin = rowEnd - positions.tipTop <= viewportHeight - 20 and 20 or 0
		if positions.tipTop >= current and rowEnd <= current + viewportHeight - margin then return current end
		return math.clamp(positions.tipTop, 0, maxScroll)
	end
	if positions.guidanceBeforeActions and positions.actionsTop + actionHeight - positions.tipTop <= viewportHeight then
		if positions.tipTop >= current and positions.actionsTop + actionHeight <= current + viewportHeight then return current end
		return math.clamp(positions.tipTop, 0, maxScroll)
	end
	if positions.sideBySide and viewportHeight >= positions.previewBottom - positions.previewTop then
		if positions.previewTop >= current and positions.previewBottom <= current + viewportHeight then return current end
		if positions.previewTop < current then return math.clamp(positions.previewTop, 0, maxScroll) end
		return math.clamp(positions.previewBottom - viewportHeight, 0, maxScroll)
	end
	if positions.actionsTop >= current and positions.actionsTop + actionHeight <= current + viewportHeight then return current end
	if showingClue and positions.actionsTop + actionHeight - positions.previewTop <= viewportHeight then
		return math.clamp(positions.previewTop, 0, maxScroll)
	end
	if positions.actionsTop < current then return math.clamp(positions.actionsTop, 0, maxScroll) end
	return math.clamp(positions.actionsTop + actionHeight - viewportHeight, 0, maxScroll)
end

return Layout
