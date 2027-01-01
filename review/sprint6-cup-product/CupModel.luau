-- Small review-only exhibition model; never sold as an asset.
local function create()
    local model=Instance.new("Model")
    local function part(name,size,position,color)
        local x=Instance.new("Part")
        x.Name=name; x.Size=size; x.CFrame=CFrame.new(position); x.Color=color
        x.Anchored=true; x.Material=Enum.Material.SmoothPlastic; x.Parent=model
    end
    local cream=Color3.fromRGB(237,225,201)
    part("Cup",Vector3.new(2.8,2,1.8),Vector3.zero,cream)
    part("Rim",Vector3.new(3,0.18,2),Vector3.new(0,1.08,0),cream)
    part("Saucer",Vector3.new(3.6,0.18,2.6),Vector3.new(0,-1.12,0),cream)
    part("Handle",Vector3.new(0.4,1.1,0.3),Vector3.new(1.6,0,0),cream)
    return model
end
return {create=create}
