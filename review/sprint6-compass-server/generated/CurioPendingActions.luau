-- Pure review candidate transitions; caller must persist all returned values atomically.
local Actions = {}
local function copy(value)
    if type(value) ~= "table" then return value end
    local out={} for k,v in pairs(value) do out[k]=copy(v) end return out
end
function Actions.apply(state, trial, ledger, action, value, rules, envelope, makeId)
    state,trial,ledger=copy(state),copy(trial),copy(ledger)
    local pending=ledger.pending
    if action == "hold" then
        if value ~= nil or (state.phase ~= "night" and state.phase ~= "sell") or not state.owned then return nil,"지금은 보관할 수 없어요." end
        if state.itemId ~= "musicBox" and state.itemId ~= "pocketWatch" and state.itemId ~= "paperLantern" and state.itemId ~= "teaCup" and state.itemId ~= "deskPhone" and state.itemId ~= "compass" then return nil,"물건 기록을 확인할 수 없어요. 지금 거래를 계속해 주세요." end
        if #pending.records >= envelope.capacity then return nil,"보관 장소가 가득 찼어요. 지금 물건은 그대로예요." end
        if state.pendingHoldId ~= nil then return nil,"물건 기록을 확인할 수 없어요. 현재 물건은 그대로예요." end
        local id=makeId()
        if type(id) ~= "string" or #id == 0 or #id > 80 then return nil,"보관할 수 없어요. 다시 시도해 주세요." end
        for _, r in ipairs(pending.records) do if r.id == id then return nil,"보관할 수 없어요. 다시 시도해 주세요." end end
        for _, r in ipairs(ledger.instances.records) do if r.id == id then return nil,"보관할 수 없어요. 다시 시도해 주세요." end end
        table.insert(pending.records,{id=id,ready=false,origin=copy(state),trade=copy(state)})
        state.phase,state.result,state.owned="closed","held",false
        state.pendingHoldId=id
        if trial.status == "active" then
            trial.customers += 1
            if trial.day == 3 and trial.customers == 3 then trial.status="complete" end
        end
        return state,trial,ledger,"물건을 보관했어요. 다음 날 선택할 수 있어요."
    end
    if type(value) ~= "string" then return nil,"보관한 물건을 선택해 주세요." end
    local index
    for i,record in ipairs(pending.records) do if record.id == value then index=i break end end
    if not index then return nil,"보관한 물건을 찾을 수 없어요." end
    local record=pending.records[index]
    if not record.ready or trial.status ~= "active" then return nil,"다음 날 선택할 수 있어요." end
    if action == "pendingPrepare" then
        if record.trade.phase ~= "night" then return nil,"이미 확인했어요." end
        local ok=rules.apply(record.trade,"observe")
        if not ok then return nil,"물건을 확인할 수 없어요." end
        ok=rules.apply(record.trade,"store")
        if not ok then return nil,"물건을 확인할 수 없어요." end
        return state,trial,ledger,"보관한 물건을 열어 확인했어요."
    elseif action == "pendingSellGeneral" or action == "pendingSellCollector" then
        if state.phase ~= "waiting" then return nil,"지금 손님을 마친 뒤 선택해 주세요." end
        if type(trial.sales) ~= "number" or trial.sales + pending.daySales >= 2 then return nil,"오늘 판매 기록을 확인할 수 없거나 판매 기회를 다 썼어요." end
        if record.trade.phase ~= "sell" then return nil,"먼저 보관한 물건을 확인해 주세요." end
        record.trade.money=state.money
        local ok,message=rules.apply(record.trade,"sell",action == "pendingSellGeneral" and "general" or "collector")
        if not ok then return nil,message end
        state.money=record.trade.money
        pending.daySales += 1
        table.remove(pending.records,index)
        return state,trial,ledger,message
    elseif action == "pendingDisplay" then
        if record.trade.phase ~= "sell" then return nil,"먼저 보관한 물건을 확인해 주세요." end
        if #ledger.instances.records >= envelope.limit then return nil,"전시 장소가 가득 찼어요. 물건은 그대로 보관돼요." end
        local retained=copy(record)
        record.trade.displayed=state.displayed
        local ok,message=rules.apply(record.trade,"display")
        if not ok then return nil,message end
        local out=envelope.record(ledger,record.trade.itemId,record.id)
        if not out then return nil,"전시를 확인할 수 없어요. 물건은 그대로 보관돼요." end
        state.displayed=record.trade.displayed
        -- Keep the original purchase provenance with the same confirmed ID.
        local shown=out.instances.records[#out.instances.records]
        if shown.origin ~= nil or shown.retainedPending ~= nil then return nil,"물건 기록을 확인할 수 없어요. 현재 기록은 그대로예요." end
        shown.origin=copy(record.origin)
        shown.retainedPending=retained
        table.remove(out.pending.records,index)
        return state,trial,out,message
    end
    return nil,"지금은 할 수 없어요."
end
return Actions
