local fs = require('@lune/fs')
local luau = require('@lune/luau')
local roblox = require('@lune/roblox')
local source = fs.readFile('src/client/CurioClient.client.luau')
local first = assert(string.find(source, 'local displayRefreshQueued = false', 1, true))
local last = assert(string.find(source, '\nrequestDisplayRefresh()\n', first, true))
local function node(className, children)
 local result = {className = className, children = children or {}}
 function result:IsA(kind) return kind == self.className or (kind == 'BasePart' and self.className == 'Part') or (kind == 'DataModelMesh' and self.className == 'SpecialMesh') or (kind == 'Decal' and self.className == 'Texture') end
 function result:Destroy()
  self.destroyed = true
  for _, child in self.children do child:Destroy() end
 end
 return result
end
local mesh, decal, texture, appearance = node('SpecialMesh'), node('Decal'), node('Texture'), node('SurfaceAppearance')
local part = node('Part', {mesh, decal, texture, appearance})
part.LocalTransparencyModifier = 0.4
local script = node('Script')
local folder = node('Folder', {part, script})
local model = node('Model', {folder})
local replica = node('Model', {model})
function replica:GetDescendants() return {model, folder, part, mesh, decal, texture, appearance, script} end
function replica:PivotTo(value) self.position = value end
local original = {Clone = function() return replica end}
local queued
local ledge
local env = {
 workspace = {FindFirstChild = function(_, name) assert(name == 'MusicBox') return original end},
 task = {defer = function(fn) queued = fn end},
 CFrame = roblox.CFrame,
 Vector3 = roblox.Vector3,
 Instance = {new = function(className) assert(className == 'Part') ledge = {} return ledge end},
 Enum = {Material = {Wood = 'wood'}}, palette = {wood = 'brown'},
 updateDisplay = function() end,
}
local request, current = luau.load(string.sub(source, first, last - 1) .. '\nreturn requestDisplayRefresh, function() return displayModel end', {environment = env})()
request()
queued()
assert(current() == replica)
assert(math.abs(replica.position.LookVector.Z - 1) < 0.001, 'representative front faces into the shop')
assert(ledge and ledge.Name == 'RepresentativeLedge' and ledge.Parent == replica and ledge.Anchored)
assert(not ledge.CanCollide and not ledge.CanTouch and not ledge.CanQuery, 'ledge must not interfere with player input or movement')
assert(not model.destroyed and not folder.destroyed and not part.destroyed, 'nested containers and their part must survive')
assert(not mesh.destroyed and not decal.destroyed and not texture.destroyed and not appearance.destroyed, 'visual descendants must survive')
assert(script.destroyed, 'nonvisual executable descendants must be removed')
assert(part.Anchored and part.LocalTransparencyModifier == 0)
assert(not part.CanCollide and not part.CanTouch and not part.CanQuery)
print('CurioRepresentativeNested: nested containers, part and filtering passed')
