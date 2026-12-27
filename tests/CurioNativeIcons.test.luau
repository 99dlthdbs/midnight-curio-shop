-- Native icon geometry and semantics use GUI doubles, not a Studio render.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local source = fs.readFile('src/client/CurioClient.client.luau')
local first = assert(source:find('figma.drawIcon = function', 1, true))
local last = assert(source:find('\nlocal function compactVisual(', first, true))
local created = {}
local env = {
 figma = {}, palette = {ink = 'ink', wood = 'wood', teal = 'teal', cream = 'cream', gold = 'gold'},
 UDim2 = {fromOffset = function(x,y) return {x=x,y=y} end, new = function(xs,x,ys,y) return {xs=xs,x=x,ys=ys,y=y} end},
 Instance = {new = function(class) assert(class == 'Frame') local node = {} table.insert(created,node) return node end},
 rounded = function() end,
}
luau.load(source:sub(first,last-1), {environment=env})()
for _, kind in {'inspect','mark','repair','price','story','back','missing','found','close'} do
 table.clear(created)
 local holder = env.figma.drawIcon({ZIndex=5},kind)
 assert(holder.Name=='NativeIcon' and #created>=3,kind..' must have native parts')
 for _, node in created do
  assert(not node.Active and not node.Selectable,kind..' must not intercept input')
  if node ~= holder then
   local bound = kind == 'price' and 26 or 18
   assert(node.Position.x>=0 and node.Position.y>=0 and node.Position.x+node.Size.x<=bound and node.Position.y+node.Size.y<=bound,kind..' must stay inside its icon slot')
   assert(not node.Name:find('Diamond',1,true) and not node.Name:find('Stitch',1,true),'icons must not encode an answer')
  end
 end
 if kind == 'missing' then assert(created[2].Name == 'EmptyRing' and created[3].Name == 'RingCenter') end
 if kind == 'found' then assert(created[2].Name == 'CheckShort' and created[3].Name == 'CheckLong') end
 if kind == 'price' then
  assert(holder.Size.x == 26 and holder.Size.y == 26 and created[2].Name == 'CoinRim' and created[2].Size.x == created[2].Size.y,
   'price has one large circular silhouette')
  assert(created[3].Name == 'CoinFace' and created[2].BackgroundColor3 ~= created[3].BackgroundColor3 and #created == 5,
   'coin face contrasts with its rim without a small central emblem')
 end
 if kind == 'close' then assert(created[2].Name == 'CloseSlash' and created[3].Name == 'CloseBackslash', 'close has a distinct crossed shape') end
end
do
 local start = assert(source:find('local function compactVisual(', 1, true))
 local finish = assert(source:find('\nlocal function compactAnswer(', start, true))
 local face
 local ui = {fromScale = function(x,y) return {x=x,y=y} end, fromOffset = function(x,y) return {x=x,y=y} end,
  new = function(xs,x,ys,y) return {xs=xs,x=x,ys=ys,y=y} end}
 local e = {figma = {drawIcon = function() return {} end}, UDim2 = ui,
  Vector2 = {new = function(x,y) return {x=x,y=y} end}, palette = {cream=1,gold=2,wood=3},
  Enum = {TextYAlignment={Bottom='bottom'},ApplyStrokeMode={Border='border'}}, rounded=function() end,
  Instance={new=function(class) assert(class=='UIStroke') return {} end},
  textLabel=function(_,_,value) face={Text=value} return face end}
 local compact = luau.load(source:sub(start,finish-1)..'\nreturn compactVisual', {environment=e})()
 for _, entry in {{'InspectTool','물건 보기','물건\n보기',''}, {'MarkTool','표시 찾기','표시\n찾기',''},
   {'RepairTool','자국 찾기','자국\n찾기',''}, {'MarkTool','표시 알리기','표시\n공개','공개'},
   {'RepairTool','자국 공개 취소','자국\n취소','취소'}, {'FigmaPrice','가격 정하기','가격',''},
   {'Negotiate','가격 정하기 →','가격',''}} do
  local button={Name=entry[1],Text=entry[2],ZIndex=4,SetAttribute=function() end,GetAttribute=function() return nil end}
  compact(button,entry[3],false)
  assert(face.Text==entry[4] and button.Text==entry[2], 'icons retain the full action name and only necessary state text')
 end
 for _, entry in {{'MarkTool',20},{'RepairTool',-20}} do
  local button={Name=entry[1],Text='찾기',ZIndex=4,SetAttribute=function() end,
   GetAttribute=function(_, key) if key=='PriceEffect' then return entry[2] end end}
  compact(button,'찾기',false)
  assert(face.Text==string.format('%+d코인',entry[2]) and face.TextSize==10 and face.Size.x==40, 'the coin effect is visible before discovery')
 end
end
do
 local rules = require('../src/shared/CurioRules')
 local start = assert(source:find('local function button(name, text, callback, accent)', 1, true))
 local finish = assert(source:find('\nrestoredAction = function', start, true))
 for _, item in {'musicBox','pocketWatch'} do
  for _, found in {false,true} do
   for _, shared in {false,true} do
    if not shared or found then
     local state = rules.newState(false)
     state.itemId=item
     state.discovered.mark, state.discovered.repair = found, found
     state.disclosed.mark, state.disclosed.repair = shared, shared
     local e={state=state,Rules=rules,actions={},palette={gold=1,cream=2},UDim2={new=function(...) return {...} end},
      makeButton=function(_,name,text) local attrs={} return {Name=name,Text=text,
       SetAttribute=function(_,k,v) attrs[k]=v end,GetAttribute=function(_,k) return attrs[k] end} end,
      compactVisual=function(node) node.renderedEffect=node:GetAttribute('PriceEffect') end}
     local button=luau.load(source:sub(start,finish-1)..'\nreturn button',{environment=e})()
     for _, test in {{'MarkTool',20},{'RepairTool',-20}} do
      local n=button(test[1],'도구',function() end)
      assert(n.renderedEffect==test[2] and n.Text:find(string.format('%+d',test[2]),1,true),item..' price must be available in every discovery state')
      assert(n:GetAttribute('ToolHintText')=='도구','the spoken action name stays short')
     end
    end
   end
  end
 end
end
print('CurioNativeIcons: distinct noninteractive native shapes and answer-neutral geometry passed with doubles')
