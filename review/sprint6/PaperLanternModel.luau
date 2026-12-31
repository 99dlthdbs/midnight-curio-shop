-- Review-only shape shared by the inspection preview and exhibition rows.
local function create()
    local model = Instance.new("Model")
    local function part(name, size, position, color, material)
        local item = Instance.new("Part")
        item.Name, item.Anchored, item.Size, item.CFrame = name, true, size, CFrame.new(position)
        item.Color, item.Material, item.Parent = color, material, model
        return item
    end
    local body = part("Paper", Vector3.new(2.8, 3, 1.8), Vector3.zero, Color3.fromRGB(237, 208, 156), Enum.Material.SmoothPlastic)
    local seam = part("Seam", Vector3.new(0.18, 1.5, 0.12), Vector3.new(-0.65, 0.25, 0.96), Color3.fromRGB(151, 102, 65), Enum.Material.SmoothPlastic)
    local light = part("Light", Vector3.new(0.65, 0.65, 0.12), Vector3.new(0.65, -0.25, 0.96), Color3.fromRGB(255, 240, 138), Enum.Material.Neon)
    light.Shape = Enum.PartType.Ball
    part("Top", Vector3.new(3, 0.18, 2), Vector3.new(0, 1.58, 0), Color3.fromRGB(88, 60, 48), Enum.Material.Wood)
    part("Base", Vector3.new(3, 0.18, 2), Vector3.new(0, -1.58, 0), Color3.fromRGB(88, 60, 48), Enum.Material.Wood)
    return model, seam, light, body
end

return {create = create}
