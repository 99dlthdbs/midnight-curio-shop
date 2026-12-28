local fit = require("../src/shared/CurioCameraFit")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local model = Instance.new(\"Model\")", 1, true))
local last = assert(source:find("\nlocal function isWatch", first, true))
local parts = {}
local env = {preview = {}, figma = {previewWorld = {}}, Vector3 = roblox.Vector3,
    Color3 = {fromRGB = function(r,g,b) return {r = r, g = g, b = b} end},
    Enum = {Material = {Wood = 1, Metal = 2, Neon = 3, SmoothPlastic = 4}, PartType = {Ball = 1, Cylinder = 2}},
    Instance = {new = function(class)
        local node = {}
        if class == "Part" then table.insert(parts, node) end
        return node
    end}}
local music, watch = luau.load(source:sub(first, last - 1) .. "\nreturn musicModel, watchModel", {environment = env})()
do
    local named = {}
    for _, node in parts do if node.Parent == music then named[node.Name] = node end end
    local function luminance(color)
        local function linear(c) c /= 255 return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
        return 0.2126 * linear(color.r) + 0.7152 * linear(color.g) + 0.0722 * linear(color.b)
    end
    local bed, cylinder = assert(named.MusicBed), assert(named.MusicCylinder)
    local target = assert(named.MarkTarget)
    assert(target.Shape == env.Enum.PartType.Ball and target.CanQuery ~= false and not target.CanCollide)
    assert(math.abs((target.Position.Y - target.Size.Y / 2) - (bed.Position.Y + bed.Size.Y / 2)) < 0.0001)
    local before
    for index = 1, 3 do
        local mark = assert(named["Mark" .. index])
        assert(mark.Transparency == 1 and mark.Size.X >= 0.36 and mark.Size.Z >= 0.36)
        assert(mark.Material == env.Enum.Material.SmoothPlastic and (luminance(bed.Color) + 0.05) / (luminance(mark.Color) + 0.05) >= 4.5,
            "clue shapes must contrast with the bed in source colors")
        assert(mark.Position.Y - mark.Size.Y / 2 > bed.Position.Y + bed.Size.Y / 2, "mark must sit above the bed")
        assert(mark.Position.Z - mark.Size.Z / 2 > cylinder.Position.Z + cylinder.Size.Z / 2, "mechanism must not cover marks")
        if before then assert(mark.Position.X - before.Position.X >= 0.65 - 0.0001, "marks must have space between them") end
        before = mark
    end
    assert(named.Mark1.Shape == env.Enum.PartType.Ball and named.Mark3.Shape == env.Enum.PartType.Ball)
    assert(named.Mark2.Shape ~= env.Enum.PartType.Ball and named.Mark2.Orientation.Y == 45, "center mark must be a diamond")
    assert(cylinder.Shape == env.Enum.PartType.Cylinder and named.MusicComb, "mechanism must retain its cylinder and comb")
    for _, name in {"MusicTurntable", "MusicFigureStand", "MusicFigure"} do
        local decoration = assert(named[name])
        assert(not decoration.CanCollide and not decoration.CanTouch and decoration.CanQuery, "figure must not block input")
        assert(decoration.Position.Z + decoration.Size.Z / 2 < named.Mark1.Position.Z - named.Mark1.Size.Z / 2,
            "turntable and figure must remain away from clue marks")
    end
    for index = 1, 8 do
        local tooth = assert(named["MusicTooth" .. index])
        assert(not tooth.CanCollide and not tooth.CanTouch and tooth.CanQuery, "mechanism must not block input or physics")
        assert(tooth.Position.Z + tooth.Size.Z / 2 < named.Mark1.Position.Z - named.Mark1.Size.Z / 2,
            "mechanism must not overlap the clue marks")
    end
end
local maxRadius = {[music] = 0, [watch] = 0}
for _, part in parts do
    local orientation = part.Orientation or roblox.Vector3.zero
    local rotation = roblox.CFrame.Angles(math.rad(orientation.X), math.rad(orientation.Y), math.rad(orientation.Z))
    for _, x in {-1, 1} do for _, y in {-1, 1} do for _, z in {-1, 1} do
        local corner = part.Position + rotation:VectorToWorldSpace(roblox.Vector3.new(x * part.Size.X / 2, y * part.Size.Y / 2, z * part.Size.Z / 2))
        maxRadius[part.Parent] = math.max(maxRadius[part.Parent], corner.Magnitude)
    end end end
