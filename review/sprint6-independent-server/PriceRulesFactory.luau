return function(config)
local Rules = {}

function Rules.itemId(state)
	return state.itemId or "musicBox"
end

function Rules.itemName(state)
	return Rules.itemId(state) == "compass" and "나침반" or Rules.itemId(state) == "deskPhone" and "탁상전화" or Rules.itemId(state) == "teaCup" and "찻잔" or Rules.itemId(state) == "paperLantern" and "종이 등" or (Rules.itemId(state) == "pocketWatch" and "오래된 회중시계" or "오르골")
end

function Rules.itemObject(state)
	return Rules.itemName(state) .. ((Rules.itemId(state) == "pocketWatch" or Rules.itemId(state) == "deskPhone") and "를" or "을")
end

-- These values describe the publicly explained asking price, not acceptance thresholds.
function Rules.priceInfo(state)
	local base, mark, repair = config.base, config.mark, config.repair
	return {
		base = base, mark = mark, repair = repair,
		expected = base + (state.disclosed.mark and mark or 0) + (state.disclosed.repair and repair or 0),
	}
end

-- Only persisted, confirmed prices are suitable for a sale receipt.
function Rules.saleSummary(state)
	if state.phase ~= "closed" or (state.result ~= "general" and state.result ~= "collector") then return nil end
	local purchase = state.purchasePrice
	local sale = state.salePrice
	local lines = { "산 가격: " .. (purchase and (purchase .. "코인") or "확인 안 됨") }
	table.insert(lines, "판 가격: " .. (sale and (sale .. "코인") or "확인 안 됨"))
	if purchase and sale then
		local difference = sale - purchase
		table.insert(lines, difference > 0 and ("번 돈: " .. difference .. "코인")
			or difference < 0 and ("잃은 돈: " .. -difference .. "코인") or "차이: 0코인")
	else
		table.insert(lines, "차이: 확인 안 됨")
	end
	return table.concat(lines, "\n")
end

function Rules.newState(waiting)
	return {
		itemId = "musicBox", version = 0, phase = waiting and "waiting" or "inspect", money = 1000, day = 1,
		discovered = { mark = false, repair = false },
		disclosed = { mark = false, repair = false },
		offers = 0, counter = 0, owned = false, appraisalMistakes = 0,
		hiddenMark = false, hiddenRepair = false,
		observed = false, stable = false, result = "", displayed = 0,
	}
end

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
   local newly=step=="share" and not s.disclosed.repair
   f.choice=step s.disclosed.repair=step=="share"
   return true,step=="hold" and "수선 공개를 보류했어요." or newly and "수선을 공개했어요. 손님: 알려 줘서 고마워요." or "수선 공개를 유지해요."
  elseif item=="pocketWatch" and (step=="markOnly" or step=="both") then
   if not f.a or (step=="both" and not f.b) then return fail("먼저 필요한 부위를 확인하세요.") end
   local newly=not s.disclosed.mark or (step=="both" and not s.disclosed.repair)
   f.choice=step s.disclosed.mark=true s.disclosed.repair=step=="both"
   return true,newly and "선택한 관찰을 공개했어요. 손님: 알려 줘서 고마워요." or "선택한 공개 상태를 유지하거나 줄였어요."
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
  if step=="seamOnly" or step=="both" then
   if not f.a or (step=="both" and not f.b) then return fail("필요한 부위를 먼저 확인하세요.") end
   local newly=not s.disclosed.mark or (step=="both" and not s.disclosed.repair)
   f.choice=step s.disclosed.mark=true s.disclosed.repair=step=="both"
   return true,newly and "선택한 관찰을 공개했어요. 손님: 알려 줘서 고마워요." or "선택한 공개 상태를 유지하거나 줄였어요."
  end
 elseif item=="teaCup" then
  if step=="pour" then f.water=true f.viewA=true return true,"물을 부은 직후와 잠시 뒤 모두 수위는 절반이고 받침은 말라 있어요." end
  if step=="wrong" or step=="right" then if not f.water then return fail("먼저 물을 부어 주세요.") end if step=="wrong" then return fail("수위와 받침을 다시 비교하세요.") end f.a=true s.cupWater=true s.discovered.repair=true return true,"이번 관찰에서 새지 않았어요. 음용 안전은 알 수 없어요." end
  if step=="empty" or step=="keep" then if not f.a or (step=="keep" and not f.water) then return fail("먼저 물이 새는지 확인하세요.") end f.choice=step if step=="empty" then f.water=false end return true,step=="empty" and "검토 화면에서 물 없음으로 선택했어요." or "검토 화면에서 물 있음으로 선택했어요." end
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

