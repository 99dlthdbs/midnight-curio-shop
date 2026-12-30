-- Evaluate both actual instance layout functions together using GUI geometry doubles.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local src=fs.readFile('src/client/CurioInstanceClient.client.luau')
local a=assert(src:find('figma.layoutEntryNotice = function()',1,true))
local b=assert(src:find('\nviewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(figma.layoutEntryNotice)',a,true))
local c=assert(src:find('    local function reflowExhibition()',1,true))
local d=assert(src:find('    reflowExhibition()',c,true))
local function dim(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end
local viewport={AbsoluteSize={X=1280,Y=720}}
local stage,help,open,panel={Visible=false},{Visible=false},{AnchorPoint={X=1}},{Visible=false}
local start,intro={},{} local figma={mode=false} local split=false
local env={viewportMeasure=viewport,stage=stage,help=help,open=open,panel=panel,start=start,intro=intro,figma=figma,state={phase='waiting'},
 list={GetChildren=function() return {} end},applyStageSplit=function(v) split=v end,
 Vector2={new=function(x,y) return {X=x,Y=y} end},UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end}}
luau.load(src:sub(a,b-1),{environment=env})()
local reflow=luau.load(src:sub(c,d-1)..'\nreturn reflowExhibition',{environment=env})()
local function bounds(pos,anchor,width,height,w,h)
 local left=pos.xs*width+pos.xo-anchor.X*w
 local top=pos.ys*height+pos.yo-anchor.Y*h
 return {l=left,r=left+w,t=top,b=top+h}
end
local function separate(x,y) return x.r<=y.l or y.r<=x.l or x.b<=y.t or y.b<=x.t end
for _,size in {{565,338},{677,338},{801,600},{900,338},{1280,720},{1920,1080}} do
 viewport.AbsoluteSize={X=size[1],Y=size[2]}
 for _,panelVisible in {false,true} do
  panel.Visible=panelVisible stage.Visible=false help.Visible=false
  figma.layoutEntryNotice() reflow()
  local entry=bounds(start.Position,start.AnchorPoint,size[1],size[2],math.min(size[1]*0.45,260),48)
  local exhibition=bounds(open.Position,{X=1,Y=0},size[1],size[2],100,44)
  assert(separate(entry,exhibition),'entry and exhibition buttons overlap at '..size[1])
  assert(exhibition.l>=0 and exhibition.r<=size[1] and exhibition.b<=size[2])
  if size[1]<=800 then assert(open.Position.xo==-12,'compact opener must remain unchanged') end
  if size[1]>800 then assert(entry.l-exhibition.r>=8,'wide opener needs a visible gap') end
 end
 stage.Visible=true panel.Visible=true figma.layoutEntryNotice() reflow()
 assert(open.Position.xo==-12,'open-trade opener must remain in its previous position')
 if size[1]<=800 then assert(split,'compact trade pane remains reserved') end
end
print('Instance entry: 565, 677 and wide PC exhibition/appraisal hit bounds separated with doubles')
