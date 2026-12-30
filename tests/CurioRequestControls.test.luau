local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('src/client/CurioInstanceClient.client.luau')
local first=assert(source:find('local function button(name, text, callback, accent)',1,true))
local last=assert(source:find('\nrestoredAction = function',first,true))
local cfirst=assert(source:find('local function clue(key, name, initial, share)',last,true))
local clast=assert(source:find('\n\t\t\tif not quotaBlocked()',cfirst,true))
local labels,callbacks,captions={},{},{}
local env={trial={status='active',day=1,sales=0},state={phase='inspect',discovered={},disclosed={}},actions={},palette={gold=1,cream=2},Rules=require('../src/shared/CurioRules'),
 UDim2={new=function(...) return {...} end}, makeButton=function(_,name,text,callback) captions[name]=text callbacks[name]=callback return {Text=text,SetAttribute=function() end} end,
 compactVisual=function(_,label) table.insert(labels,label) end,render=function() end,focusContent=function() end}
env.invoke=function(action,key) env.lastAction,env.lastKey=action,key end
env.button=luau.load(source:sub(first,last-1)..'\nreturn button',{environment=env})()
local add=luau.load(source:sub(cfirst,clast-1)..'\nreturn function() return selectedClue end, function() selectedClue=nil end',{environment=env})
for _,item in {'musicBox','pocketWatch'} do
 for day=1,3 do
  for _,quota in {0,2,'unknown'} do
   env.state.itemId=item env.state.discovered={mark=false,repair=false} env.state.disclosed={mark=false,repair=false}
   env.trial.day,env.trial.sales=day,quota table.clear(labels) env.lastAction=nil
   env.trial.request=day==2 and {clue='mark',done=false} or day==3 and {clue='repair',done=false} or nil
   local selected,reset=add()
   assert(labels[1]==(day==2 and '표시\n요청' or '표시\n찾기'))
   assert(labels[2]==(day==3 and '자국\n요청' or '자국\n찾기'))
   callbacks.MarkTool() assert(selected()=='mark' and not env.lastAction) reset()
   callbacks.RepairTool() assert(selected()=='repair' and not env.lastAction) reset()
   assert(env.Rules.priceInfo(env.state).expected==350,'opening either area must not affect price')
  end
 end
end
-- The separate action is offered only for a confirmed, already found request.
-- Opening the tools or toggling disclosure never invokes reconfirmation.
for _,item in {'musicBox','pocketWatch'} do for _,day in {2,3} do
 local clue=day==2 and 'mark' or 'repair'
 env.state.itemId=item env.state.discovered={mark=clue=='mark',repair=clue=='repair'} env.state.disclosed={mark=false,repair=false}
 env.trial.day=day env.trial.request={clue=clue,done=false,token='trade-token'}
 table.clear(callbacks) env.lastAction=nil
 add() assert(callbacks.ReconfirmRequest and env.lastAction==nil)
 callbacks[clue=='mark' and 'MarkTool' or 'RepairTool']()
 assert(env.lastAction=='disclose' and env.lastKey==clue)
 callbacks.ReconfirmRequest()
 assert(env.lastAction=='reconfirmRequest' and env.lastKey.clue==clue and env.lastKey.token=='trade-token')
 env.trial.request.done=true table.clear(callbacks) add() assert(not callbacks.ReconfirmRequest)
 env.trial.request={clue=clue,done=false} table.clear(callbacks) add() assert(not callbacks.ReconfirmRequest)
 env.trial.request={clue=clue,done=false,token='trade-token'} env.state.discovered[clue]=false
 table.clear(callbacks) add() assert(not callbacks.ReconfirmRequest)
end end
assert(source:find('if not quotaBlocked() then button("Negotiate"',1,true))
print('Request controls: two items, days, quota, both buttons and unchanged price passed')
-- After a local choice, the existing authoritative answer/disclosure rules still differ.
for _,item in {'musicBox','pocketWatch'} do
 for _,clue in {'mark','repair'} do
  local s=env.Rules.newState(false) s.itemId=item
  local correct=clue=='repair' and '3' or (item=='musicBox' and 'dot-diamond-dot' or 'star')
  local wrong=clue=='repair' and '1' or (item=='musicBox' and 'dot-dot-diamond' or 'circle')
  assert(env.Rules.apply(s,'answer',{clue=clue,answer=wrong}) and not s.discovered[clue])
  assert(env.Rules.priceInfo(s).expected==350)
  assert(env.Rules.apply(s,'answer',{clue=clue,answer=correct}) and s.discovered[clue])
  assert(env.Rules.priceInfo(s).expected==350)
  assert(env.Rules.apply(s,'disclose',clue))
  assert(env.Rules.priceInfo(s).expected==(clue=='mark' and 370 or 330))
 end
end
print('Request controls: old wrong/correct answers and disclosure outcomes unchanged')
-- Execute the actual compact face renderer; requested text and price must both survive icon rendering.
do
 local a=assert(source:find('local function compactVisual(node, label, accent)',1,true))
 local b=assert(source:find('\nlocal function compactAnswer',a,true))
 local face,icon
 local attributes={PriceEffect=20,CustomerRequested=true}
 local n={Name='MarkTool',ZIndex=1,SetAttribute=function(_,k,v) attributes[k]=v end,GetAttribute=function(_,k) return attributes[k] end}
 local e={figma={drawIcon=function() icon={Visible=true} return icon end},
  textLabel=function(_,_,label) face={Text=label} return face end,
  Vector2={new=function(x,y) return {X=x,Y=y} end},UDim2={new=function(...) return {...} end,fromScale=function(...) return {...} end,fromOffset=function(...) return {...} end},
  Enum={TextYAlignment={Bottom='bottom'},ApplyStrokeMode={Border='border'}},palette={gold=1,cream=2,wood=3},
  rounded=function() end,Instance={new=function() return {} end}}
 local render=luau.load(source:sub(a,b-1)..'\nreturn compactVisual',{environment=e})()
 render(n,'표시\n요청',true)
 assert(face.Text=='표시 요청\n+20코인' and icon.Visible==false and face.TextSize==9)
 n.Name='RepairTool' attributes.PriceEffect=-20 render(n,'자국\n요청',true)
 assert(face.Text=='자국 요청\n-20코인' and icon.Visible==false)
 attributes.CustomerRequested=false render(n,'자국\n찾기',true)
 assert(face.Text=='-20코인' and icon.Visible==true)
end
print('Request controls: actual compact rendering keeps request and price text')
