local fs,luau=require('@lune/fs'),require('@lune/luau')
for _,name in {'Cup','Lantern','Phone','Compass','Legacy','Followup'} do
 local text=fs.readFile('review/sprint6-independent-server/'..name..'.client.luau')
 assert(luau.load(text),name..' must compile')
 for _,unsupported in {'수리 목록','수리 기록','두 시계를 구별','손님이 내용을 적는 모습','검토 카드'} do
  assert(not text:find(unsupported,1,true),name..' must not claim '..unsupported)
 end
end
local State=require('../review/sprint6-independent-server/SyncState')
local s=State.new()
local function snap(version,id,token)
 return {ok=true,state={version=version,itemId='compass',curioPriceRef='token'},storyToken='token',story=id and {id=id,item='compass',token=token or 'token',finished=false} or nil}
end
local id=s.begin('get') assert(s.finish(id,true,snap(1,'compass:followup'))=='changed')
id=s.begin('get') assert(s.finish(id,true,snap(1,'compass:first'))=='unknown' and s.unknown())
id=s.begin('get') assert(s.finish(id,true,snap(1,'compass:followup'))=='changed' and not s.unknown())
id=s.begin('get') assert(s.finish(id,true,snap(2,'compass:followup','other'))=='unknown' and s.unknown())
local old=State.new() id=old.begin('get') assert(old.finish(id,true,snap(1,nil))=='changed')
local Presentation=require('../review/sprint6-independent-server/SyncPresentation')
local lantern={itemId='paperLantern',curioPriceRef='t',discovered={mark=true,repair=true},disclosed={mark=true,repair=false},curioFollowup={item='paperLantern',token='t',a=true,b=true,viewA=true,viewB=true,water=false,rotated=false,solved=false,choice='both'}}
local text=Presentation.text(lantern)
assert(text:find('선택: 이음새·불빛 공개',1,true) and text:find('현재 이음새 공개, 불빛 비공개',1,true) and not text:find('카드',1,true))
lantern.curioPriceRef='other' assert(Presentation.text(lantern):find('기록 확인 안 됨',1,true))
local source=fs.readFile('review/sprint6-independent-server/Legacy.client.luau')
assert(source:find('figma.storyId=',1,true) and source:find('발급 사연: 후속 부탁',1,true))
assert(source:find('figma.storyId==((state and state.itemId or "")..":followup")',1,true))
print('Independent clients compile, reject conflicting story identity and preserve unknown legacy state')