function Rules.validState(s)
	local function integer(n, min, max)
		return type(n) == "number" and n == n and n % 1 == 0 and n >= min and n <= max
	end
	if type(s) ~= "table" then return false end
    if not validFollowup(s) then return false end
	if s.itemId ~= nil and s.itemId ~= "musicBox" and s.itemId ~= "pocketWatch" and s.itemId ~= "paperLantern" and s.itemId ~= "teaCup" and s.itemId ~= "deskPhone" and s.itemId ~= "compass" then return false end
	local phases = { waiting = true, inspect = true, negotiate = true, counter = true, night = true, sell = true, closed = true }
	if type(s.phase) ~= "string" or not phases[s.phase] or not integer(s.version, 0, 1000000000) or not integer(s.money, 0, 1000000000)
		or not integer(s.day, 1, 1000000000) or not integer(s.offers, 0, 3)
		or not integer(s.counter, 0, 1000000) then return false end
	if s.estimate ~= nil and not integer(s.estimate, 1, 1000000) then return false end
	if s.purchasePrice ~= nil and not integer(s.purchasePrice, 1, 1000000) then return false end
	if s.salePrice ~= nil and (not integer(s.salePrice, 1, 1000000)
		or s.phase ~= "closed" or (s.result ~= "general" and s.result ~= "collector")) then return false end
	if s.appraisalMistakes ~= nil and not integer(s.appraisalMistakes, 0, 1000000000) then return false end
	if s.displayed ~= nil and not integer(s.displayed, 0, 1000000000) then return false end
	if s.itemId == "compass" then
        if s.compassOpen ~= nil and type(s.compassOpen) ~= "boolean" then return false end
        if s.compassLid ~= nil and type(s.compassLid) ~= "boolean" then return false end
        if s.compassNeedle ~= nil and type(s.compassNeedle) ~= "boolean" then return false end
        if s.compassChoice ~= nil and s.compassChoice ~= "tell" and s.compassChoice ~= "together" then return false end
        if type(s.discovered) ~= "table" or s.discovered.repair then return false end
        if (s.compassLid or s.compassNeedle) and not s.compassOpen then return false end
        if s.discovered.mark and not (s.compassLid and s.compassNeedle) then return false end
        if s.compassChoice and not s.discovered.mark then return false end
        if s.phase == "waiting" and (s.compassOpen or s.compassLid or s.compassNeedle or s.compassChoice) then return false end
    elseif s.compassOpen ~= nil or s.compassLid ~= nil or s.compassNeedle ~= nil or s.compassChoice ~= nil then return false end
	if s.itemId == "deskPhone" then
        if s.phoneDisconnected ~= nil and type(s.phoneDisconnected) ~= "boolean" then return false end
        if s.phoneChoice ~= nil and s.phoneChoice ~= "record" and s.phoneChoice ~= "wait" then return false end
        if s.phase == "waiting" and (s.phoneDisconnected or s.phoneChoice) then return false end
        if type(s.discovered) ~= "table" then return false end
        if s.discovered.repair and s.phoneDisconnected ~= true then return false end
        if s.phoneChoice and not s.discovered.repair then return false end
    elseif s.phoneDisconnected ~= nil or s.phoneChoice ~= nil then
        return false
    end
	if s.itemId == "teaCup" and s.cupWater ~= nil and type(s.cupWater) ~= "boolean" then return false end
	if s.itemId == "teaCup" and s.phase == "waiting" and s.cupWater then return false end
	for _, key in { "owned", "hiddenMark", "hiddenRepair", "observed", "stable" } do
		if type(s[key]) ~= "boolean" then return false end
	end
	for _, key in { "discovered", "disclosed" } do
		if type(s[key]) ~= "table" or type(s[key].mark) ~= "boolean" or type(s[key].repair) ~= "boolean" then return false end
	end
	if (s.disclosed.mark and not s.discovered.mark) or (s.disclosed.repair and not s.discovered.repair) then return false end
	if s.itemId == "teaCup" and s.discovered.repair and s.cupWater ~= true then return false end
	if s.result ~= "" and s.result ~= "declined" and s.result ~= "general" and s.result ~= "collector" and s.result ~= "display" then return false end
	if (s.phase == "night" or s.phase == "sell") and not s.owned then return false end
	if s.phase == "closed" and s.result == "" then return false end
	if s.phase ~= "closed" and s.result ~= "" then return false end
	if s.phase == "closed" and ((s.result == "display") ~= s.owned) then return false end
	local expected = Rules.priceInfo(s).expected
	local counterPrice = math.floor(expected * 0.95 + 0.5)
	local beforePurchase = s.phase == "waiting" or s.phase == "inspect" or s.phase == "negotiate" or s.phase == "counter" or (s.phase == "closed" and s.result == "declined")
	if beforePurchase then
		if s.phase == "waiting" and (s.discovered.mark or s.discovered.repair or s.estimate ~= nil
			or (s.appraisalMistakes or 0) ~= 0) then return false end
		if s.owned or s.observed or s.stable or s.hiddenMark or s.hiddenRepair or s.purchasePrice ~= nil then return false end
		if (s.phase == "waiting" or s.phase == "inspect") and s.offers ~= 0 then return false end
		if s.phase == "negotiate" and s.offers >= 3 then return false end
		if s.phase == "counter" then
			if s.offers < 1 or s.counter ~= counterPrice then return false end
		elseif s.counter ~= 0 and not (s.phase == "closed" and s.result == "declined" and s.offers >= 1 and s.counter == counterPrice) then return false end
	else
		if s.offers < 1 or (s.counter ~= 0 and s.counter ~= counterPrice) then return false end
		if s.hiddenMark ~= (s.discovered.mark and not s.disclosed.mark)
			or s.hiddenRepair ~= (s.discovered.repair and not s.disclosed.repair) then return false end
		if s.purchasePrice ~= nil and (s.purchasePrice < expected * 0.95
			or (s.counter ~= 0 and s.purchasePrice ~= s.counter)) then return false end
		if s.phase == "night" then
			if s.stable then return false end
		elseif not s.observed or not s.stable then return false end
		if s.phase == "closed" and s.result == "display" and s.displayed ~= nil and s.displayed < 1 then return false end
	end
	return true
