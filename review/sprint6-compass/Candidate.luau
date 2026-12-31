-- Planning-only local simulation; no trade, networking, or persistence.
local Candidate = {}
function Candidate.new()
    return { opened = false, lidSeen = false, needleSeen = false, observed = false, choice = nil }
end
function Candidate.open(s)
    s.opened = true
    return "덮개를 열었어요. 덮개 안쪽과 바늘을 각각 살펴보세요."
end
function Candidate.inspect(s, part)
    if not s.opened then return false, "먼저 덮개를 열어 주세요." end
    if part == "lid" then
        s.lidSeen = true
        return true, "덮개 화살표: ↑ 위쪽"
    elseif part == "needle" then
        s.needleSeen = true
        return true, "바늘 끝: ← 왼쪽"
    end
    return false, "살펴볼 곳을 골라 주세요."
end
function Candidate.answer(s, answer)
    if not s.lidSeen or not s.needleSeen then return false, "덮개 화살표와 바늘을 각각 살펴보세요." end
    if answer ~= "different" and answer ~= "same" then return false, "보기에서 골라 주세요." end
    if answer == "same" then return false, "화살표와 바늘을 다시 비교해 보세요." end
    s.observed = true
    return true, "두 방향이 달라요. 어느 쪽이 길을 알려 주는지는 확인하지 못했어요."
end
function Candidate.respond(s, choice)
    if not s.observed then return false, "먼저 화살표와 바늘을 비교해 주세요." end
    if choice ~= "tell" and choice ~= "together" then return false, "보기에서 골라 주세요." end
    s.choice = choice
    return true, choice == "tell"
        and "나: 덮개 화살표는 위쪽, 바늘 끝은 왼쪽이에요. 손님: 동생에게 두 방향을 말해 줄게요."
        or "나: 동생과 함께 다시 살펴보세요. 손님: 좋아요. 방향은 그때 같이 정할게요."
end
return Candidate
