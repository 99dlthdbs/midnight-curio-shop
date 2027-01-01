local Players = game:GetService("Players")
local Candidate = require(script.Parent:WaitForChild("Candidate"))
local PreviewDrag = require(script.Parent:WaitForChild("PreviewDrag"))
local UserInputService = game:GetService("UserInputService")
local state = Candidate.new()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PaperLanternModel = require(ReplicatedStorage:WaitForChild("PaperLanternModel"))
local Sync = require(script.Parent:WaitForChild("Sprint6SyncBroker"))
local Presentation = require(script.Parent:WaitForChild("Sprint6SyncPresentation"))
local remote = Sync.client(script)
local PriceView = require(script.Parent:WaitForChild("Sprint6PriceView"))
local confirmedCurrent, confirmedPending = nil, {}
local pendingRecords = {}
local trade, pending, locked, handedOff = nil, false, false, false
local gui
local handoff = script.Parent:WaitForChild("Sprint6Handoff")
local refresh
local status, actionStatus, markDisclosure, shadeDisclosure, followupStatus, followupEntry, requestInfo, requestLabel, requestButton, customerLabel
local function invoke(action, value, synchronized)
    if handedOff or pending or (locked and action ~= "get") then return end
    if action ~= "get" and not trade then return end
    if action ~= "get" and trade.itemId ~= "paperLantern" then
        status.Text = "다음 물건은 기존 게임에서 확인해야 해요. 이 사본은 종이 등 전용이에요."
        if actionStatus then actionStatus.Text = status.Text end
        return
    end
    pending = true
    if actionStatus then actionStatus.Text = "처리 중이에요." end
    local ok, result
    if synchronized then ok, result = true, synchronized else ok, result = pcall(function() return remote:InvokeServer(action, value, trade and trade.version or nil) end) end
    pending = false
    if not ok or type(result) ~= "table" or not result.state then
        locked = true
        if requestButton then requestButton.Visible=false requestButton.Active=false requestButton.Selectable=false end
        if followupEntry then followupEntry.Active=false followupEntry.Selectable=false end
        status.Text = "결과를 확인하지 못했어요. 다시 확인을 눌러 주세요."
        if actionStatus then actionStatus.Text = status.Text end
        return
    end
    trade = result.state
    requestInfo=result.trial and result.trial.request or nil
    if followupStatus then followupStatus.Text=Presentation.text(trade) end
    confirmedCurrent, confirmedPending = PriceView.read(result)
    pendingRecords = type(result.pending)=="table" and result.pending or {}
    if result.ok and trade.itemId ~= "paperLantern" then
        handedOff = true
        gui:Destroy()
        handoff:Fire(script)
        return
    end
    state.found.seam, state.found.shade = trade.discovered.mark, trade.discovered.repair
    if result.ok and (action == "next" or action == "restart") then Candidate.cancel(state) end
    locked = false
    if followupEntry then
        local story=type(result.story)=="table" and result.story or nil
        local alternate=type(trade.itemId)=="string" and story and story.id==trade.itemId..":followup" and story.token==trade.curioPriceRef
        if customerLabel then customerLabel.Text=alternate and "손님: 이음새와 필요하면 불빛을 확인하고 공개 여부를 골라 주세요." or "손님: 종이 등을 함께 살펴봐 주세요." end
        if followupStatus then followupStatus.Text=alternate and ("발급 사연: 후속 부탁 · "..Presentation.text(trade)) or (story and "발급 사연: 첫 감정" or "사연 발급 기록 확인 안 됨") end
        local ready=alternate and trade.phase=="inspect" and not locked and not pending
        followupEntry.Visible,followupEntry.Active,followupEntry.Selectable=ready,ready,ready
    end
    status.Text = result.message or "확인했어요."
    if trade.itemId ~= "paperLantern" then status.Text = "다음 물건은 기존 게임에서 확인해야 해요. 이 사본은 종이 등 전용이에요." end
    if result.trial and result.trial.request then
        status.Text ..= result.trial.request.done and " · 부탁 확인됨" or " · 부탁 확인 전"
    end
    if actionStatus then actionStatus.Text = status.Text end
    if requestLabel and requestButton then
        local clue=type(requestInfo)=="table" and requestInfo.clue
        local valid=(clue=="mark" or clue=="repair") and type(requestInfo.token)=="string"
        requestLabel.Text=valid and ((clue=="mark" and "손님 부탁: 이음새" or "손님 부탁: 불빛")..(requestInfo.done and " · 확인됨" or " · 확인 전")) or "손님 부탁: 확인 안 됨"
        local ready=valid and requestInfo.done==false and trade.phase=="inspect" and trade.discovered[clue] and not locked
        requestButton.Visible=ready and true or false requestButton.Active=requestButton.Visible requestButton.Selectable=requestButton.Visible
    end
    if refresh then refresh() end
