-- Private review candidate: the server-only policy rejects before storage.
local Policy = require(game:GetService("ServerStorage"):WaitForChild("Sprint6Candidate"):WaitForChild("ProductionPolicy"))
-- Independent fail-closed barrier until historical price validation is integrated.
local HISTORICAL_PRICE_CONTRACT_READY = false
if not HISTORICAL_PRICE_CONTRACT_READY then return end
if not Policy.allow() or not Policy.priceVersionReady() or not Policy.writerExclusionReady() then return end
-- Still blocked above; these modules are private to the alternate review project.
local priceRoot = game:GetService("ServerStorage"):WaitForChild("Sprint6Candidate")
local StoryBook = require(priceRoot:WaitForChild("StoryBook"))
local PriceSession = require(priceRoot:WaitForChild("PriceSession"))
local PriceFactory = require(priceRoot:WaitForChild("PriceRulesFactory"))
local PriceRegistry = require(priceRoot:WaitForChild("PriceRegistry"))
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Rules = require(ReplicatedStorage:WaitForChild("Sprint6Modules"):WaitForChild("CurioPendingRules"))
local Envelope = require(ReplicatedStorage:WaitForChild("Sprint6Modules"):WaitForChild("ReviewEnvelope"))
local PendingActions = require(ReplicatedStorage:WaitForChild("Sprint6Modules"):WaitForChild("CurioPendingActions"))
local store
if not RunService:IsStudio() then
	store = DataStoreService:GetDataStore("CurioPrototypeV1")
end
local remote = Instance.new("RemoteFunction")
remote.Name = "CurioAction"
remote.Parent = ReplicatedStorage
local sessions = {}
local exhibition = Instance.new("RemoteEvent")
exhibition.Name = "CurioExhibition"
exhibition.Parent = ReplicatedStorage

-- The projection is deliberately smaller than the private trade state.
local function projectLedger(ledger, name)
    local out, counts, seen = {}, {musicBox = 0, pocketWatch = 0, paperLantern = 0, teaCup = 0, deskPhone = 0, compass = 0}, {musicBox = 0, pocketWatch = 0, paperLantern = 0, teaCup = 0, deskPhone = 0, compass = 0}
    for _, record in ipairs(ledger.instances.records) do counts[record.item] += 1 end
    for _, itemId in {"musicBox", "pocketWatch", "paperLantern", "teaCup", "deskPhone", "compass"} do
        if ledger.types[itemId] then table.insert(out, {name = name, item = itemId, kindOnly = true}) end
    end
    for _, record in ipairs(ledger.instances.records) do
        seen[record.item] += 1
        table.insert(out, {name = name, item = record.item, ordinal = seen[record.item], quantity = counts[record.item]})
    end
    return out
end
local function publishExhibitions()
    for viewer in pairs(sessions) do
        local items = {}
        for owner, session in pairs(sessions) do
            local ledger = session.exhibitionLedger
            if owner ~= viewer and session.sharing and not session.busy and not session.error and ledger then
                for _, entry in ipairs(projectLedger(ledger, owner.DisplayName)) do table.insert(items, entry) end
            end
        end
        local own = sessions[viewer]
        local ready = not own.busy and not own.error and own.state and own.exhibitionLedger
        local mine = ready and projectLedger(own.exhibitionLedger, "내 전시") or (own.error and "error" or false)
        exhibition:FireClient(viewer, items, own.sharing == true, ready and own.exhibitionLedger.historyUnknown or false, mine)
    end
end

