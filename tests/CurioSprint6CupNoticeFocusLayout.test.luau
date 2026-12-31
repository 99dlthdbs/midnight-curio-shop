local fs,luau=require('@lune/fs'),require('@lune/luau')
local Layout=require('../review/sprint6-cup/CupLayout')
local source=fs.readFile('review/sprint6-cup-notice-focus/Cup.client.luau')
assert(luau.load(source),'notice client must compile')
assert(source:find('notice.Active=true',1,true) and source:find('notice.Selectable=true',1,true))
assert(source:find('notice.TextSize=16',1,true) and source:find('notice.TextWrapped=true',1,true))
local a=assert(source:find('local function updatePanelLayout()',1,true))
local b=assert(source:find('root:GetPropertyChangedSignal',a,true))
local root={AbsoluteSize={X=677,Y=280}} local panel={CanvasPosition={X=0,Y=91}} local notice={Visible=false}
local env={root=root,panel=panel,notice=notice,CupLayout=Layout,UDim2={
 new=function(xs,xo,ys,yo) return {X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end,
 fromOffset=function(x,y) return {X={Scale=0,Offset=x},Y={Scale=0,Offset=y}} end}}
local layout=luau.load(source:sub(a,b-1)..'\nreturn updatePanelLayout',{environment=env})()
local function bounds(node,w,h)
 local x=node.Position.X.Scale*w+node.Position.X.Offset local y=node.Position.Y.Scale*h+node.Position.Y.Offset
 return {x=x,y=y,w=node.Size.X.Scale*w+node.Size.X.Offset,h=node.Size.Y.Scale*h+node.Size.Y.Offset}
end
local function overlap(a,b) return a.x<b.x+b.w and b.x<a.x+a.w and a.y<b.y+b.h and b.y<a.y+a.h end
for _,size in {{677,280},{565,280},{320,280},{1280,720}} do
 local w,h=size[1],size[2] root.AbsoluteSize={X=w,Y=h}
 notice.Visible=false layout() local before=bounds(panel,w,h)
 notice.Visible=true layout() local p,n=bounds(panel,w,h),bounds(notice,w,h)
 assert(not overlap(p,n) and n.w>=160 and n.h==44)
 assert(n.x>=0 and n.x+n.w<=w and n.y>=28 and n.y+n.h<=h)
 assert(p.x>=0 and p.x+p.w<=w and p.y+p.h<=h)
 assert(panel.CanvasPosition.Y==91,'notice must not set the user scroll')
 notice.Visible=false layout() local after=bounds(panel,w,h)
 assert(before.x==after.x and before.y==after.y and before.w==after.w and before.h==after.h)
end
print('Notice avoids the cup panel at measured small, narrow and PC GUI sizes')