end
gui = Instance.new("ScreenGui")
gui.Name = "Sprint6Review"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local panel = Instance.new("ScrollingFrame")
-- Both ScreenGuis use the same core-safe coordinate space. Reserve the
-- launcher's 28-pixel banner inside that space before laying out content.
panel.Size = UDim2.new(0.9, 0, 0.9, -28)
panel.Position = UDim2.new(0.05, 0, 0.05, 28)
panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
panel.CanvasSize = UDim2.new()
panel.ScrollBarThickness = 6
panel.BackgroundColor3 = Color3.fromRGB(43, 34, 36)
panel.Parent = gui
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.Parent = panel
local nextOrder = 0
local function place(node)
    nextOrder += 1
    node.LayoutOrder = nextOrder
    node.Parent = panel
end
local function label(text, height)
    local x = Instance.new("TextLabel")
    x.Size = UDim2.new(1, -16, 0, height)
    x.Text = text
    x.TextWrapped = true
    x.TextScaled = true
    x.TextColor3 = Color3.fromRGB(255, 245, 222)
    x.BackgroundTransparency = 1
    place(x)
    return x
end
local function button(text, callback)
    local x = Instance.new("TextButton")
    x.Size = UDim2.new(1, -16, 0, 44)
    x.Text = text
    x.TextScaled = true
    x.TextWrapped = true
    place(x)
    x.Activated:Connect(callback)
    return x
end
customerLabel=label("손님: 종이 등을 함께 살펴봐 주세요.", 32)
requestLabel=label("손님 부탁: 확인 전", 44)
requestButton=button("부탁 재확인",function()
    if requestInfo and requestInfo.done==false then invoke("reconfirmRequest",{clue=requestInfo.clue,token=requestInfo.token}) end
end)
requestButton.Visible=false requestButton.Active=false requestButton.Selectable=false
status = label("종이 등에서 살펴볼 곳을 골라 주세요.", 56)
followupStatus = label("후속 부탁: 기록 확인 전", 58)
followupStatus.TextScaled=false followupStatus.TextSize=16 followupStatus.AutomaticSize=Enum.AutomaticSize.Y
followupEntry=button("후속 부탁 보기",function()
    if not pending and not locked and trade and trade.phase=="inspect" and not Sync.openFollowup(followupEntry) then status.Text="후속 부탁을 준비하고 있어요." end
end)
followupEntry.Name="FollowupEntry" followupEntry.Visible=false followupEntry.Active=false followupEntry.Selectable=false
followupEntry.SelectionGained:Connect(function()
    if not followupEntry.Visible then return end
    local top=followupEntry.AbsolutePosition.Y-panel.AbsolutePosition.Y+panel.CanvasPosition.Y
    local bottom=top+followupEntry.AbsoluteSize.Y local y=panel.CanvasPosition.Y
    if top<y then y=top elseif bottom>y+panel.AbsoluteSize.Y then y=bottom-panel.AbsoluteSize.Y end
    panel.CanvasPosition=Vector2.new(panel.CanvasPosition.X,math.clamp(y,0,math.max(0,panel.AbsoluteCanvasSize.Y-panel.AbsoluteSize.Y)))
end)
local function constrainStatus(target)
    local limit = Instance.new("UITextSizeConstraint")
    limit.MaxTextSize = 18
    limit.Parent = target
end
constrainStatus(status)
label("종이 등을 돌리고 보이는 이음새와 불빛을 눌러 보세요.", 32)
local preview = Instance.new("ViewportFrame")
local function fitPreview()
    preview.Size = UDim2.new(1, -16, 0, math.clamp(panel.AbsoluteSize.Y - 138, 40, 230))
end
preview.BackgroundColor3 = Color3.fromRGB(35, 30, 35)
preview.Ambient = Color3.fromRGB(180, 180, 180)
preview.LightColor = Color3.fromRGB(255, 240, 205)
place(preview)
panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPreview)
fitPreview()
local world = Instance.new("WorldModel")
world.Parent = preview
local model, seam, light, body = PaperLanternModel.create()
model.Parent = world
local camera = Instance.new("Camera")
camera.FieldOfView = 50
camera.CFrame = CFrame.lookAt(Vector3.new(0, 0, 7), Vector3.zero)
camera.Parent = preview
preview.CurrentCamera = camera
local priceStatus = label("가격 확인 안 됨", 0)
priceStatus.TextScaled = false
priceStatus.TextSize = 16
priceStatus.AutomaticSize = Enum.AutomaticSize.Y
local pendingPriceText = label("", 0)
pendingPriceText.TextScaled = false
pendingPriceText.TextSize = 16
pendingPriceText.AutomaticSize = Enum.AutomaticSize.Y
local function fitPriceWidth()
    local fraction = panel.AbsoluteSize.X < 400 and 0.40 or 0.55
    priceStatus.Size = UDim2.new(fraction, 0, 0, 0)
    pendingPriceText.Size = UDim2.new(fraction, 0, 0, 0)
