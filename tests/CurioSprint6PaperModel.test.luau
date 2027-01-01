local fs,luau,roblox=require("@lune/fs"),require("@lune/luau"),require("@lune/roblox")
local path=assert(require("@lune/process").args[1])
local created={}
local env={Instance={new=function(kind) local x={ClassName=kind} table.insert(created,x) return x end},
 Vector3=roblox.Vector3,CFrame=roblox.CFrame,Color3=roblox.Color3,
 Enum={Material={SmoothPlastic="plastic",Neon="neon",Wood="wood"},PartType={Ball="ball"}}}
local factory=luau.load(fs.readFile(path),{environment=env})()
local a,seam,light,body=factory.create()
assert(a.ClassName=="Model" and #created==6)
assert(body.Name=="Paper" and body.Size==roblox.Vector3.new(2.8,3,1.8))
assert(seam.Name=="Seam" and seam.CFrame.Position==roblox.Vector3.new(-0.65,0.25,0.96))
assert(light.Name=="Light" and light.Shape=="ball" and light.Material=="neon")
for i=2,6 do assert(created[i].Parent==a and created[i].Anchored) end
local b,seam2,light2,body2=factory.create()
assert(a~=b and seam~=seam2 and light~=light2 and body~=body2)
for i=8,12 do assert(created[i].Parent==b and created[i].Anchored) end
print("Shared lantern model: inspection and separate exhibition instances have matching shape")
