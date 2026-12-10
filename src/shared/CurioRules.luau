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
		return fail("가진 돈이 부족해요.")
	end
	state.money -= price
	state.owned = true
	state.hiddenMark = state.discovered.mark and not state.disclosed.mark
	state.hiddenRepair = state.discovered.repair and not state.disclosed.repair
	state.phase = "night"
	return true, "오르골을 샀어요!"
end

function Rules.apply(state, action, value)
	if action == "discover" and state.phase == "inspect" then
		if value ~= "mark" and value ~= "repair" then return fail("이 단서는 알 수 없어요.") end
		state.discovered[value] = true
		return true, value == "mark"
			and "뚜껑의 표시가 도감과 같아요!"
			or "고친 자국이 보여요. 다시 고치려면 돈이 들 수 있어요."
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
		return true, "손님은 350코인을 원해요. 얼마에 살까요?"
	elseif action == "offer" and state.phase == "negotiate" then
		if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < 1 or value > state.money then
			return fail("가진 돈보다 적은 금액을 숫자로 적어주세요.")
		end
		local expected = 350 + (state.disclosed.mark and 20 or 0) - (state.disclosed.repair and 20 or 0)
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
		state.phase = "closed"
		state.result = "declined"
		return true, "이번에는 사지 않았어요."
	elseif action == "observe" and state.phase == "night" then
		state.observed = true
		return true, "뚜껑을 열자 불빛이 어두워졌어요!"
	elseif action == "store" and state.phase == "night" then
		if not state.observed then return fail("먼저 오르골을 열어봐요.") end
		state.stable = true
		state.day = 2
		state.phase = "sell"
		return true, "진열장에 넣었어요. 다음 날이 밝았어요!"
	elseif action == "sell" and state.phase == "sell" then
		local prices = { general = 350, collector = 500 }
		local price = prices[value]
		if not price then return fail("누구에게 팔지 골라주세요.") end
		state.money += price
		state.owned = false
		state.phase = "closed"
		state.result = value
		return true, price .. "코인에 팔았어요!"
	elseif action == "display" and state.phase == "sell" then
		state.phase = "closed"
		state.result = "display"
		return true, "오르골을 가게에 전시했어요!"
	end
	return fail("지금은 할 수 없어요.")
end

return Rules
