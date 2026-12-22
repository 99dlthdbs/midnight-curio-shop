local fit = require("../src/shared/CurioCameraFit")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local model = Instance.new(\"Model\")", 1, true))
local last = assert(source:find("\nlocal function isWatch", first, true))
local parts = {}
local env = {preview = {}, Vector3 = roblox.Vector3,
    Color3 = {fromRGB = function() return 0 end},
    Enum = {Material = {Wood = 1, Metal = 2, Neon = 3}, PartType = {Ball = 1, Cylinder = 2}},
    Instance = {new = function(class)
        local node = {}
        if class == "Part" then table.insert(parts, node) end
        return node
    end}}
local music, watch = luau.load(source:sub(first, last - 1) .. "\nreturn musicModel, watchModel", {environment = env})()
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
assert(maxRadius[music] + 0.2 <= 2.95, tostring(maxRadius[music]))
assert(maxRadius[watch] + 0.2 <= 2.5, tostring(maxRadius[watch]))
local direction = roblox.Vector3.new(0, 4.5, 7).Unit
local axes = roblox.CFrame.lookAt(direction, roblox.Vector3.zero)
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
    Vector3 = roblox.Vector3, CFrame = roblox.CFrame, CameraFit = fit}
local refit, setItem, setModel = luau.load(source:sub(cameraStart, cameraEnd - 1) .. "\nreturn fitPreviewCamera, function(value) state = {itemId = value} end, function(value) model = value end", {environment = env})()
local original = camera.CFrame.Position.Magnitude
local oldMinimum = math.sqrt(6 * 6 + 4.5 * 4.5 + 7 * 7)
assert(original < oldMinimum * 0.8, "the new framing should enlarge both items")
assert(original * math.sin(math.rad(25)) >= 2.95 - 0.000001, "rotated music-box corners must stay in frame")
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
