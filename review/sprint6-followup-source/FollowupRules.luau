-- Inserted into both server-owned rules implementations by the generator.
local followupItems={musicBox=true,pocketWatch=true,paperLantern=true,teaCup=true,deskPhone=true,compass=true}
local function validFollowup(s)
 local f=s.curioFollowup
 if f==nil then return true end
 if type(f)~="table" or not followupItems[s.itemId] or f.item~=s.itemId or type(s.curioPriceRef)~="string" or f.token~=s.curioPriceRef or s.phase=="waiting" then return false end
 local allowed={item=true,token=true,open=true,a=true,b=true,viewA=true,viewB=true,water=true,rotated=true,solved=true,choice=true}
 for k in pairs(f) do if not allowed[k] then return false end end
 for _,k in {"a","b","viewA","viewB","water","rotated","solved"} do if type(f[k])~="boolean" then return false end end
 if f.open~=nil and f.open~="a" and f.open~="b" then return false end
 if f.a and not f.viewA then return false end
 if f.b and not f.viewB then return false end
 if f.choice~=nil and type(f.choice)~="string" then return false end
 local choices={musicBox={share=true,hold=true},pocketWatch={markOnly=true,both=true},paperLantern={seamOnly=true,both=true},teaCup={empty=true,keep=true},deskPhone={connected=true,disconnected=true},compass={keep=true,reset=true}}
 if f.choice and not choices[f.item][f.choice] then return false end
 if f.choice and f.item~="deskPhone" and not (f.item=="compass" and f.solved or f.item~="compass" and f.a) then return false end
 if f.choice=="both" and not f.b then return false end
 if f.item=="compass" and f.solved and not (f.a and f.b) then return false end
 return true
