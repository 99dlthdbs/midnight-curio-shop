-- Server-only product-path candidate. It cannot run with the current policy or
-- the intentionally unimplemented price-version contract below.
local PRICE_VERSION_CONTRACT_IMPLEMENTED = false
local APPROVED_PRICE_VERSION = nil
local Bootstrap = {}

function Bootstrap.start(mode)
    local RunService = game:GetService("RunService")
    local ServerStorage = game:GetService("ServerStorage")
    local root = ServerStorage:WaitForChild("Sprint6Candidate")
    local policy = require(root:WaitForChild("ProductionPolicy"))
    assert(policy.allow(), "Sprint 6 release is not approved")
    assert(policy.priceVersionReady(), "Price-version policy is not ready")
    assert(policy.writerExclusionReady(), "Old-writer exclusion is not ready")
    assert(PRICE_VERSION_CONTRACT_IMPLEMENTED and type(APPROVED_PRICE_VERSION) == "string" and APPROVED_PRICE_VERSION ~= "", "Price-version contract is not approved")
    assert(not RunService:IsStudio(), "Use the isolated Studio review path")
    assert(mode == "active" or mode == "recovery", "Unknown candidate server")

    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local ServerScriptService = game:GetService("ServerScriptService")
    local starterScripts = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
    local assets, productAssets = root:WaitForChild("Assets"), root:WaitForChild("ProductAssets")
    local modules = root:WaitForChild("Modules")
    local original = starterScripts:WaitForChild("CurioClient")
    assert(#Players:GetPlayers() == 0, "Candidate must start before players join")
    for _, name in {"Sprint6Modules", "PaperLanternModel", "CupModel", "Sprint6CupTemplate", "Sprint6PhoneTemplate", "Sprint6CompassTemplate", "Sprint6LanternTemplate", "Sprint6LegacyTemplate", "CurioAction", "CurioExhibition"} do
        assert(not ReplicatedStorage:FindFirstChild(name), "Candidate asset already exists: " .. name)
    end
    for _, name in {"Candidate", "CupCandidate", "CupLayout", "CupPendingSelection", "PhoneLayout", "PreviewDrag", "ThreeDayLauncher", "Sprint6PriceView", "Sprint6Followup", "Sprint6SyncState", "Sprint6SyncBroker", "Sprint6SyncPresentation"} do
        assert(not starterScripts:FindFirstChild(name), "Candidate script already exists: " .. name)
    end
    local selected = root:WaitForChild(mode == "active" and "ProductionActive" or "ProductionRecovery")
    local templates = {}
    for _, name in {"PaperLanternModel", "Candidate", "PreviewDrag", "CupCandidate", "CupLayout", "CupModel", "CupPendingSelection", "PhoneLayout"} do templates[name] = assets:WaitForChild(name) end
    for _, name in {"Lantern", "Legacy", "Launcher", "PriceView", "Cup", "Phone", "Compass", "Followup", "SyncState", "SyncBroker", "SyncPresentation"} do templates[name] = productAssets:WaitForChild(name) end
    local server = selected:Clone()
    local modulesCopy = modules:Clone()
    modulesCopy.Name = "Sprint6Modules"
    modulesCopy.Parent = ReplicatedStorage
    local function install(template, name, parent)
        local clone = template:Clone()
        clone.Name = name
        clone.Parent = parent
    end
    install(templates.PaperLanternModel, "PaperLanternModel", ReplicatedStorage)
    install(templates.CupModel, "CupModel", ReplicatedStorage)
    install(templates.Cup, "Sprint6CupTemplate", ReplicatedStorage)
    install(templates.Phone, "Sprint6PhoneTemplate", ReplicatedStorage)
    install(templates.Compass, "Sprint6CompassTemplate", ReplicatedStorage)
    install(templates.PriceView, "Sprint6PriceView", starterScripts)
    install(templates.Lantern, "Sprint6LanternTemplate", ReplicatedStorage)
    install(templates.Legacy, "Sprint6LegacyTemplate", ReplicatedStorage)
    install(templates.Candidate, "Candidate", starterScripts)
    install(templates.CupCandidate, "CupCandidate", starterScripts)
    install(templates.CupLayout, "CupLayout", starterScripts)
    install(templates.PhoneLayout, "PhoneLayout", starterScripts)
    install(templates.CupPendingSelection, "CupPendingSelection", starterScripts)
    install(templates.PreviewDrag, "PreviewDrag", starterScripts)
    install(templates.SyncState, "Sprint6SyncState", starterScripts)
    install(templates.SyncBroker, "Sprint6SyncBroker", starterScripts)
    install(templates.SyncPresentation, "Sprint6SyncPresentation", starterScripts)
    install(templates.Launcher, "ThreeDayLauncher", starterScripts)
    install(templates.Followup, "Sprint6Followup", starterScripts)
    original.Disabled = true
    server.Parent = ServerScriptService
    server.Disabled = false
end
return Bootstrap
