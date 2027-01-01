-- The cup remains outside the active price/rules path; policy gates stay shut.
local fs,luau=require("@lune/fs"),require("@lune/luau")
local legacy=require("../src/shared/CurioRules")
local policy=require("../src/server/sprint6/ProductionPolicy")
local registry=require("../src/server/sprint6/versioned/PriceRegistry")
local factory=luau.load(fs.readFile("src/server/sprint6/versioned/PriceRulesFactory.luau"))()
local candidate=factory({base=350,mark=20,repair=-20,general=350,collector=500})
for _,rules in {legacy,candidate} do
 local state=rules.newState(true) state.itemId="teaCup"
 assert(not rules.validState(state),"cup must not enter an existing storage format")
end
assert(not policy.allow() and not policy.priceVersionReady() and not policy.writerExclusionReady())
assert(registry.issue()==nil and not registry.trustedStoreProvenance() and next(registry.versions())==nil)
print("Cup identifier remains refused; product policy and trusted price source remain closed")
