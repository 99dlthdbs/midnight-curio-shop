-- Exercise the actual cup and lantern server-result handlers and watchers.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local Presentation=require('../review/sprint6-sync-product/SyncPresentation')
for _,kind in {'Cup','Lantern'} do
 local args=require('@lune/process').args
 local source=fs.readFile(kind=='Cup' and args[1] or 'review/sprint6-sync-product/'..kind..'.client.luau')
 local anchor=kind=='Cup' and 'local trade, pendingRecords, pending, locked, handedOff' or 'local confirmedCurrent, confirmedPending'
 local a=assert(source:find(anchor,1,true)) local b=assert(source:find('gui = Instance.new("ScreenGui")',a,true))
 local wa=assert(source:find('Sync.watch(script,function(kind,snapshot)',b,true))
 local wb=assert(source:find('refresh()\ninvoke("get")',wa,true))
 local cb local calls=0 local state={open=nil,found={seam=false,shade=false},water=false}
 local status={Text=''} local followup={Text=''} local ui={Destroy=function() end}
 local env={state=state,Presentation=Presentation,PriceView={read=function() return {expected=350,general=350,collector=500},{} end},
  Sync={watch=function(_,fn) cb=fn end},script={Parent={WaitForChild=function() return {Fire=function() end} end}},
  remote={InvokeServer=function() calls+=1 error('watchers must use the supplied snapshot') end},Candidate={cancel=function() end}}
 local setup=kind=='Cup' and 'status=__status; followupStatus=__followup; gui=__gui; refresh=function() end' or 'status=__status; followupStatus=__followup; gui=__gui; refresh=function() end'
 env.__status=status env.__followup=followup env.__gui=ui
 local api=luau.load(source:sub(a,b-1)..'\n'..setup..'\n'..source:sub(wa,wb-1)..'\nreturn {read=function() return trade,locked end}',{environment=env})()
 cb('unknown') local _,locked=api.read() assert(locked and status.Text:find('확인하지 못했어요',1,true))
 local item=kind=='Cup' and 'teaCup' or 'paperLantern'
 local snapshot={ok=true,state={version=3,itemId=item,cupWater=true,discovered={mark=true,repair=true},disclosed={mark=true,repair=false},curioFollowup={item=item,a=true,b=true,choice=item=='teaCup' and 'empty' or 'both'}},pending={}}
 cb('changed',snapshot)
 local trade,stillLocked=api.read() assert(not stillLocked and trade.version==3 and state.found.seam and state.found.shade and calls==0)
 assert(followup.Text:find('후속 부탁',1,true) and followup.Text:find(item=='teaCup' and '비움' or '두 단서',1,true))
end
print('Cup and lantern project confirmed followup discoveries without another request')
