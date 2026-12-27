local Badge = {}

-- Entry controls occupy the left side in compact landscape, and the right
-- side otherwise. Keep the summary on the opposite side in that top row.
function Badge.layout(width, height, measuredWidth)
	local compact = width >= 320 and width <= 800 and height <= 500 and width > height
	local available = math.max(0, math.floor(width / 2 - 28))
	local wanted = math.ceil(measuredWidth) + 16
	local badgeWidth = math.min(wanted, available)
	return {
		x = compact and width - 14 - badgeWidth or 14,
		y = 14,
		width = badgeWidth,
		height = 26,
		fits = badgeWidth >= wanted,
	}
end

function Badge.visible(onScreen, distance, blocked, width, height)
	return onScreen and distance <= 45 and not blocked and width >= 320 and height >= 120
end

return Badge
