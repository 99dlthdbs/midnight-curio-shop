-- Execute the instance client's actual row reflow with text measurement doubles.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('src/client/CurioInstanceClient.client.luau')
local first=assert(source:find('    local function reflowExhibition()',1,true))
local last=assert(source:find('    reflowExhibition()',first,true))
local function dim(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo,X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end
local rows={}
for _,text in {'Player1: 오르골 #1 · 새 기록 2개','Player2: 회중시계 #1 · 새 기록 2개',string.rep('긴이름',20)..': 오르골 · 이전 수량 미상'} do
 local label={Text=text,TextSize=15,Font='font'} local view={}
 local row={label=label,view=view,IsA=function(_,k) return k=='Frame' end,FindFirstChild=function(self,name) return name=='ItemView' and self.view or self.label end}
 table.insert(rows,row)
end
local panel={Visible=true} local viewport={AbsoluteSize={X=677,Y=338},AbsolutePosition={X=0,Y=0}}
local purse={AbsolutePosition={X=0,Y=70},AbsoluteSize={X=400,Y=42}}
local stage={Visible=true} local help={Visible=false} local open={} local split=false
local list={GetChildren=function() return rows end}
local status={}
local env={panel=panel,viewportMeasure=viewport,purse=purse,stage=stage,help=help,open=open,list=list,status=status,figma={mode=false},state={phase='closed'},intro={Position=dim(0,14,0,70),Size=dim(0,254,0,46)},
 applyStageSplit=function(value) split=value end,Vector2={new=function(x,y) return {X=x,Y=y} end},
 UDim2={new=dim,fromOffset=function(x,y) return dim(0,x,0,y) end},
 TextService={GetTextSize=function(_,text,size,font,bounds)
   local lines=0 for line in (text..'\n'):gmatch('(.-)\n') do lines+=math.max(1,math.ceil(utf8.len(line)*size/bounds.X)) end
   return {Y=lines*20}
 end}}
local reflow=luau.load(source:sub(first,last-1)..'\nreturn reflowExhibition',{environment=env})()
for _,case in {{565,338},{677,338},{1280,720}} do
 viewport.AbsoluteSize={X=case[1],Y=case[2]} reflow()
 local total=0
 for _,row in rows do
  local left=row.label.Position.xo local expectedWidth=panel.Size.xo-16-5-left-6
  assert(row.label.Size.xo == -left-6)
  local measured=env.TextService:GetTextSize(row.label.Text,15,'font',{X=expectedWidth})
  assert(row.Size.yo >= measured.Y+8,'wrapped text must fit its own row')
  assert(row.view.Size.yo <= row.Size.yo,'view must not overlap the next row')
  total+=row.Size.yo+4
 end
 assert(list.CanvasSize.yo==total,'scroll extent must include all variable-height rows')
 assert((case[1] <= 800)==split,'trade pane reservation changed')
 assert(rows[3].Size.yo>rows[1].Size.yo,'long names must expand, not be clipped')
end
-- Waiting at 565: the observed three-line first row must fit without
-- scrolling, while later and unusually long rows remain scrollable.
stage.Visible=false viewport.AbsoluteSize={X=565,Y=338}
rows[1].label.Text='내 전시:\n회중시계 #1 ·\n새 기록 2개'
reflow()
assert(panel.Position.yo==124 and panel.Size.yo==192)
assert(rows[1].Size.yo <= panel.Size.yo-88,'first row must fit the visible list viewport')
assert(list.CanvasSize.yo > panel.Size.yo-88,'additional rows must remain scrollable')
assert(rows[3].Size.yo > panel.Size.yo-88,'long text remains accessible by scrolling')
assert(panel.Position.yo + panel.Size.yo <= viewport.AbsoluteSize.Y-8)
-- PR75 Studio measured 565x280 after a 58px top inset, not 565x338.
-- Use the observed 68px text bounds for both known item rows.
viewport.AbsoluteSize={X=565,Y=280}
for _,item in {'회중시계','오르골'} do
 rows[1].label.Text='내 전시:\n'..item..' #1 ·\n새 기록 2개'
 local measure=env.TextService.GetTextSize
 env.TextService.GetTextSize=function(self,text,...) if text==rows[1].label.Text then return {Y=68} end return measure(self,text,...) end
 reflow()
 env.TextService.GetTextSize=measure
 assert(panel.Position.yo==116 and panel.Size.yo==156)
 assert(list.Position.yo==72 and list.Size.yo==-80)
 assert(status.Position.yo==52 and status.Size.yo==16)
 assert(rows[1].Size.yo==76 and rows[1].Size.yo<=panel.Size.yo+list.Size.yo)
 assert(list.CanvasSize.yo>panel.Size.yo+list.Size.yo,'long rows remain in scroll extent')
 assert(8+44<=status.Position.yo and status.Position.yo+status.Size.yo<=list.Position.yo)
end
-- A viewport-height change restores the normal header and trade split.
viewport.AbsoluteSize={X=565,Y=338} reflow()
assert(status.Position.yo==56 and list.Position.yo==80)
stage.Visible=true viewport.AbsoluteSize={X=565,Y=280} reflow()
assert(status.Position.yo==56 and list.Position.yo==80 and split)
stage.Visible=false
viewport.AbsoluteSize={X=677,Y=338} reflow()
assert(panel.Size.yo==160,'677 waiting panel height must not change')
viewport.AbsoluteSize={X=1280,Y=720} reflow()
assert(panel.Size.yo==220,'wide waiting panel height must not change')
print('Instance exhibition rows: text sizes, long names, scroll extent and trade split passed with doubles')
