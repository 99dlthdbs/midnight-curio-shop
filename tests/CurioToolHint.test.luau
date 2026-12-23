-- Tests focus/hover lifecycle and safety guards with isolated UI doubles.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local source = fs.readFile('src/client/CurioClient.client.luau')
local first = assert(source:find('if figma then\nfigma.refreshToolHint = function()', 1, true))
local last = assert(source:find('\nlocal start =', first, true))
local function signal()
 local cb
 return {Connect=function(_, f) cb=f end, fire=function() assert(cb) cb() end}
end
local hints, allow = {}, true
local env = {
 figma = {canShowToolHint=function(node) return allow and node.Parent ~= nil end},
 UDim2 = {new=function(xs,x,ys,y) return {xs=xs,x=x,ys=ys,y=y} end, fromOffset=function(x,y) return {x=x,y=y} end},
 Vector2 = {new=function(x,y) return {x=x,y=y} end}, palette={cream='cream'}, rounded=function() end,
 textLabel=function(node,name,text) local h={Name=name,Text=text,Parent=node}; hints[node]=h; return h end,
}
luau.load(source:sub(first,last-1), {environment=env})()
for _, item in {'musicBox','pocketWatch'} do
 for _, entry in {{'MarkTool','표시 찾기'}, {'RepairTool','자국 찾기'}, {'MarkTool','표시 알리기'}, {'RepairTool','자국 공개 취소'}} do
  local node={Name=entry[1],Text=entry[2],Parent={},SelectionGained=signal(),SelectionLost=signal(),MouseEnter=signal(),MouseLeave=signal()}
  env.figma.installToolHint(node)
  local hint=hints[node]
  assert(hint.Text==node.Text and not hint.Visible and not hint.Active and not hint.Selectable)
  assert(hint.Size.x==68 and hint.Size.y==36 and hint.Position.x==-4, item..' hint is confined beside its button')
  node.SelectionGained:fire(); assert(hint.Visible and env.figma.activeToolHint==hint, item..' focused name missing')
  allow=false; env.figma.refreshToolHint(); assert(not hint.Visible, 'busy, recovery, feedback and help must take priority')
  allow=true; env.figma.refreshToolHint(); assert(hint.Visible, 'unchanged selection regains its explanation')
  node.SelectionLost:fire(); assert(not hint.Visible, 'blur hides the explanation')
  node.MouseEnter:fire(); assert(hint.Visible, 'hover shows the explanation')
  node.MouseLeave:fire(); assert(not hint.Visible, 'leaving hides the explanation')
  node.SelectionGained:fire(); node.Parent=nil; env.figma.refreshToolHint()
  assert(not hint.Visible and not env.figma.focusedToolHint, 'removed controls do not leave stale hints')
 end
end
local a={Text='표시 찾기',Parent={},SelectionGained=signal(),SelectionLost=signal(),MouseEnter=signal(),MouseLeave=signal()}
local b={Text='자국 찾기',Parent={},SelectionGained=signal(),SelectionLost=signal(),MouseEnter=signal(),MouseLeave=signal()}
env.figma.installToolHint(a); env.figma.installToolHint(b)
a.SelectionGained:fire(); b.MouseEnter:fire()
assert(hints[a].Visible and not hints[b].Visible, 'keyboard focus takes precedence over hover')
a.SelectionLost:fire(); assert(not hints[a].Visible and hints[b].Visible, 'hover appears when focus leaves')
b.MouseLeave:fire(); assert(not hints[b].Visible)
local guardStart=assert(source:find('figma.canShowToolHint = function(node)',1,true))
local guardEnd=assert(source:find('\nlocal function compactClueHeader()',guardStart,true))
local stage={Visible=true}
local figma={mode=true}
local state={phase='inspect'}
local node={Parent={},Visible=true,Active=true,Selectable=true,IsDescendantOf=function(_, target) return target==stage end}
local guardEnv={figma=figma,stage=stage,state=state,statusMessage='',pending=false,recovering=false,helpReading=false,feedback={Visible=false}}
local set=luau.load(source:sub(guardStart,guardEnd-1)..'\n'..[[
return function(key, value)
 if key=='pending' then pending=value elseif key=='recovering' then recovering=value
 elseif key=='help' then helpReading=value elseif key=='status' then statusMessage=value
 elseif key=='clue' then selectedClue=value end
end]],{environment=guardEnv})()
assert(figma.canShowToolHint(node))
for _, pair in {{'pending',true},{'recovering',true},{'help',true},{'status','오류'},{'clue','mark'}} do
 set(pair[1],pair[2]); assert(not figma.canShowToolHint(node),pair[1]..' must suppress hints'); set(pair[1],pair[1]=='status' and '' or nil)
end
guardEnv.feedback.Visible=true; assert(not figma.canShowToolHint(node),'feedback takes priority')
print('CurioToolHint: focus, hover, priority, cleanup and full action names passed with doubles')
