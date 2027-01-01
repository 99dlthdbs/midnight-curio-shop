-- Execute both actual item request handlers with waiting, inspection and unknown states.
local fs,luau=require('@lune/fs'),require('@lune/luau')
for _,item in {'deskPhone','compass'} do
 local name=item=='deskPhone' and 'Phone' or 'Compass'
 local s=fs.readFile('review/sprint6-entry-product/'..name..'.client.luau')
 local a=assert(s:find('local function invoke(action,value,initial,synchronized)',1,true))
 local b=assert(s:find('requestLabel=label(',a,true))
 local wa=assert(s:find('Sync.watch(script,function(kind,snapshot)',b,true))
 local wb=assert(s:find('\ninvoke("get",nil,true)',wa,true))
 local prefix=[[local trade, records, prices, pendingPrices = nil, {}, nil, {}
local busy, locked, gone, chosen = false, false, false, nil
local refreshPending, refreshRequest, requestInfo=nil,nil,nil
]]
 local callback local entry={Visible=false,Active=false,Selectable=false} local status={Text=''}
 local env={followupEntry=entry,status=status,priceLabel={Text=''},followupStatus={Text=''},observation={Text=''},choiceLabel={Text=''},
  Presentation={text=function() return 'confirmed' end},PriceView={read=function() return nil,{} end},
  remote={InvokeServer=function() error('synchronized snapshots must not send') end},
  Sync={watch=function(_,fn) callback=fn end},script={},gui={Destroy=function() end},handoff={Fire=function() end},reveal=function(x,t) x.Text=t end}
 local api=luau.load(prefix..s:sub(a,b-1)..s:sub(wa,wb-1)..'\nreturn {invoke=invoke}',{environment=env})()
 local function snapshot(v,phase) return {ok=true,state={itemId=item,version=v,phase=phase},pending={}} end
 assert(api.invoke('get',nil,true,snapshot(1,'waiting')) and not entry.Visible and not entry.Active)
 callback('changed',snapshot(2,'inspect')) assert(entry.Visible and entry.Active and entry.Selectable)
 callback('unknown') assert(not entry.Active and not entry.Selectable)
 callback('changed',snapshot(3,'inspect')) assert(entry.Visible and entry.Active and entry.Selectable)
 callback('changed',snapshot(4,'closed')) assert(not entry.Visible and not entry.Active and not entry.Selectable)
end
print('Phone and compass entries follow confirmed phase, uncertainty and recovery')
