local M={}
function M.text(state)
 local f=type(state)=="table" and state.curioFollowup
 if type(f)~="table" then return "후속 부탁: 시작 전" end
 local choice={share="수선 공개",hold="수선 공개 보류",markOnly="표시만 공개",both="두 단서 선택",seamOnly="이음새만 선택",empty="검토 잔 비움",keep=f.item=="teaCup" and "검토 잔에 물 유지" or "돌린 도식 유지",connected="검토 화면 연결 · 재관찰 필요",disconnected="검토 화면 분리 유지",reset="도식 복원"}
 local first=f.a and "첫 조건 확인" or "첫 조건 미확인"
 local second=(f.item=="pocketWatch" or f.item=="paperLantern" or f.item=="compass") and (f.b and " · 둘째 조건 확인" or " · 둘째 조건 미확인") or ""
 if f.item=="compass" and f.rotated then second..=f.solved and " · 회전 확인" or " · 회전 미확인" end
 return "후속 부탁: "..first..second..(f.choice and (" · "..(choice[f.choice] or "선택 확인 불가")) or " · 선택 전")
end
return M
