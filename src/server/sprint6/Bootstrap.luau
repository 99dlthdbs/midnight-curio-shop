-- Server-only, Studio-only review bootstrap. The default server never calls it.
local Bootstrap = {}
function Bootstrap.start(mode)
    local RunService = game:GetService("RunService")
    assert(RunService:IsStudio(), "Sprint 6 review is Studio-only")
    assert(mode == "active" or mode == "recovery", "Unknown review server")
    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local ServerStorage = game:GetService("ServerStorage")
    local ServerScriptService = game:GetService("ServerScriptService")
    local starterScripts = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
    local root = ServerStorage:WaitForChild("Sprint6Candidate")
    local assets = root:WaitForChild("Assets")
    local modules = root:WaitForChild("Modules")
    local original = starterScripts:WaitForChild("CurioClient")
    -- No partial handoff or mid-session switch: this is a fresh Studio play.
    assert(#Players:GetPlayers() == 0, "Review must start before players join")
    for _, name in {"Sprint6Modules", "PaperLanternModel", "Sprint6LanternTemplate", "Sprint6LegacyTemplate", "CurioAction", "CurioExhibition"} do
        assert(not ReplicatedStorage:FindFirstChild(name), "Review asset already exists: " .. name)
    end
    for _, name in {"Candidate", "PreviewDrag", "ThreeDayLauncher"} do
        assert(not starterScripts:FindFirstChild(name), "Review script already exists: " .. name)
    end
    local selected = root:WaitForChild(mode == "active" and "Active" or "Recovery")
    local templates = {}
    for _, name in {"PaperLanternModel", "Sprint6LanternTemplate", "Sprint6LegacyTemplate", "Candidate", "PreviewDrag", "ThreeDayLauncher"} do
        templates[name] = assets:WaitForChild(name)
    end
    local server = selected:Clone()
    local reviewModules = modules:Clone()
    reviewModules.Name = "Sprint6Modules"
    reviewModules.Parent = ReplicatedStorage
    for _, name in {"PaperLanternModel", "Sprint6LanternTemplate", "Sprint6LegacyTemplate"} do
        templates[name]:Clone().Parent = ReplicatedStorage
    end
    for _, name in {"Candidate", "PreviewDrag", "ThreeDayLauncher"} do
        templates[name]:Clone().Parent = starterScripts
    end
    original.Disabled = true
    server.Parent = ServerScriptService
    server.Disabled = false
end
return Bootstrap
