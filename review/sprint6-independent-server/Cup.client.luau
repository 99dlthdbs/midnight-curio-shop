local Players = game:GetService("Players")
local Candidate = require(script.Parent:WaitForChild("CupCandidate"))
local PreviewDrag = require(script.Parent:WaitForChild("PreviewDrag"))
local CupLayout = require(script.Parent:WaitForChild("CupLayout"))
local PriceView = require(script.Parent:WaitForChild("Sprint6PriceView"))
local PendingSelection = require(script.Parent:WaitForChild("CupPendingSelection"))
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
local state = Candidate.new()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CupModel = require(ReplicatedStorage:WaitForChild("CupModel"))
local Sync = require(script.Parent:WaitForChild("Sprint6SyncBroker"))
local Presentation = require(script.Parent:WaitForChild("Sprint6SyncPresentation"))
local remote = Sync.client(script)
local exhibition = ReplicatedStorage:WaitForChild("CurioExhibition")
local handoff = script.Parent:WaitForChild("Sprint6Handoff")
local trade, pendingRecords, pending, locked, handedOff = nil, {}, false, false, false
local confirmedCurrent, confirmedPending = nil, {}
local status, gui, refresh, refreshPending, requestExhibition, followupStatus, followupEntry, customerLabel
local selectedPendingId
local function invoke(action, value, synchronized)
    if handedOff or pending or (locked and action ~= "get") or (action ~= "get" and not trade) then return false end
    if (action == "offer" or action == "counterAccept" or action == "sell") and not confirmedCurrent then return false end
    if (action == "pendingSellGeneral" or action == "pendingSellCollector") and not confirmedPending[value] then return false end
    pending = true
    local ok, result
    if synchronized then ok, result = true, synchronized else ok, result = pcall(function() return remote:InvokeServer(action, value, trade and trade.version or nil) end) end
    pending = false
    if not ok or type(result) ~= "table" or type(result.state) ~= "table" then
        locked, confirmedCurrent, confirmedPending = true, nil, {}
        if followupEntry then followupEntry.Active=false followupEntry.Selectable=false end
        if status then status.Text = "결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." end
        if refresh then refresh() end
        return false
    end
    trade, pendingRecords, locked = result.state, type(result.pending)=="table" and result.pending or {}, false
    if followupStatus then followupStatus.Text=Presentation.text(trade) end
    if followupEntry then
        local story=type(result.story)=="table" and result.story or nil
        local alternate=type(trade.itemId)=="string" and story and story.id==trade.itemId..":followup" and story.token==trade.curioPriceRef
        if customerLabel then customerLabel.Text=alternate and "손님: 잔을 전달하기 전에 누수와 검토 상태를 확인해 주세요." or "손님: 친구와 함께 쓰던 잔이에요. 물이 새는지 살펴봐 주세요." end
        if followupStatus then followupStatus.Text=alternate and ("발급 사연: 후속 부탁 · "..Presentation.text(trade)) or (story and "발급 사연: 첫 감정" or "사연 발급 기록 확인 안 됨") end
        local ready=alternate and trade.phase=="inspect" and not locked and not pending
        followupEntry.Visible,followupEntry.Active,followupEntry.Selectable=ready,ready,ready
    end
    confirmedCurrent, confirmedPending = PriceView.read(result)
    if trade.itemId ~= "teaCup" then
        if result.ok then
            handedOff = true
            if gui then gui:Destroy() end
            handoff:Fire(script)
        else
            locked = true
            if status then status.Text = "현재 물건을 다시 확인해 주세요." end
        end
        return false
    end
    state.water = trade.cupWater == true
    if result.ok and (action == "next" or action == "restart") then Candidate.cancel(state) end
    if type(trade.discovered) == "table" then
        state.found.seam = trade.discovered.mark == true
        state.found.shade = trade.discovered.repair == true
    end
    if status then status.Text = result.message or "확인했어요." end
    if refresh then refresh() end
    return result.ok == true