end
-- Allow an additional 0.2 studs for a model pivot that is not exactly at the origin.
assert(maxRadius[music] + 0.2 <= 3.3, tostring(maxRadius[music]))
assert(maxRadius[watch] + 0.2 <= 2.5, tostring(maxRadius[watch]))
local direction = roblox.Vector3.new(0, 4.5, 7).Unit
local axes = roblox.CFrame.lookAt(direction, roblox.Vector3.zero)
for _, width in {565, 677} do
    -- Geometry doubles at a 280px safe height; actual rendered glyphs need Studio QA.
    local viewportWidth, viewportHeight = 298, 208 * 280 / 338
    local corners, marks, figures = {}, {}, {}
    local target = roblox.Vector3.new(0, 0.18, 0)
    for _, part in parts do if part.Parent == music then
        if part.Name:match("^Mark%d$") then marks[part.Name] = part end
        if part.Name == "MusicFigure" or part.Name == "MusicFigureStand" then table.insert(figures, part) end
        local o = part.Orientation or roblox.Vector3.zero
        local frame = roblox.CFrame.new(part.Position) * roblox.CFrame.Angles(math.rad(o.X), math.rad(o.Y), math.rad(o.Z))
        local proxy = {Size = part.Size, Shape = part.Shape, CFrame = frame, IsA = function(_, name) return name == "Part" end}
        for _, point in fit.partPoints(proxy, roblox.Vector3.new, env.Enum.PartType.Cylinder) do table.insert(corners, point - target) end
    end end
    local distance = fit.pointsDistance(viewportWidth, viewportHeight, 50, corners, direction, axes.RightVector, axes.UpVector, 0, 1.06)
    local previousLeft, markBounds = nil, {}
    for index = 1, 3 do
        local mark = assert(marks["Mark" .. index])
        local o = mark.Orientation or roblox.Vector3.zero
        local frame = roblox.CFrame.new(mark.Position) * roblox.CFrame.Angles(math.rad(o.X), math.rad(o.Y), math.rad(o.Z))
        local left, right, top, bottom = math.huge, -math.huge, math.huge, -math.huge
        for _, x in {-1, 1} do for _, y in {-1, 1} do for _, z in {-1, 1} do
            local p = frame:PointToWorldSpace(roblox.Vector3.new(x * mark.Size.X / 2, y * mark.Size.Y / 2, z * mark.Size.Z / 2)) - target
            local pixel = viewportWidth / 2 + p:Dot(axes.RightVector) / (distance - p:Dot(direction)) * viewportHeight / (2 * math.tan(math.rad(25)))
            local vertical = viewportHeight / 2 - p:Dot(axes.UpVector) / (distance - p:Dot(direction)) * viewportHeight / (2 * math.tan(math.rad(25)))
            left, right = math.min(left, pixel), math.max(right, pixel)
            top, bottom = math.min(top, vertical), math.max(bottom, vertical)
        end end end
        assert(right - left >= 7, "mark projected width too small at viewport " .. width)
        if previousLeft then assert(previousLeft - right >= 3, "marks overlap at viewport " .. width) end
        previousLeft = left
        table.insert(markBounds, {left = left, right = right, top = top, bottom = bottom})
    end
    for _, part in figures do
        local left, right, top, bottom = math.huge, -math.huge, math.huge, -math.huge
        for _, x in {-1, 1} do for _, y in {-1, 1} do for _, z in {-1, 1} do
            local p = part.Position + roblox.Vector3.new(x * part.Size.X / 2, y * part.Size.Y / 2, z * part.Size.Z / 2) - target
            local scale = viewportHeight / (2 * math.tan(math.rad(25)) * (distance - p:Dot(direction)))
            local px, py = viewportWidth / 2 + p:Dot(axes.RightVector) * scale, viewportHeight / 2 - p:Dot(axes.UpVector) * scale
            left, right, top, bottom = math.min(left, px), math.max(right, px), math.min(top, py), math.max(bottom, py)
        end end end
        for _, mark in markBounds do
            assert(right <= mark.left or left >= mark.right or bottom <= mark.top or top >= mark.bottom,
                "music figure must not cover marks in the initial view at viewport " .. width)
        end
    end