end

local function fail(message)
	return false, message
end

local function bought(state, price)
	if state.money < price then
		return fail("가진 돈이 부족해요.")
	end
	state.money -= price
	state.purchasePrice = price
	state.owned = true
	state.hiddenMark = state.discovered.mark and not state.disclosed.mark
	state.hiddenRepair = state.discovered.repair and not state.disclosed.repair
	state.phase = "night"
	return true, price .. "코인에 " .. Rules.itemObject(state) .. " 샀어요!"
end

function Rules.apply(state, action, value)
	if action == "start" and state.phase == "waiting" and value == nil then
		state.phase = "inspect"
		return true, "손님의 " .. Rules.itemObject(state) .. " 살펴보세요."
	elseif action == "next" and state.phase == "closed" then
		state.itemId = Rules.itemId(state) == "musicBox" and "pocketWatch" or "musicBox"
		state.phase, state.result = "waiting", ""
		state.discovered.mark, state.discovered.repair = false, false
		state.disclosed.mark, state.disclosed.repair = false, false
		state.offers, state.counter, state.appraisalMistakes = 0, 0, 0
		state.owned, state.hiddenMark, state.hiddenRepair = false, false, false
		state.observed, state.stable = false, false
		state.cupWater = nil
        state.phoneDisconnected, state.phoneChoice = nil, nil
        state.compassOpen, state.compassLid, state.compassNeedle, state.compassChoice = nil, nil, nil, nil
        state.curioFollowup = nil
		state.estimate, state.purchasePrice, state.salePrice = nil, nil, nil
		return true, "새 손님이 기다리고 있어요."
	elseif action == "followup" then
        return applyFollowup(state,value)
	elseif action == "compassOpen" and state.phase == "inspect" and Rules.itemId(state) == "compass" and value == nil then
        state.compassOpen = true
        return true, "덮개를 열었어요. 덮개와 바늘을 각각 살펴보세요."
    elseif action == "compassInspect" and state.phase == "inspect" and Rules.itemId(state) == "compass" then
        if not state.compassOpen or (value ~= "lid" and value ~= "needle") then return fail("먼저 덮개를 열고 살펴볼 곳을 골라 주세요.") end
        if value == "lid" then state.compassLid = true else state.compassNeedle = true end
        return true, value == "lid" and "덮개 화살표: ↑ 위쪽" or "바늘 끝: ← 왼쪽"
    elseif action == "compassChoice" and state.phase == "inspect" and Rules.itemId(state) == "compass" then
        if not state.discovered.mark or (value ~= "tell" and value ~= "together") then return fail("먼저 두 방향을 비교해 주세요.") end
        state.compassChoice = value
        return true, value == "tell" and "두 방향을 말할 선택을 했어요. 공개 여부는 별도로 정해 주세요." or "함께 다시 볼 선택을 했어요. 공개 여부는 별도로 정해 주세요."
    elseif action == "answer" and state.phase == "inspect" and Rules.itemId(state) == "compass" then
        if type(value) ~= "table" or value.clue ~= "mark" or (value.answer ~= "same" and value.answer ~= "different") then return fail("보기에서 골라 주세요.") end
        if not state.compassLid or not state.compassNeedle then return fail("두 방향을 각각 살펴보세요.") end
        if state.discovered.mark then return fail("이미 비교했어요.") end
        if value.answer == "same" then state.appraisalMistakes = (state.appraisalMistakes or 0) + 1; return true, "두 방향을 다시 비교해 보세요." end
        state.discovered.mark = true
        return true, "두 방향이 달라요. 어느 쪽이 길을 알려 주는지는 확인하지 못했어요."
	elseif action == "phoneDisconnect" and state.phase == "inspect" and Rules.itemId(state) == "deskPhone" and value == nil then
        state.phoneDisconnected = true
        return true, "전원을 끊은 뒤 벨 그림 표시가 다시 켜졌어요."
    elseif action == "phoneChoice" and state.phase == "inspect" and Rules.itemId(state) == "deskPhone" then
        if not state.discovered.repair or (value ~= "record" and value ~= "wait") then return fail("먼저 관찰을 확인하고 보기에서 골라 주세요.") end
        state.phoneChoice = value
        return true, value == "record" and "검토 화면에 예시 메시지 ‘도착하면 창가에 두어 주세요.’를 표시했어요. 실제 음성이나 기록은 확인하지 못했어요." or "검토 화면에서 예시 메시지를 표시하지 않기로 선택했어요."
    elseif action == "answer" and state.phase == "inspect" and Rules.itemId(state) == "deskPhone" then
        if type(value) ~= "table" or value.clue ~= "repair" or (value.answer ~= "rings" and value.answer ~= "silent") then return fail("보기에서 골라 주세요.") end
        if not state.phoneDisconnected then return fail("먼저 전원선을 뽑아 주세요.") end
        if state.discovered.repair then return fail("이미 확인한 관찰이에요.") end
        if value.answer == "silent" then state.appraisalMistakes = (state.appraisalMistakes or 0) + 1; return true, "표시를 다시 살펴보세요." end
        state.discovered.repair = true
        return true, "벨 그림 표시가 다시 켜졌어요. 소리와 발신자는 확인하지 못했어요."
	elseif action == "cupPour" and state.phase == "inspect" and Rules.itemId(state) == "teaCup" and value == nil then
        state.cupWater = true
        return true, "물은 절반 높이이며 받침은 말라 있어요."
    elseif action == "answer" and state.phase == "inspect" and Rules.itemId(state) == "teaCup" then
        if type(value) ~= "table" or (value.clue ~= "mark" and value.clue ~= "repair") then return fail("이 단서는 알 수 없어요.") end
        if state.discovered[value.clue] then return fail("이미 찾은 단서예요.") end
        if value.clue == "repair" and state.cupWater ~= true then return fail("먼저 물을 부어 주세요.") end
        local right = value.clue == "mark" and "crack" or "holds"
        local wrong = value.clue == "mark" and "noCrack" or "leaks"
        if value.answer ~= right and value.answer ~= wrong then return fail("보기에서 골라주세요.") end
        if value.answer == wrong then state.appraisalMistakes = (state.appraisalMistakes or 0) + 1; return true, "다시 살펴보세요." end
        state.discovered[value.clue] = true
        return true, value.clue == "mark" and "잔에 금이 보여요." or "물이 새지 않아요. 음용 안전은 알 수 없어요."
	elseif action == "answer" and state.phase == "inspect" and Rules.itemId(state) == "paperLantern" then
        if type(value)~="table" or (value.clue~="mark" and value.clue~="repair") then return fail("이 단서는 알 수 없어요.") end
        if state.discovered[value.clue] then return fail("이미 찾은 단서예요.") end
        local right=value.clue=="mark" and (value.answer=="overlap" or value.answer=="dot-diamond-dot") or value.clue=="repair" and (value.answer=="even" or value.answer=="3")
        local wrong=value.clue=="mark" and (value.answer=="apart" or value.answer=="dot-dot-diamond" or value.answer=="diamond-dot-diamond") or value.clue=="repair" and (value.answer=="uneven" or value.answer=="1" or value.answer=="2")
        if not right and not wrong then return fail("보기에서 골라주세요.") end
        if wrong then state.appraisalMistakes=(state.appraisalMistakes or 0)+1 return true,"다시 살펴보고 골라 보세요." end
        state.discovered[value.clue]=true
        return true,value.clue=="mark" and "발견! 이음새가 겹쳐 있어요." or "발견! 빛이 고르게 나와요."
	elseif action == "answer" and state.phase == "inspect" then
		if type(value) ~= "table" or (value.clue ~= "mark" and value.clue ~= "repair") then return fail("이 단서는 알 수 없어요.") end
		local options = value.clue == "mark" and (Rules.itemId(state) == "pocketWatch" and { "star", "diamond", "circle" } or { "dot-diamond-dot", "diamond-dot-diamond", "dot-dot-diamond" }) or { "1", "2", "3" }
		if value.answer ~= options[1] and value.answer ~= options[2] and value.answer ~= options[3] then return fail("보기에서 골라주세요.") end
		if state.discovered[value.clue] then return fail("이미 찾은 단서예요.") end
		local correct = value.clue == "mark" and (Rules.itemId(state) == "pocketWatch" and "star" or "dot-diamond-dot") or "3"
		if value.answer ~= correct then
			state.appraisalMistakes = (state.appraisalMistakes or 0) + 1
			return true, "아쉬워요! 물건을 다시 살펴봐요."
		end
		state.discovered[value.clue] = true
		return true, Rules.itemId(state) == "paperLantern" and (value.clue == "mark" and "발견! 이음새가 겹쳐 있어요." or "발견! 빛이 고르게 나와요.") or (value.clue == "mark" and "발견! 도감과 같은 표시예요." or "발견! 고친 자국이 세 줄이에요.")
	elseif action == "disclose" and state.phase == "inspect" then
		if value ~= "mark" and value ~= "repair" then return fail("이 단서는 알 수 없어요.") end
		if not state.discovered[value] then return fail("먼저 단서를 찾아봐요.") end
		state.disclosed[value] = not state.disclosed[value]
		return true, state.disclosed[value] and "손님에게 알려줬어요." or "손님에게 알리지 않았어요."
	elseif action == "estimate" and (state.phase == "inspect" or state.phase == "negotiate") then
		if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < 1 or value > 1000000 then
			return fail("1~1,000,000 사이의 정수 코인으로 추정하세요.")
		end
		state.estimate = value
		return true, "생각한 가격을 적었어요."
	elseif action == "negotiate" and state.phase == "inspect" then
		state.phase = "negotiate"
		local expected = Rules.priceInfo(state).expected
		return true, "알린 단서를 반영해 손님은 " .. expected .. "코인을 원해요. 얼마에 살까요?"
	elseif action == "offer" and state.phase == "negotiate" then
		if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < 1 or value > state.money or value > 1000000 then
			return fail("가진 돈 이내의 1~1,000,000 코인을 입력해 주세요.")
		end
		local expected = Rules.priceInfo(state).expected
		state.offers += 1
		if value >= expected * 0.95 then
			return bought(state, value)
		elseif value >= expected * 0.85 then
			state.counter = math.floor(expected * 0.95 + 0.5)
			state.phase = "counter"
			return true, "손님이 " .. state.counter .. "코인은 어떠냐고 물어봐요."
		elseif state.offers >= 3 then
			state.phase = "closed"
			state.result = "declined"
			return true, "손님이 다음에 다시 오겠대요."
		end
		return true, "손님이 너무 싸다고 해요. 다시 말해볼까요?"
	elseif action == "counterAccept" and state.phase == "counter" then
		return bought(state, state.counter)
	elseif action == "counterReject" and state.phase == "counter" then
		state.counter = 0
		if state.offers >= 3 then
			state.phase = "closed"
			state.result = "declined"
			return true, "손님이 다음에 다시 오겠대요."
		end
		state.phase = "negotiate"
		return true, "다른 가격을 말하거나 그만둘 수 있어요."
	elseif action == "decline" and (state.phase == "inspect" or state.phase == "negotiate" or state.phase == "counter") then
		state.counter = 0
		state.phase = "closed"
		state.result = "declined"
		return true, "이번에는 사지 않았어요."
	elseif action == "observe" and state.phase == "night" then
		state.observed = true
		return true, Rules.itemId(state) == "compass" and "나침반의 두 방향을 다시 살펴봤어요." or Rules.itemId(state) == "deskPhone" and "전화를 살펴보자 벨 그림 표시가 켜졌어요." or Rules.itemId(state) == "pocketWatch" and "시계를 열자 불빛이 어두워졌어요!" or "뚜껑을 열자 불빛이 어두워졌어요!"
	elseif action == "store" and state.phase == "night" then
		if not state.observed then return fail("먼저 " .. Rules.itemObject(state) .. (Rules.itemId(state) == "deskPhone" and " 관찰해요." or " 열어봐요.")) end
		state.stable = true
		state.day += 1
		state.phase = "sell"
		return true, "진열장에 넣었어요. 다음 날이 밝았어요!"
	elseif action == "sell" and state.phase == "sell" then
		local prices = { general = config.general, collector = config.collector }
		local price = prices[value]
		if not price then return fail("누구에게 팔지 골라주세요.") end
		state.money += price
		state.salePrice = price
		state.owned = false
		state.phase = "closed"
		state.result = value
		return true, price .. "코인에 팔았어요!"
	elseif action == "display" and state.phase == "sell" then
		if state.displayed ~= nil then state.displayed += 1 end
		state.phase = "closed"
		state.result = "display"
		return true, Rules.itemObject(state) .. " 가게에 전시했어요!"
	end
	return fail("지금은 할 수 없어요.")
end

return Rules
end
