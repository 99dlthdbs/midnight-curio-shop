local fs,luau=require('@lune/fs'),require('@lune/luau')
for _,name in {'Cup','Lantern','Phone','Compass','Legacy','Followup'} do
 assert(luau.load(fs.readFile('review/sprint6-independent-server/'..name..'.client.luau')),name..' must compile')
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
local source=fs.readFile('review/sprint6-independent-server/Legacy.client.luau')
assert(source:find('figma.storyId=',1,true) and source:find('발급 사연: 후속 부탁',1,true))
assert(source:find('figma.storyId==((state and state.itemId or "")..":followup")',1,true))
print('Independent clients compile, reject conflicting story identity and preserve unknown legacy state')
