local fs,luau=require('@lune/fs'),require('@lune/luau')
local State=require('../review/sprint6-sync-product/SyncState')
local deferred,timers,threads={}, {}, {}
local taskMock={}
function taskMock.defer(fn) table.insert(deferred,fn) end
function taskMock.delay(_,fn) table.insert(timers,fn) end
function taskMock.spawn(fn)
 local co=coroutine.create(fn) table.insert(threads,co)
 local ok,err=coroutine.resume(co) assert(ok,err)
end
local function drain() while #deferred>0 do table.remove(deferred,1)() end end
local function signal() return {Connect=function(self,fn) self.fn=fn end,fire=function(self) if self.fn then self.fn() end end} end
local function bindable()
 local waiter local x={Event={}}
 function x.Event:Wait() waiter=coroutine.running() return coroutine.yield() end
 function x:Fire() if waiter then local co=waiter waiter=nil local ok,err=coroutine.resume(co) assert(ok,err) end end
 function x:Destroy() end
 return x
end
local delayed=false local version=1 local sent=0
local remote={InvokeServer=function(_,action)
 sent+=1
 if delayed then coroutine.yield() end
 return {ok=true,state={version=version,itemId='musicBox',curioPriceRef='token',discovered={mark=false,repair=version>=2}},storyToken=action=='get' and 'token' or nil}
end}
local env={game={GetService=function() return {WaitForChild=function() return remote end} end},script={Parent={WaitForChild=function() return 'state' end}},require=function() return State end,task=taskMock,Instance={new=function() return bindable() end}}
local args=require('@lune/process').args
local Broker=luau.load(fs.readFile(args[1] or 'review/sprint6-sync-product/SyncBroker.luau'),{environment=env})()
local ownerA={Destroying=signal()} local ownerB={Destroying=signal()} local seenA,seenB={},{}
Broker.watch(ownerA,function(k,s) table.insert(seenA,{k,s}) end)
Broker.watch(ownerB,function(k,s) table.insert(seenB,{k,s}) end)
assert(Broker.request(ownerA,'get').state.version==1) drain() assert(seenB[#seenB][2].state.version==1)
delayed=true version=2 local firstResult
local first=coroutine.create(function() firstResult=Broker.request(ownerA,'followup',{},1) end)
assert(coroutine.resume(first) and coroutine.status(first)=='suspended')
local before=sent local busy=Broker.request(ownerB,'answer',{},1)
assert(busy.ok==false and busy.reason=='throttled' and sent==before)
assert(coroutine.resume(threads[#threads])) drain()
assert(firstResult.state.version==2 and seenB[#seenB][2].state.version==2)
version=3 local lostResult='not returned'
local lost=coroutine.create(function() lostResult=Broker.request(ownerA,'followup',{},2) end)
assert(coroutine.resume(lost) and coroutine.status(lost)=='suspended')
local zombie=threads[#threads] timers[#timers]() drain()
assert(lostResult==nil and seenB[#seenB][1]=='unknown')
assert(Broker.request(ownerB,'answer',{},2)==nil)
delayed=false version=3 assert(Broker.request(ownerB,'get').state.version==3) drain()
assert(seenA[#seenA][1]=='changed' and seenA[#seenA][2].state.version==3)
version=2 assert(coroutine.resume(zombie)) drain()
assert(seenA[#seenA][2].state.version==3)
if args[1] then
 local observed={}
 Broker.watchModal(ownerB,function(open) table.insert(observed,open) end)
 Broker.setModal(true,ownerA) assert(Broker.isModalOpen() and observed[1]==true)
 local count=sent local blocked=Broker.request(ownerB,'followup',{},3)
 assert(not blocked.ok and sent==count)
 Broker.setModal(false,ownerB) assert(Broker.isModalOpen())
 Broker.setModal(false,ownerA) assert(not Broker.isModalOpen() and observed[2]==false)
end
if args[2]=='entry' then
 assert(not Broker.openFollowup({}))
 local count=0 local origin={}
 assert(Broker.registerFollowup(ownerA,function(value) assert(value==origin) count+=1 return true end))
 assert(not Broker.registerFollowup(ownerB,function() end))
 assert(Broker.openFollowup(origin) and count==1)
 Broker.setModal(true,ownerB) assert(not Broker.openFollowup(origin)) Broker.setModal(false,ownerB)
 ownerA.Destroying:fire() assert(not Broker.openFollowup(origin))
end
print('Shared broker blocks overlap, broadcasts recovery and ignores late replies')
