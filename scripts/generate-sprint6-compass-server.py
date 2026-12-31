#!/usr/bin/env python3
"""Derive an isolated v18 candidate from the disabled v17 phone server."""
import argparse
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / 'review/sprint6-phone-server/generated'
OUT = ROOT / 'review/sprint6-compass-server/generated'

def once(s, old, new):
    if s.count(old) != 1:
        raise ValueError(f'anchor count {s.count(old)}: {old!r}')
    return s.replace(old, new, 1)

def transform(name, s):
    if name in ('CurioRules', 'PriceRulesFactory'):
        s = once(s, 's.itemId ~= "deskPhone" then', 's.itemId ~= "deskPhone" and s.itemId ~= "compass" then')
        s = once(s, 'return Rules.itemId(state) == "deskPhone" and "탁상전화" or', 'return Rules.itemId(state) == "compass" and "나침반" or Rules.itemId(state) == "deskPhone" and "탁상전화" or')
        s = once(s, '\tif s.itemId == "deskPhone" then', '''\tif s.itemId == "compass" then
        if s.compassOpen ~= nil and type(s.compassOpen) ~= "boolean" then return false end
        if s.compassLid ~= nil and type(s.compassLid) ~= "boolean" then return false end
        if s.compassNeedle ~= nil and type(s.compassNeedle) ~= "boolean" then return false end
        if s.compassChoice ~= nil and s.compassChoice ~= "tell" and s.compassChoice ~= "together" then return false end
        if type(s.discovered) ~= "table" or s.discovered.repair then return false end
        if (s.compassLid or s.compassNeedle) and not s.compassOpen then return false end
        if s.discovered.mark and not (s.compassLid and s.compassNeedle) then return false end
        if s.compassChoice and not s.discovered.mark then return false end
        if s.phase == "waiting" and (s.compassOpen or s.compassLid or s.compassNeedle or s.compassChoice) then return false end
    elseif s.compassOpen ~= nil or s.compassLid ~= nil or s.compassNeedle ~= nil or s.compassChoice ~= nil then return false end
\tif s.itemId == "deskPhone" then''')
        s = once(s, 'state.phoneDisconnected, state.phoneChoice = nil, nil', 'state.phoneDisconnected, state.phoneChoice = nil, nil\n        state.compassOpen, state.compassLid, state.compassNeedle, state.compassChoice = nil, nil, nil, nil')
        s = once(s, '\telseif action == "phoneDisconnect"', '''\telseif action == "compassOpen" and state.phase == "inspect" and Rules.itemId(state) == "compass" and value == nil then
        state.compassOpen = true
        return true, "덮개를 열었어요. 덮개와 바늘을 각각 살펴보세요."
    elseif action == "compassInspect" and state.phase == "inspect" and Rules.itemId(state) == "compass" then
        if not state.compassOpen or (value ~= "lid" and value ~= "needle") then return fail("먼저 덮개를 열고 살펴볼 곳을 골라 주세요.") end
        if value == "lid" then state.compassLid = true else state.compassNeedle = true end
        return true, value == "lid" and "덮개 화살표: ↑ 위쪽" or "바늘 끝: ← 왼쪽"
    elseif action == "compassChoice" and state.phase == "inspect" and Rules.itemId(state) == "compass" then
        if not state.discovered.mark or (value ~= "tell" and value ~= "together") then return fail("먼저 두 방향을 비교해 주세요.") end
        state.compassChoice = value
        return true, value == "tell" and "두 방향을 말해요. 손님은 동생에게 전하기로 해요." or "동생과 함께 다시 보자고 말해요. 손님은 나중에 같이 정하기로 해요."
    elseif action == "answer" and state.phase == "inspect" and Rules.itemId(state) == "compass" then
        if type(value) ~= "table" or value.clue ~= "mark" or (value.answer ~= "same" and value.answer ~= "different") then return fail("보기에서 골라 주세요.") end
        if not state.compassLid or not state.compassNeedle then return fail("두 방향을 각각 살펴보세요.") end
        if state.discovered.mark then return fail("이미 비교했어요.") end
        if value.answer == "same" then state.appraisalMistakes = (state.appraisalMistakes or 0) + 1; return true, "두 방향을 다시 비교해 보세요." end
        state.discovered.mark = true
        return true, "두 방향이 달라요. 어느 쪽이 길을 알려 주는지는 확인하지 못했어요."
\telseif action == "phoneDisconnect"''')
        s = once(s, 'return true, Rules.itemId(state) == "deskPhone" and "전화를', 'return true, Rules.itemId(state) == "compass" and "나침반의 두 방향을 다시 살펴봤어요." or Rules.itemId(state) == "deskPhone" and "전화를')
        return s
    if name == 'CurioPersistentEnvelope':
        s = once(s, '"teaCup", "deskPhone"}', '"teaCup", "deskPhone", "compass"}')
        return once(s, 'id == "deskPhone" then', 'id == "deskPhone" or id == "compass" then')
    if name in ('CurioInstanceEnvelope', 'CurioPendingEnvelope', 'CurioPendingActions'):
        field = {'CurioInstanceEnvelope':'item', 'CurioPendingEnvelope':'r.origin.itemId', 'CurioPendingActions':'state.itemId'}[name]
        if name == 'CurioInstanceEnvelope':
            s = once(s, 'r.item ~= "deskPhone")', 'r.item ~= "deskPhone" and r.item ~= "compass")')
        end = ')' if name == 'CurioPendingEnvelope' else ' then'
        return once(s, field + ' ~= "deskPhone"' + end, field + ' ~= "deskPhone" and ' + field + ' ~= "compass"' + end)
    if name == 'CurioStoryEnvelope':
        return once(s, 'trade.itemId=="deskPhone"', 'trade.itemId=="deskPhone" or trade.itemId=="compass"')
    if name == 'CurioIssuedEnvelope':
        return once(s, 'e.item~="deskPhone"', 'e.item~="deskPhone" and e.item~="compass"')
    if name in ('VersionedActive', 'VersionedRecovery'):
        s = s.replace('deskPhone = 0}', 'deskPhone = 0, compass = 0}')
        s = once(s, '"teaCup", "deskPhone"}', '"teaCup", "deskPhone", "compass"}')
        s = once(s, 'session.exhibitionLedger.types.deskPhone or #', 'session.exhibitionLedger.types.deskPhone or session.exhibitionLedger.types.compass or #')
        s = once(s, 'selected ~= "deskPhone")', 'selected ~= "deskPhone" and selected ~= "compass")')
        return once(s, 'nextState.itemId == "deskPhone")', 'nextState.itemId == "deskPhone" or nextState.itemId == "compass")')
    if name == 'PriceSession':
        s = once(s, "local MARKER='curio-phone-price-v17'", "local MARKER='curio-compass-price-v18'\nlocal PHONE_MARKER='curio-phone-price-v17'")
        s = once(s, 'if x==MARKER or x==CUP_MARKER or x==OLD_MARKER', 'if x==MARKER or x==PHONE_MARKER or x==CUP_MARKER or x==OLD_MARKER')
        s = once(s, 'if x==MARKER or x==CUP_MARKER or x=="teaCup"', 'if x==MARKER or x==PHONE_MARKER or x==CUP_MARKER or x=="teaCup"')
        s = once(s, 'if x==MARKER or x=="deskPhone"', 'if x==MARKER or x==PHONE_MARKER or x=="deskPhone"')
        s = once(s, 'local function samePrice(a,b)', '''local function hasCompassReserved(x,seen)
 if x==MARKER or x=="compass" or x=="compassOpen" or x=="compassLid" or x=="compassNeedle" or x=="compassChoice" then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if hasCompassReserved(k,seen) or hasCompassReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function samePrice(a,b)''')
        s = once(s, "  elseif type(raw)=='table' and raw.phase==nil and raw.format==CUP_MARKER and not hasPhoneReserved(raw) then", "  elseif type(raw)=='table' and raw.phase==nil and raw.format==PHONE_MARKER and not hasCompassReserved(raw) then\n   outer=copy(raw) outer.format=MARKER source=copy(raw.source) entries=copy(raw.entries)\n  elseif type(raw)=='table' and raw.phase==nil and raw.format==CUP_MARKER and not hasPhoneReserved(raw) and not hasCompassReserved(raw) then")
        s = once(s, "raw.format==OLD_MARKER and not hasCupReserved(raw) and not hasPhoneReserved(raw) then", "raw.format==OLD_MARKER and not hasCupReserved(raw) and not hasPhoneReserved(raw) and not hasCompassReserved(raw) then")
        s = once(s, 'and not hasReserved(raw) and not hasCupReserved(raw) and not hasPhoneReserved(raw) then', 'and not hasReserved(raw) and not hasCupReserved(raw) and not hasPhoneReserved(raw) and not hasCompassReserved(raw) then')
        return once(s, 'state.itemId=="deskPhone") and state.phase', 'state.itemId=="deskPhone" or state.itemId=="compass") and state.phase')
    return s

p=argparse.ArgumentParser(); p.add_argument('--check', action='store_true'); args=p.parse_args()
results={f.name:transform(f.name.split('.')[0],f.read_text()) for f in SOURCE.glob('*.luau')}
if args.check:
    if not OUT.exists() or set(results)!={f.name for f in OUT.iterdir()}: raise SystemExit('generated file list differs')
    for name,data in results.items():
        if (OUT/name).read_text()!=data: raise SystemExit('generated file differs: '+name)
    print('Compass candidate matches phone sources')
else:
    OUT.mkdir(parents=True, exist_ok=True)
    for name,data in results.items(): (OUT/name).write_text(data)
