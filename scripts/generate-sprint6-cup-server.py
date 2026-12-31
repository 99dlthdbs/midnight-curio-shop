#!/usr/bin/env python3
"""Generate a private, disabled cup server candidate from pinned PR101 sources."""
import argparse
import difflib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'review/sprint6-cup-server/generated'

def once(source, old, new):
    if source.count(old) != 1:
        raise ValueError('unexpected anchor: ' + old[:100])
    return source.replace(old, new, 1)

def rules(source):
    source = once(source, 's.itemId ~= "paperLantern" then', 's.itemId ~= "paperLantern" and s.itemId ~= "teaCup" then')
    source = once(source, 'return Rules.itemId(state) == "paperLantern" and "종이 등" or (', 'return Rules.itemId(state) == "teaCup" and "찻잔" or Rules.itemId(state) == "paperLantern" and "종이 등" or (')
    anchor = '\tfor _, key in { "owned", "hiddenMark", "hiddenRepair", "observed", "stable" } do'
    source = once(source, anchor, '\tif s.itemId == "teaCup" and s.cupWater ~= nil and type(s.cupWater) ~= "boolean" then return false end\n\tif s.itemId == "teaCup" and s.phase == "waiting" and s.cupWater then return false end\n'+anchor)
    source = once(source, '\t\tstate.estimate, state.purchasePrice, state.salePrice = nil, nil, nil', '\t\tstate.cupWater = nil\n\t\tstate.estimate, state.purchasePrice, state.salePrice = nil, nil, nil')
    anchor = '\tif (s.disclosed.mark and not s.discovered.mark) or (s.disclosed.repair and not s.discovered.repair) then return false end'
    source = once(source, anchor, anchor+'\n\tif s.itemId == "teaCup" and s.discovered.repair and s.cupWater ~= true then return false end')
    anchor = '\telseif action == "answer" and state.phase == "inspect" then'
    inject = '''\telseif action == "cupPour" and state.phase == "inspect" and Rules.itemId(state) == "teaCup" and value == nil then
        state.cupWater = true
        return true, "물은 절반 높이이며 받침은 말라 있어요."
    elseif action == "answer" and state.phase == "inspect" and Rules.itemId(state) == "teaCup" then
        if type(value) ~= "table" or (value.clue ~= "mark" and value.clue ~= "repair") then return fail("이 단서는 알 수 없어요.") end
        if state.discovered[value.clue] then return fail("이미 찾은 단서예요.") end
        if value.clue == "repair" and state.cupWater ~= true then return fail("먼저 물을 부어 주세요.") end
        local right = value.clue == "mark" and "crack" or "holds"
        local wrong = value.clue == "mark" and "noCrack" or "leaks"
        if value.answer ~= right and value.answer ~= wrong then return fail("보기에서 골라주세요.") end
        if value.answer == wrong then state.appraisalMistakes = (state.appraisalMistakes or 0) + 1; return true, "다시 살펴보세요." end
        state.discovered[value.clue] = true
        return true, value.clue == "mark" and "잔에 금이 보여요." or "물이 새지 않아요. 음용 안전은 알 수 없어요."
'''
    return once(source, anchor, inject+anchor)

