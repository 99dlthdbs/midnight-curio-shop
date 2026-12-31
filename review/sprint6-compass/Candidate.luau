-- Planning-only local simulation; no trade, networking, or persistence.
local Candidate = {}
function Candidate.new()
    return { opened = false, observed = false, choice = nil }
end
function Candidate.open(s)
    s.opened = true
    return "덮개 안쪽에 화살표가 있고 바늘은 그 화살표와 다른 방향을 가리켜요."
end
function Candidate.answer(s, answer)
    if not s.opened then return false, "먼저 덮개 안쪽을 살펴보세요." end
    if answer ~= "different" and answer ~= "same" then return false, "보기에서 골라 주세요." end
    if answer == "same" then return false, "바늘과 덮개 안쪽 화살표를 다시 비교해 보세요." end
    s.observed = true
    return true, "바늘과 화살표가 달라요. 어느 쪽이 길을 알려 주는지는 확인하지 못했어요."
end
function Candidate.respond(s, choice)
    if not s.observed then return false, "먼저 바늘과 화살표를 비교해 주세요." end
    if choice ~= "sketch" and choice ~= "close" then return false, "보기에서 골라 주세요." end
    s.choice = choice
    return true, choice == "sketch"
        and "손님은 서로 다른 두 방향을 종이에 그려 동생에게 보여 주기로 해요. 이 화면의 그림 계획은 저장되지 않아요."
        or "손님은 방향을 정하지 않고 덮개를 닫아 동생과 함께 다시 보기로 해요. 이 화면의 선택은 저장되지 않아요."
end
return Candidate
