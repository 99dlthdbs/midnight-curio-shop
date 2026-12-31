-- Re-run the actual six-story cross-server recovery test with the new projection.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local code=fs.readFile('tests/CurioSprint6FollowupServer.test.luau')
local function once(old,new)
 local i=assert(code:find(old,1,true),old) assert(not code:find(old,i+#old,true),'ambiguous anchor')
 code=code:sub(1,i-1)..new..code:sub(i+#old)
end
once('local cases={',[[local Presentation=require('../review/sprint6-specific-product/SyncPresentation')
local expected={musicBox='수선 공개 보류',pocketWatch='별 표시·수선 공개',paperLantern='검토 카드에 이음새·불빛',teaCup='검토 잔 비움',deskPhone='검토 화면 연결로 복원',compass='원래 도식으로 복원'}
assert(Presentation.text({itemId='musicBox'})=='후속 부탁: 기록 확인 안 됨')
local cases={]])
local anchor="second.leave(p) p=first.join(id) r=first.call(p,'get') assert(r.ok and r.state.curioFollowup.choice==cases[item].second and r.state.future.keep=='opaque')"
once(anchor,anchor.."\n  local visible=Presentation.text(r.state) assert(visible:find(expected[item],1,true),item..':'..visible)")
luau.load(code,{environment={require=function(n) return require(n) end}})()
print('All six summaries survive confirmed active/recovery reconnects and preserve unknown data')
