#!/usr/bin/env python3
"""Derive private phone modules from the pinned cup candidate."""
import argparse
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / 'review/sprint6-cup-server/generated'
OUT = ROOT / 'review/sprint6-phone-server/generated'

def once(s, old, new):
    if s.count(old) != 1:
        raise ValueError(f'anchor count {s.count(old)}: {old!r}')
    return s.replace(old, new, 1)

def transform(name, s):
    if name in ('CurioRules', 'PriceRulesFactory'):
        s = once(s, 's.itemId ~= "teaCup" then', 's.itemId ~= "teaCup" and s.itemId ~= "deskPhone" then')
        s = once(s, 'return Rules.itemId(state) == "teaCup" and "찻잔" or', 'return Rules.itemId(state) == "deskPhone" and "탁상전화" or Rules.itemId(state) == "teaCup" and "찻잔" or')
        s = once(s, 'Rules.itemId(state) == "pocketWatch" and "를" or "을"', '(Rules.itemId(state) == "pocketWatch" or Rules.itemId(state) == "deskPhone") and "를" or "을"')
        s = once(s, 'return true, Rules.itemId(state) == "pocketWatch" and "시계를 열자 불빛이 어두워졌어요!" or "뚜껑을 열자 불빛이 어두워졌어요!"', 'return true, Rules.itemId(state) == "deskPhone" and "전화를 살펴보자 벨 그림 표시가 켜졌어요." or Rules.itemId(state) == "pocketWatch" and "시계를 열자 불빛이 어두워졌어요!" or "뚜껑을 열자 불빛이 어두워졌어요!"')
        s = once(s, 'if not state.observed then return fail("먼저 " .. Rules.itemObject(state) .. " 열어봐요.") end', 'if not state.observed then return fail("먼저 " .. Rules.itemObject(state) .. (Rules.itemId(state) == "deskPhone" and " 관찰해요." or " 열어봐요.")) end')
        s = once(s, '\tif s.itemId == "teaCup" and s.cupWater ~= nil', '''\tif s.itemId == "deskPhone" then
        if s.phoneDisconnected ~= nil and type(s.phoneDisconnected) ~= "boolean" then return false end
        if s.phoneChoice ~= nil and s.phoneChoice ~= "record" and s.phoneChoice ~= "wait" then return false end
        if s.phase == "waiting" and (s.phoneDisconnected or s.phoneChoice) then return false end
        if type(s.discovered) ~= "table" then return false end
        if s.discovered.repair and s.phoneDisconnected ~= true then return false end
        if s.phoneChoice and not s.discovered.repair then return false end
    elseif s.phoneDisconnected ~= nil or s.phoneChoice ~= nil then
        return false
    end
\tif s.itemId == "teaCup" and s.cupWater ~= nil''')
        s = once(s, '\t\tstate.cupWater = nil', '\t\tstate.cupWater = nil\n        state.phoneDisconnected, state.phoneChoice = nil, nil')
        return once(s, '\telseif action == "cupPour"', '''\telseif action == "phoneDisconnect" and state.phase == "inspect" and Rules.itemId(state) == "deskPhone" and value == nil then
        state.phoneDisconnected = true
        return true, "전원을 끊은 뒤 벨 그림 표시가 다시 켜졌어요."
    elseif action == "phoneChoice" and state.phase == "inspect" and Rules.itemId(state) == "deskPhone" then
        if not state.discovered.repair or (value ~= "record" and value ~= "wait") then return fail("먼저 관찰을 확인하고 보기에서 골라 주세요.") end
        state.phoneChoice = value
        return true, value == "record" and "이번 선택 화면에 기록된 예시 메시지: ‘도착하면 창가에 두어 주세요.’ 손님이 내용을 적는 모습이 보여요." or "이번 선택 화면에서는 기록 장치를 켜지 않아요. 벨 그림 표시가 꺼지고 메시지가 표시되지 않아요. 손님은 다음에 다시 확인하기로 해요."
    elseif action == "answer" and state.phase == "inspect" and Rules.itemId(state) == "deskPhone" then
        if type(value) ~= "table" or value.clue ~= "repair" or (value.answer ~= "rings" and value.answer ~= "silent") then return fail("보기에서 골라 주세요.") end
        if not state.phoneDisconnected then return fail("먼저 전원선을 뽑아 주세요.") end
        if state.discovered.repair then return fail("이미 확인한 관찰이에요.") end
        if value.answer == "silent" then state.appraisalMistakes = (state.appraisalMistakes or 0) + 1; return true, "표시를 다시 살펴보세요." end
        state.discovered.repair = true
        return true, "벨 그림 표시가 다시 켜졌어요. 소리와 발신자는 확인하지 못했어요."
\telseif action == "cupPour"''')
    if name == 'CurioPersistentEnvelope':
        s = once(s, '{"musicBox", "pocketWatch", "paperLantern", "teaCup"}', '{"musicBox", "pocketWatch", "paperLantern", "teaCup", "deskPhone"}')
        return once(s, 'id == "teaCup" then', 'id == "teaCup" or id == "deskPhone" then')
    if name in ('CurioInstanceEnvelope', 'CurioPendingEnvelope', 'CurioPendingActions'):
        field = {'CurioInstanceEnvelope': 'item', 'CurioPendingEnvelope': 'r.origin.itemId', 'CurioPendingActions': 'state.itemId'}[name]
        if name == 'CurioInstanceEnvelope':
            s = once(s, 'r.item ~= "teaCup")', 'r.item ~= "teaCup" and r.item ~= "deskPhone")')
        return once(s, field + ' ~= "teaCup" then', field + ' ~= "teaCup" and ' + field + ' ~= "deskPhone" then') if name != 'CurioPendingEnvelope' else once(s, field + ' ~= "teaCup")', field + ' ~= "teaCup" and ' + field + ' ~= "deskPhone")')
    if name == 'CurioStoryEnvelope':
        return once(s, 'trade.itemId=="teaCup"', 'trade.itemId=="teaCup" or trade.itemId=="deskPhone"')
    if name == 'CurioIssuedEnvelope':
        return once(s, 'e.item~="teaCup"', 'e.item~="teaCup" and e.item~="deskPhone"')
    if name in ('VersionedActive', 'VersionedRecovery'):
        s = s.replace('teaCup = 0}', 'teaCup = 0, deskPhone = 0}')
        s = once(s, '{"musicBox", "pocketWatch", "paperLantern", "teaCup"}', '{"musicBox", "pocketWatch", "paperLantern", "teaCup", "deskPhone"}')
        s = once(s, 'session.exhibitionLedger.types.teaCup or #', 'session.exhibitionLedger.types.teaCup or session.exhibitionLedger.types.deskPhone or #')
        s = once(s, 'selected ~= "teaCup")', 'selected ~= "teaCup" and selected ~= "deskPhone")')
        s = once(s, 'nextState.itemId == "teaCup")', 'nextState.itemId == "teaCup" or nextState.itemId == "deskPhone")')
        s = once(s, 'if session.tokens < 1 then return { ok = false, message = "요청이 너무 많아요. 잠시 후 다시 시도하세요." } end', 'if session.tokens < 1 then return { ok = false, reason = "throttled", message = "요청이 너무 많아요. 잠시 후 다시 시도하세요." } end')
        return once(s, 'message = item .. (session.state.observed and " 진열장에 넣어보세요." or " 열어보세요.")', 'message = item .. (session.state.observed and " 진열장에 넣어보세요." or (session.state.itemId == "deskPhone" and " 관찰해보세요." or " 열어보세요."))')
    if name == 'PriceSession':
        s = once(s, "local MARKER='curio-cup-price-v16'", "local MARKER='curio-phone-price-v17'\nlocal CUP_MARKER='curio-cup-price-v16'")
        s = once(s, 'if x==MARKER or x==OLD_MARKER or x=="paperLantern"', 'if x==MARKER or x==CUP_MARKER or x==OLD_MARKER or x=="paperLantern"')
        s = once(s, 'if x==MARKER or x=="teaCup"', 'if x==MARKER or x==CUP_MARKER or x=="teaCup"')
        s = once(s, 'local function samePrice(a,b)', '''local function hasPhoneReserved(x,seen)
 if x==MARKER or x=="deskPhone" or x=="phoneDisconnected" or x=="phoneChoice" then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if hasPhoneReserved(k,seen) or hasPhoneReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function samePrice(a,b)''')
        s = once(s, "  elseif type(raw)=='table' and raw.phase==nil and raw.format==OLD_MARKER and not hasCupReserved(raw) then", "  elseif type(raw)=='table' and raw.phase==nil and raw.format==CUP_MARKER and not hasPhoneReserved(raw) then\n   outer=copy(raw) outer.format=MARKER source=copy(raw.source) entries=copy(raw.entries)\n  elseif type(raw)=='table' and raw.phase==nil and raw.format==OLD_MARKER and not hasCupReserved(raw) and not hasPhoneReserved(raw) then")
        s = once(s, 'not hasReserved(raw) and not hasCupReserved(raw) then', 'not hasReserved(raw) and not hasCupReserved(raw) and not hasPhoneReserved(raw) then')
        return once(s, 'if state.itemId=="teaCup" and state.phase~="waiting" then return nil end', 'if (state.itemId=="teaCup" or state.itemId=="deskPhone") and state.phase~="waiting" then return nil end')
    return s

parser = argparse.ArgumentParser()
parser.add_argument('--check', action='store_true')
args = parser.parse_args()
results = {p.name: transform(p.name.split('.')[0], p.read_text()) for p in SOURCE.glob('*.luau')}
if args.check:
    if not OUT.exists() or set(results) != {p.name for p in OUT.iterdir()}:
        raise SystemExit('generated file list differs')
    for name, contents in results.items():
        if (OUT / name).read_text() != contents:
            raise SystemExit('generated file differs: ' + name)
    print('Phone generation matches the pinned cup sources')
else:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, contents in results.items():
        (OUT / name).write_text(contents)
