-- Review-only, ephemeral observation candidate. No prices or persisted state.
local Candidate = {}
function Candidate.new()
    return { open = nil, found = { seam = false, shade = false }, requestDone = false }
end
function Candidate.open(s, clue)
    if clue ~= "seam" and clue ~= "shade" then return false end
    s.open = clue
    return true
end
function Candidate.cancel(s)
    s.open = nil
end
function Candidate.answer(s, choice)
    local clue = s.open
    if not clue then return false, "먼저 살펴볼 곳을 골라 주세요." end
    if s.found[clue] then return false, "이미 찾은 단서예요. 다시 확인했어요." end
    local answers = clue == "seam" and {"겹쳐 있어요", "떨어져 있어요"} or {"빛이 고르게 나와요", "한쪽이 어두워요"}
    if choice ~= answers[1] and choice ~= answers[2] then return false, "보기에서 골라 주세요." end
    if choice ~= answers[1] then return true, "다시 살펴보고 골라 보세요." end
    s.found[clue] = true
    if clue == "shade" then s.requestDone = true end
    s.open = nil
    return true, clue == "seam" and "발견! 종이 이음새가 겹쳐 있어요." or "발견! 빛이 고르게 나와요. 손님의 부탁을 확인했어요."
end
return Candidate
