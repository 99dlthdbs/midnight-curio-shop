-- Check the candidate summary containers use wrapping/growth, including long translations.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local long=string.rep('A long translated clue and choice. ',30)..'완료'
for _,name in {'Cup','Lantern'} do
 local s=fs.readFile('review/sprint6-specific-product/'..name..'.client.luau')
 assert(s:find('x.TextWrapped = true',1,true),'summary label must wrap')
 local a=assert(s:find('followupStatus = label("후속 부탁: 기록 확인 전", 58)',1,true))
 local b=assert(s:find('\n',assert(s:find('followupStatus.AutomaticSize=Enum.AutomaticSize.Y',a,true)),true))
 local x={}
 local get=luau.load(s:sub(a,b-1)..'\nreturn followupStatus',{environment={label=function(_,height) assert(height==58) return x end,Enum={AutomaticSize={Y='Y'}}}})
 assert(get()==x and x.TextScaled==false and x.TextSize==16 and x.AutomaticSize=='Y')
 x.Text=long assert(x.Text==long)
end
for _,name in {'Phone','Compass'} do
 local s=fs.readFile('review/sprint6-specific-product/'..name..'.client.luau')
 local a=assert(s:find('local function label(text,height)',1,true)) local b=assert(s:find('\nlocal function button',a,true))
 local make=luau.load(s:sub(a,b-1)..'\nreturn label',{environment={add=function(_,text,height) return {Text=text,height=height} end,Enum={AutomaticSize={Y='Y'}},Color3={fromRGB=function() return 'white' end}}})()
 local x=make(long,58) assert(x.Text==long and x.TextScaled==false and x.TextSize==18 and x.AutomaticSize=='Y')
end
local legacy=fs.readFile('review/sprint6-specific-product/Legacy.client.luau')
assert(legacy:find('scrollHint.Active, scrollHint.Selectable = true, true',1,true))
assert(legacy:find('activeNotice.CanvasSize = UDim2.fromOffset(0, contentHeight)',1,true))
assert(legacy:find('action=="get" and state.curioFollowup~=nil',1,true))
print('All existing screens preserve long wrapped summaries in growable or scrollable containers')
