-- Exercise the linked client's response handling and its actual answer mapping.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('review/sprint6-cup-server/Cup3D.client.luau')
assert(luau.load(source),'linked client must compile')
local a=assert(source:find('local trade, pendingRecords, pending, locked',1,true))
local b=assert(source:find('local gui',a,true))
local action, argument, revision, calls, mode = nil,nil,nil,0,'ok'
local confirmed={itemId='teaCup',version=3,cupWater=false,discovered={mark=false,repair=false}}
local state={found={},water=false}
local remote={InvokeServer=function(_,act,value,ver)
 calls+=1 action,argument,revision=act,value,ver
 if mode=='lost' then error('lost') end
 if mode=='unknown' then return {} end
 return {ok=mode=='ok',state=confirmed,pending={},message='server'}
end}
local chunk=source:sub(a,b-1)..'\nreturn {invoke=invoke, setStatus=function(s) status=s end, getTrade=function() return trade end}'
local api=luau.load(chunk,{environment={remote=remote,state=state}})()
local status={} api.setStatus(status)
assert(not api.invoke('cupPour') and calls==0)
assert(api.invoke('get') and calls==1 and api.getTrade().version==3)
confirmed={itemId='teaCup',version=4,cupWater=true,discovered={mark=true,repair=false}}
assert(api.invoke('cupPour') and revision==3 and state.water and state.found.seam)
mode='lost' assert(not api.invoke('answer',{clue='repair',answer='holds'}))
local lockedCalls=calls assert(not api.invoke('cupPour') and calls==lockedCalls)
mode='ok' assert(api.invoke('get') and calls==lockedCalls+1)
confirmed={itemId='musicBox',version=5,discovered={mark=false,repair=false}}
assert(not api.invoke('get') and not api.invoke('offer',350))
local start=assert(source:find('local function answer(correct)',1,true))
local finish=assert(source:find('one = button(',start,true))
local observed={}
local view={open='shade',found={seam=false,shade=false}}
local env={state=view,Candidate={cancel=function(s) s.open=nil end},status={Text='server'},show=function() end,refresh=function() end,
 invoke=function(act,val) observed={act,val}; if val.answer=='holds' then view.found.shade=true end end}
local answer=luau.load(source:sub(start,finish-1)..'\nreturn answer',{environment=env})()
answer(false) assert(observed[1]=='answer' and observed[2].clue=='repair' and observed[2].answer=='leaks' and view.open=='shade')
answer(true) assert(observed[2].answer=='holds' and view.open==nil)
view.open='seam' answer(false) assert(observed[2].clue=='mark' and observed[2].answer=='noCrack')
print('Cup client uses server-confirmed discoveries, version and fail-closed retry')
