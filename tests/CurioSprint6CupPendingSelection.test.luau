local Selection=require('../review/sprint6-cup-inventory/PendingSelection')
local records={
 {id='owned-a',ready=true,trade={itemId='teaCup',phase='sell'}},
 {id='owned-b',ready=true,trade={itemId='teaCup',phase='sell'}},
 {id='owned-c',ready=false,trade={itemId='musicBox',phase='night'}},
}
local prices={['owned-a']={general=350,collector=500},['owned-b']={general=420,collector=600}}
assert(Selection.validate(records))
assert(Selection.action(records,'owned-b','pendingSellGeneral',prices)=='owned-b')
assert(Selection.action({records[2],records[1]},'owned-b','pendingDisplay',prices)=='owned-b')
assert(not Selection.action({records[1]},'owned-b','pendingDisplay',prices))
assert(not Selection.action({records[1],records[1]},'owned-a','pendingDisplay',prices))
assert(not Selection.action(records,'foreign-id','pendingDisplay',prices))
assert(not Selection.action(records,'owned-c','pendingPrepare',prices))
assert(not Selection.action(records,'owned-a','pendingPrepare',prices))
assert(not Selection.action(records,'owned-b','pendingSellCollector',{['owned-a']=prices['owned-a']}))
assert(not Selection.action(records,'owned-b','pendingSellGeneral',{['owned-b']={general=0/0}}))
assert(Selection.action(records,'owned-b','pendingDisplay',{})=='owned-b')
print('Pending selection rejects duplicates, missing IDs, unready rows and unconfirmed prices')
