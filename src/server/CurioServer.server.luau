local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Rules = require(ReplicatedStorage:WaitForChild("CurioRules"))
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
local function publishExhibitions()
    for viewer in pairs(sessions) do
        local items = {}
        for owner, session in pairs(sessions) do
            local current = session.state
            if owner ~= viewer and session.sharing and not session.busy and not session.error
                and current and current.phase == "closed" and current.result == "display"
                and (current.itemId == "musicBox" or current.itemId == "pocketWatch") then
                table.insert(items, {name = owner.DisplayName, item = current.itemId})
            end
        end
        local own = sessions[viewer]
        exhibition:FireClient(viewer, items, own.sharing == true)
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
        if not session.busy and not session.error and current and current.version == expectedVersion and current.phase == "closed"
            and current.result == "display" and (current.itemId == "musicBox" or current.itemId == "pocketWatch") then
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

-- The checked legacy server rejects tagged phases, untouched legacy records remain unprotected.
local savedPhasePrefix = "curio2:"
local function decodeSaved(value)
	local state = copy(value)
	if type(state) == "table" and type(state.phase) == "string" and string.sub(state.phase, 1, #savedPhasePrefix) == savedPhasePrefix then
		state.phase = string.sub(state.phase, #savedPhasePrefix + 1)
	end
	if Rules.validState(state) then return state end
	return nil
end

local function encodeSaved(state)
	local value = copy(state)
	value.phase = savedPhasePrefix .. state.phase
	return value
end

local function loadPlayer(player)
	local session = { busy = true, state = nil, error = nil, tokens = 5, lastRequest = os.clock(),
		trial = { day = 1, customers = 0, sales = 0, complete = false } }
	sessions[player] = session
	if RunService:IsStudio() then
		session.state = Rules.newState(true)
	else
		local success, value = pcall(function()
			return store:GetAsync("player_" .. player.UserId)
		end)
		local decoded = success and value ~= nil and decodeSaved(value) or nil
		if success and (value == nil or decoded ~= nil) then
			session.state = decoded or Rules.newState(true)
			session.hadRecord = value ~= nil
			session.saved = copy(value)
		else
			session.error = "저장 데이터를 불러오지 못했습니다. 다시 접속해 주세요."
		end
	end
	-- A resumed sale is one opportunity in this new, temporary trial.
	if session.state and session.state.phase == "sell" then session.trial.sales = 1 end
	session.busy = false
end

Players.PlayerAdded:Connect(loadPlayer)
Players.PlayerRemoving:Connect(function(player) sessions[player] = nil; publishExhibitions() end)
for _, player in Players:GetPlayers() do task.spawn(loadPlayer, player) end

remote.OnServerInvoke = function(player, action, value, expectedVersion)
	local session = sessions[player]
	if not session or session.busy then return { ok = false, message = "잠시 후 다시 시도하세요." } end
	if session.error then return { ok = false, message = session.error } end
	local now = os.clock()
	session.tokens = math.min(5, session.tokens + (now - session.lastRequest) * 0.5)
	session.lastRequest = now
	if session.tokens < 1 then return { ok = false, message = "요청이 너무 많아요. 잠시 후 다시 시도하세요." } end
	session.tokens -= 1
	if type(action) ~= "string" or #action > 32 then return { ok = false, message = "알 수 없는 요청이에요." } end
	if action == "get" then
		local object = Rules.itemObject(session.state)
		local messages = { general = object .. " 팔았어요!", collector = object .. " 팔았어요!", display = object .. " 가게에 전시했어요!", declined = "이번에는 사지 않았어요." }
		local message = session.state.phase == "waiting" and "손님: 안녕하세요! 이 물건 좀 봐 주실래요?" or messages[session.state.result]
		if not message and session.state.phase == "night" then
			local item = session.state.purchasePrice and (session.state.purchasePrice .. "코인에 산 " .. object) or object
			message = item .. (session.state.observed and " 진열장에 넣어보세요." or " 열어보세요.")
		elseif not message and session.state.phase == "sell" then
			message = object .. " 팔거나 가게에 전시할지 골라보세요."
		end
		return { ok = true, state = copy(session.state), message = message or ("손님의 " .. object .. " 살펴보세요."), storyToken = session.storyToken, trial = copy(session.trial) }
	end
	if expectedVersion ~= session.state.version then
		return { ok = false, state = copy(session.state), message = "상태가 변경되어 화면을 새로 고쳤습니다." }
	end
	if action == "start" and session.state.phase == "waiting" then
		local customer = workspace:FindFirstChild("Customer")
		local body = customer and customer:FindFirstChild("Body")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not body or not body:IsA("BasePart") then
			return { ok = false, state = copy(session.state), message = "손님을 찾을 수 없어요. 잠시 후 다시 눌러 주세요." }
		end
		if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			return { ok = false, state = copy(session.state), message = "캐릭터가 준비되면 다시 눌러 주세요." }
		end
		if (root.Position - body.Position).Magnitude > 12 then
			return { ok = false, state = copy(session.state), message = "손님에게 가까이 가서 다시 눌러 주세요." }
		end
	end

	session.busy = true
	local nextState = copy(session.state)
	local called, ok, message = pcall(Rules.apply, nextState, action, value)
	if not called then
		session.busy = false
		session.error = "처리 중 문제가 생겼어요. 다시 접속해 주세요."
		return { ok = false, message = session.error }
	end
	if not ok then
		session.busy = false
		return { ok = false, state = copy(session.state), message = message }
	end
	nextState.version += 1
	if not Rules.validState(nextState) then
		session.busy = false
		return { ok = false, state = copy(session.state), message = "이 행동을 처리할 수 없어요." }
	end
	if not RunService:IsStudio() then
		-- Compare the exact encoded or legacy snapshot loaded for this session.
		local savedNext = encodeSaved(nextState)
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
			session.error = conflict and "저장 데이터가 변경되었거나 올바르지 않습니다. 다시 접속해 주세요."
				or "저장 결과를 확인할 수 없어요. 다시 접속해 확인해 주세요."
			if (action == "next") and session.sharing then session.sharing = false; publishExhibitions() end
			return { ok = false, message = session.error }
		end
		session.hadRecord = true
		session.saved = savedNext
	end
	-- This review-only tally never enters the saved trade snapshot.
	local trial = session.trial
	if not trial.complete then
		if session.state.phase ~= "sell" and nextState.phase == "sell" then
			trial.sales += 1
		end
		if session.state.phase ~= "closed" and nextState.phase == "closed" then
			trial.customers += 1
			if trial.day == 3 and trial.customers == 3 then trial.complete = true end
		elseif action == "next" and trial.customers == 3 then
			trial.day += 1
			trial.customers, trial.sales = 0, 0
		end
	end
	session.state = nextState
	if action == "start" and nextState.phase == "inspect" then
		local issued, token = pcall(function() return HttpService:GenerateGUID(false) end)
		session.storyToken = issued and type(token) == "string" and token ~= "" and token or nil
	elseif nextState.phase ~= "inspect" and nextState.phase ~= "negotiate" and nextState.phase ~= "counter" then
		session.storyToken = nil
	end
	session.busy = false
	if (action == "next") and session.sharing then session.sharing = false; publishExhibitions() end
	return { ok = true, state = copy(nextState), message = message, storyToken = action == "start" and session.storyToken or nil, trial = copy(trial) }
end
