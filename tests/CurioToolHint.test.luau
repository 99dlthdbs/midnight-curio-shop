-- Tests focus/hover lifecycle and safety guards with isolated UI doubles.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local source = fs.readFile('src/client/CurioClient.client.luau')
local first = assert(source:find('if figma then\nfigma.refreshToolHint = function()', 1, true))
local last = assert(source:find('\nlocal start =', first, true))
local function signal()
 local cb
 return {Connect=function(_, f) cb=f end, fire=function(_,...) assert(cb) cb(...) end}
end
local hints, allow = {}, true
local env = {
 figma = {canShowToolHint=function(node) return allow and node.Parent ~= nil end},
 UDim2 = {new=function(xs,x,ys,y) return {xs=xs,x=x,ys=ys,y=y} end, fromOffset=function(x,y) return {x=x,y=y} end},
 Vector2 = {new=function(x,y) return {x=x,y=y} end}, palette={cream='cream'}, rounded=function() end, Enum={UserInputType={Touch='touch'}},
 textLabel=function(node,name,text) local h={Name=name,Text=text,Parent=node}; hints[node]=h; return h end,
}
luau.load(source:sub(first,last-1), {environment=env})()
for _, item in {'musicBox','pocketWatch'} do
 for _, entry in {{'MarkTool','표시 찾기'}, {'RepairTool','자국 찾기'}, {'MarkTool','표시 알리기'}, {'RepairTool','자국 공개 취소'}} do
  local node={Name=entry[1],Text=entry[2],Parent={},SelectionGained=signal(),SelectionLost=signal(),MouseEnter=signal(),MouseLeave=signal(),InputBegan=signal(),InputEnded=signal(),GetAttribute=function() return nil end}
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
  node.InputBegan:fire({UserInputType='touch'}); assert(hint.Visible, 'touch press shows the short tool name')
  node.InputEnded:fire({UserInputType='touch'}); assert(not hint.Visible, 'touch release hides the name')
  node.SelectionGained:fire(); node.Parent=nil; env.figma.refreshToolHint()
  assert(not hint.Visible and not env.figma.focusedToolHint, 'removed controls do not leave stale hints')
 end
end
local a={Text='표시 찾기',Parent={},SelectionGained=signal(),SelectionLost=signal(),MouseEnter=signal(),MouseLeave=signal(),InputBegan=signal(),InputEnded=signal(),GetAttribute=function() return nil end}
local b={Text='자국 찾기',Parent={},SelectionGained=signal(),SelectionLost=signal(),MouseEnter=signal(),MouseLeave=signal(),InputBegan=signal(),InputEnded=signal(),GetAttribute=function() return nil end}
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

-- A live candidate remains selected while the real guard and header refresh
-- run together. This is a non-vacuous UI double, not a Studio observation.
do
 local updateStart=assert(source:find('updateHeaderNotice = function()',1,true))
 local updateEnd=assert(source:find('\nlocal purse =',updateStart,true))
 local function dim(xs,x,ys,y) return {X={Scale=xs,Offset=x},Y={Scale=ys,Offset=y}} end
 for _, width in {565,677} do
  for _, item in {'musicBox','pocketWatch'} do
   for _, entry in {{'MarkTool','표시 찾기'},{'RepairTool','자국 찾기'}} do
    local stage={Visible=true,CanvasPosition={Y=12},AbsolutePosition={Y=60},AbsoluteSize={Y=220},CanvasSize=dim(0,0,0,600)}
    local node={Name=entry[1],Text=entry[2],Parent=stage,Visible=true,Active=true,Selectable=true,
     SelectionGained=signal(),SelectionLost=signal(),MouseEnter=signal(),MouseLeave=signal(),InputBegan=signal(),InputEnded=signal(),GetAttribute=function() return nil end,
     IsDescendantOf=function(_,parent) return parent==stage end}
    local hint
    local board={mode=true}
    local function ui() return {Size=dim(1,-178,0,42),Position=dim(.5,21,0,12)} end
    local e={figma=board,stage=stage,viewportMeasure={AbsoluteSize={X=width,Y=338}},state={phase='inspect',itemId=item},pending=false,recovering=false,helpReading=false,statusMessage='',
     feedback={Visible=false,Size=dim(1,-178,0,42)},recoveryNotice={},help={},scrollHint=ui(),scrollHintText={},
     scrollHintLimit={MaxSize={X=360}},keyboardGuide={},GuiService={SelectedObject=node,GuiNavigationEnabled=true},
     UserInputService={GetLastInputType=function() return 'Mouse' end},isGamepadInput=function() return false end,
     compactClueHeader=function() return width-160,89 end,resizeFeedback=function() end,
     UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end},
     Vector2={zero={X=0,Y=0},new=function(x,y) return {X=x,Y=y} end},Enum={UserInputType={Touch='touch'}},palette={cream='cream'},rounded=function() end,
     textLabel=function(parent,name,text) hint={Parent=parent,Name=name,Text=text} return hint end}
    local update,set = luau.load(source:sub(first,last-1)..'\n'..source:sub(guardStart,guardEnd-1)..'\n'..source:sub(updateStart,updateEnd-1)..'\n'..[[
return updateHeaderNotice,function(key,value)
 if key=='pending' then pending=value elseif key=='recovering' then recovering=value
 elseif key=='help' then helpReading=value elseif key=='status' then statusMessage=value
 elseif key=='feedback' then feedback.Visible=value end
end]],{environment=e})()
    board.installToolHint(node)
    node.SelectionGained:fire()
    assert(hint.Visible and hint.Text==node.Text, item..' '..entry[1]..' must begin with a live hint')
    for _, case in {{'pending',true},{'recovering',true},{'help',true},{'status','연결 오류'},{'feedback',true}} do
     set(case[1],case[2]); update()
     assert(not hint.Visible and board.focusedToolHint and board.focusedToolHint.node==node,
      item..' '..entry[1]..' '..case[1]..' must suppress an existing candidate')
     assert(e.GuiService.SelectedObject==node and stage.CanvasPosition.Y==12,'priority must not claim focus or scroll')
     if case[1]=='recovering' then assert(e.recoveryNotice.Visible,'recovery control must remain visible') end
     set(case[1],case[1]=='status' and '' or false); update()
     assert(hint.Visible,'the same candidate may resume only after the notice clears')
    end
    node.SelectionLost:fire()
    assert(not hint.Visible,'selection loss hides the hint')
   end
  end
 end
end
print('CurioToolHint: real guard and header refresh suppress a live selected candidate in doubles')
