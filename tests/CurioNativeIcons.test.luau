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
for _, kind in {'inspect','mark','repair','price','story','back'} do
 table.clear(created)
 local holder = env.figma.drawIcon({ZIndex=5},kind)
 assert(holder.Name=='NativeIcon' and #created>=3,kind..' must have native parts')
 for _, node in created do
  assert(not node.Active and not node.Selectable,kind..' must not intercept input')
  if node ~= holder then
   assert(node.Position.x>=0 and node.Position.y>=0 and node.Position.x+node.Size.x<=18 and node.Position.y+node.Size.y<=18,kind..' must stay inside its icon slot')
   assert(not node.Name:find('Diamond',1,true) and not node.Name:find('Stitch',1,true),'icons must not encode an answer')
  end
 end
end
print('CurioNativeIcons: distinct noninteractive native shapes and answer-neutral geometry passed with doubles')
