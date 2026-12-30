-- Evaluate both actual instance layout functions together using GUI geometry doubles.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local src=fs.readFile('src/client/CurioInstanceClient.client.luau')
local a=assert(src:find('figma.layoutEntryNotice = function()',1,true))
local b=assert(src:find('\nviewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(figma.layoutEntryNotice)',a,true))
local c=assert(src:find('    local function reflowExhibition()',1,true))
local d=assert(src:find('    reflowExhibition()',c,true))
local function dim(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo,X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end
local viewport={AbsoluteSize={X=1280,Y=720},AbsolutePosition={X=0,Y=0}}
local purse={AbsolutePosition={X=866,Y=70},AbsoluteSize={X=400,Y=42}}
local stage,help,open,panel={Visible=false},{Visible=false},{AnchorPoint={X=1}},{Visible=false}
local start,intro={},{Size=dim(0.45,0,0,42)} local figma={mode=false} local split=false
local env={viewportMeasure=viewport,purse=purse,stage=stage,help=help,open=open,panel=panel,start=start,intro=intro,figma=figma,state={phase='waiting'},
 status={},list={GetChildren=function() return {} end},applyStageSplit=function(v) split=v end,
 Vector2={new=function(x,y) return {X=x,Y=y} end},UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end}}
luau.load(src:sub(a,b-1),{environment=env})()
local reflow=luau.load(src:sub(c,d-1)..'\nreturn reflowExhibition',{environment=env})()
local function bounds(pos,anchor,width,height,w,h)
 local left=pos.xs*width+pos.xo-anchor.X*w
 local top=pos.ys*height+pos.yo-anchor.Y*h
 return {l=left,r=left+w,t=top,b=top+h}
end
local function separate(x,y) return x.r<=y.l or y.r<=x.l or x.b<=y.t or y.b<=x.t end
-- Dimensions are GUI content sizes, which can differ from camera viewport.
for _,size in {{565,280},{565,338},{677,280},{677,338},{801,542},{801,600},{900,280},{900,338},{1280,662},{1280,720},{1920,1080}} do
 viewport.AbsoluteSize={X=size[1],Y=size[2]}
 for _,panelVisible in {false,true} do
  panel.Visible=panelVisible stage.Visible=false help.Visible=false
  figma.layoutEntryNotice() reflow()
  local entry=bounds(start.Position,start.AnchorPoint,size[1],size[2],math.min(size[1]*0.45,260),48)
  local exhibition=bounds(open.Position,{X=1,Y=0},size[1],size[2],100,44)
  assert(separate(entry,exhibition),'entry and exhibition buttons overlap at '..size[1])
  local greeting=bounds(intro.Position,intro.AnchorPoint,size[1],size[2],math.min(size[1]*0.45,260),intro.Size.yo)
  local exhibitionPanel=bounds(panel.Position,panel.AnchorPoint,size[1],size[2],panel.Size.xo,panel.Size.yo)
  assert(separate(greeting,exhibitionPanel),'greeting and panel overlap at '..size[1])
  if size[1]==565 then assert(panel.AnchorPoint.X==0.5 and panel.Position.xo==50 and panel.Position.yo>=(size[2]<=300 and 112 or 120)) end
  if size[1]==565 and panelVisible then
   local jumpReserve={l=size[1]-120,r=size[1],t=size[2]-124,b=size[2]}
   assert(separate(exhibitionPanel,jumpReserve), 'panel must clear the modeled bottom-right touch region')
  end
  if size[1]==677 then assert(panel.AnchorPoint.X==0.5 and panel.Position.xo==50 and panel.Position.yo==70, '677 existing panel position must stay') end
  if size[1]==1280 then assert(panel.AnchorPoint.X==1 and panel.Position.xo==-282 and panel.Position.yo==70) end
  assert(exhibition.l>=0 and exhibition.r<=size[1] and exhibition.b<=size[2])
  if size[1]<=800 then assert(open.Position.xo==-12,'compact opener must remain unchanged') end
  if size[1]>800 then assert(entry.l-exhibition.r>=8,'wide opener needs a visible gap') end
 end
 stage.Visible=true panel.Visible=true figma.layoutEntryNotice() reflow()
 if size[1]>=1100 and size[2]>500 then
  assert(open.Position.xo==-422, 'wide trade opener must clear the purse')
  local openRight=size[1]+open.Position.xo local purseLeft=size[1]-14-400
  assert(openRight+8<=purseLeft)
  assert(panel.Position.yo>=purse.AbsolutePosition.Y+purse.AbsoluteSize.Y+8, 'panel must clear the measured purse')
 else assert(open.Position.xo==-12,'compact trade opener must stay') end
 if size[1]<=800 then assert(split,'compact trade pane remains reserved') end
end
-- Reflow follows a taller measured greeting while keeping the panel on screen.
for _,size in {{565,338},{677,338},{1280,720}} do
 viewport.AbsoluteSize={X=size[1],Y=size[2]} stage.Visible=false panel.Visible=true
 for _,height in {42,62,92} do
  intro.Size=dim(0.45,0,0,height) figma.layoutEntryNotice() reflow()
  local greeting=bounds(intro.Position,intro.AnchorPoint,size[1],size[2],math.min(size[1]*0.45,260),height)
  local exhibitionPanel=bounds(panel.Position,panel.AnchorPoint,size[1],size[2],panel.Size.xo,panel.Size.yo)
  assert(separate(greeting,exhibitionPanel) and panel.Position.yo+panel.Size.yo<=size[2])
  assert(panel.Size.yo>=100,'panel retains space for 44-pixel controls')
 end
end
-- At intermediate width there is no safe side pane; wrap growth must move it down.
viewport.AbsoluteSize={X=900,Y=338} stage.Visible=false panel.Visible=true
intro.Size=dim(0.45,0,0,92) figma.layoutEntryNotice() reflow()
assert(panel.Position.yo>=70+92+8 and panel.Position.yo+panel.Size.yo<=338)
intro.Size=dim(0.45,0,0,42)
print('Instance entry: 565, 677 and wide PC exhibition/appraisal hit bounds separated with doubles')
