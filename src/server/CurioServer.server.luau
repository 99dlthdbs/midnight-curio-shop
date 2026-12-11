local DataStoreService = game:GetService("DataStoreService")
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

local function copy(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for key, item in pairs(value) do result[key] = copy(item) end
	return result
end

local function loadPlayer(player)
	local session = { busy = true, state = nil, error = nil }
	sessions[player] = session
	if RunService:IsStudio() then
		session.state = Rules.newState()
	else
		local success, value = pcall(function()
			return store:GetAsync("player_" .. player.UserId)
		end)
		if success and (value == nil or (type(value) == "table" and type(value.version) == "number")) then
			session.state = value or Rules.newState()
		else
			session.error = "저장 데이터를 불러오지 못했습니다. 다시 접속해 주세요."
		end
	end
	session.busy = false
end

Players.PlayerAdded:Connect(loadPlayer)
Players.PlayerRemoving:Connect(function(player) sessions[player] = nil end)
for _, player in Players:GetPlayers() do task.spawn(loadPlayer, player) end

remote.OnServerInvoke = function(player, action, value, expectedVersion)
	local session = sessions[player]
	if not session or session.busy then return { ok = false, message = "잠시 후 다시 시도하세요." } end
	if session.error then return { ok = false, message = session.error } end
	if action == "get" then
		return { ok = true, state = copy(session.state), message = "손님의 오르골을 살펴보세요." }
	end
	if expectedVersion ~= session.state.version then
		return { ok = false, state = copy(session.state), message = "상태가 변경되어 화면을 새로 고쳤습니다." }
	end
	session.busy = true
	local nextState = copy(session.state)
	local ok, message = Rules.apply(nextState, action, value)
	if not ok then
		session.busy = false
		return { ok = false, state = copy(session.state), message = message }
	end
	nextState.version += 1
	if not RunService:IsStudio() then
		local conflict = false
		local success = pcall(function()
			store:UpdateAsync("player_" .. player.UserId, function(old)
				local storedVersion = old and old.version or 0
				if storedVersion ~= session.state.version then
					conflict = true
					return nil
				end
				return nextState
			end)
		end)
		if not success or conflict then
			session.busy = false
			if conflict then session.error = "다른 접속에서 저장 데이터가 변경되었습니다. 다시 접속해 주세요." end
			return { ok = false, state = copy(session.state), message = session.error or "저장하지 못했습니다. 다시 시도하세요." }
		end
	end
	session.state = nextState
	session.busy = false
	return { ok = true, state = copy(nextState), message = message }
end
