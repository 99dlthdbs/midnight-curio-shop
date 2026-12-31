-- Actual approved Rules code is loaded locally; replace only base in memory as
-- a synthetic experiment, leaving repository and every game project unchanged.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('src/shared/CurioRules.luau')
local marker='local base, mark, repair = 350, 20, -20'
local at=assert(source:find(marker,1,true))
assert(not source:find(marker,at+#marker,true))
local expected={ [300]={offer=270,counter=285,cash=715,general=1065,collector=1215},
 [350]={offer=315,counter=333,cash=667,general=1017,collector=1167},
 [400]={offer=360,counter=380,cash=620,general=970,collector=1120} }
local function run(base,item,buyer)
 local s=source:sub(1,at-1)..('local base, mark, repair = %d, 20, -20'):format(base)..source:sub(at+#marker)
 local rules=luau.load(s)()
 local state=rules.newState(false) state.itemId=item
 assert(state.money==1000 and rules.priceInfo(state).expected==base)
 assert(rules.apply(state,'negotiate'))
 assert(rules.apply(state,'offer',expected[base].offer))
 assert(state.phase=='counter' and state.counter==expected[base].counter and state.money==1000)
 assert(rules.apply(state,'counterAccept'))
 assert(state.purchasePrice==expected[base].counter and state.money==expected[base].cash and rules.validState(state))
 assert(rules.apply(state,'observe')) assert(rules.apply(state,'store'))
 assert(rules.apply(state,'sell',buyer))
 assert(state.money==expected[base][buyer] and rules.validState(state))
 return state
end
for _,base in {300,350,400} do
 for _,item in {'musicBox','pocketWatch'} do
  for _,buyer in {'general','collector'} do
   local result=run(base,item,buyer)
   print(('base=%d item=%s offer=%d purchase=%d buyer=%s sale=%d profit=%d cash=%d'):format(base,item,expected[base].offer,result.purchasePrice,buyer,result.salePrice,result.salePrice-result.purchasePrice,result.money))
  end
 end
end
print('Synthetic comparison passed against actual CurioRules')