end
gui = Instance.new("ScreenGui")
gui.Name = "Cup3DReview"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundTransparency = 1
root.Parent = gui
local panel = Instance.new("ScrollingFrame")
panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
panel.CanvasSize = UDim2.new()
panel.ScrollBarThickness = 6
panel.BackgroundColor3 = Color3.fromRGB(43, 34, 36)
panel.Parent = root
local notice=Instance.new("TextButton")
notice.Name="ExhibitionNotice"
notice.Visible=false
notice.Active=true
notice.Selectable=true
notice.TextSize=16
notice.TextScaled=false
notice.TextWrapped=true
notice.Font=Enum.Font.Gotham
notice.BackgroundColor3=Color3.fromRGB(245,226,190)
notice.TextColor3=Color3.fromRGB(55,36,27)
notice.ZIndex=10
notice.Parent=root
local noticeMode
-- Automatic canvas clamping on layout changes is not a user scroll.
local inputRevision=0
UserInputService.InputBegan:Connect(function() inputRevision+=1 end)
UserInputService.InputChanged:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseWheel then inputRevision+=1 end
end)
local function updatePanelLayout()
    local screenWidth,screenHeight=root.AbsoluteSize.X,root.AbsoluteSize.Y
    local left, width = CupLayout.panel(screenWidth,screenHeight)
    local side=screenHeight<=400 and left>=200
    local shift=0
    if notice.Visible then
        if side then
            notice.Size=UDim2.fromOffset(math.min(280,left-16),44)
            notice.Position=UDim2.fromOffset(8,32)
        else
            notice.Size=UDim2.fromOffset(width,44)
            notice.Position=UDim2.fromOffset(left,28)
            shift=math.max(0,80-(screenHeight*0.05+28))
        end
    end
    panel.Size = UDim2.new(0, width, 0.9, -28-shift)
    panel.Position = UDim2.new(0, left, 0.05, 28+shift)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePanelLayout)
updatePanelLayout()
local function setNotice(mode)
    noticeMode=mode
    notice.Text=mode=="ready" and "전시 결과 보기" or "전시 다시 확인"
    notice.Visible=mode~=nil
    updatePanelLayout()
