local fs, luau = require("@lune/fs"), require("@lune/luau")

-- Test the real default-server product branch without executing a storage API.
for _, mode in {"Active", "Recovery"} do
    for _, path in {
        "src/server/sprint6/generated/" .. mode .. ".server.luau",
        "src/server/sprint6/durable/Production" .. mode .. ".server.luau",
    } do
        local candidate = fs.readFile(path)
        assert(not candidate:find("SPRINT6_PRODUCT_CANDIDATE", 1, true), "candidate must not recursively run product bootstrap")
        assert(not candidate:find("SPRINT6_STUDIO_PREVIEW", 1, true), "candidate must not recursively run Studio bootstrap")
    end
    local source = fs.readFile("src/server/CurioInstance" .. mode .. ".server.luau")
    local first = assert(source:find("local SPRINT6_PRODUCT_CANDIDATE = false", 1, true))
    local last = assert(source:find("\nend", first, true))
    local gate = source:sub(first, last + 3)
    local function run(enabled, allowed)
        local calls, starts = {}, {}
        local root = {WaitForChild = function(_, name) return name end}
        local env = {game = {GetService = function(_, name)
            table.insert(calls, name)
            assert(name == "ServerStorage")
            return {WaitForChild = function(_, name) assert(name == "Sprint6Candidate") return root end}
        end}, require = function(name)
            if name == "ProductionPolicy" then return {allow = function() return allowed end} end
            assert(name == "ProductionBootstrap")
            return {start = function(value) table.insert(starts, value) end}
        end}
        local code = enabled and gate:gsub("SPRINT6_PRODUCT_CANDIDATE = false", "SPRINT6_PRODUCT_CANDIDATE = true", 1) or gate
        local ok = pcall(luau.load(code, {environment = env}))
        return ok, calls, starts
    end
    local ok, calls, starts = run(false, false)
    assert(ok and #calls == 0 and #starts == 0)
    ok, calls, starts = run(true, false)
    assert(not ok and #calls == 1 and #starts == 0, "unapproved request must stop before candidate")
    ok, calls, starts = run(true, true)
    assert(ok and #starts == 1 and starts[1] == string.lower(mode))
end

local bootstrap = fs.readFile("src/server/sprint6/ProductionBootstrap.luau")
local function environment(allowed, studio, withPlayer, collision, missing, syntheticContract, priceReady, writerReady)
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
    local root, assets, products = container("Sprint6Candidate"), container("Assets"), container("ProductAssets")
    storage.children.Sprint6Candidate = root
    root.children.Assets, root.children.ProductAssets = assets, products
    root.children.ProductionPolicy = "policy"
    root.children.Modules = template("Modules")
    root.children.ProductionActive, root.children.ProductionRecovery = template("ProductionActive"), template("ProductionRecovery")
    for _, name in {"PaperLanternModel", "Candidate", "PreviewDrag"} do assets.children[name] = template(name) end
    for _, name in {"Lantern", "Legacy", "Launcher"} do products.children[name] = template(name) end
    if missing then products.children.Launcher = nil end
    local original = {Disabled = false}
    starter.children.CurioClient = original
    if collision then replicated.children.CurioAction = {} end
    local services = {RunService = {IsStudio = function() return studio end}, Players = {GetPlayers = function() return withPlayer and {{}} or {} end},
        ReplicatedStorage = replicated, ServerStorage = storage, ServerScriptService = server,
        StarterPlayer = {WaitForChild = function(_, name) assert(name == "StarterPlayerScripts") return starter end}}
    local env = {game = {GetService = function(_, name) return assert(services[name], name) end},
        require = function(name) assert(name == "policy") return {allow = function() return allowed end,priceVersionReady=function() return priceReady ~= false end,writerExclusionReady=function() return writerReady ~= false end} end}
    local code = bootstrap
    if syntheticContract then
        code = code:gsub("PRICE_VERSION_CONTRACT_IMPLEMENTED = false", "PRICE_VERSION_CONTRACT_IMPLEMENTED = true", 1)
        code = code:gsub("APPROVED_PRICE_VERSION = nil", 'APPROVED_PRICE_VERSION = "synthetic-v1"', 1)
    end
    return luau.load(code, {environment = env})(), replicated, server, starter, original, writes
end

-- The shipped bootstrap still rejects an accidentally permissive policy.
for _, allowed in {false, true} do
    local b, _, _, _, original, writes = environment(allowed, false, false, false, false, false)
    assert(not pcall(b.start, "active") and not original.Disabled and #writes == 0)
end
for _, gates in {{false,true},{true,false}} do
    local b, _, _, _, original, writes = environment(true, false, false, false, false, true, gates[1], gates[2])
    assert(not pcall(b.start, "active") and not original.Disabled and #writes == 0)
end
-- Test the plumbing only with an in-memory synthetic contract and policy.
for _, mode in {"active", "recovery"} do
    local b, replicated, server, starter, original = environment(true, false, false, false, false, true)
    b.start(mode)
    assert(original.Disabled and replicated.children.Sprint6Modules and replicated.children.PaperLanternModel)
    assert(replicated.children.Sprint6LanternTemplate and replicated.children.Sprint6LegacyTemplate)
    assert(starter.children.Candidate and starter.children.PreviewDrag and starter.children.ThreeDayLauncher)
    local selected = mode == "active" and "ProductionActive" or "ProductionRecovery"
    assert(server.children[selected] and server.children[selected].Disabled == false)
end
for _, case in {{true, true, false, false, false}, {true, false, true, false, false}, {true, false, false, true, false}, {true, false, false, false, true}} do
    local b, _, _, _, original, writes = environment(case[1], case[2], case[3], case[4], case[5], true)
    assert(not pcall(b.start, "active") and not original.Disabled and #writes == 0)
end
print("Product path: default closed, unapproved price blocked, synthetic routing and prechecks passed")
