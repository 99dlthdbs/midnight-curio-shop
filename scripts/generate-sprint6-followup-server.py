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
        return once(s,'\telseif action == "compassOpen"','\telseif action == "followup" then\n        return applyFollowup(state,value)\n\telseif action == "compassOpen"')
    if name in ('VersionedActive','VersionedRecovery'):
        return once(s,'    if action == "deleteList" then','''    if action == "followup" and (type(value)~="table" or type(value.token)~="string" or value.token=="" or value.token~=session.storyToken or value.token~=session.state.curioPriceRef) then
        return {ok=false,state=copy(session.state),message="이 거래의 사연을 확인할 수 없어요."}
    end
    if action == "deleteList" then''')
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
