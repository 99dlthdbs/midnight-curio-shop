-- Actual candidate request path with transport doubles, including a lost response.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local s=fs.readFile('review/sprint6-six-product/Compass.client.luau')
local a=assert(s:find('local function invoke(action,value,initial)',1,true))
local b=assert(s:find('button("현재 상태 확인"',a,true))
local prefix=[[local trade, records, prices, pendingPrices = nil, {}, nil, {}
local busy, locked, gone, chosen = false, false, false, nil
local refreshPending=nil
]]
local sent={} local response
local env={status={Text=''},priceLabel={Text=''},observation={Text=''},choiceLabel={Text=''},
 remote={InvokeServer=function(_,action,value,version) table.insert(sent,{action,value,version}); if response=='lost' then error('lost') end return response end},
 PriceView={read=function(r) return r.prices or nil,{} end},gui={Destroy=function() end},handoff={Fire=function() end},script={},reveal=function(x,message) x.Text=message end}
local api=luau.load(prefix..s:sub(a,b-1)..'\nreturn {invoke=invoke, state=function() return locked,prices end}',{environment=env})()
response={ok=true,state={itemId='compass',version=3},pending={},prices={expected=350,general=350,collector=500}}
assert(api.invoke('get',nil,true))
response={ok=true,state={itemId='compass',version=4,compassLid=true,compassNeedle=true},pending={},prices={expected=350,general=350,collector=500}}
assert(api.invoke('compassInspect','needle') and sent[2][3]==3 and env.observation.Text:find('↑',1,true) and env.observation.Text:find('←',1,true))
response='lost' assert(not api.invoke('compassChoice','tell'))
local locked,price=api.state() assert(locked and not price)
local n=#sent assert(not api.invoke('offer',350) and #sent==n)
response={ok=true,state={itemId='compass',version=5,compassChoice='tell'},pending={},prices={expected=350,general=350,collector=500}}
assert(api.invoke('get') and env.choiceLabel.Text:find('두 방향',1,true))
print('Compass client uses confirmed version and locks after lost response')
