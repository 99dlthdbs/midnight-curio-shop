local Badge = require("../src/shared/CurioDisplayBadge")

-- The entry control is at the opposite edge and at most 45% or 260px wide.
for _, viewport in {{565, 338}, {677, 338}, {1081, 660}} do
	local width, height = viewport[1], viewport[2]
	local badge = Badge.layout(width, height, 152) -- measured maximum count at 14px
	local startWidth = math.min(width * 0.45, 260)
	assert(badge.fits and badge.width >= 168 and badge.y == 14 and badge.height == 26)
	if width <= 800 then
		assert(badge.x >= 14 + startWidth, "badge overlaps compact entry")
	else
		assert(badge.x + badge.width <= width - 14 - startWidth, "badge overlaps desktop entry")
	end
	assert(Badge.visible(true, 45, false, width, height))
	assert(not Badge.visible(true, 45.01, false, width, height))
	assert(not Badge.visible(true, 10, true, width, height))
	assert(not Badge.visible(false, 10, false, width, height))
end
assert(not Badge.layout(320, 200, 152).fits)
assert(not Badge.visible(true, 10, false, 319, 200))
print("CurioDisplayBadge: layout, visibility, range and obstruction passed")
