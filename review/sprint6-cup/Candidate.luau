-- Ephemeral planning candidate; no economy, networking, or persistence.
local Candidate = {}
function Candidate.new()
    return { water = false, observed = false, answer = nil, emotion = nil }
end
function Candidate.pour(s)
    s.water = true
    return "물을 부은 직후: 잔의 절반까지 물이 차 있고 받침은 말라 있어요.\n잠시 뒤: 물은 여전히 절반 높이이고 받침도 말라 있어요."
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
    return true, "이번 관찰에서는 물이 새지 않았어요. 이것만으로 음용 안전은 알 수 없어요."
end
function Candidate.respond(s, choice)
    if not s.observed then return false, "먼저 컵의 상태를 확인해 주세요." end
    if choice ~= "remember" and choice ~= "use" then return false, "보기에서 골라 주세요." end
    s.emotion = choice
    return true, choice == "remember"
        and "손님이 잔을 두 손으로 감싸 쥐어요.\n손님: 친구와 보낸 시간을 천천히 떠올려 볼게요."
        or "손님이 잔을 조심스레 받침에 내려놓아요.\n손님: 서두르지 않고 다른 쓰임을 생각해 볼게요."
end
return Candidate
