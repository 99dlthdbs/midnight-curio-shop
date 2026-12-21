local CameraFit = {}

-- Fit a conservative sphere around either item at any rotation.
function CameraFit.distance(width, height, fieldOfView, radius, minimum)
    if width <= 0 or height <= 0 then return minimum end
    local vertical = math.rad(fieldOfView / 2)
    local limiting = math.atan(math.tan(vertical) * math.min(1, width / height))
    return math.max(minimum, radius / math.sin(limiting))
end

-- Fit all projected corners at the current rotation, with a little breathing room.
function CameraFit.pointsDistance(width, height, fieldOfView, points, direction, right, up, minimum)
    if width <= 0 or height <= 0 or #points == 0 then return minimum end
    local vertical = math.tan(math.rad(fieldOfView / 2))
    local horizontal = vertical * width / height
    local distance = minimum
    for _, point in points do
        local depth = point:Dot(direction)
        distance = math.max(distance, depth + 1.1 * math.abs(point:Dot(right)) / horizontal,
            depth + 1.1 * math.abs(point:Dot(up)) / vertical)
    end
    return distance
end

return CameraFit
