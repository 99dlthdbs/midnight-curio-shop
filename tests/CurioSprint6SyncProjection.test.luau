-- Exercise the actual cup and lantern server-result handlers and watchers.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local args=require('@lune/process').args
local Presentation=args[4]=='independent' and require('../review/sprint6-independent-server/SyncPresentation') or args[2]=='specific' and require('../review/sprint6-specific-product/SyncPresentation') or require('../review/sprint6-sync-product/SyncPresentation')
for _,kind in {'Cup','Lantern'} do
 local source=fs.readFile(kind=='Cup' and args[1] or (kind=='Lantern' and args[3]) or 'review/sprint6-sync-product/'..kind..'.client.luau')
 local anchor=kind=='Cup' and 'local trade, pendingRecords, pending, locked, handedOff' or 'local confirmedCurrent, confirmedPending'
 local a=assert(source:find(anchor,1,true)) local b=assert(source:find('gui = Instance.new("ScreenGui")',a,true))
 local wa=assert(source:find('Sync.watch(script,function(kind,snapshot)',b,true))
 local wb=assert(source:find('refresh()\ninvoke("get")',wa,true))
 local cb local calls=0 local state={open=nil,found={seam=false,shade=false},water=false}
 local status={Text=''} local followup={Text=''} local entry={Visible=true,Active=true,Selectable=true} local ui={Destroy=function() end}
 local env={state=state,Presentation=Presentation,PriceView={read=function() return {expected=350,general=350,collector=500},{} end},
  Sync={watch=function(_,fn) cb=fn end},script={Parent={WaitForChild=function() return {Fire=function() end} end}},
  remote={InvokeServer=function() calls+=1 error('watchers must use the supplied snapshot') end},Candidate={cancel=function() end}}
 local entryMode=args[4]=='entry' or args[4]=='independent'
 local setup='status=__status; followupStatus=__followup; gui=__gui; refresh=function() end'..(entryMode and '; followupEntry=__entry' or '')
 env.__status=status env.__followup=followup env.__gui=ui env.__entry=entry
 local api=luau.load(source:sub(a,b-1)..'\n'..setup..'\n'..source:sub(wa,wb-1)..'\nreturn {read=function() return trade,locked end}',{environment=env})()
 cb('unknown') local _,locked=api.read() assert(locked and status.Text:find('확인하지 못했어요',1,true))
 if entryMode then assert(not entry.Active and not entry.Selectable) end
 local item=kind=='Cup' and 'teaCup' or 'paperLantern'
 local snapshot={ok=true,state={version=3,phase='inspect',itemId=item,curioPriceRef='ref',cupWater=true,discovered={mark=true,repair=true},disclosed={mark=true,repair=false},curioFollowup={item=item,token='ref',a=true,b=item=='paperLantern',viewA=true,viewB=item=='paperLantern',water=false,rotated=false,solved=false,choice=item=='teaCup' and 'empty' or 'both'}},pending={}}
 if args[4]=='independent' then snapshot.story={id=item..':followup',item=item,token='ref',finished=false} end
 cb('changed',snapshot)
 local trade,stillLocked=api.read() assert(not stillLocked and trade.version==3 and state.found.seam and state.found.shade and calls==0)
 if entryMode then assert(entry.Visible and entry.Active and entry.Selectable) end
 local expected=item=='teaCup' and '비움' or (args[4]=='independent' and '이음새·불빛 공개' or args[2]=='specific' and '검토 카드에 이음새·불빛' or '두 단서')
 assert(followup.Text:find(expected,1,true))
 if entryMode then
  snapshot={ok=true,state=table.clone(snapshot.state),pending={},story=snapshot.story} snapshot.state.version=4 snapshot.state.phase='closed' cb('changed',snapshot)
  assert(not entry.Visible and not entry.Active and not entry.Selectable)
  snapshot={ok=true,state=table.clone(snapshot.state),pending={},story=snapshot.story} snapshot.state.version=5 snapshot.state.phase='inspect' cb('changed',snapshot)
  assert(entry.Visible and entry.Active and entry.Selectable)
  if args[4]=='independent' then
   snapshot={ok=true,state=table.clone(snapshot.state),pending={},story={id=item..':first',item=item,token='ref',finished=false}} snapshot.state.version=6 cb('changed',snapshot)
   assert(not entry.Visible and not entry.Active and not entry.Selectable)
  end
 end
end
print('Cup and lantern project confirmed followup discoveries without another request')
