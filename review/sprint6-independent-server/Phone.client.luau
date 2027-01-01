local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Layout = require(script.Parent:WaitForChild("PhoneLayout"))
local PriceView = require(script.Parent:WaitForChild("Sprint6PriceView"))
local Selection = require(script.Parent:WaitForChild("CupPendingSelection"))
local Sync = require(script.Parent:WaitForChild("Sprint6SyncBroker"))
local Presentation = require(script.Parent:WaitForChild("Sprint6SyncPresentation"))
local remote = Sync.client(script)
local exhibition = ReplicatedStorage:WaitForChild("CurioExhibition")
local handoff = script.Parent:WaitForChild("Sprint6Handoff")
local itemNames={musicBox="오르골",pocketWatch="회중시계",paperLantern="종이 등",teaCup="찻잔",deskPhone="탁상전화",compass="나침반"}
local trade, records, prices, pendingPrices = nil, {}, nil, {}
local busy, locked, gone, chosen = false, false, false, nil
local gui = Instance.new("ScreenGui")
gui.Name = "PhoneProductReview"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1,1)
root.BackgroundTransparency = 1
root.Parent = gui
local panel = Instance.new("ScrollingFrame")
panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
panel.CanvasSize = UDim2.new()
panel.ScrollBarThickness = 8
panel.BackgroundColor3 = Color3.fromRGB(43,34,36)
panel.Parent = root
local function resize()
    local x,w=Layout.panel(root.AbsoluteSize.X,root.AbsoluteSize.Y)
    panel.Position=UDim2.new(0,x,0.05,28)
    panel.Size=UDim2.new(0,w,0.9,-28)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()
local flow=Instance.new("UIListLayout")
flow.SortOrder=Enum.SortOrder.LayoutOrder
flow.Padding=UDim.new(0,6)
flow.Parent=panel
local order=0
local function add(class,text,height)
    local x=Instance.new(class)
    order+=1 x.LayoutOrder=order
    x.Size=UDim2.new(1,-8,0,height)
    x.Text=text x.TextWrapped=true x.TextScaled=true
    x.Parent=panel
    return x
end
local function label(text,height)
    local x=add("TextLabel",text,height)
    x.TextScaled=false x.TextSize=18 x.AutomaticSize=Enum.AutomaticSize.Y
    x.BackgroundTransparency=1 x.TextColor3=Color3.fromRGB(255,245,222)
    return x
end
local function button(text,fn)
    local x=add("TextButton",text,48)
    x.Selectable=true x.Activated:Connect(fn)
    return x
end
local function reveal(target,message)
    if gone or not target.Parent then return end
    target.Text=message
    task.defer(function()
        if gone or not target.Parent then return end
        local y=target.AbsolutePosition.Y-panel.AbsolutePosition.Y+panel.CanvasPosition.Y
        panel.CanvasPosition=Vector2.new(panel.CanvasPosition.X,math.clamp(y+target.AbsoluteSize.Y-panel.AbsoluteSize.Y+8,0,math.max(0,panel.AbsoluteCanvasSize.Y-panel.AbsoluteSize.Y)))
    end)
