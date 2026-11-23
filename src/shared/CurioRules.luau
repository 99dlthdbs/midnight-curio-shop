local Rules = {}

function Rules.newState()
	return {
		version = 0, phase = "inspect", money = 1000, day = 1,
		discovered = { mark = false, repair = false },
		disclosed = { mark = false, repair = false },
		offers = 0, counter = 0, owned = false,
		hiddenMark = false, hiddenRepair = false,
		observed = false, stable = false, result = "",
	}
end

local function fail(message)
	return false, message
end

local function bought(state, price)
	if state.money < price then
		return fail("소지금이 부족합니다.")
	end
	state.money -= price
	state.owned = true
	state.hiddenMark = state.discovered.mark and not state.disclosed.mark
	state.hiddenRepair = state.discovered.repair and not state.disclosed.repair
	state.phase = "night"
	return true, "오르골을 매입했습니다."
end

function Rules.apply(state, action, value)
	if action == "discover" and state.phase == "inspect" then
		if value ~= "mark" and value ~= "repair" then return fail("알 수 없는 단서입니다.") end
		state.discovered[value] = true
		return true, value == "mark"
			and "제작 각인이 도감의 기록과 일치합니다. 출처의 신뢰도를 높이는 근거입니다."
			or "자외선 아래에서 수선 흔적이 보입니다. 추가 수선 비용이 생길 수 있습니다."
	elseif action == "disclose" and state.phase == "inspect" then
		if value ~= "mark" and value ~= "repair" then return fail("알 수 없는 단서입니다.") end
		if not state.discovered[value] then return fail("먼저 단서를 확인하세요.") end
		state.disclosed[value] = not state.disclosed[value]
		return true, state.disclosed[value] and "손님에게 공개합니다." or "손님에게 숨깁니다."
	elseif action == "estimate" and (state.phase == "inspect" or state.phase == "negotiate") then
		if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < 1 or value > 1000000 then
			return fail("1~1,000,000 사이의 정수 코인으로 추정하세요.")
		end
		state.estimate = value
		return true, "나의 추정액을 기록했습니다."
	elseif action == "negotiate" and state.phase == "inspect" then
		state.phase = "negotiate"
		return true, "매입 가격을 제안하세요."
	elseif action == "offer" and state.phase == "negotiate" then
		if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < 1 or value > state.money then
			return fail("소지금 이내의 정수 금액을 입력하세요.")
		end
		local expected = 350 + (state.disclosed.mark and 20 or 0) - (state.disclosed.repair and 20 or 0)
		state.offers += 1
		if value >= expected * 0.95 then
			return bought(state, value)
		elseif value >= expected * 0.85 then
			state.counter = math.floor(expected * 0.95 + 0.5)
			state.phase = "counter"
			return true, "손님이 " .. state.counter .. "코인을 역제안했습니다."
		elseif state.offers >= 3 then
			state.phase = "closed"
			state.result = "declined"
			return true, "손님이 거래를 종료했습니다."
		end
		return true, "가격 차이가 큽니다. 다시 제안할 수 있습니다."
	elseif action == "counterAccept" and state.phase == "counter" then
		return bought(state, state.counter)
	elseif action == "counterReject" and state.phase == "counter" then
		state.counter = 0
		if state.offers >= 3 then
			state.phase = "closed"
			state.result = "declined"
			return true, "손님이 거래를 종료했습니다."
		end
		state.phase = "negotiate"
		return true, "다시 제안하거나 거래를 종료하세요."
	elseif action == "decline" and (state.phase == "inspect" or state.phase == "negotiate" or state.phase == "counter") then
		state.phase = "closed"
		state.result = "declined"
		return true, "거래를 종료했습니다."
	elseif action == "observe" and state.phase == "night" then
		state.observed = true
		return true, "뚜껑을 열자 조명이 어두워졌습니다."
	elseif action == "store" and state.phase == "night" then
		if not state.observed then return fail("먼저 오르골을 관찰하세요.") end
		state.stable = true
		state.day = 2
		state.phase = "sell"
		return true, "닫힌 진열함에 보관했습니다. 다음 날이 밝았습니다."
	elseif action == "sell" and state.phase == "sell" then
		local prices = { general = 350, collector = 500 }
		local price = prices[value]
		if not price then return fail("구매자를 선택하세요.") end
		state.money += price
		state.owned = false
		state.phase = "closed"
		state.result = value
		return true, price .. "코인에 판매했습니다."
	elseif action == "display" and state.phase == "sell" then
		state.phase = "closed"
		state.result = "display"
		return true, "오르골을 전시했습니다."
	end
	return fail("현재 단계에서 할 수 없는 행동입니다.")
end

return Rules
