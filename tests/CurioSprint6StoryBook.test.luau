local StoryBook=require('../review/sprint6-independent/StoryBook')
local legacy={format='curio-followup-price-v19',future={keep='opaque'}}
local book=assert(StoryBook.open(legacy)) assert(book.history().priorUnknown and #book.history().records==0)
local unchanged=assert(book.wrap(legacy)) assert(unchanged.format==legacy.format and unchanged.future.keep=='opaque')
local state={itemId='musicBox',curioPriceRef='t1',version=1,phase='inspect',future={keep='state'}}
local req={clue='repair',token='t1',done=false,curioIndependentRequest='musicBox:followup'}
assert(book.issue('musicBox','musicBox:followup','t1',state,req))
assert(not book.issue('musicBox','musicBox:first','t2',state,nil))
local copied=book.history() copied.records[1].state.future.keep='tampered'
assert(book.history().records[1].state.future.keep=='state')
state.version=2 req.done=true assert(book.capture(state,req))
state.version=3 state.phase='closed' assert(book.capture(state,nil))
local out=assert(book.wrap(legacy)) out.futureOuter={keep='outer'} out.curioIndependentStories.future={keep='ledger'}
local restored=assert(StoryBook.open(out)) local history=restored.history()
assert(history.records[1].finished and history.records[1].request==nil and history.records[1].lastRequest.done)
local round=assert(restored.wrap(legacy)) assert(round.futureOuter.keep=='outer' and round.curioIndependentStories.future.keep=='ledger')
round.curioIndependentStories.records[1].token='forged' assert(not StoryBook.open(round))
local bad={format='legacy',future={curioIndependentRequest='unknown'}} assert(not StoryBook.open(bad) and bad.future.curioIndependentRequest=='unknown')
local full=assert(StoryBook.open(nil)) assert(not full.history().priorUnknown)
for i=1,128 do
 local token='t'..i local s={itemId='compass',curioPriceRef=token,version=i,phase='inspect'}
 assert(full.issue('compass','compass:first',token,s,nil)) s.phase='closed' assert(full.capture(s,nil))
end
assert(not full.issue('compass','compass:first','t129',{itemId='compass',curioPriceRef='t129',version=129,phase='inspect'},nil))
assert(#full.history().records==128,'capacity failure must retain history')
print('Independent envelope preserves unknown fields, requests and bounded history')
