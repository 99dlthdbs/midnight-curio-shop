#!/usr/bin/env python3
"""Derive a new isolated guard without changing earlier pinned QA copies."""
import argparse
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
target=ROOT/'scripts/build-sprint6-independent-guard.py'
s=(ROOT/'scripts/build-sprint6-entry-product-guard.py').read_text()
def once(old,new):
    global s
    if s.count(old)!=1: raise ValueError('anchor '+repr(old)+': '+str(s.count(old)))
    s=s.replace(old,new,1)
once("p=argparse.ArgumentParser();p.add_argument('output'", "p=argparse.ArgumentParser();p.add_argument('--seed-reconfirm',action='store_true');p.add_argument('--story',choices=('first','followup'),default='followup');p.add_argument('output'")
once("out=args.output.resolve()", "out=args.output.resolve()\nif args.seed_reconfirm and args.item not in ('compass','deskPhone','paperLantern'): raise SystemExit('reconfirm seed supports compass, deskPhone or paperLantern')")
once("'entry-product-review.project.json' if args.server=='active' else 'entry-product-recovery-review.project.json'", "'independent-product-review.project.json' if args.server=='active' else 'independent-product-recovery-review.project.json'")
once("'PriceRulesFactory':copy.deepcopy(candidate['PriceRulesFactory'])}", "'PriceRulesFactory':copy.deepcopy(candidate['PriceRulesFactory']),'StoryBook':copy.deepcopy(candidate['StoryBook'])}")
once("ROOT/'review/sprint6-followup-server/generated'/('VersionedActive.server.luau'", "ROOT/'review/sprint6-independent-server'/('VersionedActive.server.luau'")
once("    source=guard.server_source(source,350)", '''    source=guard.server_source(source,350)
    source=guard.once(source,'nextItem=function() return nil end}', 'nextItem=function() return "'+args.item+'" end,nextStory=function(item,history) local n=0 for _,r in ipairs(history.records) do if r.item==item then n+=1 end end local first="'+args.story+'" local second=first=="first" and "followup" or "first" return item..":"..(n%2==0 and first or second) end}')''')
once("    source=guard.once(source,'state.itemId=\"paperLantern\"','state.itemId=\"'+args.item+'\"')", '''    source=guard.once(source,'state.itemId="paperLantern"','state.itemId="'+args.item+'"')
    if args.seed_reconfirm:
        source=guard.once(source,\'''local trial={status="active",day=1,customers=0,sales=0}
  local raw=assert(Envelope.encode(state,trial,Rules,nil,Envelope.freshLedger()))
  local book=assert(PriceSession.open(nil,PriceRegistry.versions(),Rules,PriceFactory,true))
  memory[key]=assert(book.wrap(raw))\''',\'''local clue=state.itemId=="compass" and "mark" or "repair"
  local trial={status="active",day=state.itemId=="deskPhone" and 2 or 3,customers=0,sales=0}
  state.phase="inspect" state.discovered[clue]=true
  if state.itemId=="compass" then state.compassOpen=true state.compassLid=true state.compassNeedle=true end
  if state.itemId=="deskPhone" then state.phoneDisconnected=true end
  local book=assert(PriceSession.open(nil,PriceRegistry.versions(),Rules,PriceFactory,true))
  local token="qa-legacy-"..key assert(book.issue(state,token,"fixture"))
  local request={clue=clue,done=false,token=token}
  local raw=assert(Envelope.encode(state,trial,book.rules,nil,Envelope.freshLedger(),token,false,{}, {},request))
  memory[key]=assert(book.wrap(raw))\''')''')
once("    launcher=tmp/'Launcher.client.luau';launcher.write_text(guard.HEADER+product_source('Launcher'))", "    banner='Studio 검토 전용 · 합성 금액 · 이전 요청 재확인' if args.seed_reconfirm else 'Studio 검토 전용 · 합성 금액 · 같은 물건의 두 사연 반복'\n    launcherText=product_source('Launcher').replace('Studio 검토 전용 · 모든 금액은 합성 시험값',banner)\n    launcher=tmp/'Launcher.client.luau';launcher.write_text(guard.HEADER+launcherText)")
once("serialized.get('ThreeDayLauncher') != guard.HEADER+product_source('Launcher')", "serialized.get('ThreeDayLauncher') != guard.HEADER+launcherText")
once("'Sprint6SyncPresentation','PriceSession','PriceRulesFactory'):", "'Sprint6SyncPresentation','PriceSession','PriceRulesFactory','StoryBook'):")
once("    for name in ('PriceSession','PriceRulesFactory'):\n        if serialized.get(name)!=(ROOT/('review/sprint6-followup-server/generated/'+name+'.luau')).read_text(): raise ValueError('serialized price module mismatch: '+name)", "    if serialized.get('PriceSession')!=(ROOT/'review/sprint6-followup-server/generated/PriceSession.luau').read_text(): raise ValueError('serialized price session mismatch')\n    if serialized.get('PriceRulesFactory')!=(ROOT/'review/sprint6-independent-server/PriceRulesFactory.luau').read_text(): raise ValueError('serialized price rules mismatch')\n    if serialized.get('StoryBook')!=(ROOT/'review/sprint6-independent/StoryBook.luau').read_text(): raise ValueError('serialized story ledger mismatch')")
once("    expectedModules['ReviewEnvelope']=(ROOT/'review/sprint6-followup-server/generated/ReviewEnvelope.luau').read_text()", "    expectedModules['ReviewEnvelope']=(ROOT/'review/sprint6-followup-server/generated/ReviewEnvelope.luau').read_text()\n    expectedModules['CurioIssuedEnvelope']=(ROOT/'review/sprint6-independent-server/CurioIssuedEnvelope.luau').read_text()\n    expectedModules['CurioRules']=(ROOT/'review/sprint6-independent-server/CurioRules.luau').read_text()")
once("tests/CurioSprint6FollowupGuard.test.luau',str(serializedServer),args.item", "tests/CurioSprint6IndependentGuard.test.luau',str(serializedServer),args.item,args.story,'reconfirm' if args.seed_reconfirm else 'normal'")
once("with tempfile.TemporaryDirectory(prefix='phone-product-',dir=out.parent) as folder:", '''subprocess.run(['lune','run','tests/CurioSprint6IndependentServer.test.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6StoryBook.test.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6IndependentUi.test.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6ModalUi.test.luau','review/sprint6-independent-server/Followup.client.luau','entry'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6IndependentGate.test.luau'],cwd=ROOT,check=True)
subprocess.run(['python3','tests/CurioSprint6IndependentProject.test.py'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6SyncUi.test.luau','review/sprint6-independent-server/Followup.client.luau','specific','review/sprint6-independent-server/Phone.client.luau','deskPhone','independent'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6SyncUi.test.luau','review/sprint6-independent-server/Followup.client.luau','specific','review/sprint6-independent-server/Compass.client.luau','compass','independent'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6SyncProjection.test.luau','review/sprint6-independent-server/Cup.client.luau','specific','review/sprint6-independent-server/Lantern.client.luau','independent'],cwd=ROOT,check=True)
with tempfile.TemporaryDirectory(prefix='independent-product-',dir=out.parent) as folder:''')
once("print('Studio-only item-entry fixture:',out)", "print('Studio-only independent fixture:',out)")
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
if args.check:
    if not target.exists() or target.read_text()!=s: raise SystemExit('stale: '+str(target))
    print('Independent guard matches fixed entry guard')
else: target.write_text(s)
