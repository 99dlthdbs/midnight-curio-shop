local Selection=require('../review/sprint6-cup-inventory/PendingSelection')
local rows={}
local prices={}
for i,item in {'musicBox','pocketWatch','paperLantern','teaCup'} do
 local id='owned-'..i
 rows[i]={id=id,ready=true,trade={itemId=item,phase='sell'}}
 prices[id]={general=300+i,collector=500+i}
end
assert(Selection.validate(rows))
for _,r in ipairs(rows) do
 assert(Selection.action(rows,r.id,'pendingDisplay',prices)==r.id)
 assert(Selection.action(rows,r.id,'pendingSellGeneral',prices)==r.id)
end
local reordered={rows[4],rows[2],rows[1],rows[3]}
assert(Selection.find(reordered,'owned-4').trade.itemId=='teaCup')
assert(Selection.action(reordered,'owned-4','pendingSellCollector',prices)=='owned-4')
assert(not Selection.action(reordered,'other-user-id','pendingDisplay',prices))
assert(not Selection.action({rows[1],rows[1]},rows[1].id,'pendingDisplay',prices))
print('Four-item pending selections stay bound to the confirmed owner ID')
