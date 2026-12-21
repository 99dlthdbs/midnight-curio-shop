local CameraFit = {}

-- Fit a conservative sphere around either item at any rotation.
function CameraFit.distance(width, height, fieldOfView, radius, minimum)
    if width <= 0 or height <= 0 then return minimum end
    local vertical = math.rad(fieldOfView / 2)
    local limiting = math.atan(math.tan(vertical) * math.min(1, width / height))
    return math.max(minimum, radius / math.sin(limiting))
end

return CameraFit
