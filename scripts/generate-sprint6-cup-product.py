#!/usr/bin/env python3
"""Generate the existing-item clients with cup routing in an isolated candidate."""
import argparse
import difflib
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'review/sprint6-cup-product'
def once(s,a,b):
    if s.count(a)!=1: raise ValueError('unexpected client anchor: '+a[:100])
    return s.replace(a,b,1)
def legacy():
    s=(ROOT/'src/server/sprint6/versioned/VersionedLegacy.client.luau').read_text()
    anchor='\tlocal wasFound = action == "answer" and state and state.discovered[value.clue]'
    handoff='''\tif result.ok and type(result.state)=="table" and (result.state.itemId=="paperLantern" or result.state.itemId=="teaCup") then
        -- Release camera, controls and local-only world objects before routing.
        if stage.Visible then setOpen(false) end
        if rotationMode then rotationMode:blur() end
        if keyboardEntry then keyboardEntry:windowLost() end
        if stopDrag then stopDrag() end
        if inspectPrompt then inspectPrompt.Enabled=false end
        promptBinding:destroy()
        displayFolder:Destroy()
        gui:Destroy()
        script.Parent:WaitForChild("Sprint6Handoff"):Fire(script)
        return
    end
'''
    s=once(s,anchor,handoff+anchor)
    s=once(s,'entry.item == "pocketWatch" or entry.item == "paperLantern")','entry.item == "pocketWatch" or entry.item == "paperLantern" or entry.item == "teaCup")')
    s=once(s,'(entry.item == "paperLantern" and "종이 등" or (', '(entry.item == "teaCup" and "찻잔" or entry.item == "paperLantern" and "종이 등" or (')
    s=once(s,'local item = entry.item == "paperLantern" and require(ReplicatedStorage:WaitForChild("PaperLanternModel")).create() or (original and original:Clone())',
        'local item = entry.item == "teaCup" and require(ReplicatedStorage:WaitForChild("CupModel")).create() or entry.item == "paperLantern" and require(ReplicatedStorage:WaitForChild("PaperLanternModel")).create() or (original and original:Clone())')
    s=once(s,'(entry.itemId == "paperLantern" and "종이 등" or (','(entry.itemId == "teaCup" and "찻잔" or entry.itemId == "paperLantern" and "종이 등" or (')
    s=once(s,'proposal.item=="paperLantern" and "종이 등" or (','proposal.item=="teaCup" and "찻잔" or proposal.item=="paperLantern" and "종이 등" or (')
    s=once(s,'(record.item=="paperLantern" and "종이 등 · " or (','(record.item=="teaCup" and "찻잔 · " or record.item=="paperLantern" and "종이 등 · " or (')
    return s
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
path=OUT/'Legacy.client.luau'; result=legacy()
if args.check:
    old=path.read_text() if path.exists() else ''
    if old!=result:
        print(''.join(difflib.unified_diff(old.splitlines(True),result.splitlines(True))))
        raise SystemExit('cup product legacy candidate stale')
    print('Cup product legacy client matches the reviewed source and handoff transform')
else: path.write_text(result)
