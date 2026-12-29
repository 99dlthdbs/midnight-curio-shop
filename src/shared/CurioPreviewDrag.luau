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

function Drag.contains(camera, size, world, target, surface, normal, x, y, clip)
	if size.X <= 0 or size.Y <= 0 or not target or not surface then return false end
	local towardCamera = camera.CFrame.Position - target.Position
	if towardCamera.Magnitude == 0 or normal:Dot(towardCamera.Unit) <= 0.2 then return false end
	local focal = size.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
	local p = camera.CFrame:PointToObjectSpace(target.Position)
	if p.Z >= -0.01 then return false end
	local px, py = size.X / 2 + focal * p.X / -p.Z, size.Y / 2 - focal * p.Y / -p.Z
	if px < 0 or py < 0 or px >= size.X or py >= size.Y then return false end
	if clip and (px < clip.left or px >= clip.right or py < clip.top or py >= clip.bottom) then return false end
	-- A 44-pixel touch region surrounds the small visible marker.
	if (x - px)^2 + (y - py)^2 > 22^2 then return false end
	-- The marker itself must be the first queryable surface from the camera.
	local centerHit = world:Raycast(camera.CFrame.Position, target.Position - camera.CFrame.Position)
	if not centerHit or centerHit.Instance ~= target then return false end
	local frame = camera.CFrame
	local direction = (frame.LookVector + frame.RightVector * ((x - size.X / 2) / focal)
		+ frame.UpVector * (-(y - size.Y / 2) / focal)).Unit
	local hit = world:Raycast(camera.CFrame.Position, direction * (towardCamera.Magnitude + 2))
	return hit ~= nil and (hit.Instance == target or hit.Instance == surface)
end


return Drag