exhibition.OnServerEvent:Connect(function(player, action, expectedVersion)
    local session = sessions[player]
    if not session or type(action) ~= "string" then return end
    if action ~= "hide" then
        local now = os.clock()
        session.exhibitionTokens = math.min(4, (session.exhibitionTokens or 4) + (now - (session.exhibitionTime or now)))
        session.exhibitionTime = now
        if session.exhibitionTokens < 1 then return end
        session.exhibitionTokens -= 1
    end
    if action == "hide" then
        if session.sharing then session.sharing = false; publishExhibitions() end
    elseif action == "show" then
        local current = session.state
        if not session.busy and not session.error and current and current.version == expectedVersion
            and session.exhibitionLedger and (session.exhibitionLedger.types.musicBox or session.exhibitionLedger.types.pocketWatch or session.exhibitionLedger.types.paperLantern or session.exhibitionLedger.types.teaCup or session.exhibitionLedger.types.deskPhone or session.exhibitionLedger.types.compass or #session.exhibitionLedger.instances.records > 0) then
            session.sharing = true
        end
        publishExhibitions()
    elseif action == "view" then
        publishExhibitions()
    end
end)


local function copy(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for key, item in pairs(value) do result[key] = copy(item) end
	return result
end

local function requestedClue(trial,item)
    if not trial or trial.status~="active" then return nil end
    if trial.day==2 then return item=="deskPhone" and "repair" or "mark" end
    if trial.day==3 then return item=="compass" and "mark" or "repair" end
    return nil
end
local function independentRequest(item)
    return ({musicBox="repair",pocketWatch="mark",paperLantern="mark",teaCup="repair",deskPhone="repair",compass="mark"})[item]
end
local function publicTrial(session)
    local trial = copy(session.trial)
    if trial then trial.request=nil end
    if trial and session.request then trial.request={clue=session.request.clue,done=session.request.done,token=session.request.token} end
    if trial and type(trial.sales) == "number" and session.exhibitionLedger and session.exhibitionLedger.pending then
        trial.sales += session.exhibitionLedger.pending.daySales
    end
    local carry = session.exhibitionLedger and session.exhibitionLedger.pending.currentCarry
    if trial and carry and carry.final then trial.status = "complete" end
    local log = session.exhibitionLedger and session.exhibitionLedger.pending.earlyCloseLog
    if trial and trial.status == "complete" and log and not log.previousUnknown then
        local total = (trial.day - 1) * 3 + trial.customers
        for _, entry in ipairs(log.entries) do
            if entry.cycle == log.cycle and entry.day < trial.day then total -= entry.skipped end
        end
        trial.completedTotal = total
    end
    return trial
end

local function canCarry(session)
    local state, trial, ledger = session.state, session.trial, session.exhibitionLedger
    if not state or not ledger or not ledger.pending or ledger.pending.currentCarry or trial.status ~= "active"
        or (state.phase ~= "night" and state.phase ~= "sell") or not state.owned
        or type(trial.customers) ~= "number" or trial.customers < 0 or trial.customers > 2 or type(trial.sales) ~= "number"
        or trial.sales + ledger.pending.daySales ~= 2 then return false end
    return #ledger.pending.records >= Envelope.capacity and #ledger.instances.records >= Envelope.limit
end
local function carryFinal(session)
    local carry = session.exhibitionLedger and session.exhibitionLedger.pending.currentCarry
    return carry ~= nil and carry.final == true
end
local function carryActive(session)
    return session.exhibitionLedger ~= nil and session.exhibitionLedger.pending.currentCarry ~= nil
end

-- Compare the entire saved snapshot, including fields from older or newer versions.
local function sameValue(a, b)
	if type(a) ~= type(b) then return false end
	if type(a) ~= "table" then return a == b end
	for key, value in pairs(a) do
		if not sameValue(value, b[key]) then return false end
	end
	for key in pairs(b) do
		if a[key] == nil then return false end
	end
	return true
end

local function loadPlayer(player)
	local session = { busy = true, state = nil, error = nil, tokens = 5, lastRequest = os.clock(),
		trial = Envelope.fresh(), exhibitionLedger = Envelope.freshLedger() }
	sessions[player] = session
	if RunService:IsStudio() then
		session.state = Rules.newState(true)
        session.deleted = {}
	else
		local success, value = pcall(function()
			return store:GetAsync("player_" .. player.UserId)
		end)
        local registryOk, registry = pcall(PriceRegistry.versions)
        local trustOk, trusted = pcall(PriceRegistry.trustedStoreProvenance)
        local stories = success and StoryBook.open(value) or nil
        local book = stories and registryOk and trustOk and PriceSession.open(stories.source, registry, Rules, PriceFactory, trusted) or nil
        if book and not stories.audit(book.rules) then book=nil end
		local decoded, progress, ledger, storyToken, deleted, issuedRecords, saved, request
        if book and value ~= nil then
            local ok, a, b, c, d, e, f, g, snapshot = pcall(function()
                local trade, trial, exhibition, token, tombstones, issuances, request = Envelope.decode(book.source, book.rules)
                if not trade or not book.consistent(exhibition, issuances) or not stories.matches(trade,request) then return nil end
                return trade, trial, exhibition, token, tombstones, issuances, request, copy(value)
            end)
            if ok then decoded, progress, ledger, storyToken, deleted, issuedRecords, request, saved = a, b, c, d, e, f, g, snapshot end
        end
		if success and book and (value == nil or decoded ~= nil) then
			session.state = decoded or Rules.newState(true)
			session.trial = progress or Envelope.fresh()
			session.exhibitionLedger = ledger or Envelope.freshLedger()
            session.storyToken = storyToken
            session.request = request
            session.deleted = deleted or {}
            session.issuedRecords = issuedRecords or {}
			session.hadRecord = value ~= nil
			session.saved = saved
		else
			session.error = success and value ~= nil and "저장 데이터 형식을 확인하지 못했어요. 데이터를 변경하지 않았어요. 다시 접속해 주세요."
                or "저장 데이터를 불러오지 못했습니다. 다시 접속해 주세요."
		end
	end
	session.busy = false
end

Players.PlayerAdded:Connect(loadPlayer)
Players.PlayerRemoving:Connect(function(player) sessions[player] = nil; publishExhibitions() end)
for _, player in Players:GetPlayers() do task.spawn(loadPlayer, player) end

local function runConfirmedAction(player, action, value, expectedVersion)
	local session = sessions[player]
	if not session or session.busy then return { ok = false, message = "잠시 후 다시 시도하세요." } end
	if session.error then return { ok = false, message = session.error } end
    -- Reconstruct a fresh transaction context for each request. Failed attempts
    -- do not mutate the last confirmed session or its durable envelope.
    local registryOk, registry = pcall(PriceRegistry.versions)
    local trustOk, trusted = pcall(PriceRegistry.trustedStoreProvenance)
    local stories = StoryBook.open(session.saved)
    local book = stories and registryOk and trustOk and PriceSession.open(stories.source, registry, Rules, PriceFactory, trusted) or nil
    if book and (not stories.audit(book.rules) or not stories.matches(session.state,session.request)) then book=nil end
    if not book then return {ok=false, message="가격 이력을 확인할 수 없어요. 다시 접속해 주세요."} end
    local Rules = book.rules
	local now = os.clock()
	session.tokens = math.min(5, session.tokens + (now - session.lastRequest) * 0.5)
	session.lastRequest = now
	if session.tokens < 1 then return { ok = false, reason = "throttled", message = "요청이 너무 많아요. 잠시 후 다시 시도하세요." } end
	session.tokens -= 1
	if type(action) ~= "string" or #action > 32 then return { ok = false, message = "알 수 없는 요청이에요." } end
	-- Review option A uses the exact same atomic transition as restart.
	if action == "continue" then action = "restart" end
	if action == "get" then
		local object = Rules.itemObject(session.state)
		local messages = { held = object .. " 보관했어요.", general = object .. " 팔았어요!", collector = object .. " 팔았어요!", display = object .. " 가게에 전시했어요!", declined = "이번에는 사지 않았어요." }
		local message = carryFinal(session) and "3일이 끝났어요. 다시 시작한 뒤 이 물건을 계속 처리해요." or session.state.phase == "waiting" and "손님: 안녕하세요! 이 물건 좀 봐 주실래요?" or messages[session.state.result]
		if not message and session.state.phase == "night" then
			local item = session.state.purchasePrice and (session.state.purchasePrice .. "코인에 산 " .. object) or object
			message = item .. (session.state.observed and " 진열장에 넣어보세요." or (session.state.itemId == "deskPhone" and " 관찰해보세요." or " 열어보세요."))
		elseif not message and session.state.phase == "sell" then
			message = object .. " 팔거나 가게에 전시할지 골라보세요."
		end
		return { ok = true, state = copy(session.state), message = message or ("손님의 " .. object .. " 살펴보세요."), storyToken = session.storyToken, storyPersisted = session.storyToken ~= nil and not RunService:IsStudio(), trial = publicTrial(session), deleted = copy(session.deleted or {}), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session) }
	end
	if expectedVersion ~= session.state.version then
		return { ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = "상태가 변경되어 화면을 새로 고쳤습니다." }
	end
    local currentStory=stories.current()
    if action=="followup" and currentStory and currentStory.storyId~=currentStory.item..":followup" then
        return {ok=false,state=copy(session.state),trial=publicTrial(session),message="이 거래에는 이 부탁이 발급되지 않았어요."}
    end
    if currentStory and currentStory.storyId==currentStory.item..":followup" then
        if action=="answer" or action=="disclose" or action=="compassChoice" or action=="phoneChoice" then
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="발급된 사연의 부탁에서 확인해 주세요."}
        end
        if action=="negotiate" and (type(session.state.curioFollowup)~="table" or session.state.curioFollowup.choice==nil) then
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="먼저 발급된 부탁을 확인하고 선택해 주세요."}
        end
    end
    if action == "followup" and (type(value)~="table" or type(value.token)~="string" or value.token=="" or value.token~=session.storyToken or value.token~=session.state.curioPriceRef) then
        return {ok=false,state=copy(session.state),message="이 거래의 사연을 확인할 수 없어요."}
    end
    if action == "deleteList" then
        local list={}
        for _,record in ipairs(session.exhibitionLedger.instances.records) do
            if Envelope.findVerified(session.issuedRecords or {},record,Rules,session.state.version) then table.insert(list,{id=record.id,item=record.item}) end
        end
        return {ok=true,state=copy(session.state),trial=publicTrial(session),deleteRecords=list}
    end
    if action == "deletePrepare" then
        session.deleteProposal=nil
        if type(value)~="string" or #value==0 or #value>80 then return {ok=false,state=copy(session.state),trial=publicTrial(session),message="물건을 선택해 주세요."} end
        local l=session.exhibitionLedger local count=#l.instances.records local target
        for _,record in ipairs(l.instances.records) do if record.id==value then target=record break end end
        if not target or not Envelope.findVerified(session.issuedRecords or {},target,Rules,session.state.version) or type(session.state.displayed)~="number" or session.state.displayed~=count
            or count<1 or (session.state.phase=="closed" and session.state.result=="display" and count==1) then
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="이 기록의 삭제 영향을 확인할 수 없어요."}
        end
        local ok,nonce=pcall(function() return HttpService:GenerateGUID(false) end)
        local issued,request=pcall(function() return HttpService:GenerateGUID(false) end)
        if not ok or not issued or type(nonce)~="string" or type(request)~="string" or #nonce==0 or #request==0 or #nonce>80 or #request>80 then
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="삭제 확인을 준비할 수 없어요."}
        end
        session.deleteProposal={id=value,item=target.item,nonce=nonce,requestId=request,version=session.state.version,count=count}
        return {ok=true,state=copy(session.state),trial=publicTrial(session),deleteProposal=copy(session.deleteProposal)}
    end
    if action == "deleteConfirm" then
        if RunService:IsStudio() or type(value)~="table" or type(value.id)~="string" or type(value.nonce)~="string" or type(value.requestId)~="string" then
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="삭제 확인을 검증할 수 없어요."}
        end
        for _,t in ipairs(session.deleted or {}) do
            if t.id==value.id or (t.requestId and t.requestId==value.requestId) then
                return {ok=false,state=copy(session.state),trial=publicTrial(session),message="이미 처리되었거나 요청을 확인할 수 없어요."}
            end
        end
        local proposal=session.deleteProposal
        if not proposal or value.id~=proposal.id or value.nonce~=proposal.nonce or value.requestId~=proposal.requestId
            or proposal.version~=session.state.version then
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="삭제 확인이 만료됐어요."}
        end
    end
	if action == "start" and session.state.phase == "waiting" then
		local customer = workspace:FindFirstChild("Customer")
		local body = customer and customer:FindFirstChild("Body")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not body or not body:IsA("BasePart") then
			return { ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = "손님을 찾을 수 없어요. 잠시 후 다시 눌러 주세요." }
		end
		if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			return { ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = "캐릭터가 준비되면 다시 눌러 주세요." }
		end
		if (root.Position - body.Position).Magnitude > 12 then
			return { ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = "손님에게 가까이 가서 다시 눌러 주세요." }
		end
	end

	-- After the two confirmed sales, this customer can inspect and decline.
	local quota = session.trial
	local used = type(quota.sales) == "number" and quota.sales + session.exhibitionLedger.pending.daySales or quota.sales
	local blocked = quota.status == "active" and (used == "unknown" or used >= 2)
	if blocked and (action == "negotiate" or action == "offer" or action == "counterAccept" or action == "counterReject") then
		local reason = quota.sales == "unknown" and "오늘 판매 기록을 확인할 수 없어요. 살펴보고 안 살래요를 눌러요."
			or "오늘 판매 기회를 다 썼어요. 살펴보고 안 살래요를 눌러요."
		return {ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = reason}
	end
	if (session.trial.status == "complete" or carryFinal(session)) and action ~= "restart" and action ~= "compactLossless" and action ~= "deleteConfirm" then
		return {ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = "3일 결과를 확인하고 다시 시작해요."}
	end
	if action == "restart" and not carryFinal(session) and (session.trial.status ~= "complete" or session.state.phase ~= "closed" or value ~= nil) then
		return {ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = "지금은 다시 시작할 수 없어요."}
	end
	local currentCarry = session.exhibitionLedger.pending.currentCarry
	if action == "carryDay" and (value ~= "confirm-close" or not canCarry(session)) then
		return {ok=false, state=copy(session.state), pending=copy(session.exhibitionLedger.pending.records), canCarry=canCarry(session), carryFinal=carryFinal(session), carryActive=carryActive(session), trial=publicTrial(session), message="지금은 다음 날로 넘길 수 없어요."}
	end
	if currentCarry and not currentCarry.final and action ~= "observe" and action ~= "store" and action ~= "sell" and action ~= "display" and action ~= "compactLossless" and action ~= "deleteConfirm" then
		return {ok=false, state=copy(session.state), pending=copy(session.exhibitionLedger.pending.records), canCarry=false, carryFinal=false, carryActive=true, trial=publicTrial(session), message="먼저 현재 물건을 처리해 주세요."}
	end
	if currentCarry and currentCarry.final and action == "restart" and value ~= nil then
		return {ok=false, state=copy(session.state), pending=copy(session.exhibitionLedger.pending.records), canCarry=false, carryFinal=true, carryActive=true, trial=publicTrial(session), message="지금은 다시 시작할 수 없어요."}
	end
    if action == "compactLossless" and RunService:IsStudio() then
        return {ok=false, state=copy(session.state), trial=publicTrial(session), message="저장 결과를 확인할 수 없는 환경이에요."}
    end
    if action == "compactLossless" and value ~= "confirm" then
        return {ok=false, state=copy(session.state), trial=publicTrial(session), message="정확히 같은 기록만 줄일 수 있어요. 확인 후 선택해 주세요."}
    end
    if action == "compactLossless" and Envelope.hasCompaction(book.source) then
        return {ok=true, state=copy(session.state), trial=publicTrial(session), pending=copy(session.exhibitionLedger.pending.records),
            canCarry=canCarry(session), carryFinal=carryFinal(session), carryActive=carryActive(session),
            message="같은 기록을 보존하고 있어요. 물건과 잔액은 그대로예요."}
    end
	local isPending = action == "hold" or action == "pendingPrepare" or action == "pendingSellGeneral" or action == "pendingSellCollector" or action == "pendingDisplay"
	if action == "sell" and type(used) == "number" and used >= 2 then
		return {ok=false, state=copy(session.state), pending=copy(session.exhibitionLedger.pending.records), canCarry=canCarry(session), carryFinal=carryFinal(session), carryActive=carryActive(session), trial=publicTrial(session), message="오늘 판매 기회를 다 썼거나 기록을 확인할 수 없어요."}
	end
    if action == "reconfirmRequest" then
        local req=session.request
        local clue=requestedClue(session.trial,session.state.itemId)
        if clue and currentStory and currentStory.storyId==currentStory.item..":followup" then clue=independentRequest(currentStory.item) end
        local legacy=session.trial.status=="active" and (session.trial.day==2 and "mark" or session.trial.day==3 and "repair" or nil)
        if type(value)~="table" or type(req)~="table" or not clue or value.clue~=req.clue or (req.clue~=clue and req.clue~=legacy)
            or type(value.token)~="string" or value.token=="" or value.token~=req.token or req.token~=session.storyToken
            or req.done~=false or session.state.phase~="inspect" or session.state.discovered[clue]~=true then
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="이 요청은 확인할 수 없어요."}
        end
    end
	session.busy = true
	local nextState, trial, ledger, message
    local deleted=copy(session.deleted or {})
    local issuedRecords=copy(session.issuedRecords or {})
    local pendingOriginal
    if action == "pendingDisplay" then
        for _,record in ipairs(session.exhibitionLedger.pending.records) do
            if record.id==value then pendingOriginal=copy(record) break end
        end
    end
    if action == "reconfirmRequest" then
        nextState,trial,ledger=copy(session.state),copy(session.trial),copy(session.exhibitionLedger)
        message="손님: 다시 봐 줘서 고마워요."
    elseif action == "deleteConfirm" then
        nextState,trial,ledger=copy(session.state),copy(session.trial),copy(session.exhibitionLedger)
        local proposal=session.deleteProposal local found
        for index,record in ipairs(ledger.instances.records) do if record.id==proposal.id and record.item==proposal.item then found=index break end end
        if not found or #ledger.instances.records~=proposal.count or nextState.displayed~=proposal.count then
            session.busy=false session.deleteProposal=nil
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="삭제 영향을 다시 확인해 주세요."}
        end
        local evidenceIndex=Envelope.findVerified(issuedRecords,ledger.instances.records[found],Rules,session.state.version)
        if not evidenceIndex then session.busy=false session.deleteProposal=nil return {ok=false,state=copy(session.state),trial=publicTrial(session),message="물건 출처를 확인할 수 없어요."} end
        table.remove(issuedRecords,evidenceIndex)
        table.remove(ledger.instances.records,found) nextState.displayed-=1
        table.insert(deleted,{id=proposal.id,requestId=proposal.requestId})
        message="선택한 전시 기록을 영구 삭제했어요."
    elseif action == "compactLossless" then
        nextState,trial,ledger=copy(session.state),copy(session.trial),copy(session.exhibitionLedger)
        message="기록 표현을 확인했어요. 물건과 잔액은 그대로예요."
	elseif action == "carryDay" then
		nextState, trial, ledger = copy(session.state), copy(session.trial), copy(session.exhibitionLedger)
		table.insert(ledger.pending.earlyCloseLog.entries, {cycle=ledger.pending.earlyCloseLog.cycle,
            day=trial.day, completed=trial.customers, skipped=3-trial.customers})
        ledger.pending.currentCarry = {version=1, sourceDay=trial.day, final=trial.day == 3}
		if trial.day == 3 then
			message = "3일이 끝났어요. 다시 시작한 뒤 이 물건을 처리해요."
		else
			trial.day, trial.customers, trial.sales = trial.day + 1, 0, 0
			ledger.pending.daySales = 0
			for _, record in ipairs(ledger.pending.records) do record.ready = true end
			message = "다음 날이에요. 먼저 이 물건을 처리해요."
		end
	elseif action == "restart" and currentCarry and currentCarry.final then
		nextState, trial, ledger = copy(session.state), copy(session.trial), copy(session.exhibitionLedger)
		trial.status, trial.day, trial.customers, trial.sales = "active", 1, 0, 0
		ledger.pending.daySales = 0
		ledger.pending.currentCarry.final = false
		for _, record in ipairs(ledger.pending.records) do record.ready = true end
		message = "다시 시작했어요. 먼저 이 물건을 처리해요."
	elseif isPending then
		local called, nextValue, trialValue, ledgerValue, text = pcall(PendingActions.apply, session.state, session.trial, session.exhibitionLedger, action, value, Rules, Envelope, function()
			return HttpService:GenerateGUID(false)
		end)
		if not called then
			session.busy=false
			return {ok=false, state=copy(session.state), pending=copy(session.exhibitionLedger.pending.records), canCarry=canCarry(session), carryFinal=carryFinal(session), carryActive=carryActive(session), trial=publicTrial(session), message="처리하지 못했어요. 현재 물건은 그대로예요."}
		end
		if not nextValue then
			session.busy=false
			return {ok=false, state=copy(session.state), pending=copy(session.exhibitionLedger.pending.records), canCarry=canCarry(session), carryFinal=carryFinal(session), carryActive=carryActive(session), trial=publicTrial(session), message=trialValue}
		end
		nextState,trial,ledger,message=nextValue,trialValue,ledgerValue,text
	else
	local nextState0 = copy(session.state)
	local called, ok, text = pcall(Rules.apply, nextState0, action == "restart" and "next" or action, value)
	nextState, message = nextState0, text
	if not called then
		session.busy = false
		session.error = "처리 중 문제가 생겼어요. 다시 접속해 주세요."
        if session.sharing then session.sharing = false; publishExhibitions() end
		return { ok = false, message = session.error }
	end
	if not ok then
		session.busy = false
        if session.sharing then publishExhibitions() end
		return { ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = message }
	end
	-- A future reviewed server policy may select the new item only at a
	-- confirmed ordinary next-customer transition, never from client input.
	if action == "next" and not currentCarry and session.trial.status == "active"
		and session.state.phase == "closed" and session.state.itemId ~= nil
		and nextState.phase == "waiting" then
		local selectedOk, selected = pcall(Policy.nextItem, copy(session.state), copy(session.trial))
		if not selectedOk or (selected ~= nil and selected ~= "paperLantern" and selected ~= "teaCup" and selected ~= "deskPhone" and selected ~= "compass" and selected ~= "musicBox" and selected ~= "pocketWatch") then
			session.busy = false
			return {ok = false, state = copy(session.state), trial = publicTrial(session), message = "다음 물건을 확인하지 못했어요."}
		end
		if selected then nextState.itemId = selected end
	end
	trial = copy(session.trial)
	if currentCarry then
		-- The carried customer was already finished at the day boundary.
	elseif action == "restart" then
		trial.status, trial.day, trial.customers, trial.sales = "active", 1, 0, 0
	elseif trial.status == "legacy" then
		trial = Envelope.afterLegacy(trial, session.state, nextState, action)
	elseif trial.status == "active" then
		if action == "sell" and nextState.phase == "closed" and (nextState.result == "general" or nextState.result == "collector") and type(trial.sales) == "number" then
			trial.sales += 1
		end
		if session.state.phase ~= "closed" and nextState.phase == "closed" then
			trial.customers += 1
			if trial.day == 3 and trial.customers == 3 then trial.status = "complete" end
		elseif action == "next" and trial.customers == 3 then
			trial.day += 1
			trial.customers, trial.sales = 0, 0
		end
	end
	ledger = copy(session.exhibitionLedger)
    if currentCarry and (action == "sell" or action == "display") then
        if action == "sell" then ledger.pending.daySales += 1 end
        ledger.pending.currentCarry = nil
    end
    if action == "display" then
        local id
        if nextState.itemId ~= nil then
            if #ledger.instances.records >= Envelope.limit then
                session.busy = false
                if session.sharing then publishExhibitions() end
                local reason = session.trial.status == "active" and type(used) == "number" and used >= 2
                    and "전시 기록이 가득 찼고 오늘 판매 기회도 다 썼어요."
                    or "전시 기록이 가득 찼어요. 팔 수 있어요."
                return {ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = reason}
            end
            local issued, token = pcall(function() return HttpService:GenerateGUID(false) end)
            if not issued then token = nil end
            id = token
        end
        ledger = Envelope.record(ledger, nextState.itemId, id)
    end
    end
	if not ledger then session.busy = false; session.error = "전시 기록을 확인할 수 없어요. 다시 접속해 주세요."; if session.sharing then session.sharing = false; publishExhibitions() end; return {ok = false, message = session.error} end
    if (action == "next" or action == "restart") and session.state.result == "held" then nextState.pendingHoldId = nil end
    if action == "restart" then
        ledger.pending.earlyCloseLog.cycle += 1
        ledger.pending.earlyCloseLog.previousUnknown = false
    end
    if action == "restart" or (action == "next" and (trial.day ~= session.trial.day or (session.trial.status == "legacy" and trial.status == "active"))) then
        ledger.pending.daySales = 0
        for _, record in ipairs(ledger.pending.records) do record.ready = true end
    end
    if (action == "next" or action == "restart") and nextState.phase == "waiting" then
        if not book.clearForNext(nextState) then session.busy=false return {ok=false,message="가격 이력을 확인할 수 없어요."} end
    end
    local nextStoryToken = session.storyToken
    if action == "start" and nextState.phase == "inspect" and (nextState.itemId == "musicBox" or nextState.itemId == "pocketWatch" or nextState.itemId == "paperLantern" or nextState.itemId == "teaCup" or nextState.itemId == "deskPhone" or nextState.itemId == "compass") then
        local issued, token = pcall(function() return HttpService:GenerateGUID(false) end)
        local versionOk, version = pcall(PriceRegistry.issue)
        if not versionOk or not issued or type(token) ~= "string" or #token == 0 or #token > 80 or not book.issue(nextState, token, version) then
            session.busy=false
            return {ok=false, state=copy(session.state), trial=publicTrial(session), message="거래 가격을 확인할 수 없어요."}
        end
        nextStoryToken=token
    elseif nextState.phase ~= "inspect" and nextState.phase ~= "negotiate" and nextState.phase ~= "counter" then
        nextStoryToken=nil
    end
	nextState.version += 1
	if not Rules.validState(nextState) then
		session.busy = false
        if session.sharing then publishExhibitions() end
		return { ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = "이 행동을 처리할 수 없어요." }
	end
    if (action == "display" and nextState.itemId ~= nil) or action == "pendingDisplay" then
        local record=ledger.instances.records[#ledger.instances.records]
        local kind=action == "display" and "direct" or "pending"
        local original=kind == "direct" and session.state or pendingOriginal
        local made,evidence=pcall(Envelope.makeEvidence,kind,record,original,session.state.version,Rules)
        if not made or not evidence then session.busy=false return {ok=false,state=copy(session.state),trial=publicTrial(session),message="물건 출처를 확인할 수 없어요."} end
        for _,old in ipairs(issuedRecords) do if old.id==evidence.id then session.busy=false return {ok=false,state=copy(session.state),trial=publicTrial(session),message="물건 출처가 중복됐어요."} end end
        table.insert(issuedRecords,evidence)
    end
    local selectedStory
    if action=="start" then
        local selectedOk
        selectedOk,selectedStory=pcall(Policy.nextStory,nextState.itemId,stories.history())
        if not selectedOk or type(selectedStory)~="string" then
            session.busy=false
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="이 거래의 사연을 발급할 수 없어요."}
        end
        if selectedStory==nextState.itemId..":followup" then
            message=({musicBox="손님: 수리 기록을 위해 수선 자국을 확인해 주세요.",pocketWatch="손님: 닮은 시계의 표시와 필요하면 수선을 확인해 주세요.",paperLantern="손님: 수리 목록에 이음새와 필요하면 불빛을 표시해 주세요.",teaCup="손님: 잔을 전달하기 전 누수와 검토 상태를 확인해 주세요.",deskPhone="손님: 이동 전 분리 후 표시와 검토 상태를 확인해 주세요.",compass="손님: 두 방향을 비교하고 돌린 문자 도식의 바늘을 확인해 주세요."})[nextState.itemId]
        end
    end
    local nextRequest=copy(session.request)
    if action=="start" then
        local clue=requestedClue(trial,nextState.itemId)
        if clue and selectedStory==nextState.itemId..":followup" then clue=independentRequest(nextState.itemId) end
        nextRequest=clue and nextStoryToken and {clue=clue,done=false,token=nextStoryToken} or nil
        if nextRequest and selectedStory==nextState.itemId..":followup" then nextRequest.curioIndependentRequest=selectedStory end
    elseif nextStoryToken==nil then
        nextRequest=nil
    elseif nextRequest and action=="reconfirmRequest" then
        nextRequest.done=true
    elseif nextRequest and (action=="answer" or action=="followup")
        and not session.state.discovered[nextRequest.clue] and nextState.discovered[nextRequest.clue] then
        nextRequest.done=true
        local replies={paperLantern={mark="손님: 이음새가 겹친 걸 알려 줘서 고마워요.",repair="손님: 불빛이 고른 걸 확인해 줘서 고마워요."},compass={mark="손님: 두 방향이 다른 걸 확인해 줘서 고마워요."},deskPhone={repair="손님: 분리 뒤 벨 표시를 확인해 줘서 고마워요."}}
        local itemReplies=replies[nextState.itemId]
        message=itemReplies and itemReplies[nextRequest.clue] or "손님: 찾아 줘서 고마워요."
    end
    if action=="start" then
        if not stories.issue(nextState.itemId,selectedStory,nextStoryToken,nextState,nextRequest) then
            session.busy=false
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="이 거래의 사연을 발급할 수 없어요."}
        end
    elseif not stories.capture(nextState,nextRequest) then
        session.busy=false session.error="사연 기록을 확인할 수 없어요. 다시 접속해 주세요."
        return {ok=false,message=session.error}
    end
	if not RunService:IsStudio() then
		-- Compare the exact encoded or legacy snapshot loaded for this session.
        local encoded, savedNext = pcall(Envelope.encode, nextState, trial, Rules, book.source, ledger, nextStoryToken, action == "compactLossless", deleted, issuedRecords, nextRequest or false)
        if not encoded then
            session.busy=false
            session.error="저장 데이터를 확인하지 못했어요. 다시 접속해 주세요."
            if session.sharing then session.sharing=false; publishExhibitions() end
            return {ok=false,message=session.error}
        end
		if not savedNext then
			session.busy = false
            if action == "compactLossless" then
                session.error = "기록을 줄여 저장할 수 있는지 확인하지 못했어요. 마지막 확인 상태로 다시 접속해 주세요."
                if session.sharing then session.sharing = false; publishExhibitions() end
                return {ok=false, message=session.error}
            end
            if session.sharing then publishExhibitions() end
			return {ok = false, state = copy(session.state), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session), trial = publicTrial(session), message = "이 행동을 처리할 수 없어요."}
		end
        if not book.consistent(ledger, issuedRecords) then session.busy=false; session.error="거래 가격 이력을 확인할 수 없어요. 다시 접속해 주세요."; return {ok=false,message=session.error} end
        savedNext = book.wrap(savedNext)
        if savedNext then savedNext=stories.wrap(savedNext) end
        if not savedNext then session.busy=false; session.error="가격 이력을 저장할 수 없어요. 다시 접속해 주세요."; return {ok=false,message=session.error} end
        if action == "compactLossless" then
            -- JSON length is only a conservative candidate check, not a platform capacity claim.
            local measured, before, after = pcall(function()
                if session.saved == nil then return nil, nil end
                return HttpService:JSONEncode(session.saved), HttpService:JSONEncode(savedNext)
            end)
            if not measured or type(before) ~= "string" or type(after) ~= "string" or #after >= #before then
                session.busy=false
                session.error="기록을 줄여 저장할 수 있는지 확인하지 못했어요. 마지막 확인 상태로 다시 접속해 주세요."
                if session.sharing then session.sharing=false; publishExhibitions() end
                return {ok=false,message=session.error}
            end
        end
		local conflict = false
		local success = pcall(function()
			store:UpdateAsync("player_" .. player.UserId, function(old)
				conflict = false
				if (old ~= nil) ~= session.hadRecord or (old ~= nil and not sameValue(old, session.saved)) then
					conflict = true
					return nil
				end
				return savedNext
			end)
		end)
		if not success or conflict then
			session.busy = false
			session.error = conflict and "마지막 확인 상태예요. 저장 데이터가 바뀌었어요. 다시 접속해 확인해 주세요."
				or "마지막 확인 상태예요. 방금 거래의 저장 결과는 알 수 없어요. 다시 접속해 확인해 주세요."
			if session.sharing then session.sharing = false; publishExhibitions() end
			return { ok = false, message = session.error }
		end
		session.hadRecord = true
		session.saved = savedNext
	end
    session.deleted = deleted
    session.issuedRecords = issuedRecords
    session.deleteProposal = nil
	if action == "deleteConfirm" and session.sharing then session.sharing=false end
	session.trial = trial
	session.exhibitionLedger = ledger
	session.state = nextState
	session.storyToken = nextStoryToken
    session.request = nextRequest
	session.busy = false
    if action == "deleteConfirm" then publishExhibitions() end
	if session.sharing then
        -- Renew consent after any newly completed display or next trade.
        if action == "next" or action == "restart" or action == "display" or action == "pendingDisplay" then session.sharing = false end
        publishExhibitions()
    end
	return { ok = true, state = copy(nextState), message = message, storyToken = action == "start" and session.storyToken or nil, trial = publicTrial(session), pending = copy(session.exhibitionLedger.pending.records), canCarry = canCarry(session), carryFinal = carryFinal(session), carryActive = carryActive(session) }
end

remote.OnServerInvoke = function(player, action, value, expectedVersion)
    local result = runConfirmedAction(player, action, value, expectedVersion)
    local session = sessions[player]
    if type(result) ~= "table" or type(result.state) ~= "table" or not session or session.error
        or not session.state or result.state.version ~= session.state.version then return result end
    local ok, registry = pcall(PriceRegistry.versions)
    local trustOk, trusted = pcall(PriceRegistry.trustedStoreProvenance)
    local stories = StoryBook.open(session.saved)
    local book = stories and ok and trustOk and PriceSession.open(stories.source, registry, Rules, PriceFactory, trusted) or nil
    if not book then return result end
    local prices = {revision=result.state.version, current=book.view(result.state), pending={}}
    if type(result.pending) == "table" then
        for _,record in ipairs(result.pending) do
            if type(record.id) == "string" and type(record.trade) == "table" then
                prices.pending[record.id] = book.view(record.trade)
            end
        end
    end
    if session.busy or session.error or not session.state or result.state.version ~= session.state.version then return result end
    result.prices=prices
    local story=stories.forState(result.state)
    if story then result.story={id=story.storyId,item=story.item,token=story.token,finished=story.finished} end
    return result
end
