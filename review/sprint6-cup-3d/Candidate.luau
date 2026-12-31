-- Isolated, ephemeral 3D planning candidate, with no authority or storage.
local Candidate = {}
function Candidate.new() return {open=nil, found={seam=false,shade=false}, water=false} end
function Candidate.pour(s)
 s.water=true
 return "물을 부은 직후와 잠시 뒤 모두 수위는 절반이고 받침은 말라 있어요."
end
function Candidate.open(s, clue)
 if clue ~= "seam" and clue ~= "shade" then return false end
 if clue == "shade" and not s.water then return false end
 s.open=clue return true
end
function Candidate.cancel(s) s.open=nil end
function Candidate.answer(s, choice)
 local clue=s.open
 if not clue then return false,"먼저 살펴볼 곳을 골라 주세요." end
 if s.found[clue] then return false,"이미 확인한 내용이에요." end
 local correct=clue == "seam" and "금이 보여요" or "새지 않아요"
 local wrong=clue == "seam" and "금이 없어요" or "새요"
 if choice ~= correct and choice ~= wrong then return false,"보기에서 골라 주세요." end
 if choice == wrong then return false,"다시 살펴보고 골라 보세요." end
 s.found[clue]=true s.open=nil
 return true, clue == "seam" and "잔 안쪽에 금이 보여요." or "이번 관찰에서 물은 새지 않았어요. 음용 안전은 알 수 없어요."
end
function Candidate.respond(s, choice)
 if not s.found.shade then return "먼저 누수 여부를 확인해 주세요." end
 if choice == "remember" then return "손님이 잔을 감싸 쥐어요. 함께한 시간을 떠올려 볼게요." end
 if choice == "use" then return "손님이 잔을 받침에 내려놓아요. 다른 쓰임을 천천히 생각해 볼게요." end
 return "보기에서 골라 주세요."
end
return Candidate
