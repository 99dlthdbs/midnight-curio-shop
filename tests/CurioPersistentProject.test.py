import copy, json
from pathlib import Path
root=Path(__file__).resolve().parent.parent
for original,candidate,server in (("three-day.project.json","persistent.project.json","CurioPersistentActive.server.luau"),("recovery.project.json","persistent-recovery.project.json","CurioPersistentRecovery.server.luau")):
    base=json.loads((root/original).read_text())
    new=json.loads((root/candidate).read_text())
    assert new["tree"]["ServerScriptService"]["CurioServer"]["$path"] == "src/server/" + server
    assert new["tree"]["ReplicatedStorage"]["CurioPersistentEnvelope"]["$path"] == "src/server/CurioPersistentEnvelope.luau"
    normalized=copy.deepcopy(new)
    normalized["tree"]["ServerScriptService"]["CurioServer"]=base["tree"]["ServerScriptService"]["CurioServer"]
    del normalized["tree"]["ReplicatedStorage"]["CurioPersistentEnvelope"]
    assert normalized == base
print("Persistent candidate projects only change the server and add the codec")
