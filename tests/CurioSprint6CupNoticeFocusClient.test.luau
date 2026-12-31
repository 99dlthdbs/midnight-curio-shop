local fs,luau=require('@lune/fs'),require('@lune/luau')
local PriceView=require('../src/server/sprint6/versioned/PriceView')
local source=fs.readFile('review/sprint6-cup-notice-focus/Cup.client.luau')
assert(luau.load(source),'cup product client must compile')
local a=assert(source:find('local trade, pendingRecords, pending, locked, handedOff',1,true))
local b=assert(source:find('gui = Instance.new("ScreenGui")',a,true))
local state={found={},water=false}
local remoteCalls=0 local handoffs=0 local destroyed=0 local fail=false
local trade={itemId='teaCup',version=4,cupWater=false,discovered={mark=false,repair=false},disclosed={mark=false,repair=false}}
local price={base=350,mark=20,repair=-20,expected=350,general=350,collector=500}
local response={ok=true,state=trade,pending={},prices={revision=4,current=price,pending={}}}
local env={state=state,PriceView=PriceView,Candidate={cancel=function(s) s.open=nil end},script={},handoff={Fire=function() handoffs+=1 end},
 remote={InvokeServer=function() remoteCalls+=1; if fail then error('lost') end; return response end}}
local part=source:sub(a,b-1)..'\nreturn {invoke=invoke,setStatus=function(s) status=s end,setGui=function(g) gui=g end}'
local api=luau.load(part,{environment=env})()
api.setStatus({}) api.setGui({Destroy=function() destroyed+=1 end})
assert(not api.invoke('offer',350) and remoteCalls==0)
assert(api.invoke('get') and api.invoke('offer',350) and remoteCalls==2)
response={ok=true,state=trade,pending={},prices={revision=5,current=price,pending={}}}
assert(api.invoke('get'))
local before=remoteCalls assert(not api.invoke('offer',350) and not api.invoke('sell','general') and remoteCalls==before)
response={ok=true,state=trade,pending={},prices={revision=4,current=price,pending={}}}
assert(api.invoke('get')) fail=true assert(not api.invoke('cupPour'))
before=remoteCalls fail=false assert(not api.invoke('offer',350) and remoteCalls==before)
assert(api.invoke('get'))
response={ok=true,state={itemId='musicBox',version=5},pending={}}
assert(not api.invoke('next') and handoffs==1 and destroyed==1)
before=remoteCalls assert(not api.invoke('get') and remoteCalls==before)
assert(not source:find('invoke("offer",350)',1,true),'unconfirmed static price must not be offered')
print('Cup product uses confirmed price revision, locks on loss and hands off once')
