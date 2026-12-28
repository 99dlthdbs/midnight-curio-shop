-- Track one pointer independently of Roblox input objects and screen size.
local Drag = {}
Drag.__index = Drag

function Drag.new()
	return setmetatable({}, Drag)
end

function Drag:begin(pointer, x, y)
	if self.pointer ~= nil then return false end
	self.pointer, self.x, self.y = pointer, x, y
	self.startX, self.startY, self.moved = x, y, false
	return true
end

function Drag:move(pointer, x, y)
	if self.pointer ~= pointer then return nil end
	local dx, dy = x - self.x, y - self.y
	if (x - self.startX)^2 + (y - self.startY)^2 > 8^2 then self.moved = true end
	self.x, self.y = x, y
	return dx, dy
end

function Drag:finish(pointer)
	if self.pointer ~= pointer then return false end
	self:cancel()
	return true
end

function Drag:cancel()
	self.pointer, self.x, self.y = nil, nil, nil
	self.startX, self.startY, self.moved = nil, nil, nil
end

function Drag.contains(camera, size, marks, normal, x, y)
	if size.X <= 0 or size.Y <= 0 or #marks == 0 then return false end
	local center = marks[1].Position
	local towardCamera = camera.CFrame.Position - center
	if towardCamera.Magnitude == 0 or normal:Dot(towardCamera.Unit) <= 0.2 then return false end
	local focal = size.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
	local left, right, top, bottom = math.huge, -math.huge, math.huge, -math.huge
	for _, mark in marks do
		local p = camera.CFrame:PointToObjectSpace(mark.Position)
		if p.Z >= -0.01 then return false end
		local px, py = size.X / 2 + focal * p.X / -p.Z, size.Y / 2 - focal * p.Y / -p.Z
		left, right = math.min(left, px), math.max(right, px)
		top, bottom = math.min(top, py), math.max(bottom, py)
	end
	local padding = 14
	return x >= left - padding and x <= right + padding and y >= top - padding and y <= bottom + padding
end


return Drag
