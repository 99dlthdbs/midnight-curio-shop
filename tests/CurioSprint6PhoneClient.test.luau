-- Exercise the phone client's real request/lock/handoff function with transport doubles.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('review/sprint6-phone-product/Phone.client.luau')
local start=assert(source:find('local function invoke(action,value,initial)',1,true))
local finish=assert(source:find('button("현재 상태 확인"',start,true))
local prefix=[[local trade, records, prices, pendingPrices = nil, {}, nil, {}
local busy, locked, gone, chosen = false, false, false, nil
local refreshPending=nil
]]
local suffix=[[return {invoke=invoke, state=function() return trade,locked,gone,prices end}]]
local sent={} local nextResult
local status,priceLabel,observation,choiceLabel={Text=''},{Text=''},{Text=''},{Text=''}
local destroyed=false local handoffs=0 local reveals=0
local env={status=status,priceLabel=priceLabel,observation=observation,choiceLabel=choiceLabel,
 remote={InvokeServer=function(_,action,value,version) table.insert(sent,{action,value,version});if nextResult=='lost' then error('lost') end;return nextResult end},
 PriceView={read=function(result) return result.prices or nil,{} end},
 gui={Destroy=function() destroyed=true end},handoff={Fire=function() handoffs+=1 end},script={},
 reveal=function(target,message) reveals+=1 target.Text=message end}
local api=luau.load(prefix..source:sub(start,finish-1)..suffix,{environment=env})()
nextResult={ok=true,state={itemId='deskPhone',phase='inspect',version=7},pending={},prices={expected=350,general=350,collector=500}}
assert(api.invoke('get',nil,true) and sent[1][1]=='get' and sent[1][3]==nil and reveals==0)
nextResult={ok=true,state={itemId='deskPhone',phase='inspect',version=8,phoneDisconnected=true,phoneChoice='record'},pending={},prices={expected=350,general=350,collector=500}}
assert(api.invoke('phoneDisconnect') and sent[2][3]==7 and observation.Text:find('다시 켜졌어요',1,true) and choiceLabel.Text:find('도착하면',1,true))
nextResult={ok=false,reason='throttled',message='요청이 너무 많아요.'}
assert(not api.invoke('phoneChoice','wait'))
local _,throttledLocked,_,throttledPrice=api.state()
assert(not throttledLocked and throttledPrice and status.Text:find('잠시 후',1,true))
nextResult='lost' assert(not api.invoke('phoneChoice','wait'))
local _,locked=api.state() assert(locked)
local n=#sent assert(not api.invoke('offer',350) and #sent==n)
nextResult={ok=false,reason='throttled'}
assert(not api.invoke('get'))
local _,stillLocked,_,stillNoPrice=api.state() assert(stillLocked and stillNoPrice==nil)
nextResult={ok=true,state={itemId='deskPhone',phase='inspect',version=9,phoneChoice='wait',phoneDisconnected=true},pending={},prices={expected=350,general=350,collector=500}}
assert(api.invoke('get') and choiceLabel.Text:find('표시되지 않아요',1,true))
nextResult={ok=true,state={itemId='teaCup',version=10},pending={}}
assert(not api.invoke('next') and destroyed and handoffs==1)
local transportCount=0 local shouldYield=false
local concurrentEnv={status={Text=''},priceLabel={Text=''},observation={Text=''},choiceLabel={Text=''},
 remote={InvokeServer=function(_,action)
  transportCount+=1
  if shouldYield then coroutine.yield() end
  return {ok=true,state={itemId='deskPhone',phase='inspect',version=2},pending={}}
 end},
 PriceView={read=function() return nil,{} end},gui={Destroy=function() end},handoff={Fire=function() end},script={},
 reveal=function(target,message) target.Text=message end}
local concurrent=luau.load(prefix..source:sub(start,finish-1)..suffix,{environment=concurrentEnv})()
assert(concurrent.invoke('get',nil,true))
shouldYield=true
local co=coroutine.create(function() return concurrent.invoke('phoneDisconnect') end)
assert(coroutine.resume(co) and coroutine.status(co)=='suspended')
local sentBefore=transportCount
assert(not concurrent.invoke('phoneChoice','record') and transportCount==sentBefore)
assert(concurrentEnv.status.Text:find('처리하고',1,true))
assert(coroutine.resume(co) and coroutine.status(co)=='dead')
print('Phone client uses confirmed revision, locks on lost response and hands off')
