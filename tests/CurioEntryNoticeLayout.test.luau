-- Test actual entry UI wiring with deterministic size and text doubles, not a render.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find('local start = makeButton(gui, "OpenAppraisal"', 1, true))
local last = assert(source:find('\n-- The shop remains visible:', first, true))
local function dim(xs, xo, ys, yo) return {X = {Scale = xs, Offset = xo}, Y = {Scale = ys, Offset = yo}} end
local function signal() return {Connect = function() end} end
local function node(text)
	return {Text = text, TextSize = 16, Font = "font", AbsoluteSize = {X = 0},
		GetPropertyChangedSignal = function() return signal() end}
end
for _, width in {320, 565, 677, 1081} do
	for _, text in {"손님: 이 물건 좀 봐 주실래요?", "진행 중인 거래를 살펴보세요.", "연결을 확인하고 있어요. 잠시 기다려 주세요."} do
		local button, label, limits = nil, nil, {}
		local env = {
			gui = {}, palette = {cream = "cream"}, rounded = function() end,
			makeButton = function(_, _, value) button = node(value) return button end,
			textLabel = function(_, _, value) label = node(value) return label end,
			Instance = {new = function() local result = {} table.insert(limits, result) return result end},
			Vector2 = {new = function(x, y) return {X = x, Y = y} end},
			UDim2 = {new = dim},
			TextService = {GetTextSize = function(_, value, size, _, bounds)
				return {Y = math.max(1, math.ceil(utf8.len(value) * size / bounds.X)) * 20}
			end},
		}
		local resize = luau.load(source:sub(first, last - 1) .. "\nreturn resizeIntro", {environment = env})()
		label.Text = text
		local buttonWidth = math.min(width * button.Size.X.Scale, limits[1].MaxSize.X)
		local labelWidth = math.min(width * label.Size.X.Scale, limits[2].MaxSize.X)
		label.AbsoluteSize.X = labelWidth
		resize()
		assert(button.AnchorPoint.X == 1 and label.AnchorPoint.X == 1)
		assert(width + button.Position.X.Offset - buttonWidth >= width * 0.5, "entry control covers the central display")
		assert(width + label.Position.X.Offset - labelWidth >= width * 0.5, "entry notice covers the central display")
		assert(buttonWidth >= 44 and button.Size.Y.Offset >= 44 and label.Size.Y.Offset >= 42)
		assert(label.Position.Y.Offset >= button.Position.Y.Offset + button.Size.Y.Offset)
		assert(label.Size.Y.Offset >= env.TextService:GetTextSize(text, 16, "font", {X = labelWidth - 12}).Y + 12,
			"wrapped notice must fit the measured height")
	end
end
do
	local a = assert(source:find("figma.layoutEntryNotice = function()", 1, true))
	local b = assert(source:find('\nviewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(figma.layoutEntryNotice)', a, true))
	local env = {figma = {}, viewportMeasure = {AbsoluteSize = {}}, start = {}, intro = {},
		Vector2 = {new = function(x, y) return {X = x, Y = y} end}, UDim2 = {new = dim}}
	luau.load(source:sub(a, b - 1), {environment = env})()
	for _, size in {{565, 338}, {677, 338}, {1081, 660}, {320, 568}, {677, 338}} do
		env.viewportMeasure.AbsoluteSize = {X = size[1], Y = size[2]}
		env.figma.layoutEntryNotice()
		local left = size[1] >= 320 and size[1] <= 800 and size[2] <= 500 and size[1] > size[2]
		assert(env.start.AnchorPoint.X == (left and 0 or 1) and env.intro.AnchorPoint.X == (left and 0 or 1))
		assert(env.start.Position.X.Offset == (left and 14 or -14) and env.intro.Position.X.Offset == (left and 14 or -14))
	end
end
print("CurioEntryNoticeLayout: edge placement, hit size and wrapped text passed with doubles")
