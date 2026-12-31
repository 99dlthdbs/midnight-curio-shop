-- Planning-only, in-memory candidate. No economy, networking, or persistence.
local Candidate = {}
function Candidate.new()
    return { disconnected = false, observed = false, choice = nil }
end
function Candidate.disconnect(s)
    s.disconnected = true
    return "전원선을 뽑았어요. 잠시 뒤 벨 표시가 다시 켜졌어요."
end
function Candidate.answer(s, choice)
    if not s.disconnected then return false, "먼저 전원선을 뽑아 비교해 주세요." end
    if choice ~= "rings" and choice ~= "silent" then return false, "보기에서 골라 주세요." end
    if choice == "silent" then return false, "벨 표시가 어떻게 바뀌었는지 다시 살펴보세요." end
    s.observed = true
    return true, "전원을 끊은 뒤에도 벨 표시가 켜졌어요. 발신자의 정체는 아직 알 수 없어요."
end
function Candidate.respond(s, choice)
    if not s.observed then return false, "먼저 전원 분리 후의 변화를 확인해 주세요." end
    if choice ~= "record" and choice ~= "wait" then return false, "보기에서 골라 주세요." end
    s.choice = choice
    return true, choice == "record"
        and "옆에 둔 기록 장치에 짧은 메시지가 남아요: ‘도착하면 창가에 두어 주세요.’ 손님은 메모에 내용을 옮겨 적어요."
        or "기록 장치를 켜지 않고 기다려요. 벨 표시가 꺼지고 메시지는 남지 않아요. 손님은 다음에 다시 확인하기로 해요."
end
return Candidate
