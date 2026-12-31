-- Actual sizing functions with conservative font metric doubles.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('review/sprint6-cup-notice-focus/Cup.client.luau')
assert(luau.load(source),'compact candidate must compile')
local metrics={fail=false,lastWidth=nil}
function metrics:GetTextSize(text,size,_,area)
 if self.fail then error('measurement unavailable') end
 self.lastWidth=area.X
 local lines=math.max(1,math.ceil((utf8.len(text) or #text)*size/area.X))
 return {Y=lines*20}
end
local udim={new=function(xs,xo,ys,yo) return {X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end}
local env={TextService=metrics,UDim2=udim,Vector2={new=function(x,y) return {X=x,Y=y} end}}
local a=assert(source:find('local function fitButton',1,true))
local b=assert(source:find('local textButtons=',a,true))
local fit=luau.load(source:sub(a,b-1)..'\nreturn fitButton',{environment=env})()
for _,width in {176,187,243,1152} do
 for _,text in {'선택한 보류품 수집가 판매','확인된 희망 가격 제안',string.rep('긴',80)} do
  local x={Text=text,TextSize=16,Font='gotham',Size=udim.new(1,-16,0,44)}
  fit(x,{AbsoluteSize={X=width}},44)
  assert(x.Size.X.Offset==-16 and x.Size.Y.Offset>=44)
  assert(metrics.lastWidth==width-28)
  local required=math.max(1,math.ceil(utf8.len(text)*16/(width-28)))*20
  assert(x.Size.Y.Offset>=required+12)
 end
end
metrics.fail=true
local fallback={Text=string.rep('긴',40),TextSize=16,Font='gotham',Size=udim.new(1,-16,0,44)}
fit(fallback,{AbsoluteSize={X=176}},44) assert(fallback.Size.Y.Offset>44)
metrics.fail=false
local x={Text='선택',TextSize=16,Font='gotham',Size=udim.new(1,-16,0,48)}
fit(x,{AbsoluteSize={X=176}},48) assert(x.Size.Y.Offset>=48)

local rowStart=assert(source:find('local function fitExhibitionRow',1,true))
local rowEnd=assert(source:find('exhibitionList:GetPropertyChangedSignal',rowStart,true))
local list={AbsoluteSize={X=227}}
env.exhibitionList=list
local fitRow=luau.load(source:sub(rowStart,rowEnd-1)..'\nreturn fitExhibitionRow',{environment=env})()
local function row(text)
 local title={Text=text,TextSize=16,Font='gotham'}
 return {Size=udim.new(1,-16,0,56),FindFirstChild=function(_,name) assert(name=='ExhibitionLabel');return title end}
end
local one,two=row('내 전시 · 찻잔 #1'),row('내 전시 · 찻잔 #2')
fitRow(one) fitRow(two)
assert(one.Size.Y.Offset==56 and two.Size.Y.Offset==56)
assert(44+4+32+4+one.Size.Y.Offset+4+two.Size.Y.Offset<=224,'view control, status and two short rows should fit the measured panel')
local long=row(string.rep('긴',100)) fitRow(long) assert(long.Size.Y.Offset>56)
print('Compact text and exhibition sizing uses measured width, padding, wrap and minimum targets')
