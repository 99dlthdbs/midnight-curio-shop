-- A projection of confirmed v19 fields only; absent legacy fields stay unknown.
local M={}
local function flag(value,yes,no,unknown)
 if value==true then return yes elseif value==false then return no end
 return unknown or "확인 안 됨"
end
local function selected(f,options)
 if f.choice==nil then return "선택 전" end
 if f.choice=="both" and f.b~=true then return "선택 확인 안 됨" end
 if f.item=="deskPhone" and f.choice=="disconnected" and f.a~=true then return "선택 확인 안 됨" end
 if f.item=="compass" and f.solved~=true then return "선택 확인 안 됨" end
 if f.item~="compass" and f.item~="deskPhone" and f.a~=true then return "선택 확인 안 됨" end
 return type(f.choice)=="string" and options[f.choice] or "선택 확인 안 됨"
end
local function disclosed(state,clue)
 local d=state.disclosed
 return type(d)=="table" and flag(d[clue],"공개","비공개") or "확인 안 됨"
end
function M.text(state)
 if type(state)~="table" or type(state.curioFollowup)~="table" then return "후속 부탁: 기록 확인 안 됨" end
 local f=state.curioFollowup
 if type(state.itemId)~="string" or f.item~=state.itemId or type(state.curioPriceRef)~="string" or state.curioPriceRef=="" or f.token~=state.curioPriceRef then return "후속 부탁: 기록 확인 안 됨" end
 for _,key in {"a","b","viewA","viewB","water","rotated","solved"} do if type(f[key])~="boolean" then return "후속 부탁: 기록 확인 안 됨" end end
 if (f.a==true and f.viewA~=true) or (f.b==true and f.viewB~=true) then return "후속 부탁: 기록 확인 안 됨" end
 local d=state.discovered
 local primary={musicBox="repair",pocketWatch="mark",paperLantern="mark",teaCup="repair",deskPhone="repair",compass="mark"}
 local secondary={pocketWatch="repair",paperLantern="repair",compass="mark"}
 if f.a and (type(d)~="table" or not primary[f.item] or d[primary[f.item]]~=true) then return "후속 부탁: 기록 확인 안 됨" end
 if f.b and (type(d)~="table" or not secondary[f.item] or d[secondary[f.item]]~=true) then return "후속 부탁: 기록 확인 안 됨" end
 if f.item=="musicBox" then
  return flag(f.a,"수선 자국 세 줄 확인","수선 자국 미확인","수선 자국 확인 안 됨").."\n선택: "..selected(f,{share="수선 공개",hold="수선 공개 보류"}).." · 현재 수선 "..disclosed(state,"repair")
 elseif f.item=="pocketWatch" then
  return flag(f.a,"별 표시 확인","별 표시 미확인","별 표시 확인 안 됨").." · "..flag(f.b,"수선 세 줄 확인","수선 미확인","수선 확인 안 됨").."\n선택: "..selected(f,{markOnly="별 표시만 공개",both="별 표시·수선 공개"}).." · 현재 표시 "..disclosed(state,"mark")..", 수선 "..disclosed(state,"repair")
 elseif f.item=="paperLantern" then
  return flag(f.a,"이음새 겹침 확인","이음새 미확인","이음새 확인 안 됨").." · "..flag(f.b,"불빛 고름 확인","불빛 미확인","불빛 확인 안 됨").."\n선택: "..selected(f,{seamOnly="이음새만 공개",both="이음새·불빛 공개"}).." · 현재 이음새 "..disclosed(state,"mark")..", 불빛 "..disclosed(state,"repair")
 elseif f.item=="teaCup" then
  local water= f.viewA==true and flag(f.water,"물 있음","물 없음") or (f.viewA==false and "확인 전" or "확인 안 됨")
  return flag(f.a,"누수: 이번 관찰에서 새지 않음","누수 미확인","누수 확인 안 됨").."\n선택: "..selected(f,{empty="검토 잔 비움",keep="검토 잔 유지"}).." · 검토 잔: "..water
 elseif f.item=="deskPhone" then
  local display=flag(f.a,"분리 뒤 벨 그림 켜짐 확인",f.choice=="connected" and "벨 그림 재확인 필요" or "벨 그림 미확인","벨 그림 확인 안 됨")
  local connection= f.water==true and f.viewA==true and "분리" or (f.choice=="connected" and f.water==false and "연결로 복원" or "확인 전")
  if type(f.water)~="boolean" or type(f.viewA)~="boolean" then connection="확인 안 됨" end
  return display.."\n선택: "..selected(f,{connected="검토 화면 연결로 복원",disconnected="검토 화면 분리 유지"}).." · 현재 검토 화면: "..connection
 elseif f.item=="compass" then
  local comparison
  if f.a==true and f.b==true then comparison="방향 다름 확인"
  elseif f.a==false and f.b==false then comparison="방향 비교 전" else comparison="방향 비교 확인 안 됨" end
  local rotated=f.solved==true and " · 돌린 바늘 ↑ 확인" or (f.rotated==true and " · 돌린 바늘 미확인" or "")
  return flag(f.viewA,"덮개 ↑ 확인","덮개 미확인","덮개 확인 안 됨").." · "..flag(f.viewB,"바늘 ← 확인","바늘 미확인","바늘 확인 안 됨").." · "..comparison..rotated.."\n선택: "..selected(f,{keep="돌린 도식 유지",reset="원래 도식으로 복원"})
 end
 return "후속 부탁: 기록 확인 안 됨"
end
return M