end
panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPriceWidth)
fitPriceWidth()
local prompt = label("", 36)
local one, two, lowOffer, fullOffer, generalSale, collectorSale, counterAccept
refresh = function()
    local price = confirmedCurrent
    priceStatus.Text = price and ("희망 "..price.expected.."코인\n일반 "..price.general.."코인\n수집가 "..price.collector.."코인") or "가격 확인 안 됨"
    local pendingLines={}
    for _,record in ipairs(pendingRecords) do
        local old=confirmedPending[record.id]
        local item=type(record.trade)=="table" and record.trade.itemId
        local itemName=item=="compass" and "나침반" or item=="deskPhone" and "탁상전화" or item=="teaCup" and "찻잔" or item=="paperLantern" and "종이 등" or item=="pocketWatch" and "회중시계" or item=="musicBox" and "오르골" or "종류 확인 안 됨"
        table.insert(pendingLines,old and (itemName.."\n일반 "..old.general.."코인\n수집가 "..old.collector.."코인") or (itemName.."\n가격 확인 안 됨"))
    end
    pendingPriceText.Text=table.concat(pendingLines,"\n")
    if lowOffer and fullOffer and generalSale and collectorSale and counterAccept then
        lowOffer.Text=price and (math.floor(price.expected*0.9+0.5).."코인 제안") or "제안 가격 확인 안 됨"
        fullOffer.Text=price and (price.expected.."코인 제안") or "제안 가격 확인 안 됨"
        generalSale.Text=PriceView.saleLabel("일반 손님에게 판매",price,"general")
        collectorSale.Text=PriceView.saleLabel("수집가에게 판매",price,"collector")
        for _,node in {lowOffer,fullOffer,generalSale,collectorSale,counterAccept} do node.Active=price~=nil; node.Selectable=price~=nil end
    end
    local clue = state.open
    local found = clue and state.found[clue]
    prompt.Text = found and (clue == "seam" and "다시 보기: 종이 이음새가 겹쳐 있어요." or "다시 보기: 빛이 고르게 나와요.") or (clue == "seam" and "이음새는 어떻게 놓였나요?" or clue == "shade" and "불빛은 어떻게 보이나요?" or "살펴볼 곳을 고르세요.")
    one.Visible, two.Visible = clue ~= nil and not found, clue ~= nil and not found
    if clue then
        one.Text = clue == "seam" and "겹쳐 있어요" or "빛이 고르게 나와요"
        two.Text = clue == "seam" and "떨어져 있어요" or "한쪽이 어두워요"
    end
    if markDisclosure and shadeDisclosure then
        local disclosed = trade and trade.disclosed or {}
        markDisclosure.Text = disclosed.mark and "이음새 공개 중 · 공개 취소" or "이음새 공개하기"
        shadeDisclosure.Text = disclosed.repair and "불빛 공개 중 · 공개 취소" or "불빛 공개하기"
    end
