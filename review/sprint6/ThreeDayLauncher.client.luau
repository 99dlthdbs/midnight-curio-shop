local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remote = ReplicatedStorage:WaitForChild("CurioAction")
local gui = Instance.new("ScreenGui")
gui.Name = "Sprint6ReviewBanner"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.DisplayOrder = 100
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local banner = Instance.new("TextLabel")
banner.Size = UDim2.new(1, 0, 0, 28)
banner.Text = "Studio 검토 전용 · 모든 금액은 합성 시험값"
banner.BackgroundColor3 = Color3.fromRGB(78, 52, 39)
banner.TextColor3 = Color3.fromRGB(255, 245, 220)
banner.TextScaled = true
banner.Parent = gui
local retry = Instance.new("TextButton")
retry.Size = UDim2.new(0, 260, 0, 50)
retry.Position = UDim2.new(0.5, -130, 0.5, -25)
retry.Text = "진행 확인 중 · 다시 확인"
retry.Visible = false
retry.Parent = gui
local handoff = Instance.new("BindableEvent")
handoff.Name = "Sprint6Handoff"
handoff.Parent = script.Parent
local busy, legacyLoaded, lanternLoaded = false, false, false
local function route()
 if busy or legacyLoaded then return end
 busy = true
 local ok, result = pcall(function() return remote:InvokeServer("get") end)
 busy = false
 if not ok or type(result) ~= "table" or not result.ok or type(result.state) ~= "table" then
  retry.Text = "진행을 확인하지 못했어요. 다시 확인"
  retry.Visible = true
  return
 end
 local item = result.state.itemId
 if item == "paperLantern" and not lanternLoaded then
  lanternLoaded = true
  ReplicatedStorage:WaitForChild("Sprint6LanternTemplate"):Clone().Parent = script.Parent
 elseif item == "musicBox" or item == "pocketWatch" then
  legacyLoaded = true
  ReplicatedStorage:WaitForChild("Sprint6LegacyTemplate"):Clone().Parent = script.Parent
 else
  retry.Text = "물건을 확인하지 못했어요. 다시 확인"
  retry.Visible = true
  return
 end
 retry.Visible = false
end
retry.Activated:Connect(route)
handoff.Event:Connect(route)
route()
