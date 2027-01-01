local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sync = require(script.Parent:WaitForChild("Sprint6SyncBroker"))
local Presentation = require(script.Parent:WaitForChild("Sprint6SyncPresentation"))
local remote = Sync.client(script)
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
local busy, pendingRoute, current, currentKind = false, false, nil, nil
local function route()
 if busy then pendingRoute=true; return end
 busy = true
 local ok, result = pcall(function() return remote:InvokeServer("get") end)
 busy = false
 if pendingRoute then pendingRoute=false; route(); return end
 if not ok or type(result) ~= "table" or not result.ok or type(result.state) ~= "table" then
  retry.Text = "진행을 확인하지 못했어요. 다시 확인"
  retry.Visible = true
  return
 end
 local item = result.state.itemId
 local kind = item == "paperLantern" and "Lantern" or item == "teaCup" and "Cup" or item == "deskPhone" and "Phone" or item == "compass" and "Compass" or (item == "musicBox" or item == "pocketWatch") and "Legacy" or nil
 if not kind then
  retry.Text = "물건을 확인하지 못했어요. 다시 확인"
  retry.Visible = true
  return
 end
 if current and currentKind == kind then retry.Visible=false return end
 local names={Lantern="Sprint6LanternTemplate",Cup="Sprint6CupTemplate",Phone="Sprint6PhoneTemplate",Compass="Sprint6CompassTemplate",Legacy="Sprint6LegacyTemplate"}
 local template=ReplicatedStorage:FindFirstChild(names[kind])
 if not template then retry.Text="화면을 확인하지 못했어요. 다시 확인"; retry.Visible=true; return end
 if current then current:Destroy() end
 current, currentKind = template:Clone(), kind
 current.Parent = script.Parent
 retry.Visible = false
end
retry.Activated:Connect(route)
handoff.Event:Connect(function(sender)
 if sender == current then currentKind=nil; route() end
end)
route()
