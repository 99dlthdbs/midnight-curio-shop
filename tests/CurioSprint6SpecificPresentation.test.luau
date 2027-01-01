-- Project server-owned followup states, including choice changes and malformed history.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local P=require('../review/sprint6-specific-product/SyncPresentation')
local Rules=luau.load(fs.readFile('review/sprint6-followup-server/generated/PriceRulesFactory.luau'))()({base=350,mark=20,repair=-20,general=350,collector=500})
local function contains(s,part) assert(s:find(part,1,true),s..' missing '..part) end
local function make(item)
 local s=Rules.newState(false) s.itemId=item s.curioPriceRef='same-trade'
 local function step(a) local ok,msg=Rules.apply(s,'followup',{token='same-trade',step=a}); assert(ok,a..':'..tostring(msg)); assert(Rules.validState(s)) end
 step('start') return s,step
end
assert(P.text(nil)=='후속 부탁: 기록 확인 안 됨')
assert(P.text({itemId='musicBox'})=='후속 부탁: 기록 확인 안 됨')
do
 local s,step=make('musicBox') contains(P.text(s),'수선 자국 미확인')
 s.discovered.repair=true contains(P.text(s),'수선 자국 미확인')
 step('viewRepair') step('repair3') step('share') local t=P.text(s)
 contains(t,'수선 자국 세 줄 확인') contains(t,'선택: 수선 공개') contains(t,'현재 수선 공개')
 assert(Rules.apply(s,'disclose','repair')) t=P.text(s) contains(t,'선택: 수선 공개') contains(t,'현재 수선 비공개')
 step('hold') contains(P.text(s),'선택: 수선 공개 보류')
end
do
 local s,step=make('pocketWatch') step('viewMark') step('markStar') step('markOnly')
 local t=P.text(s) contains(t,'별 표시 확인') contains(t,'수선 미확인') contains(t,'별 표시만 공개')
 step('viewRepair') step('repair3') step('both') t=P.text(s)
 contains(t,'별 표시 확인') contains(t,'수선 세 줄 확인') contains(t,'별 표시·수선 공개')
end
do
 local s,step=make('paperLantern') step('shade') step('shadeRight') local t=P.text(s)
 contains(t,'불빛 고름 확인') contains(t,'이음새 미확인') assert(not t:find('이음새 겹침 확인',1,true))
 step('seam') step('seamRight') step('both') t=P.text(s)
 contains(t,'이음새 겹침 확인') contains(t,'불빛 고름 확인') contains(t,'검토 카드에 이음새·불빛')
 step('seamOnly') contains(P.text(s),'검토 카드에 이음새만')
end
do
 local s,step=make('teaCup') contains(P.text(s),'누수 미확인') contains(P.text(s),'검토 잔: 확인 전')
 step('pour') step('right') step('empty') local t=P.text(s)
 contains(t,'이번 관찰에서 새지 않음') contains(t,'선택: 검토 잔 비움') contains(t,'검토 잔: 물 없음')
 step('pour') t=P.text(s) contains(t,'선택: 검토 잔 비움') contains(t,'검토 잔: 물 있음')
 step('keep') contains(P.text(s),'선택: 검토 잔 유지')
end
do
 local s,step=make('deskPhone') step('unplug') step('right') step('disconnected') local t=P.text(s)
 contains(t,'분리 뒤 벨 그림 켜짐 확인') contains(t,'검토 화면 분리 유지') contains(t,'현재 검토 화면: 분리')
 step('connected') t=P.text(s) contains(t,'벨 그림 재확인 필요') contains(t,'연결로 복원')
 step('unplug') t=P.text(s) contains(t,'선택: 검토 화면 연결로 복원') contains(t,'현재 검토 화면: 분리')
end
do
 local s,step=make('compass') step('open') step('lid') local t=P.text(s)
 contains(t,'덮개 ↑ 확인') contains(t,'바늘 미확인') assert(not t:find('바늘 ← 확인',1,true))
 step('needle') step('right') step('turn') t=P.text(s) contains(t,'방향 다름 확인') contains(t,'돌린 바늘 미확인')
 step('turnRight') step('keep') t=P.text(s) contains(t,'돌린 바늘 ↑ 확인') contains(t,'돌린 도식 유지')
 step('reset') contains(P.text(s),'원래 도식으로 복원')
end
do
 local s=make('paperLantern') s.future={nested={keep='unknown'}}
 s.curioFollowup.token='other' assert(P.text(s)=='후속 부탁: 기록 확인 안 됨')
 s.curioFollowup.token='same-trade' s.curioFollowup.a=nil assert(P.text(s)=='후속 부탁: 기록 확인 안 됨')
 s.curioFollowup.a=true s.curioFollowup.viewA=false assert(P.text(s)=='후속 부탁: 기록 확인 안 됨')
 s.curioFollowup.viewA=true assert(P.text(s)=='후속 부탁: 기록 확인 안 됨')
 assert(s.future.nested.keep=='unknown')
end
do
 local s,step=make('musicBox') step('viewRepair') step('repair3')
 s.curioFollowup.choice='unknown-choice' contains(P.text(s),'선택 확인 안 됨')
 s.discovered=nil assert(P.text(s)=='후속 부탁: 기록 확인 안 됨')
end
print('Six story summaries show confirmed clues, choices and current state without inventing legacy facts')
