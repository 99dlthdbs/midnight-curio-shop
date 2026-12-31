local fs,luau=require('@lune/fs'),require('@lune/luau')
local phone=luau.load(fs.readFile('review/sprint6-phone-server/generated/PriceRulesFactory.luau'))()({base=350,mark=20,repair=-20,general=350,collector=500})
local old=luau.load(fs.readFile('review/sprint6-cup-server/generated/PriceRulesFactory.luau'))()({base=350,mark=20,repair=-20,general=350,collector=500})
for _,item in {'musicBox','pocketWatch','paperLantern','teaCup'} do
 local a,b=old.newState(false),phone.newState(false)
 a.itemId=item b.itemId=item
 assert(old.itemObject(a)==phone.itemObject(b))
 for _,action in {'negotiate','offer'} do
  local value=action=='offer' and 350 or nil
  local ok1,msg1=old.apply(a,action,value) local ok2,msg2=phone.apply(b,action,value)
  assert(ok1==ok2 and msg1==msg2)
 end
 local ok1,msg1=old.apply(a,'observe') local ok2,msg2=phone.apply(b,'observe')
 assert(ok1==ok2 and msg1==msg2)
end
local s=phone.newState(false) s.itemId='deskPhone'
assert(phone.itemObject(s)=='탁상전화를')
assert(phone.apply(s,'negotiate')) assert(phone.apply(s,'offer',350))
local ok,msg=phone.apply(s,'store') assert(not ok and msg:find('탁상전화를 관찰',1,true))
ok,msg=phone.apply(s,'observe') assert(ok and msg:find('벨 그림',1,true) and not msg:find('뚜껑',1,true))
print('Phone particles and night text are correct; four existing items remain unchanged')
