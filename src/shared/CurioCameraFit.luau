local CameraFit = {}

-- Fit a conservative sphere around either item at any rotation.
function CameraFit.distance(width, height, fieldOfView, radius, minimum)
    if width <= 0 or height <= 0 then return minimum end
    local vertical = math.rad(fieldOfView / 2)
    local limiting = math.atan(math.tan(vertical) * math.min(1, width / height))
    return math.max(minimum, radius / math.sin(limiting))
end

-- Fit all projected corners at the current rotation, with a little breathing room.
function CameraFit.pointsDistance(width, height, fieldOfView, points, direction, right, up, minimum, padding)
    if width <= 0 or height <= 0 or #points == 0 then return minimum end
    local vertical = math.tan(math.rad(fieldOfView / 2))
    local horizontal = vertical * width / height
    local distance = minimum
    padding = math.max(1, padding or 1.1)
    for _, point in points do
        local depth = point:Dot(direction)
        distance = math.max(distance, depth + padding * math.abs(point:Dot(right)) / horizontal,
            depth + padding * math.abs(point:Dot(up)) / vertical)
    end
    return distance
end

-- A circumscribed polygon contains a cylinder's entire round cross-section.
-- Other parts keep conservative box corners; the caller supplies engine types.
function CameraFit.partPoints(part, vector, cylinderShape)
    local points = {}
    local size = part.Size
    if part:IsA("Part") and part.Shape == cylinderShape then
        local sides = 16
        local outward = 1 / math.cos(math.pi / sides)
        for _, x in {-1, 1} do
            for i = 0, sides - 1 do
                local angle = (i + 0.5) * 2 * math.pi / sides
                table.insert(points, part.CFrame:PointToWorldSpace(vector(x * size.X / 2,
                    math.cos(angle) * size.Y / 2 * outward, math.sin(angle) * size.Z / 2 * outward)))
            end
        end
    else
        for _, x in {-1, 1} do for _, y in {-1, 1} do for _, z in {-1, 1} do
            table.insert(points, part.CFrame:PointToWorldSpace(vector(x * size.X / 2, y * size.Y / 2, z * size.Z / 2)))
        end end end
    end
    return points
end

return CameraFit