end
label("기획 미승인 검토 · 탁상전화",42)
local customerLabel=label("손님: 벨 그림 표시가 전원 없이도 켜지는지 궁금해요. 남겨진 말을 찾고 싶어요.",72)
local observation=label("전원이 연결된 상태: 벨 그림 표시가 켜졌다 꺼져요.",64)
local status=label("진행을 확인하고 있어요.",86)
local priceLabel=label("합성 가격 확인 전",58)
local choiceLabel=label("선택 전",92)
local followupStatus=label("후속 부탁: 기록 확인 전",58)
local followupEntry
followupEntry=button("후속 부탁 보기",function()
    if not busy and not locked and trade and trade.phase=="inspect" and not Sync.openFollowup(followupEntry) then status.Text="후속 부탁을 준비하고 있어요." end
end)
followupEntry.Name="FollowupEntry" followupEntry.Visible=false followupEntry.Active=false followupEntry.Selectable=false
followupEntry.SelectionGained:Connect(function()
    if not followupEntry.Visible then return end
    local top=followupEntry.AbsolutePosition.Y-panel.AbsolutePosition.Y+panel.CanvasPosition.Y
    local bottom=top+followupEntry.AbsoluteSize.Y local y=panel.CanvasPosition.Y
    if top<y then y=top elseif bottom>y+panel.AbsoluteSize.Y then y=bottom-panel.AbsoluteSize.Y end
    panel.CanvasPosition=Vector2.new(panel.CanvasPosition.X,math.clamp(y,0,math.max(0,panel.AbsoluteCanvasSize.Y-panel.AbsoluteSize.Y)))
end)
local refreshPending, refreshRequest, requestInfo, requestLabel, requestButton
local function invoke(action,value,initial,synchronized)
    if gone then return false end
    if busy then status.Text="앞선 요청을 처리하고 있어요." return false end
    if (locked and action~="get") or (action~="get" and not trade) then return false end
    if (action=="offer" or action=="counterAccept" or action=="sell") and not prices then return false end
    if (action=="pendingSellGeneral" or action=="pendingSellCollector") and not pendingPrices[value] then return false end
    busy=true
    local ok, result
    if synchronized then ok, result = true, synchronized else ok,result=pcall(function() return remote:InvokeServer(action,value,trade and trade.version or nil) end) end
    busy=false
    if ok and type(result)=="table" and result.ok==false and result.reason=="throttled" then
        status.Text="요청이 너무 많아요. 잠시 후 다시 시도하세요."
        return false
    end
    if not ok or type(result)~="table" or type(result.state)~="table" then
        locked=true prices=nil pendingPrices={} followupEntry.Active=false followupEntry.Selectable=false
        if refreshRequest then refreshRequest() end
        if initial then status.Text="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요."
        else reveal(status,"결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요.") end
        return false
    end
    trade=result.state records=type(result.pending)=="table" and result.pending or {}
    requestInfo=result.trial and result.trial.request or nil
    followupStatus.Text=Presentation.text(trade)
    locked=false prices,pendingPrices=PriceView.read(result)
    local story=type(result.story)=="table" and result.story or nil
    local alternate=type(trade.itemId)=="string" and story and story.id==trade.itemId..":followup" and story.token==trade.curioPriceRef
    customerLabel.Text=alternate and "손님: 분리 후 표시와 검토 화면 상태를 확인해 주세요." or "손님: 벨 그림 표시가 전원 없이도 켜지는지 궁금해요. 남겨진 말을 찾고 싶어요."
    followupStatus.Text=alternate and ("발급 사연: 후속 부탁 · "..Presentation.text(trade)) or (story and "발급 사연: 첫 감정" or "사연 발급 기록 확인 안 됨")
    local ready=alternate and trade.phase=="inspect" and not locked and not busy
    followupEntry.Visible,followupEntry.Active,followupEntry.Selectable=ready,ready,ready
    if trade.itemId~="deskPhone" then
        if result.ok then gone=true gui:Destroy() handoff:Fire(script) else locked=true end
        return false
    end
    priceLabel.Text=prices and ("합성 희망 "..prices.expected.." · 일반 "..prices.general.." · 수집가 "..prices.collector) or "합성 가격 확인 안 됨"
    observation.Text=trade.phoneDisconnected and "전원을 끊은 뒤 벨 그림 표시가 다시 켜졌어요. 소리와 발신자는 확인하지 못했어요." or "전원이 연결된 상태: 벨 그림 표시가 켜졌다 꺼져요."
    observation.Text="기본 관찰 · "..observation.Text
    if trade.phoneChoice=="record" then
        choiceLabel.Text="검토 화면에 예시 메시지 ‘도착하면 창가에 두어 주세요.’를 표시했어요. 실제 음성이나 기록은 확인하지 못했어요."
    elseif trade.phoneChoice=="wait" then
        choiceLabel.Text="검토 화면에서 예시 메시지를 표시하지 않기로 선택했어요."
    else
        choiceLabel.Text="선택 전"
    end
    if refreshPending then refreshPending() end
    if refreshRequest then refreshRequest() end
    if initial then status.Text=result.message or "현재 상태를 확인했어요."
    else reveal(status,result.message or "현재 상태를 확인했어요.") end
    return result.ok==true
end
requestLabel=label("손님 부탁: 확인 전",48)
requestButton=button("부탁 재확인",function()
    if requestInfo and requestInfo.done==false then invoke("reconfirmRequest",{clue=requestInfo.clue,token=requestInfo.token}) end
end)
requestButton.Visible=false requestButton.Active=false requestButton.Selectable=false
refreshRequest=function()
    local valid=type(requestInfo)=="table" and requestInfo.clue=="repair" and type(requestInfo.token)=="string"
    requestLabel.Text=valid and ("손님 부탁: 분리 후 벨 표시"..(requestInfo.done and " · 확인됨" or " · 확인 전")) or (requestInfo and "기존 부탁: 관찰 대상 확인 안 됨" or "손님 부탁: 확인 안 됨")
    local ready=valid and requestInfo.done==false and trade and trade.itemId=="deskPhone" and trade.phase=="inspect" and trade.discovered["repair"] and not locked
    requestButton.Visible=ready and true or false requestButton.Active=requestButton.Visible requestButton.Selectable=requestButton.Visible
