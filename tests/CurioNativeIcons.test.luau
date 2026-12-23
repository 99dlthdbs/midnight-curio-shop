-- Native icon geometry and semantics use GUI doubles, not a Studio render.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local source = fs.readFile('src/client/CurioClient.client.luau')
local first = assert(source:find('figma.drawIcon = function', 1, true))
local last = assert(source:find('\nlocal function compactVisual(', first, true))
local created = {}
local env = {
 figma = {}, palette = {wood = 'wood', teal = 'teal', cream = 'cream', gold = 'gold'},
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
   local bound = kind == 'price' and 22 or 18
   assert(node.Position.x>=0 and node.Position.y>=0 and node.Position.x+node.Size.x<=bound and node.Position.y+node.Size.y<=bound,kind..' must stay inside its icon slot')
   assert(not node.Name:find('Diamond',1,true) and not node.Name:find('Stitch',1,true),'icons must not encode an answer')
  end
 end
 if kind == 'missing' then assert(created[2].Name == 'EmptyRing' and created[3].Name == 'RingCenter') end
 if kind == 'found' then assert(created[2].Name == 'CheckShort' and created[3].Name == 'CheckLong') end
 if kind == 'price' then assert(holder.Size.x == 22 and created[2].Name == 'CoinRim' and created[3].Name == 'CoinFace' and created[4].Name == 'CoinMoon' and created[5].Name == 'CoinMoonCut', 'price uses the game moon emblem rather than a real currency symbol') end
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
   {'RepairTool','자국 공개 취소','자국\n취소','취소'}} do
  local button={Name=entry[1],Text=entry[2],ZIndex=4,SetAttribute=function() end}
  compact(button,entry[3],false)
  assert(face.Text==entry[4] and button.Text==entry[2], 'icons retain the full action name and only necessary state text')
 end
end
print('CurioNativeIcons: distinct noninteractive native shapes and answer-neutral geometry passed with doubles')
