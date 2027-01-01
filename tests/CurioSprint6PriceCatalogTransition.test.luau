-- Structural comparison is not a trusted source, a write fence or approval.
local Catalog=require('../src/server/sprint6/versioned/PriceCatalogTransition')
local Session=require('../review/sprint6-followup-server/generated/PriceSession')
local Rules=require('../review/sprint6-followup-server/generated/CurioRules')
local Factory=require('../review/sprint6-followup-server/generated/PriceRulesFactory')
local old={first={base=350,mark=20,repair=-20,general=350,collector=500}}
local newer={first={base=350,mark=20,repair=-20,general=350,collector=500},second={base=400,mark=20,repair=-20,general=420,collector=600}}
assert(Catalog.compare(old,newer))
assert(not Catalog.compare(old,{second=newer.second}))
for _,field in {'base','mark','repair','general','collector'} do
 local changed={first=table.clone(old.first)} changed.first[field]+=1
 assert(not Catalog.compare(old,changed),field)
end
for _,bad in {nil,false,0/0,math.huge,1.5,1000001} do
 local changed={first=table.clone(old.first)} changed.first.base=bad
 assert(not Catalog.compare(old,changed))
end
local unknown={first=table.clone(old.first)} unknown.first.future='unknown'
assert(not Catalog.compare(old,unknown))
assert(not Catalog.compare(old,{first=setmetatable(table.clone(old.first),{})}))
assert(not Catalog.compare(old,{['']=old.first}))
local underflow={first=table.clone(old.first)} underflow.first.repair=-350
assert(not Catalog.compare(old,underflow))
assert(not Catalog.compare(nil,newer) and not Catalog.compare(old,nil))

-- The actual session still requires separately asserted provenance.
assert(not Session.open(nil,newer,Rules,Factory,false))
local invalid=table.clone(newer) invalid.unused={base=0,mark=0,repair=0,general=1,collector=1}
assert(not Session.open(nil,invalid,Rules,Factory,true),'even unused invalid versions must fail closed')
invalid=table.clone(newer) invalid.unused={base=10,mark=0,repair=0,general=1,collector=1,unknown=true}
assert(not Session.open(nil,invalid,Rules,Factory,true),'unknown policy fields must not be ignored')
local book=assert(Session.open(nil,newer,Rules,Factory,true))
local state=Rules.newState(false) assert(book.issue(state,'synthetic-token','first'))
assert(book.view(state).base==350)
newer.first.base=777
assert(book.view(state).base==350,'opened session must snapshot its policy')
assert(not Catalog.compare(old,newer),'changing a retained version must be rejected')
print('Catalog transition rejects mutation and removal; provenance and release remain separate')
