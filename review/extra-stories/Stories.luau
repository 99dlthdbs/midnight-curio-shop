-- Local, planning-only candidates; Rules is the unchanged main rules module.
local Stories = {}
function Stories.new(Rules, id)
    if id ~= "musicRepair" and id ~= "watchSort" then return nil end
    local base = Rules.newState(false)
    base.itemId = id == "musicRepair" and "musicBox" or "pocketWatch"
    return { id = id, base = base, viewed = {}, choice = nil }
end
function Stories.inspect(s, part)
    if part ~= "mark" and part ~= "repair" then return false, "살펴볼 곳을 골라 주세요." end
    if s.id == "musicRepair" and part ~= "repair" then return false, "손님이 부탁한 수선 자국부터 살펴보세요." end
    if s.id == "watchSort" and part == "repair" and not s.base.discovered.mark then return false, "먼저 시계의 표시를 확인해 주세요." end
    s.viewed[part] = true
    return true, part == "mark" and "시계 표시: ★ 별 모양" or "수선 자국: │ │ │ 세로선"
end
function Stories.answer(Rules, s, part, answer)
    if not s.viewed[part] then return false, "먼저 해당 부위를 살펴보세요." end
    if s.base.discovered[part] then return false, "이미 확인한 부위예요." end
    local ok, msg = Rules.apply(s.base, "answer", {clue=part, answer=answer})
    if not ok then return false, msg end
    if not s.base.discovered[part] then return false, "다시 살펴보고 골라 보세요." end
    return true, part == "mark" and "별 표시를 확인했어요." or "수선 자국 세 줄을 확인했어요."
end
local function disclose(Rules, s, part, want)
    if s.base.disclosed[part] ~= want then
        local ok = Rules.apply(s.base, "disclose", part)
        assert(ok)
    end
end
function Stories.choose(Rules, s, choice)
    local needed = s.id == "musicRepair" and "repair" or "mark"
    if not s.base.discovered[needed] then return false, "먼저 손님이 부탁한 부위를 확인해 주세요." end
    if s.id == "musicRepair" then
        if choice ~= "share" and choice ~= "hold" then return false, "보기에서 골라 주세요." end
        disclose(Rules, s, "repair", choice == "share")
        s.choice = choice
        return true, choice == "share"
            and "나: 고친 자국은 세 줄이에요. 손님: 수리 기록에 적을 수 있겠어요. (수선 공개 켜짐)"
            or "나: 지금은 알리지 않을게요. 손님: 확인할 때까지 기록을 비워 둘게요. (수선 공개 꺼짐)"
    end
    if choice ~= "markOnly" and choice ~= "both" then return false, "보기에서 골라 주세요." end
    if choice == "both" and not s.base.discovered.repair then return false, "수선 부위도 살펴보고 줄 수를 확인해 주세요." end
    disclose(Rules, s, "mark", true)
    if s.base.discovered.repair then disclose(Rules, s, "repair", choice == "both") end
    s.choice = choice
    return true, choice == "markOnly"
        and "나: 별 표시가 있어요. 손님: 다른 시계와 구별해 볼게요. (표시만 공개)"
        or "나: 별 표시와 세 줄 수선 자국이 있어요. 손님: 두 특징을 함께 비교해 볼게요. (표시와 수선 공개)"
end
return Stories