end
local function applyFollowup(s,v)
 local function fail(m) return false,m end
 if s.phase~="inspect" or type(v)~="table" or type(v.token)~="string" or v.token~=s.curioPriceRef or type(v.step)~="string" then return fail("사연을 확인할 수 없어요.") end
 for k in pairs(v) do if k~="token" and k~="step" then return fail("사연을 확인할 수 없어요.") end end
 local f=s.curioFollowup
 if v.step=="start" then
  if f~=nil or not followupItems[s.itemId] then return fail("이미 시작했거나 사연을 확인할 수 없어요.") end
  s.curioFollowup={item=s.itemId,token=v.token,a=false,b=false,viewA=false,viewB=false,water=false,rotated=false,solved=false}
  return true,"손님의 후속 부탁을 확인해 주세요."
 end
 if not validFollowup(s) or not f or f.token~=v.token then return fail("먼저 이 거래의 사연을 시작해 주세요.") end
 local step,item=v.step,s.itemId
 if item=="musicBox" or item=="pocketWatch" then
  if step=="viewRepair" then
   if item=="pocketWatch" and not f.a then return fail("먼저 시계의 표시를 확인해 주세요.") end
   if item=="musicBox" then f.viewA=true else f.viewB=true end
   return true,"수선 자국: │ │ │ 세로선"
  elseif step=="viewMark" and item=="pocketWatch" then f.viewA=true return true,"시계 표시: ★ 별 모양"
  elseif step=="repair1" or step=="repair2" or step=="repair3" then
   local viewed=item=="musicBox" and f.viewA or item=="pocketWatch" and f.viewB
   if not viewed then return fail("먼저 수선 부위를 살펴보세요.") end
   if (item=="musicBox" and f.a) or (item=="pocketWatch" and f.b) then return fail("이미 확인한 부위예요.") end
   if step~="repair3" then return fail("다시 살펴보고 골라 보세요.") end
   if item=="musicBox" then f.a=true else f.b=true end
   s.discovered.repair=true return true,"수선 자국 세 줄을 확인했어요."
  elseif (step=="markStar" or step=="markCircle") and item=="pocketWatch" then
   if not f.viewA or f.a then return fail("먼저 표시를 살펴보세요.") end
   if step~="markStar" then return fail("다시 살펴보고 골라 보세요.") end
   f.a=true s.discovered.mark=true return true,"별 표시를 확인했어요."
  elseif item=="musicBox" and (step=="share" or step=="hold") then
   if not f.a then return fail("먼저 수선 자국을 확인하세요.") end
   f.choice=step s.disclosed.repair=step=="share"
   return true,step=="share" and "세 줄 수선을 알려요. 손님은 수리 기록에 적을 수 있겠다고 말해요." or "지금은 알리지 않아요. 손님은 기록을 비워 두기로 해요."
  elseif item=="pocketWatch" and (step=="markOnly" or step=="both") then
   if not f.a or (step=="both" and not f.b) then return fail("먼저 필요한 부위를 확인하세요.") end
   f.choice=step s.disclosed.mark=true s.disclosed.repair=step=="both"
   return true,step=="both" and "별 표시와 세 줄 수선을 알려요." or "별 표시만 알려요."
  end
 elseif item=="paperLantern" then
  if step=="seam" or step=="shade" then f.open=step=="seam" and "a" or "b" if f.open=="a" then f.viewA=true else f.viewB=true end return true,step=="seam" and "이음새가 겹쳐 보여요." or "불빛이 고르게 보여요." end
  if step=="seamRight" or step=="seamWrong" or step=="shadeRight" or step=="shadeWrong" then
   local seam=step=="seamRight" or step=="seamWrong" local part=seam and "a" or "b"
   if f.open~=part or (seam and f.a) or (not seam and f.b) then return fail("먼저 해당 부위를 선택하세요.") end
   if step=="seamWrong" or step=="shadeWrong" then return fail("다시 살펴보세요.") end
   if seam then f.a=true s.discovered.mark=true else f.b=true s.discovered.repair=true end f.open=nil
   return true,seam and "이음새가 겹쳐 있어요. 이음새 부탁을 확인했어요." or (f.a and "빛이 고르게 나와요." or "빛이 고르게 나와요. 이음새 확인이 남았어요.")
  end
  if step=="seamOnly" or step=="both" then if not f.a or (step=="both" and not f.b) then return fail("필요한 부위를 먼저 확인하세요.") end f.choice=step s.disclosed.mark=true s.disclosed.repair=step=="both" return true,step=="both" and "검토 카드: 이음새 겹침, 불빛 고름을 공개해요." or "검토 카드: 이음새 겹침만 공개해요." end
 elseif item=="teaCup" then
  if step=="pour" then f.water=true f.viewA=true return true,"물을 부은 직후와 잠시 뒤 모두 수위는 절반이고 받침은 말라 있어요." end
  if step=="wrong" or step=="right" then if not f.water then return fail("먼저 물을 부어 주세요.") end if step=="wrong" then return fail("수위와 받침을 다시 비교하세요.") end f.a=true s.cupWater=true s.discovered.repair=true return true,"이번 관찰에서 새지 않았어요. 음용 안전은 알 수 없어요." end
  if step=="empty" or step=="keep" then if not f.a or (step=="keep" and not f.water) then return fail("먼저 물이 새는지 확인하세요.") end f.choice=step if step=="empty" then f.water=false end return true,step=="empty" and "검토 상태에서 잔을 비웠어요." or "검토 상태에서 물을 유지해요." end
 elseif item=="deskPhone" then
  if step=="unplug" then f.water=true f.viewA=true return true,"전원을 끊은 뒤 벨 그림 표시가 다시 켜졌어요." end
  if step=="wrong" or step=="right" then if not f.water then return fail("먼저 전원을 분리해 주세요.") end if step=="wrong" then return fail("벨 그림 표시를 다시 살펴보세요.") end f.a=true s.phoneDisconnected=true s.discovered.repair=true return true,"표시가 다시 켜졌어요. 소리와 발신자는 확인하지 못했어요." end
  if step=="connected" or step=="disconnected" then if not f.a then return fail("먼저 분리 뒤 표시를 확인하세요.") end f.choice=step if step=="connected" then f.water=false f.a=false f.viewA=false end return true,step=="connected" and "검토 화면을 연결 상태로 되돌려 다시 관찰해야 해요." or "검토 화면의 분리 상태를 유지해요." end
 elseif item=="compass" then
  if step=="open" then f.water=true return true,"덮개와 바늘을 각각 살펴보세요." end
  if step=="lid" or step=="needle" then if not f.water then return fail("먼저 덮개를 열어 주세요.") end if step=="lid" then f.viewA=true else f.viewB=true end return true,step=="lid" and "덮개: ↑ 위쪽" or "바늘: ← 왼쪽" end
  if step=="wrong" or step=="right" then if not f.viewA or not f.viewB then return fail("두 방향을 각각 살펴보세요.") end if step=="wrong" then return fail("두 방향을 다시 비교하세요.") end f.a=true f.b=true s.compassOpen=true s.compassLid=true s.compassNeedle=true s.discovered.mark=true return true,"두 방향이 달라요. 실제 길은 알 수 없어요." end
  if step=="turn" then if not f.a then return fail("먼저 두 방향을 비교하세요.") end f.rotated=true f.solved=false f.choice=nil return true,"문자 도식만 오른쪽으로 돌림: 덮개 →, 바늘 ↑." end
  if step=="turnWrong" or step=="turnRight" then if not f.rotated then return fail("먼저 도식을 돌려 보세요.") end if step=="turnWrong" then return fail("돌린 바늘을 다시 보세요.") end f.solved=true return true,"돌린 도식의 바늘은 위쪽이에요. 실제 길은 알 수 없어요." end
  if step=="keep" or step=="reset" then if not f.solved or (step=="keep" and not f.rotated) then return fail("먼저 돌린 도식을 확인하세요.") end f.choice=step if step=="reset" then f.rotated=false end return true,step=="reset" and "원래 도식: 덮개 ↑, 바늘 ←." or "돌린 도식: 덮개 →, 바늘 ↑." end
 end
 return fail("이 사연에서 할 수 없는 행동이에요.")
end
