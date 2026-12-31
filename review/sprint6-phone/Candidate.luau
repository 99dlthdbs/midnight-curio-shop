-- Planning-only, in-memory candidate. No economy, networking, or persistence.
local Candidate = {}
function Candidate.new()
    return { disconnected = false, observed = false, choice = nil }
end
function Candidate.disconnect(s)
    s.disconnected = true
    return "전원선을 뽑았어요. 잠시 뒤 벨 그림 표시가 다시 켜졌어요."
end
function Candidate.answer(s, choice)
    if not s.disconnected then return false, "먼저 전원선을 뽑아 비교해 주세요." end
    if choice ~= "rings" and choice ~= "silent" then return false, "보기에서 골라 주세요." end
    if choice == "silent" then return false, "벨 표시가 어떻게 바뀌었는지 다시 살펴보세요." end
    s.observed = true
    return true, "전원을 끊은 뒤 벨 그림 표시가 다시 켜졌어요. 소리와 발신자의 정체는 확인하지 못했어요."
end
function Candidate.respond(s, choice)
    if not s.observed then return false, "먼저 전원 분리 후의 변화를 확인해 주세요." end
    if choice ~= "record" and choice ~= "wait" then return false, "보기에서 골라 주세요." end
    s.choice = choice
    return true, choice == "record"
        and "이번 선택 화면에 기록된 예시 메시지: ‘도착하면 창가에 두어 주세요.’ 손님이 내용을 적는 모습이 보여요."
        or "이번 선택 화면에서는 기록 장치를 켜지 않아요. 벨 그림 표시가 꺼지고 메시지가 표시되지 않아요. 손님은 다음에 다시 확인하기로 해요."
end
return Candidate
