local fs = require('@lune/fs')
local luau = require('@lune/luau')
local src = fs.readFile('src/client/CurioInstanceClient.client.luau')
local first = assert(src:find('function figma.customerContext', 1, true))
local last = assert(src:find('setInteractive = function()', first, true))
local env = {figma = {}}
luau.load(src:sub(first,last-1),{environment=env})()
local f=env.figma.customerContext
local byItem={musicBox={},pocketWatch={}}
for _,item in {'musicBox','pocketWatch'} do
 for day=1,3 do
  local s={phase='waiting',itemId=item,money=0,version=17}
  local p={status='active',day=day,customers=2,sales=2}
  local line=assert(f(s,p))
  assert(line:find('손님:',1,true) and line:find(item=='musicBox' and '오르골' or '시계',1,true))
  assert(not line:find('코인',1,true) and not line:find('팔',1,true))
  assert(s.money==0 and s.version==17 and p.sales==2)
  assert(f(s,p)==line, 'reconnect or later period with same confirmed input must match')
  byItem[item][day]=line
 end
 assert(byItem[item][1]~=byItem[item][2] and byItem[item][2]~=byItem[item][3])
end
assert(f({phase='waiting',itemId=nil},{status='active',day=1})==nil)
assert(f({phase='waiting',itemId='musicBox'},{status='legacy'})==nil)
assert(f({phase='inspect',itemId='musicBox'},{status='active',day=1})==nil)
assert(f({phase='waiting',itemId='musicBox'},{status='complete',day=3})==nil)
assert(f({phase='waiting',itemId='musicBox'},{status='active',day=4})==nil)
assert(src:find('pending and "처리하고 있어요.',1,true) and src:find('recovering and recoveryDetail',1,true))
assert(src:find('figma.customerContext(state, trial)',1,true))
print('Customer context: six present-tense greetings, safe fallbacks and no snapshot mutation passed')
