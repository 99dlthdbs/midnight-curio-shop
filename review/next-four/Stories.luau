-- Planning-only local state. Dependencies are unmodified pinned candidate modules.
local Stories = {}
function Stories.new(deps, id)
    local module = deps[id]
    if not module then return nil end
    return {id=id, base=module.new(), requestDone=false, solved=false, rotated=false, choice=nil}
end
function Stories.act(deps,s,action)
    local C, b = deps[s.id], s.base
    if s.id == "lantern" then
        if action == "seam" then C.open(b,"seam"); return true,"이음새: 종이 가장자리가 서로 겹쳐 보입니다." end
        if action == "shade" then C.open(b,"shade"); return true,"불빛: 등 전체가 고르게 밝아 보입니다." end
        if action == "seamWrong" or action == "seamRight" or action == "shadeWrong" or action == "shadeRight" then
            local clue = action:sub(1,4) == "seam" and "seam" or "shade"
            if b.open ~= clue then return false,"먼저 해당 부위를 선택하세요." end
            if b.found[clue] then return false,"이미 확인한 부위예요." end
            local value = action == "seamRight" and "겹쳐 있어요" or action == "seamWrong" and "떨어져 있어요" or action == "shadeRight" and "빛이 고르게 나와요" or "한쪽이 어두워요"
            local _,message = C.answer(b,value)
            if not b.found[clue] then return false,message end
            -- PR101's requestDone belongs to its light request, not this seam request.
            s.requestDone = b.found.seam
            if clue == "shade" then
                return true, s.requestDone and "발견! 빛이 고르게 나와요." or "발견! 빛이 고르게 나와요. 이음새 확인이 남았어요."
            end
            return true, "발견! 종이 이음새가 겹쳐 있어요. 손님의 이음새 부탁을 확인했어요."
        end
        if action == "seamOnly" or action == "both" then
            if not s.requestDone then return false,"먼저 이음새를 확인하세요." end
            if action == "both" and not b.found.shade then return false,"불빛도 확인하세요." end
            s.choice=action
            return true, action == "seamOnly" and "검토 카드: 이음새가 겹침. 불빛은 카드에 넣지 않았어요." or "검토 카드: 이음새가 겹침. 불빛이 고름."
        end
    elseif s.id == "cup" then
        if action == "pour" then return true,C.pour(b) end
        if action == "wrong" or action == "right" then return C.answer(b,action == "wrong" and "leaks" or "holds") end
        if action == "empty" or action == "keep" then
            if not b.observed then return false,"먼저 물이 새는지 확인하세요." end
            if action == "keep" and not b.water then return false,"먼저 물을 다시 부어 주세요." end
            s.choice=action
            if action == "empty" then C.empty(b); return true,"검토 상태: 물을 비웠어요. 전달 전 빈 잔 상태예요." end
            return true,"검토 상태: 물이 담긴 채예요. 비우기 전 상태예요."
        end
    elseif s.id == "phone" then
        if action == "unplug" then return true,C.disconnect(b) end
        if action == "wrong" or action == "right" then return C.answer(b,action == "wrong" and "silent" or "rings") end
        if action == "connected" or action == "disconnected" then
            if not b.observed then return false,"먼저 전원 분리 뒤 표시를 확인하세요." end
            s.choice=action
            if action == "connected" then s.base=C.new(); return true,"검토 화면을 연결 상태로 되돌렸어요. 표시 재확인은 아직 하지 않았어요." end
            return true,"검토 화면에 전원 분리 상태를 유지했어요."
        end
    elseif s.id == "compass" then
        if action == "open" then return true,C.open(b) end
        if action == "lid" or action == "needle" then return C.inspect(b,action) end
        if action == "wrong" or action == "right" then return C.answer(b,action == "wrong" and "same" or "different") end
        if action == "turn" then
            if not b.observed then return false,"먼저 두 방향을 비교하세요." end
            s.rotated=true; s.solved=false
            return true,"종이 도식만 오른쪽으로 90도 돌림: 덮개 화살표 → 오른쪽, 바늘 ↑ 위쪽."
        end
        if action == "turnWrong" or action == "turnRight" then
            if not s.rotated then return false,"먼저 도식을 돌려 보세요." end
            if action == "turnWrong" then return false,"돌린 도식의 바늘을 다시 보세요." end
            s.solved=true; return true,"돌린 도식의 바늘은 위쪽이에요. 실제 길은 알 수 없어요."
        end
        if action == "reset" or action == "keep" then
            if not s.solved then return false,"먼저 돌린 도식의 바늘을 확인하세요." end
            if action == "keep" and not s.rotated then return false,"먼저 도식을 다시 돌려 확인하세요." end
            s.choice=action
            if action == "reset" then s.rotated=false; return true,"도식을 원래대로: 덮개 ↑ 위쪽, 바늘 ← 왼쪽." end
            return true,"돌린 도식을 유지: 덮개 → 오른쪽, 바늘 ↑ 위쪽."
        end
    end
    return false,"이 행동은 선택할 수 없어요."
end
return Stories
