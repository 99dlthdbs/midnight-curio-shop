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
for _, item in {music, watch} do assert(maxRadius[item] + 0.2 <= 3.2, tostring(maxRadius[item])) end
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
luau.load(source:sub(cameraStart, cameraEnd - 1), {environment = {preview = viewport, previewCamera = camera,
    Vector3 = roblox.Vector3, CFrame = roblox.CFrame, CameraFit = fit}})()
local original = camera.CFrame.Position.Magnitude
local oldMinimum = math.sqrt(6 * 6 + 4.5 * 4.5 + 7 * 7)
assert(original < oldMinimum * 0.8, "the new framing should enlarge both items")
assert(original * math.sin(math.rad(25)) >= 3.2 - 0.000001, "rotated model corners must stay in frame")
viewport.AbsoluteSize = {X = 80, Y = 200}
resize()
assert(camera.CFrame.Position.Magnitude > original)
assert(math.abs(camera.CFrame.Position.Magnitude - fit.distance(80, 200, 50, 3.2, 0)) < 0.0001)
print("CurioCameraFit: item bounds and aspect ratio framing passed with geometry doubles")