end
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.Parent = panel
local order = 0
local function place(node)
    order += 1
    node.LayoutOrder = order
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
local function fitButton(x, container, minimum)
    local width=container.AbsoluteSize.X-16
    if width<=0 then return end
    local usable=math.max(1,width-12)
    local ok,bounds=pcall(function() return TextService:GetTextSize(x.Text,x.TextSize,x.Font,Vector2.new(usable,10000)) end)
    local height=ok and bounds and bounds.Y or (math.ceil((utf8.len(x.Text) or #x.Text)*x.TextSize/usable)*20)
    local desired=math.max(minimum,math.ceil(height)+12)
    if x.Size.Y.Offset~=desired then x.Size=UDim2.new(1,-16,0,desired) end
end
local textButtons={}
local function button(text, callback)
    local x = Instance.new("TextButton")
    x.Size = UDim2.new(1, -16, 0, 44)
    x.Text = text
    x.TextScaled = false
    x.TextSize = 16
    x.Font = Enum.Font.Gotham
    x.TextWrapped = true
    place(x)
    table.insert(textButtons,x)
    x:GetPropertyChangedSignal("Text"):Connect(function() fitButton(x,panel,44) end)
    fitButton(x,panel,44)
    x.Activated:Connect(callback)
    return x
end
panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
    for _,x in ipairs(textButtons) do fitButton(x,panel,44) end
end)
label("기획 검토 전 3D 후보 · 금 간 찻잔", 40)
customerLabel=label("손님: 친구와 함께 쓰던 잔이에요. 물이 새는지 살펴봐 주세요.", 56)
status = label("진행을 확인하고 있어요.", 58)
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
local priceStatus = label("가격 확인 안 됨", 60)
local function show(target, message)
    if handedOff or not target.Parent then return end
    target.Text = message
    task.defer(function()
        if handedOff or not target.Parent then return end
        local top = target.AbsolutePosition.Y - panel.AbsolutePosition.Y + panel.CanvasPosition.Y
        local bottom = top + target.AbsoluteSize.Y
        local maxScroll = math.max(0, panel.AbsoluteCanvasSize.Y - panel.AbsoluteSize.Y)
        local nextY = math.clamp(bottom - panel.AbsoluteSize.Y + 8, 0, maxScroll)
        if top < panel.CanvasPosition.Y then nextY = math.clamp(top, 0, maxScroll) end
        panel.CanvasPosition = Vector2.new(panel.CanvasPosition.X, nextY)
    end)
end
label("기본 감정: 잔을 돌려 금과 물 표식을 살펴보세요. 후속 부탁의 물 상태는 위에 따로 표시돼요.", 66)
local inspection=Instance.new("Frame") inspection.Name="CupInspection" inspection.Size=UDim2.new(1,0,0,0) inspection.AutomaticSize=Enum.AutomaticSize.Y inspection.BackgroundTransparency=1
place(inspection)
local inspectionLayout=Instance.new("UIListLayout") inspectionLayout.SortOrder=Enum.SortOrder.LayoutOrder inspectionLayout.Padding=UDim.new(0,4) inspectionLayout.Parent=inspection
local rotationRow=Instance.new("Frame") rotationRow.Size=UDim2.new(1,0,0,44) rotationRow.LayoutOrder=1 rotationRow.BackgroundTransparency=1 rotationRow.Parent=inspection
local leftTurn=Instance.new("TextButton") leftTurn.Text="왼쪽으로 돌리기" leftTurn.Size=UDim2.new(0.5,-2,1,0) leftTurn.TextWrapped=true leftTurn.TextScaled=true leftTurn.Selectable=true leftTurn.Parent=rotationRow
local rightTurn=Instance.new("TextButton") rightTurn.Text="오른쪽으로 돌리기" rightTurn.Position=UDim2.new(0.5,2,0,0) rightTurn.Size=UDim2.new(0.5,-2,1,0) rightTurn.TextWrapped=true rightTurn.TextScaled=true rightTurn.Selectable=true rightTurn.Parent=rotationRow
local preview = Instance.new("ViewportFrame") preview.LayoutOrder=2
local function resizePreview()
    preview.Size = UDim2.new(1, 0, 0, math.max(1, math.min(230, panel.AbsoluteSize.Y - 64)))
end
panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizePreview)
resizePreview()
preview.BackgroundColor3 = Color3.fromRGB(35, 30, 35)
preview.Ambient = Color3.fromRGB(180, 180, 180)
preview.LightColor = Color3.fromRGB(255, 240, 205)
preview.Parent=inspection
local world = Instance.new("WorldModel")
world.Parent = preview
local model = Instance.new("Model")
model.Parent = world
local function part(name, size, position, color, material)
    local x = Instance.new("Part")
    x.Name, x.Anchored, x.Size, x.CFrame = name, true, size, CFrame.new(position)
    x.Color, x.Material, x.Parent = color, material, model
    return x
end
local body = part("Cup", Vector3.new(2.8, 2, 1.8), Vector3.zero, Color3.fromRGB(237, 225, 201), Enum.Material.SmoothPlastic)
local seam = part("Crack", Vector3.new(0.15, 1.0, 0.12), Vector3.new(-0.65, 0.1, 0.96), Color3.fromRGB(85, 65, 55), Enum.Material.SmoothPlastic)
local light = part("WaterMark", Vector3.new(0.5, 0.5, 0.12), Vector3.new(0.65, 0, 0.96), Color3.fromRGB(100, 180, 220), Enum.Material.SmoothPlastic)
light.Shape = Enum.PartType.Ball
light.Transparency = 0.65
part("Rim", Vector3.new(3, 0.18, 2), Vector3.new(0, 1.08, 0), Color3.fromRGB(220, 205, 178), Enum.Material.SmoothPlastic)
part("Saucer", Vector3.new(3.6, 0.18, 2.6), Vector3.new(0, -1.12, 0), Color3.fromRGB(220, 205, 178), Enum.Material.SmoothPlastic)
part("Handle", Vector3.new(0.4, 1.1, 0.3), Vector3.new(1.6, 0, 0), Color3.fromRGB(220, 205, 178), Enum.Material.SmoothPlastic)
local camera = Instance.new("Camera")
camera.FieldOfView = 50
camera.CFrame = CFrame.lookAt(Vector3.new(0, 0, 7), Vector3.zero)
camera.Parent = preview
preview.CurrentCamera = camera
local function rotateModel(dx,dy)
    local pivot=model:GetPivot()
    local rotation=CFrame.fromAxisAngle(camera.CFrame.UpVector,math.rad(dx))*CFrame.fromAxisAngle(camera.CFrame.RightVector,math.rad(dy))
    model:PivotTo(CFrame.new(pivot.Position)*rotation*(pivot-pivot.Position))
end
leftTurn.Activated:Connect(function() rotateModel(-20,0) end)
rightTurn.Activated:Connect(function() rotateModel(20,0) end)
local function revealInspection(origin)
    local revision=inputRevision
    task.defer(function()
        task.wait()
        if handedOff or Sync.isModalOpen() or not inspection.Parent or not panel.Parent or inputRevision~=revision then return end
        local focused=origin and GuiService.SelectedObject==origin
        local top=inspection.AbsolutePosition.Y-panel.AbsolutePosition.Y+panel.CanvasPosition.Y
        local maximum=math.max(0,panel.AbsoluteCanvasSize.Y-panel.AbsoluteSize.Y)
        panel.CanvasPosition=Vector2.new(panel.CanvasPosition.X,math.clamp(top,0,maximum))
        if focused then
            task.defer(function()
                task.wait()
                if handedOff or Sync.isModalOpen() or inputRevision~=revision or not leftTurn.Parent then return end
                if GuiService.SelectedObject==origin or GuiService.SelectedObject==nil then GuiService.SelectedObject=leftTurn end
            end)
        end
    end)
end
local prompt = label("", 36)
local one, two
refresh = function()
    if handedOff then return end
    light.Transparency = state.water and 0 or 0.65
    priceStatus.Text = confirmedCurrent and ("희망 "..confirmedCurrent.expected.."코인 · 일반 "..confirmedCurrent.general.."코인 · 수집가 "..confirmedCurrent.collector.."코인") or "가격 확인 안 됨"
    if refreshPending then refreshPending() end
    local clue = state.open
    local found = clue and state.found[clue]
    prompt.Text = found and (clue == "seam" and "다시 보기: 잔에 금이 보여요." or "다시 보기: 관찰 중 물은 새지 않았어요.") or (clue == "seam" and "잔에 금이 보이나요?" or clue == "shade" and "관찰 중 물이 새나요?" or "살펴볼 곳을 고르세요.")
    one.Visible, two.Visible = clue ~= nil and not found, clue ~= nil and not found
    if clue then
        one.Text = clue == "seam" and "금이 보여요" or "새지 않아요"
        two.Text = clue == "seam" and "금이 없어요" or "새요"
    end
end
-- Alternative buttons remain available for keyboard users.
button("물을 부어 비교하기", function() if invoke("cupPour") then light.Transparency = 0 end; show(status, status.Text) end)
local markButton,waterButton
markButton=button("금 살펴보기", function() Candidate.open(state, "seam"); refresh(); revealInspection(markButton) end)
waterButton=button("물 살펴보기", function() if not Candidate.open(state, "shade") then show(status, "먼저 물을 부어 주세요.") else revealInspection(waterButton) end; refresh() end)
local function answer(correct)
    local clue = state.open
    if not clue then return end
    local serverClue = clue == "seam" and "mark" or "repair"
    local value = clue == "seam" and (correct and "crack" or "noCrack") or (correct and "holds" or "leaks")
    invoke("answer", {clue=serverClue, answer=value})
    if state.found[clue] then Candidate.cancel(state) end
    show(status, status.Text); refresh()
end
one = button("", function() answer(true) end)
two = button("", function() answer(false) end)
button("질문 닫기", function() Candidate.cancel(state); show(status, "질문을 닫았어요."); refresh() end)
button("함께한 시간을 간직해요", function() show(status, Candidate.respond(state, "remember")) end)
button("다른 쓰임을 천천히 생각해요", function() show(status, Candidate.respond(state, "use")) end)
button("현재 상태 확인", function() invoke("get"); refresh(); show(status,status.Text) end)
button("감정 시작", function() invoke("start"); refresh(); show(status,status.Text) end)
button("금 발견 공개 / 취소", function() invoke("disclose","mark"); show(status,status.Text) end)
button("누수 발견 공개 / 취소", function() invoke("disclose","repair"); show(status,status.Text) end)
button("흥정 시작", function() invoke("negotiate"); show(status,status.Text) end)
button("확인된 희망 가격 제안", function() if confirmedCurrent then invoke("offer",confirmedCurrent.expected); show(status,status.Text) end end)
button("역제안 수락", function() invoke("counterAccept"); show(status,status.Text) end)
button("역제안 거절", function() invoke("counterReject"); show(status,status.Text) end)
button("거래 거절", function() invoke("decline"); show(status,status.Text) end)
button("야간 관찰", function() invoke("observe"); show(status,status.Text) end)
button("보관", function() invoke("store"); show(status,status.Text) end)
button("일반 판매 · 합성값", function() invoke("sell","general"); show(status,status.Text) end)
button("수집가 판매 · 합성값", function() invoke("sell","collector"); show(status,status.Text) end)
button("전시", function() if invoke("display") then requestExhibition() else show(status,status.Text) end end)
button("보류", function() invoke("hold"); show(status,status.Text) end)
label("보류품 선택", 44)
local pendingFeedback=label("보류품을 선택해 주세요.", 54)
local pendingList=Instance.new("Frame")
pendingList.Name="CupPendingList"
pendingList.Size=UDim2.new(1,-16,0,0)
pendingList.AutomaticSize=Enum.AutomaticSize.Y
pendingList.BackgroundTransparency=1
place(pendingList)
local pendingLayout=Instance.new("UIListLayout")
pendingLayout.SortOrder=Enum.SortOrder.LayoutOrder
pendingLayout.Padding=UDim.new(0,4)
pendingLayout.Parent=pendingList
local names={musicBox="오르골",pocketWatch="회중시계",paperLantern="종이 등",teaCup="찻잔",deskPhone="탁상전화",compass="나침반"}
refreshPending = function()
    if handedOff then return end
    local valid=PendingSelection.validate(pendingRecords)
    if not valid or not PendingSelection.find(pendingRecords,selectedPendingId) then selectedPendingId=nil end
    local selected=GuiService.SelectedObject
    local focusId=selected and selected:IsDescendantOf(pendingList) and selected:GetAttribute("PendingId") or nil
    if focusId then GuiService.SelectedObject=nil end
    for _,child in ipairs(pendingList:GetChildren()) do if child:IsA("TextButton") then child:Destroy() end end
    local restore, first
    if valid then
        for index,record in ipairs(pendingRecords) do
            local id=record.id
            local x=Instance.new("TextButton")
            x.Name="PendingChoice"; x.Size=UDim2.new(1,-16,0,48); x.LayoutOrder=index
            x.TextWrapped=true; x.TextScaled=false; x.TextSize=16; x.Font=Enum.Font.Gotham
            x.Text=(selectedPendingId==id and "선택됨 · " or "선택 · ")..index.."/"..#pendingRecords.." · "..(names[record.trade.itemId] or "종류 확인 안 됨")..(record.ready and " · 준비 가능" or " · 다음 날")
            x:SetAttribute("PendingId",id)
            x.Active=not pending and not locked; x.Selectable=x.Active
            x.Parent=pendingList
            fitButton(x,pendingList,48)
            if x.Selectable and not first then first=x end
            if x.Selectable and id==focusId then restore=x end
            x.Activated:Connect(function()
                if pending or locked or not PendingSelection.find(pendingRecords,id) then return end
                selectedPendingId=id
                refreshPending()
            end)
        end
    end
    if focusId then GuiService.SelectedObject=restore or first end
    local record=PendingSelection.find(pendingRecords,selectedPendingId)
    if not valid then pendingFeedback.Text="보류 기록을 확인할 수 없어요. 다시 확인해 주세요."
    elseif not record then pendingFeedback.Text=#pendingRecords==0 and "보류품이 없어요." or "보류품을 선택해 주세요."
    else
        local price=confirmedPending[record.id]
        pendingFeedback.Text=(names[record.trade.itemId] or "종류 확인 안 됨")..(record.ready and " · 선택됨" or " · 다음 날 선택")
        pendingFeedback.Text ..= price and ("\n일반 "..price.general.." · 수집가 "..price.collector.."코인") or "\n가격 확인 안 됨"
    end
end
pendingList:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
    for _,x in ipairs(pendingList:GetChildren()) do if x:IsA("TextButton") then fitButton(x,pendingList,48) end end
end)
local function selectedAction(action)
    if pending or locked then show(pendingFeedback,"현재 상태를 다시 확인해 주세요."); return end
    local id,message=PendingSelection.action(pendingRecords,selectedPendingId,action,confirmedPending)
    if not id then show(pendingFeedback,message); return end
    local success=invoke(action,id)
    if handedOff then return end
    local response=status.Text
    refreshPending()
    if success and action=="pendingDisplay" then requestExhibition() else show(pendingFeedback,response) end