end
button("현재 상태 확인",function() invoke("get") end)
button("감정 시작",function() invoke("start") end)
button("전원선을 뽑아 보기",function() invoke("phoneDisconnect") end)
button("벨 그림 표시가 다시 켜졌어요",function() invoke("answer",{clue="repair",answer="rings"}) end)
button("벨 그림 표시가 켜지지 않았어요",function() invoke("answer",{clue="repair",answer="silent"}) end)
button("예시 메시지 표시",function() if invoke("phoneChoice","record") then reveal(choiceLabel,choiceLabel.Text) end end)
button("예시 메시지 표시 안 함",function() if invoke("phoneChoice","wait") then reveal(choiceLabel,choiceLabel.Text) end end)
button("관찰 공개 / 취소",function() invoke("disclose","repair") end)
button("흥정 시작",function() invoke("negotiate") end)
button("확인된 합성 희망 가격 제안",function() if prices then invoke("offer",prices.expected) end end)
button("역제안 수락",function() invoke("counterAccept") end)
button("역제안 거절",function() invoke("counterReject") end)
button("거래 거절",function() invoke("decline") end)
button("야간 관찰",function() invoke("observe") end)
button("보관",function() invoke("store") end)
button("일반 판매 · 합성값",function() invoke("sell","general") end)
button("수집가 판매 · 합성값",function() invoke("sell","collector") end)
button("전시",function() if invoke("display") then exhibition:FireServer("view") end end)
button("보류",function() invoke("hold") end)
local pendingLabel=label("보류품을 선택해 주세요.",58)
local list=Instance.new("Frame")
list.AutomaticSize=Enum.AutomaticSize.Y list.Size=UDim2.new(1,-8,0,0) list.BackgroundTransparency=1
order+=1 list.LayoutOrder=order list.Parent=panel
local listLayout=Instance.new("UIListLayout") listLayout.SortOrder=Enum.SortOrder.LayoutOrder listLayout.Parent=list
refreshPending=function()
    local valid=Selection.validate(records)
    if not valid or not Selection.find(records,chosen) then chosen=nil end
    for _,x in ipairs(list:GetChildren()) do if x:IsA("TextButton") then x:Destroy() end end
    if not valid then pendingLabel.Text="보류 기록을 확인할 수 없어요." return end
    for i,record in ipairs(records) do
        local id=record.id
        local x=Instance.new("TextButton") x.Size=UDim2.new(1,0,0,48) x.LayoutOrder=i
        x.Text=(chosen==id and "선택됨 · " or "선택 · ")..i.." · "..(itemNames[record.trade.itemId] or "종류 확인 안 됨")
        x.TextWrapped=true x.TextScaled=true x.Selectable=true x.Parent=list
        x.Activated:Connect(function() if not busy and not locked and Selection.find(records,id) then chosen=id refreshPending() end end)
    end
    local selectedRecord=chosen and Selection.find(records,chosen)
    pendingLabel.Text=selectedRecord and ((itemNames[selectedRecord.trade.itemId] or "종류 확인 안 됨").." · 선택됨") or "보류품을 선택해 주세요."
end
local function selected(action)
    if busy or locked then return end
    local id,msg=Selection.action(records,chosen,action,pendingPrices)
    if not id then reveal(pendingLabel,msg) return end
    if invoke(action,id) and action=="pendingDisplay" then exhibition:FireServer("view") end
end
button("선택한 보류품 준비",function() selected("pendingPrepare") end)
button("선택한 보류품 전시",function() selected("pendingDisplay") end)
button("선택한 보류품 일반 판매",function() selected("pendingSellGeneral") end)
button("선택한 보류품 수집가 판매",function() selected("pendingSellCollector") end)
button("다음 손님",function() invoke("next") end)
local exhibitionLabel=label("전시 확인 전",100)
button("전시 확인",function() exhibition:FireServer("view") end)
exhibition.OnClientEvent:Connect(function(items,sharing,unknown,mine)
    if gone then return end
    local lines={mine=="error" and "전시를 확인하지 못했어요." or unknown and "이전 전시 수량 미상" or "개별 전시"}
    for _,group in ipairs({type(items)=="table" and items or {},type(mine)=="table" and mine or {}}) do
        for _,entry in ipairs(group) do
            if type(entry)=="table" then table.insert(lines,(type(entry.name)=="string" and entry.name or "전시").." · "..(itemNames[entry.item] or "종류 확인 안 됨")..(entry.kindOnly and " · 수량 미상" or " · #"..tostring(entry.ordinal))) end
        end
    end
    exhibitionLabel.Text=table.concat(lines,"\n")
end)
Sync.watch(script,function(kind,snapshot)
    if gone then return end
    if kind=="unknown" then locked=true prices=nil pendingPrices={} followupEntry.Active=false followupEntry.Selectable=false if refreshRequest then refreshRequest() end status.Text="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." return end
    if snapshot and type(snapshot.state)=="table" and not busy and (locked or not trade or snapshot.state.version>trade.version) then invoke("get",nil,true,snapshot) end
end)
invoke("get",nil,true)
