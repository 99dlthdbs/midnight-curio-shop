-- Ephemeral planning candidate; no economy, networking, or persistence.
local Candidate = {}
function Candidate.new()
    return { water = false, observed = false, answer = nil, emotion = nil }
end
function Candidate.pour(s)
    s.water = true
    return "물의 높이는 그대로이고 받침은 말라 있어요."
end
function Candidate.empty(s)
    s.water = false
    return "물을 비웠어요. 다시 부어 비교할 수 있어요."
end
function Candidate.answer(s, choice)
    if not s.water then return false, "먼저 물을 부어 살펴봐 주세요." end
    if choice ~= "holds" and choice ~= "leaks" then return false, "보기에서 골라 주세요." end
    if choice == "leaks" then return false, "받침과 물의 높이를 다시 비교해 보세요." end
    s.observed, s.answer = true, choice
    return true, "금이 보이지만 물은 새지 않아요."
end
function Candidate.respond(s, choice)
    if not s.observed then return false, "먼저 컵의 상태를 확인해 주세요." end
    if choice ~= "remember" and choice ~= "use" then return false, "보기에서 골라 주세요." end
    s.emotion = choice
    return true, choice == "remember" and "손님: 함께 마시던 시간을 기억해 줘서 고마워요." or "손님: 다시 차를 마실 용기가 생겼어요."
end
return Candidate
