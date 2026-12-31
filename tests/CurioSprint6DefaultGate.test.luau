local fs, luau = require("@lune/fs"), require("@lune/luau")

-- Exercise each actual entry gate with default, forged-enabled production and
-- explicitly enabled Studio settings. No other server code runs in this test.
for _, mode in {"Active", "Recovery"} do
    local source = fs.readFile("src/server/CurioInstance" .. mode .. ".server.luau")
    local first = assert(source:find("local SPRINT6_STUDIO_PREVIEW = false", 1, true))
    local last = assert(source:find("\nend", first, true))
    local gate = source:sub(first, last + 3)
    local function check(enabled, studio)
        local serviceCalls, starts = 0, {}
        local env = {
            RunService = {IsStudio = function() return studio end},
            game = {GetService = function(_, name)
                assert(name == "ServerStorage")
                serviceCalls += 1
                return {WaitForChild = function() return {WaitForChild = function() return "bootstrap" end} end}
            end},
            require = function(name)
                assert(name == "bootstrap")
                return {start = function(which) table.insert(starts, which) end}
            end,
        }
        local code = enabled and gate:gsub("SPRINT6_STUDIO_PREVIEW = false", "SPRINT6_STUDIO_PREVIEW = true", 1) or gate
        luau.load(code, {environment = env})()
        return serviceCalls, starts
    end
    for _, studio in {false, true} do
        local calls, starts = check(false, studio)
        assert(calls == 0 and #starts == 0, "default gate exposed candidate")
    end
    local calls, starts = check(true, false)
    assert(calls == 0 and #starts == 0, "candidate exposed outside Studio")
    calls, starts = check(true, true)
    assert(calls == 1 and #starts == 1 and starts[1] == string.lower(mode))
end

local bootstrap = fs.readFile("src/server/sprint6/Bootstrap.luau")
local function environment(studio, players, collision, missing)
    local writes = {}
    local function container(name)
        local c = {Name = name, children = {}}
        function c:WaitForChild(key) assert(self.children[key], "missing " .. key) return self.children[key] end
        function c:FindFirstChild(key) return self.children[key] end
        return c
    end
    local function template(name)
        return {Name = name, Clone = function()
            local data = {Name = name, Disabled = true}
            return setmetatable({}, {__index = data, __newindex = function(_, key, value)
                data[key] = value
                if key == "Parent" then
                    assert(value.children and not value.children[data.Name])
                    value.children[data.Name] = data
                    table.insert(writes, data.Name)
                end
            end})
        end}
    end
    local replicated, storage, server, starter = container("ReplicatedStorage"), container("ServerStorage"), container("ServerScriptService"), container("StarterPlayerScripts")
    local root, assets = container("Sprint6Candidate"), container("Assets")
    storage.children.Sprint6Candidate = root
    root.children.Assets = assets
    root.children.Modules = template("Modules")
    root.children.Active, root.children.Recovery = template("Active"), template("Recovery")
    for _, name in {"PaperLanternModel", "Sprint6LanternTemplate", "Sprint6LegacyTemplate", "Candidate", "PreviewDrag", "ThreeDayLauncher"} do assets.children[name] = template(name) end
    if missing then assets.children.ThreeDayLauncher = nil end
    local original = {Disabled = false}
    starter.children.CurioClient = original
    if collision then replicated.children.CurioAction = {} end
    local services = {RunService = {IsStudio = function() return studio end}, Players = {GetPlayers = function() return players and {{}} or {} end},
        ReplicatedStorage = replicated, ServerStorage = storage, ServerScriptService = server,
        StarterPlayer = {WaitForChild = function(_, name) assert(name == "StarterPlayerScripts") return starter end}}
    local env = {game = {GetService = function(_, name) return assert(services[name], name) end}}
    return luau.load(bootstrap, {environment = env})(), replicated, server, starter, original, writes
end
for _, mode in {"active", "recovery"} do
    local b, replicated, server, starter, original = environment(true, false, false)
    b.start(mode)
    assert(original.Disabled and replicated.children.Sprint6Modules and replicated.children.PaperLanternModel)
    assert(replicated.children.Sprint6LanternTemplate and replicated.children.Sprint6LegacyTemplate)
    assert(starter.children.Candidate and starter.children.PreviewDrag and starter.children.ThreeDayLauncher)
    local selected = mode == "active" and "Active" or "Recovery"
    assert(server.children[selected] and server.children[selected].Disabled == false)
end
for _, case in {{false, false, false, false}, {true, true, false, false}, {true, false, true, false}, {true, false, false, true}} do
    local b, _, _, _, original, writes = environment(case[1], case[2], case[3], case[4])
    assert(not pcall(b.start, "active"))
    assert(not original.Disabled and #writes == 0, "rejected bootstrap changed runtime")
end
print("Default-disabled gate, Studio-only bootstrap and fail-closed prechecks passed")
