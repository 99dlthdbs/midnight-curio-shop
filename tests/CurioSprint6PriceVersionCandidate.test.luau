-- Isolated synthetic store: this does not execute a Roblox server or DataStore.
local C = require('../review/sprint6/PriceVersionCandidate')
local function copy(v) if type(v) ~= 'table' then return v end local r={} for k,x in v do r[k]=copy(x) end return r end
local function eq(a,b)
 if type(a) ~= type(b) then return false end
 if type(a) ~= 'table' then return a==b end
 for k,v in a do if not eq(v,b[k]) then return false end end
 for k in b do if a[k]==nil then return false end end
 return true
end
local function recognized(s) return s.version == 13 and (s.item=='musicBox' or s.item=='pocketWatch') end
local function policy(version,base) return {approved=true,version=version,values={base=base,mark=20,repair=-20,general=350,collector=500}} end
local a=assert(C.wrap({version=13,item='musicBox',future={nested={value='preserve'}}},recognized))
a.futureWrapper={nested='keep'}
local b=assert(C.wrap({version=13,item='pocketWatch',future={list={'unknown'}}},recognized))
local store={alice=copy(a),bob=copy(b)}
local function transaction(user,token,p,mode,expected)
 if mode=='before' then return nil,'failure before callback' end
 local snapshot=copy(store[user])
 if mode=='conflict' then store[user].futureWrapper={other='concurrent'} end
 if expected and not eq(snapshot, expected) then return nil,'stale' end
 if not eq(snapshot, store[user]) then return nil,'conflict' end
 local out,reason=C.bind(snapshot,token,p,recognized)
 if not out then return nil,reason end
 if mode=='retry' then assert(eq(out,assert(C.bind(snapshot,token,p,recognized)))) end
 store[user]=copy(out)
 if mode=='lost' then return nil,'response lost' end
 return copy(out)
end
local p1=policy('synthetic-a',300)
local p2=policy('synthetic-b',400)
assert(not transaction('alice','one',p1,'before'))
assert(eq(store.alice,a) and eq(store.bob,b))
assert(not transaction('alice','one',p1,'lost'))
assert(C.read(store.alice,'one',recognized).values.base==300)
assert(transaction('alice','one',p1,'retry'))
assert(#store.alice.entries==1 and eq(store.bob,b))
assert(not transaction('alice','two',policy('synthetic-a',350)))
assert(transaction('alice','two',p2))
assert(C.read(copy(store.alice),'one',recognized).values.base==300)
assert(C.read(copy(store.alice),'two',recognized).values.base==400)
assert(store.alice.futureWrapper.nested=='keep' and store.alice.source.future.nested.value=='preserve')
assert(not transaction('alice','three',{approved=false,version='synthetic-c',values=p1.values}))
assert(C.read(store.alice,'one',recognized).version=='synthetic-a')
assert(not transaction('alice','one',p2))
local old=copy(store.bob)
assert(not transaction('bob','other',p1,'conflict'))
assert(not transaction('bob','other',p1,nil,old))
assert(transaction('bob','other',p1))
assert(store.bob.source.item=='pocketWatch' and store.bob.source.future.list[1]=='unknown')
assert(C.read(store.alice,'other',recognized)==nil and C.read(store.bob,'one',recognized)==nil)
local malformed=copy(store.alice) malformed.entries[2].version='synthetic-a'
assert(not C.bind(malformed,'bad',p1,recognized) and not C.read(malformed,'one',recognized))
assert(not C.wrap({version=99,item='musicBox',unknown='leave intact'},recognized))
assert(not C.wrap({format='curio-price-snapshot-research-v1'},recognized))
local invalid=policy('bad',300) invalid.values.base=0/0
assert(not C.bind(a,'bad',invalid,recognized))
local noapproval=policy('bad',300) noapproval.approved=nil
assert(not C.bind(a,'bad',noapproval,recognized))
print('Synthetic price-version contract checks passed')
