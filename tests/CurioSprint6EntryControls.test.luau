-- Execute the candidate's actual auxiliary-control layout with GUI doubles.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('src/server/sprint6/versioned/VersionedLegacy.client.luau')
assert(luau.load(source),'versioned legacy client must compile')
local first=assert(source:find('figma.layoutEntryAuxiliary = function()',1,true))
local last=assert(source:find('viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(figma.layoutEntryAuxiliary)',first,true))
local viewport={AbsoluteSize={X=677,Y=280}}
local figma={pendingRecords={{id="held"}}}
local selection={SelectedObject=nil}
local stage={Visible=false}
local intro={Position={Y={Offset=70}},Size={Y={Offset=42}}}
local env={figma=figma,viewportMeasure=viewport,stage=stage,intro=intro,GuiService=selection,UDim2={
 new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end,
 fromOffset=function(x,y) return {xs=0,xo=x,ys=0,yo=y} end,
}}
luau.load(source:sub(first,last-1),{environment=env})()
figma.layoutEntryAuxiliary() -- Both async controls may not exist yet.
figma.pendingOpen={} figma.deleteOpen={}
local function bounds(p,w,h,W,H) local x=p.xs*W+p.xo local y=p.ys*H+p.yo return {x,x+w,y,y+h} end
local function overlap(a,b) return a[1]<b[2] and b[1]<a[2] and a[3]<b[4] and b[3]<a[4] end
for _,size in {{320,280},{360,280},{565,280},{677,280},{677,338},{800,338},{320,600},{900,500},{1280,720}} do
 local w,h=size[1],size[2] viewport.AbsoluteSize={X=w,Y=h}
 stage.Visible=false figma.layoutEntryAuxiliary()
 local left=w>=320 and w<=800 and h<=500 and w>h
 local greetingWidth=math.min(w*0.45,260)
 local greetingLeft=left and 14 or w-14-greetingWidth
 -- A taller translated or wrapped line still stays clear horizontally.
 local greeting={greetingLeft,greetingLeft+greetingWidth,70,70+intro.Size.Y.Offset}
 local pending=bounds(figma.pendingOpen.Position,112,44,w,h)
 local delete=bounds(figma.deleteOpen.Position,112,44,w,h)
 assert(not overlap(greeting,pending),'customer text overlaps pending control at '..w..'x'..h)
 assert(not overlap(greeting,delete),'customer text overlaps delete control at '..w..'x'..h)
 assert(not overlap(pending,delete),'entry controls overlap at '..w..'x'..h)
 assert(pending[1]>=0 and pending[2]<=w and pending[3]>=0 and pending[4]<=h)
 assert(delete[1]>=0 and delete[2]<=w and delete[3]>=0 and delete[4]<=h)
 if left then
  for _,top in {21,60} do
   local exhibition={w-112,w-12,top,top+44}
   assert(not overlap(pending,exhibition) and not overlap(delete,exhibition),'entry opener collision')
  end
  assert(pending[1]==w-124 and pending[3]==110 and delete[1]==8 and delete[3]==120)
 else assert(pending[1]==8 and pending[3]==62 and delete[1]==8 and delete[3]==110) end
 -- Existing trade-panel geometry must not change when appraisal is open.
 stage.Visible=true figma.layoutEntryAuxiliary()
 assert(figma.pendingOpen.Position.xo==8 and figma.pendingOpen.Position.yo==62)
 assert(figma.deleteOpen.Position.xo==8 and figma.deleteOpen.Position.yo==110)
end
assert(source:find('viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(figma.layoutEntryAuxiliary)',1,true))
assert(source:find('stage:GetPropertyChangedSignal("Visible"):Connect(figma.layoutEntryAuxiliary)',1,true))
assert(source:find('intro:GetPropertyChangedSignal("Size"):Connect(figma.layoutEntryAuxiliary)',1,true))
viewport.AbsoluteSize={X=677,Y=280} stage.Visible=false intro.Size.Y.Offset=80 figma.layoutEntryAuxiliary()
assert(figma.deleteOpen.Position.yo==158,'expanded customer line must move the left control below it')
intro.Size.Y.Offset=42
-- An open exhibition must not be covered by either high-Z auxiliary button.
local visibilityCallbacks={}
figma.exhibitionOpen={}
figma.exhibitionPanel={Visible=false,GetPropertyChangedSignal=function(_,name)
 assert(name=='Visible') return {Connect=function(_,fn) table.insert(visibilityCallbacks,fn) end}
end}
figma.bindAuxiliaryExhibition() figma.bindAuxiliaryExhibition()
assert(#visibilityCallbacks==1,'async panel binding must not duplicate listeners')
figma.exhibitionPanel.Visible=true selection.SelectedObject=figma.pendingOpen visibilityCallbacks[1]()
assert(not figma.pendingOpen.Visible and not figma.deleteOpen.Visible and selection.SelectedObject==figma.exhibitionOpen)
figma.exhibitionPanel.Visible=false visibilityCallbacks[1]()
assert(figma.pendingOpen.Visible and figma.deleteOpen.Visible)
selection.SelectedObject=figma.deleteOpen figma.exhibitionPanel.Visible=true visibilityCallbacks[1]()
assert(selection.SelectedObject==figma.exhibitionOpen and not figma.deleteOpen.Visible)
figma.exhibitionPanel.Visible=false visibilityCallbacks[1]()
figma.pendingRecords={} figma.layoutEntryAuxiliary() assert(not figma.pendingOpen.Visible and figma.deleteOpen.Visible)
figma.pendingRecords={{id='held'}} figma.carryActive=true figma.layoutEntryAuxiliary() assert(not figma.pendingOpen.Visible)
figma.carryActive=false figma.layoutEntryAuxiliary() assert(figma.pendingOpen.Visible)
assert(source:find('figma.pendingOpen, figma.pendingPanel = open, panel\n    figma.layoutEntryAuxiliary()',1,true))
assert(source:find('figma.deleteOpen=open\n    figma.layoutEntryAuxiliary()',1,true))
print('Compact customer and entry controls: actual layout function, resize and PC doubles passed')

-- Exercise existing cancel, selection and deletion UI tests on the new client.
local ui=fs.readFile('tests/CurioPendingUi.test.luau')
local function replaceOnce(old,new)
 local at=assert(ui:find(old,1,true)) ui=ui:sub(1,at-1)..new..ui:sub(at+#old)
end
replaceOnce('src/client/CurioInstanceClient.client.luau','src/server/sprint6/versioned/VersionedLegacy.client.luau')
replaceOnce('local figma, selection = {pendingRecords=records}, {SelectedObject=nil}',
 'local figma, selection = {pendingRecords=records,confirmedPending={one={general=350,collector=500}},priceView=require("../src/server/sprint6/versioned/PriceView"),layoutEntryAuxiliary=function() end}, {SelectedObject=nil}')
luau.load(ui,{environment={require=function(name) return require(name) end}})()