def transform(name, source):
    if name in ('CurioRules', 'PriceRulesFactory'):
        return rules(source)
    if name == 'CurioPersistentEnvelope':
        source = once(source, '{"musicBox", "pocketWatch", "paperLantern"}', '{"musicBox", "pocketWatch", "paperLantern", "teaCup"}')
        return once(source, 'id == "musicBox" or id == "pocketWatch" or id == "paperLantern"', 'id == "musicBox" or id == "pocketWatch" or id == "paperLantern" or id == "teaCup"')
    if name in ('CurioInstanceEnvelope', 'CurioPendingEnvelope', 'CurioPendingActions'):
        if name == 'CurioInstanceEnvelope':
            source = once(source, 'if item ~= "musicBox" and item ~= "pocketWatch" and item ~= "paperLantern"', 'if item ~= "musicBox" and item ~= "pocketWatch" and item ~= "paperLantern" and item ~= "teaCup"')
            return once(source, 'r.item ~= "paperLantern"', 'r.item ~= "paperLantern" and r.item ~= "teaCup"')
        return once(source, '~= "paperLantern"', '~= "paperLantern" and '+{'CurioPendingEnvelope':'r.origin.itemId','CurioPendingActions':'state.itemId'}[name]+' ~= "teaCup"')
    if name == 'CurioStoryEnvelope': return source.replace('trade.itemId=="paperLantern"', 'trade.itemId=="paperLantern" or trade.itemId=="teaCup"')
    if name == 'CurioIssuedEnvelope': return source.replace('e.item~="paperLantern"', 'e.item~="paperLantern" and e.item~="teaCup"')
    if name in ('VersionedActive', 'VersionedRecovery'):
        source=source.replace('paperLantern = 0}', 'paperLantern = 0, teaCup = 0}')
        source=source.replace('{"musicBox", "pocketWatch", "paperLantern"}', '{"musicBox", "pocketWatch", "paperLantern", "teaCup"}')
        source=source.replace('session.exhibitionLedger.types.paperLantern or #', 'session.exhibitionLedger.types.paperLantern or session.exhibitionLedger.types.teaCup or #')
        source=source.replace('selected ~= "paperLantern")', 'selected ~= "paperLantern" and selected ~= "teaCup")')
        source=source.replace('nextState.itemId == "paperLantern")', 'nextState.itemId == "paperLantern" or nextState.itemId == "teaCup")')
        return source
    if name == 'PriceSession':
        source=once(source, "local MARKER='curio-sprint6-price-v15'", "local MARKER='curio-cup-price-v16'\nlocal OLD_MARKER='curio-sprint6-price-v15'")
        source=once(source, 'if x==MARKER or x=="paperLantern" then return true end', 'if x==MARKER or x==OLD_MARKER or x=="paperLantern" then return true end')
        source=once(source, 'local function samePrice(a,b)', '''local function hasCupReserved(x,seen)
 if x==MARKER or x=="teaCup" or x=="cupWater" then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if hasCupReserved(k,seen) or hasCupReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function samePrice(a,b)''')
        anchor="  elseif type(raw)=='table' and not hasReserved(raw) then source=copy(raw) entries={}"
        source=once(source, anchor, "  elseif type(raw)=='table' and raw.phase==nil and raw.format==OLD_MARKER and not hasCupReserved(raw) then\n   outer=copy(raw) outer.format=MARKER source=copy(raw.source) entries=copy(raw.entries)\n  elseif type(raw)=='table' and not hasReserved(raw) and not hasCupReserved(raw) then source=copy(raw) entries={}")
        source=once(source, '   if token==nil then return legacy end', '   if token==nil then\n    if state.itemId=="teaCup" and state.phase~="waiting" then return nil end\n    return legacy\n   end')
        return source
    return source

def generate():
    output={}
    for path in (ROOT/'src/server/sprint6/generated').glob('*.luau'):
        if path.name in ('Active.server.luau','Recovery.server.luau','Legacy.client.luau'): continue
        output[path.name]=transform(path.stem,path.read_text())
    for name in ('PriceRulesFactory','PriceSession'):
        output[name+'.luau']=transform(name,(ROOT/'src/server/sprint6/versioned'/f'{name}.luau').read_text())
    for mode in ('Active','Recovery'):
        name='Versioned'+mode
        output[name+'.server.luau']=transform(name,(ROOT/'src/server/sprint6/versioned'/(name+'.server.luau')).read_text())
    return output

p=argparse.ArgumentParser(); p.add_argument('--check', action='store_true'); args=p.parse_args()
result=generate()
if args.check:
    if not OUT.exists() or set(result)!={p.name for p in OUT.iterdir()}: raise SystemExit('cup server candidate file list differs')
    for name,text in result.items():
        old=(OUT/name).read_text()
        if old!=text:
            print(''.join(difflib.unified_diff(old.splitlines(True),text.splitlines(True))))
            raise SystemExit('cup server candidate is stale')
    print('Cup server candidate matches source transforms')
else:
    OUT.mkdir(parents=True,exist_ok=True)
    for name,text in result.items(): (OUT/name).write_text(text)