end
button("선택한 보류품 준비", function() selectedAction("pendingPrepare") end)
button("선택한 보류품 전시", function() selectedAction("pendingDisplay") end)
button("선택한 보류품 일반 판매", function() selectedAction("pendingSellGeneral") end)
button("선택한 보류품 수집가 판매", function() selectedAction("pendingSellCollector") end)
button("다음 손님", function() invoke("next"); refresh(); show(status,status.Text) end)
local pendingReveal, revealSequence
revealSequence=0
local exhibitionView=button("전시 확인", function() requestExhibition() end)
local exhibitionStatus=label("전시 정보 확인 전", 32)
local exhibitionList=Instance.new("Frame")
exhibitionList.Name="CupExhibitionList"
exhibitionList.Size=UDim2.new(1,-16,0,0)
exhibitionList.AutomaticSize=Enum.AutomaticSize.Y
exhibitionList.BackgroundTransparency=1
place(exhibitionList)
local exhibitionLayout=Instance.new("UIListLayout")
exhibitionLayout.SortOrder=Enum.SortOrder.LayoutOrder
exhibitionLayout.Padding=UDim.new(0,4)
exhibitionLayout.Parent=exhibitionList
local function fitExhibitionRow(row)
    local title=row:FindFirstChild("ExhibitionLabel")
    local width=exhibitionList.AbsoluteSize.X-16
    if not title or width<=0 then return end
    local usable=math.max(1,width-56-8)
    local ok,bounds=pcall(function() return TextService:GetTextSize(title.Text,title.TextSize,title.Font,Vector2.new(usable,10000)) end)
    local height=ok and bounds and bounds.Y or (math.ceil((utf8.len(title.Text) or #title.Text)*title.TextSize/usable)*20)
    local desired=math.max(56,math.ceil(height)+8)
    if row.Size.Y.Offset~=desired then row.Size=UDim2.new(1,-16,0,desired) end
end
exhibitionList:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
    for _,row in ipairs(exhibitionList:GetChildren()) do if row:IsA("Frame") then fitExhibitionRow(row) end end
end)
button("전시 공개", function() if trade and not pending and not locked then exhibition:FireServer("show",trade.version) end end)
button("전시 비공개", function() exhibition:FireServer("hide") end)
requestExhibition=function()
    revealSequence+=1
    local ticket=revealSequence
    pendingReveal={ticket=ticket,input=inputRevision,focus=GuiService.SelectedObject,auto=true}
    if notice.Visible then notice.Text="전시 확인 중" end
    exhibition:FireServer("view")
    task.delay(5,function()
        if pendingReveal and pendingReveal.ticket==ticket then
            pendingReveal.auto=false
            setNotice("waiting")
        end
    end)
end
-- An explicit activation is already user intent; do not re-check its own input
-- or hide the selected button before transferring focus.
local function commitExhibitionMove(focus)
    if handedOff or not exhibitionView.Parent or not panel.Parent then return end
    local top=exhibitionView.AbsolutePosition.Y-panel.AbsolutePosition.Y+panel.CanvasPosition.Y
    local maxScroll=math.max(0,panel.AbsoluteCanvasSize.Y-panel.AbsoluteSize.Y)
    if focus==notice or (focus and focus:IsDescendantOf(panel)) then
        GuiService.SelectedObject=exhibitionView
    end
    panel.CanvasPosition=Vector2.new(panel.CanvasPosition.X,math.clamp(top,0,maxScroll))
    if notice.Visible then setNotice(nil) end
end
local function moveToExhibition(revision,focus)
    task.defer(function()
        task.wait()
        if handedOff or not exhibitionView.Parent or not panel.Parent then return end
        if inputRevision~=revision or GuiService.SelectedObject~=focus then setNotice("ready"); return end
        commitExhibitionMove(focus)
    end)
end
notice.Activated:Connect(function()
    if noticeMode=="ready" then commitExhibitionMove(GuiService.SelectedObject)
    elseif noticeMode=="waiting" then requestExhibition() end
end)
exhibition.OnClientEvent:Connect(function(items,sharing,unknown,mine)
    if handedOff then return end
    exhibitionStatus.Text=mine == "error" and "전시를 확인하지 못했어요. 다시 접속해 주세요." or mine == false and "전시 확인 중" or unknown and "이전 전시 미상" or (sharing and "전시 공개 중" or "전시 비공개")
    for _,child in ipairs(exhibitionList:GetChildren()) do if child:IsA("Frame") then child:Destroy() end end
    local entries={}
    if type(items)=="table" then for _,item in ipairs(items) do table.insert(entries,item) end end
    if type(mine)=="table" then for _,item in ipairs(mine) do table.insert(entries,item) end end
    for index,item in ipairs(entries) do
        if type(item)=="table" then
            local row=Instance.new("Frame")
            row.Name="ExhibitionRow"; row.Size=UDim2.new(1,-16,0,56); row.BackgroundTransparency=1; row.LayoutOrder=index
            row.Parent=exhibitionList
            local title=Instance.new("TextLabel")
            title.Name="ExhibitionLabel"; title.Size=UDim2.new(1,-56,1,0); title.Position=UDim2.fromOffset(56,0)
            title.BackgroundTransparency=1; title.TextWrapped=true; title.TextScaled=false; title.TextSize=16; title.Font=Enum.Font.Gotham
            title.TextColor3=Color3.fromRGB(255,245,222)
            title.Text=(type(item.name)=="string" and item.name or "전시").." · "..(names[item.item] or "종류 확인 안 됨")..(item.kindOnly and " · 이전 수량 미상" or (" #"..tostring(item.ordinal or "?")))
            title.Parent=row
            if item.item=="teaCup" then
                local view=Instance.new("ViewportFrame")
                view.Name="CupThumbnail"; view.Size=UDim2.fromOffset(48,48); view.Position=UDim2.fromOffset(4,4); view.BackgroundTransparency=1; view.Parent=row
                local cup=CupModel.create(); cup.Parent=view
                local thumbCamera=Instance.new("Camera")
                thumbCamera.FieldOfView=48; thumbCamera.Parent=view
                local box=cup:GetBoundingBox()
                thumbCamera.CFrame=CFrame.lookAt(box.Position+Vector3.new(0,4.5,7).Unit*6.3,box.Position)
                view.CurrentCamera=thumbCamera
            end
            fitExhibitionRow(row)
        end
    end
    local reveal=pendingReveal
    if reveal and mine~=false then
        pendingReveal=nil
        if reveal.auto then moveToExhibition(reveal.input,reveal.focus) else setNotice("ready") end
    end
end)
Sync.watch(script,function(kind,snapshot)
    if handedOff then return end
    if kind=="unknown" then locked=true confirmedCurrent=nil confirmedPending={} if followupEntry then followupEntry.Active=false followupEntry.Selectable=false end status.Text="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." if refresh then refresh() end return end
    if snapshot and type(snapshot.state)=="table" and not pending and (locked or not trade or snapshot.state.version>trade.version) then invoke("get",nil,snapshot) end
end)
refresh()
invoke("get")
refresh()

local drag = PreviewDrag.new()
local pointer, oldScroll
local function position(input)
    -- InputObject.Position and GUI AbsolutePosition share CoreUISafeInsets coordinates.
    return Vector2.new(input.Position.X,input.Position.Y)
end
local function stopDrag()
    drag:cancel()
    pointer = nil
    if oldScroll ~= nil then panel.ScrollingEnabled = oldScroll; oldScroll = nil end
end
Sync.watchModal(script,function(open) if open then stopDrag() end end)
local function inside(p)
    local a, z, c, d = preview.AbsolutePosition, preview.AbsoluteSize, panel.AbsolutePosition, panel.AbsoluteSize
    return p.X >= a.X and p.X < a.X + z.X and p.Y >= a.Y and p.Y < a.Y + z.Y
        and p.X >= c.X and p.X < c.X + d.X and p.Y >= c.Y and p.Y < c.Y + d.Y
end
local function selectAt(p)
    if state.open then return end
    local a, c, d = preview.AbsolutePosition, panel.AbsolutePosition, panel.AbsoluteSize
    local clip = {left=c.X-a.X, top=c.Y-a.Y, right=c.X-a.X+d.X, bottom=c.Y-a.Y+d.Y}
    local function hit(target)
        return PreviewDrag.contains(camera, preview.AbsoluteSize, world, target, body, -target.CFrame.LookVector, p.X-a.X, p.Y-a.Y, clip)
    end
    local s, l = hit(seam), hit(light)
    if s == l then return end
    if not Candidate.open(state, s and "seam" or "shade") then show(status, "먼저 물을 부어 주세요.") end
    refresh()
end
preview.InputBegan:Connect(function(input)
    local p = position(input)
    if Sync.isModalOpen() or not inside(p) then return end
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
    if not drag:begin(input, p.X, p.Y) then return end
    pointer, oldScroll = input, panel.ScrollingEnabled
    panel.ScrollingEnabled = false
end)
UserInputService.InputChanged:Connect(function(input)
    if not pointer then return end
    local mouse = pointer.UserInputType == Enum.UserInputType.MouseButton1
    if input ~= pointer and not (mouse and input.UserInputType == Enum.UserInputType.MouseMovement) then return end
    if input.UserInputState == Enum.UserInputState.Cancel or Sync.isModalOpen() then stopDrag(); return end
    local p = position(input)
    local dx, dy = drag:move(pointer, p.X, p.Y)
    if not dx then stopDrag(); return end
    rotateModel(dx * 0.5,dy * 0.5)
end)
UserInputService.InputEnded:Connect(function(input)
    if input ~= pointer then return end
    local p = position(input)
    local tapped = not drag.moved and (p.X-drag.startX)^2 + (p.Y-drag.startY)^2 <= 8^2
        and input.UserInputState ~= Enum.UserInputState.Cancel and inside(p)
    stopDrag()
    if tapped then selectAt(p) end
end)
UserInputService.WindowFocusReleased:Connect(stopDrag)