end
for _, item in {music, watch} do
    for _, yaw in {0, 45, 90, 180, 270} do for _, pitch in {0, 45, 90, 180} do
        local transform = roblox.CFrame.Angles(math.rad(pitch), math.rad(yaw), 0)
        local corners = {}
        for _, part in parts do if part.Parent == item then
            local o = part.Orientation or roblox.Vector3.zero
            local partFrame = roblox.CFrame.new(part.Position) * roblox.CFrame.Angles(math.rad(o.X), math.rad(o.Y), math.rad(o.Z))
            for _, x in {-1, 1} do for _, y in {-1, 1} do for _, z in {-1, 1} do
                table.insert(corners, transform:PointToWorldSpace(partFrame:PointToWorldSpace(roblox.Vector3.new(x * part.Size.X / 2, y * part.Size.Y / 2, z * part.Size.Z / 2))))
            end end end
        end end
        for _, aspect in {0.5, 1, 2} do
            local distance = fit.pointsDistance(200 * aspect, 200, 50, corners, direction, axes.RightVector, axes.UpVector, 0)
            local tangent = math.tan(math.rad(25))
            for _, p in corners do
                local depth = distance - p:Dot(direction)
                assert(depth > 0 and math.abs(p:Dot(axes.RightVector)) <= depth * tangent * aspect / 1.1 + 0.00001)
                assert(math.abs(p:Dot(axes.UpVector)) <= depth * tangent / 1.1 + 0.00001)
            end
            if yaw == 0 and pitch == 0 and aspect == 2 then
                assert(distance < fit.distance(400, 200, 50, 3.2, 0), "initial orientation should use the available preview area")
            end
        end
        if yaw == 0 and pitch == 0 then
            local function projectedWidth(candidate)
                local view = roblox.CFrame.lookAt(candidate, roblox.Vector3.zero)
                local d = fit.pointsDistance(298, 167, 50, corners, candidate, view.RightVector, view.UpVector, 0)
                local left, right = math.huge, -math.huge
                for _, p in corners do
                    local x = p:Dot(view.RightVector) / (d - p:Dot(candidate))
                    left, right = math.min(left, x), math.max(right, x)
                end
                return right - left
            end
            local previous = projectedWidth(roblox.Vector3.new(6, 4.5, 7).Unit)
            local revised = projectedWidth(direction)
            assert(revised > previous * (item == music and 1.2 or 1), "the front view must improve projected width")
        end
    end end
end
local minimum = math.sqrt(6 * 6 + 4.5 * 4.5 + 7 * 7)
for _, aspect in {0.25, 0.5, 1, 2, 4} do
    local width, height = 200 * aspect, 200
    local distance = fit.distance(width, height, 50, 3.2, minimum)
    local halfAngle = math.atan(math.tan(math.rad(25)) * math.min(1, aspect))
    assert(distance >= minimum and distance * math.sin(halfAngle) >= 3.2 - 0.000001)
