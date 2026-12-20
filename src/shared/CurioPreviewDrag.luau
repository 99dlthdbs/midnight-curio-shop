-- Track one pointer independently of Roblox input objects and screen size.
local Drag = {}
Drag.__index = Drag

function Drag.new()
	return setmetatable({}, Drag)
end

function Drag:begin(pointer, x, y)
	if self.pointer ~= nil then return false end
	self.pointer, self.x, self.y = pointer, x, y
	return true
end

function Drag:move(pointer, x, y, inside)
	if self.pointer ~= pointer then return nil end
	if not inside then self:cancel() return nil end
	local dx, dy = x - self.x, y - self.y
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
end

return Drag
