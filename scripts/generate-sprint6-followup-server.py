#!/usr/bin/env python3
"""Derive a closed v19 candidate from the fixed v18 server modules."""
import argparse
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
SOURCE=ROOT/'review/sprint6-compass-server/generated'
OUT=ROOT/'review/sprint6-followup-server/generated'
def once(s,a,b):
    if s.count(a)!=1: raise ValueError(f'anchor {a!r}: {s.count(a)}')
    return s.replace(a,b,1)
def transform(name,s):
    if name in ('CurioRules','PriceRulesFactory'):
        source=(ROOT/'review/sprint6-followup-source/FollowupRules.luau').read_text()
        s=once(s,'function Rules.validState(s)',source+'\nfunction Rules.validState(s)')
        s=once(s,'\tif type(s) ~= "table" then return false end','\tif type(s) ~= "table" then return false end\n    if not validFollowup(s) then return false end')
        s=once(s,'state.compassOpen, state.compassLid, state.compassNeedle, state.compassChoice = nil, nil, nil, nil','state.compassOpen, state.compassLid, state.compassNeedle, state.compassChoice = nil, nil, nil, nil\n        state.curioFollowup = nil')
        s=once(s,'\telseif action == "compassOpen"','\telseif action == "followup" then\n        return applyFollowup(state,value)\n\telseif action == "compassOpen"')
        s=once(s,'\telseif action == "answer" and state.phase == "inspect" then\n\t\tif type(value)', '''\telseif action == "answer" and state.phase == "inspect" and Rules.itemId(state) == "paperLantern" then
        if type(value)~="table" or (value.clue~="mark" and value.clue~="repair") then return fail("이 단서는 알 수 없어요.") end
        if state.discovered[value.clue] then return fail("이미 찾은 단서예요.") end
        local right=value.clue=="mark" and (value.answer=="overlap" or value.answer=="dot-diamond-dot") or value.clue=="repair" and (value.answer=="even" or value.answer=="3")
        local wrong=value.clue=="mark" and (value.answer=="apart" or value.answer=="dot-dot-diamond" or value.answer=="diamond-dot-diamond") or value.clue=="repair" and (value.answer=="uneven" or value.answer=="1" or value.answer=="2")
        if not right and not wrong then return fail("보기에서 골라주세요.") end
        if wrong then state.appraisalMistakes=(state.appraisalMistakes or 0)+1 return true,"다시 살펴보고 골라 보세요." end
        state.discovered[value.clue]=true
        return true,value.clue=="mark" and "발견! 이음새가 겹쳐 있어요." or "발견! 빛이 고르게 나와요."
\telseif action == "answer" and state.phase == "inspect" then
\t\tif type(value)''')
        return s
    if name in ('VersionedActive','VersionedRecovery'):
        s=once(s,'    if action == "deleteList" then','''    if action == "followup" and (type(value)~="table" or type(value.token)~="string" or value.token=="" or value.token~=session.storyToken or value.token~=session.state.curioPriceRef) then
        return {ok=false,state=copy(session.state),message="이 거래의 사연을 확인할 수 없어요."}
    end
    if action == "deleteList" then''')
        s=once(s,'local function publicTrial(session)', '''local function requestedClue(trial,item)
    if not trial or trial.status~="active" then return nil end
    if trial.day==2 then return item=="deskPhone" and "repair" or "mark" end
    if trial.day==3 then return item=="compass" and "mark" or "repair" end
    return nil
end
local function publicTrial(session)''')
        old='local clue=session.trial.status=="active" and (session.trial.day==2 and "mark" or session.trial.day==3 and "repair" or nil)'
        s=once(s,old,'local clue=requestedClue(session.trial,session.state.itemId)\n        local legacy=session.trial.status=="active" and (session.trial.day==2 and "mark" or session.trial.day==3 and "repair" or nil)')
        s=once(s,'not clue or value.clue~=clue or req.clue~=clue','not clue or value.clue~=req.clue or (req.clue~=clue and req.clue~=legacy)')
        s=once(s,'local clue=trial.status=="active" and (trial.day==2 and "mark" or trial.day==3 and "repair" or nil)','local clue=requestedClue(trial,nextState.itemId)')
        s=once(s,'''    elseif nextRequest and action=="answer" and type(value)=="table" and value.clue==nextRequest.clue
        and not session.state.discovered[value.clue] and nextState.discovered[value.clue] then''','''    elseif nextRequest and (action=="answer" or action=="followup")
        and not session.state.discovered[nextRequest.clue] and nextState.discovered[nextRequest.clue] then''')
        s=once(s,'        message="손님: 찾아 줘서 고마워요."', '''        local replies={paperLantern={mark="손님: 이음새가 겹친 걸 알려 줘서 고마워요.",repair="손님: 불빛이 고른 걸 확인해 줘서 고마워요."},compass={mark="손님: 두 방향이 다른 걸 확인해 줘서 고마워요."},deskPhone={repair="손님: 분리 뒤 벨 표시를 확인해 줘서 고마워요."}}
        local itemReplies=replies[nextState.itemId]
        message=itemReplies and itemReplies[nextRequest.clue] or "손님: 찾아 줘서 고마워요."''')
        return s
    if name=='CurioIssuedEnvelope':
        s=once(s,'  if not clue or request.clue~=clue or type(request.done)~="boolean"', '''  local mapped=trial and trial.status=="active" and ((trial.day==3 and trade.itemId=="compass" and "mark") or (trial.day==2 and trade.itemId=="deskPhone" and "repair"))
  if not clue or (request.clue~=clue and request.clue~=mapped) or type(request.done)~="boolean"''')
        return once(s,'or (request.done and not trade.discovered[clue])','or (request.done and not trade.discovered[request.clue])')
    if name=='PriceSession':
        catalog=(ROOT/'src/server/sprint6/versioned/PriceCatalogTransition.luau').read_text()
        s=once(s,'local M={}', 'local Catalog=(function()\n'+catalog+'\nend)()\nlocal M={}')
        s=once(s,'  registry=copy(registry)', '  if not Catalog.compare(registry,registry) then return nil end\n  registry=copy(registry)')
        s=once(s,"local MARKER='curio-compass-price-v18'", "local MARKER='curio-followup-price-v19'\nlocal COMPASS_MARKER='curio-compass-price-v18'")
        s=once(s,'if x==MARKER or x==PHONE_MARKER or x==CUP_MARKER or x==OLD_MARKER','if x==MARKER or x==COMPASS_MARKER or x==PHONE_MARKER or x==CUP_MARKER or x==OLD_MARKER')
        s=once(s,'if x==MARKER or x==PHONE_MARKER or x==CUP_MARKER or x=="teaCup"','if x==MARKER or x==COMPASS_MARKER or x==PHONE_MARKER or x==CUP_MARKER or x=="teaCup"')
        s=once(s,'if x==MARKER or x==PHONE_MARKER or x=="deskPhone"','if x==MARKER or x==COMPASS_MARKER or x==PHONE_MARKER or x=="deskPhone"')
        s=once(s,'if x==MARKER or x=="compass"','if x==MARKER or x==COMPASS_MARKER or x=="compass"')
        s=once(s,'local function samePrice(a,b)', '''local function hasFollowupReserved(x,seen)
 if x==MARKER or x=="curioFollowup" then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if hasFollowupReserved(k,seen) or hasFollowupReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function samePrice(a,b)''')
        s=once(s,"  elseif type(raw)=='table' and raw.phase==nil and raw.format==PHONE_MARKER and not hasCompassReserved(raw) then", "  elseif type(raw)=='table' and raw.phase==nil and raw.format==COMPASS_MARKER and not hasFollowupReserved(raw) then\n   outer=copy(raw) outer.format=MARKER source=copy(raw.source) entries=copy(raw.entries)\n  elseif type(raw)=='table' and raw.phase==nil and raw.format==PHONE_MARKER and not hasCompassReserved(raw) and not hasFollowupReserved(raw) then")
        s=once(s,"raw.format==CUP_MARKER and not hasPhoneReserved(raw) and not hasCompassReserved(raw) then", "raw.format==CUP_MARKER and not hasPhoneReserved(raw) and not hasCompassReserved(raw) and not hasFollowupReserved(raw) then")
        s=once(s,"raw.format==OLD_MARKER and not hasCupReserved(raw) and not hasPhoneReserved(raw) and not hasCompassReserved(raw) then", "raw.format==OLD_MARKER and not hasCupReserved(raw) and not hasPhoneReserved(raw) and not hasCompassReserved(raw) and not hasFollowupReserved(raw) then")
        return once(s,'and not hasReserved(raw) and not hasCupReserved(raw) and not hasPhoneReserved(raw) and not hasCompassReserved(raw) then','and not hasReserved(raw) and not hasCupReserved(raw) and not hasPhoneReserved(raw) and not hasCompassReserved(raw) and not hasFollowupReserved(raw) then')
    return s
p=argparse.ArgumentParser(); p.add_argument('--check',action='store_true'); args=p.parse_args()
files={f.name:transform(f.name.split('.')[0],f.read_text()) for f in SOURCE.glob('*.luau')}
if args.check:
    if not OUT.exists() or set(files)!={f.name for f in OUT.iterdir()}: raise SystemExit('generated file list differs')
    for name,data in files.items():
        if (OUT/name).read_text()!=data: raise SystemExit('stale: '+name)
    print('Followup candidate matches v18 sources')
else:
    OUT.mkdir(parents=True,exist_ok=True)
    for name,data in files.items(): (OUT/name).write_text(data)