end
assert(fit.distance(0, 200, 50, 3.2, minimum) == minimum)
-- Independently sample true cylinder surfaces at 64 angles. The 16-sided
-- circumscribed hull used by the runtime must enclose them at every rotation.
for _, item in {music, watch} do
    for _, yaw in {0, 45, 90, 180, 270} do for _, pitch in {0, 45, 90, 180} do
        local transform = roblox.CFrame.Angles(math.rad(pitch), math.rad(yaw), 0)
        local hull, oldBoxes, actual = {}, {}, {}
        for _, part in parts do if part.Parent == item then
            local o = part.Orientation or roblox.Vector3.zero
            local frame = transform * roblox.CFrame.new(part.Position) * roblox.CFrame.Angles(math.rad(o.X), math.rad(o.Y), math.rad(o.Z))
            local proxy = {Size = part.Size, Shape = part.Shape, CFrame = frame, IsA = function(_, name) return name == "Part" end}
            for _, p in fit.partPoints(proxy, roblox.Vector3.new, env.Enum.PartType.Cylinder) do table.insert(hull, p) end
            for _, x in {-1, 1} do for _, y in {-1, 1} do for _, z in {-1, 1} do
                local point = frame:PointToWorldSpace(roblox.Vector3.new(x * part.Size.X / 2, y * part.Size.Y / 2, z * part.Size.Z / 2))
                table.insert(oldBoxes, point)
                if part.Shape ~= env.Enum.PartType.Cylinder then table.insert(actual, point) end
            end end end
            if part.Shape == env.Enum.PartType.Cylinder then
                for _, x in {-1, 1} do for index = 0, 63 do
                    local angle = index * 2 * math.pi / 64
                    table.insert(actual, frame:PointToWorldSpace(roblox.Vector3.new(x * part.Size.X / 2,
                        math.cos(angle) * part.Size.Y / 2, math.sin(angle) * part.Size.Z / 2)))
                end end
            end
        end end
        for _, viewport in {{565, 298, 172}, {677, 298, 172}} do
            local width, height = viewport[2], viewport[3]
            local padding = item == watch and 1.08 or 1.06
            local target = roblox.Vector3.new(0, item == watch and 0.35 or 0.18, 0)
            local relativeHull = {}
            for _, p in hull do table.insert(relativeHull, p - target) end
            local distance = fit.pointsDistance(width, height, 50, relativeHull, direction, axes.RightVector, axes.UpVector, 0, padding)
            local tangent = math.tan(math.rad(25))
            for _, p in actual do
                local relative = p - target
                local depth = distance - relative:Dot(direction)
                assert(depth > 0 and math.abs(relative:Dot(axes.RightVector)) <= depth * tangent * width / height / padding + 0.0001)
                assert(math.abs(relative:Dot(axes.UpVector)) <= depth * tangent / padding + 0.0001)
            end
            if yaw == 0 and pitch == 0 then
                local old = fit.pointsDistance(width, height, 50, oldBoxes, direction, axes.RightVector, axes.UpVector, 0)
                local function heightAt(candidate, offset)
                    local top, bottom = math.huge, -math.huge
                    for _, p in actual do
                        local relative = p - offset
                        local y = height / 2 - relative:Dot(axes.UpVector) / (candidate - relative:Dot(direction)) * height / (2 * tangent)
                        top, bottom = math.min(top, y), math.max(bottom, y)
                    end
                    return bottom - top
                end
                local oldHeight, newHeight = heightAt(old, roblox.Vector3.zero), heightAt(distance, target)
                assert(newHeight > oldHeight * (item == watch and 1.1 or 1.05), "item must use materially more of the fixed preview")
                if viewport[1] == 677 then print("CurioCameraFit projected heights:", item == watch and "watch" or "music", oldHeight, newHeight) end
            end
        end
    end end
end
local cameraStart = assert(source:find("local previewDirection =", 1, true))
local cameraEnd = assert(source:find("\nlocal drag =", cameraStart, true))
local resize
local viewport = {AbsoluteSize = {X = 200, Y = 200}}
function viewport:GetPropertyChangedSignal(name)
    assert(name == "AbsoluteSize")
    return {Connect = function(_, fn) resize = fn end}
end
local camera = {FieldOfView = 50}
local env = {preview = viewport, previewCamera = camera, state = {itemId = "musicBox"},
    isWatch = function(state) return state.itemId == "pocketWatch" end,
    Vector3 = roblox.Vector3, CFrame = roblox.CFrame, CameraFit = fit, Enum = {PartType = {Cylinder = 2}}}
local refit, setItem, setModel = luau.load(source:sub(cameraStart, cameraEnd - 1) .. "\nreturn fitPreviewCamera, function(value) state = {itemId = value} end, function(value) model = value end", {environment = env})()
local original = camera.CFrame.Position.Magnitude
local oldMinimum = math.sqrt(6 * 6 + 4.5 * 4.5 + 7 * 7)
assert(original < oldMinimum, "the fallback framing should retain a closer view")
assert(original * math.sin(math.rad(25)) >= 3.3 - 0.000001, "rotated music-box corners must stay in frame")
setItem("pocketWatch")
refit()
assert(camera.CFrame.Position.Magnitude < original, "the smaller watch gets a closer frame")
assert(camera.CFrame.Position.Magnitude * math.sin(math.rad(25)) >= 2.5 - 0.000001, "rotated watch corners must stay in frame")
viewport.AbsoluteSize = {X = 80, Y = 200}
resize()
assert(camera.CFrame.Position.Magnitude > original)
assert(math.abs(camera.CFrame.Position.Magnitude - fit.distance(80, 200, 50, 2.5, 0)) < 0.0001)
local testPart = {Size = roblox.Vector3.new(4, 1.5, 2.6), CFrame = roblox.CFrame.new(), IsA = function(_, name) return name == "BasePart" end}
setModel({GetDescendants = function() return {testPart} end})
viewport.AbsoluteSize = {X = 400, Y = 200}
refit()
assert(camera.CFrame.Position.Magnitude < fit.distance(400, 200, 50, 3.2, 0), "runtime uses the current model corners")
print("CurioCameraFit: item bounds and aspect ratio framing passed with geometry doubles")