end
-- Alternative buttons remain available for keyboard users.
button("이음새 살펴보기", function() Candidate.open(state, "seam"); refresh() end)
button("불빛 살펴보기", function() Candidate.open(state, "shade"); refresh() end)
one = button("", function()
    local clue = state.open
    if not clue then return end
    invoke("answer", {clue=clue == "seam" and "mark" or "repair", answer=clue == "seam" and "overlap" or "even"})
    if not locked and state.found[clue] then Candidate.cancel(state); refresh() end
end)
two = button("", function()
    local clue = state.open
    if not clue then return end
    invoke("answer", {clue=clue == "seam" and "mark" or "repair", answer=clue == "seam" and "apart" or "uneven"})
end)
button("질문 닫기", function() Candidate.cancel(state); status.Text = "질문을 닫았어요."; refresh() end)
button("손님 맞기", function() invoke("start") end)
actionStatus = label("단서를 찾은 뒤 손님에게 알려줄 수 있어요.", 72)
constrainStatus(actionStatus)
markDisclosure = button("이음새 공개하기", function() invoke("disclose", "mark") end)
shadeDisclosure = button("불빛 공개하기", function() invoke("disclose", "repair") end)
button("가격 정하기", function() invoke("negotiate") end)
lowOffer=button("제안 가격 확인 안 됨", function() if confirmedCurrent then invoke("offer",math.floor(confirmedCurrent.expected*0.9+0.5)) end end)
fullOffer=button("제안 가격 확인 안 됨", function() if confirmedCurrent then invoke("offer",confirmedCurrent.expected) end end)
counterAccept=button("역제안 수락", function() if confirmedCurrent then invoke("counterAccept") end end)
button("역제안 거절", function() invoke("counterReject") end)
button("야간 관찰", function() invoke("observe") end)
button("진열장 보관", function() invoke("store") end)
button("거래 물건 보관", function() invoke("hold") end)
generalSale=button("일반 손님에게 판매", function() if confirmedCurrent then invoke("sell", "general") end end)
collectorSale=button("수집가에게 판매", function() if confirmedCurrent then invoke("sell", "collector") end end)
button("가게에 전시", function() invoke("display") end)
button("거절", function() invoke("decline") end)
button("다음 손님", function() invoke("next") end)
button("다음 3일", function() invoke("restart") end)
button("다시 확인", function() invoke("get") end)
Sync.watch(script,function(kind,snapshot)
    if handedOff then return end
    if kind=="unknown" then locked=true if requestButton then requestButton.Visible=false requestButton.Active=false requestButton.Selectable=false end confirmedCurrent=nil confirmedPending={} if followupEntry then followupEntry.Active=false followupEntry.Selectable=false end status.Text="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." if refresh then refresh() end return end
    if snapshot and type(snapshot.state)=="table" and not pending and (locked or not trade or snapshot.state.version>trade.version) then invoke("get",nil,snapshot) end
end)
refresh()
invoke("get")

local drag = PreviewDrag.new()
local pointer, oldScroll
local function stopDrag()
    drag:cancel()
    pointer = nil
    if oldScroll ~= nil then panel.ScrollingEnabled = oldScroll; oldScroll = nil end
end
local function inside(p)
    local a, z, c, d = preview.AbsolutePosition, preview.AbsoluteSize, panel.AbsolutePosition, panel.AbsoluteSize
    return p.X >= a.X and p.X < a.X + z.X and p.Y >= a.Y and p.Y < a.Y + z.Y
        and p.X >= c.X and p.X < c.X + d.X and p.Y >= c.Y and p.Y < c.Y + d.Y
end
local function selectAt(p)
    if state.open or not trade or trade.phase ~= "inspect" or pending or locked then return end
    local a, c, d = preview.AbsolutePosition, panel.AbsolutePosition, panel.AbsoluteSize
    local clip = {left=c.X-a.X, top=c.Y-a.Y, right=c.X-a.X+d.X, bottom=c.Y-a.Y+d.Y}
    local function hit(target)
        return PreviewDrag.contains(camera, preview.AbsoluteSize, world, target, body, -target.CFrame.LookVector, p.X-a.X, p.Y-a.Y, clip)
    end
    local s, l = hit(seam), hit(light)
    if s == l then return end
    Candidate.open(state, s and "seam" or "shade")
    refresh()
end
preview.InputBegan:Connect(function(input)
    if handedOff or state.open or not inside(input.Position) then return end
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
    if not drag:begin(input, input.Position.X, input.Position.Y) then return end
    pointer, oldScroll = input, panel.ScrollingEnabled
    panel.ScrollingEnabled = false
end)
UserInputService.InputChanged:Connect(function(input)
    if handedOff then stopDrag(); return end
    if not pointer then return end
    local mouse = pointer.UserInputType == Enum.UserInputType.MouseButton1
    if input ~= pointer and not (mouse and input.UserInputType == Enum.UserInputType.MouseMovement) then return end
    if input.UserInputState == Enum.UserInputState.Cancel or state.open then stopDrag(); return end
    local dx, dy = drag:move(pointer, input.Position.X, input.Position.Y)
    if not dx then stopDrag(); return end
    local pivot = model:GetPivot()
    local rotation = CFrame.fromAxisAngle(camera.CFrame.UpVector, math.rad(dx * 0.5)) * CFrame.fromAxisAngle(camera.CFrame.RightVector, math.rad(dy * 0.5))
    model:PivotTo(CFrame.new(pivot.Position) * rotation * (pivot - pivot.Position))
end)
UserInputService.InputEnded:Connect(function(input)
    if handedOff then stopDrag(); return end
    if input ~= pointer then return end
    local p = input.Position
    local tapped = not drag.moved and (p.X-drag.startX)^2 + (p.Y-drag.startY)^2 <= 8^2
        and input.UserInputState ~= Enum.UserInputState.Cancel and inside(p)
    stopDrag()
    if tapped then selectAt(p) end
end)
UserInputService.WindowFocusReleased:Connect(stopDrag)
