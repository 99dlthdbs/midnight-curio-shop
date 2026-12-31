import json
from pathlib import Path

root=Path(__file__).resolve().parent.parent
for path in ('cup-notice-focus-product-review.project.json','cup-notice-focus-product-recovery-review.project.json'):
    tree=json.loads((root/path).read_text())['tree']; node=tree['ServerStorage']['Sprint6Candidate']
    assert node['ProductionPolicy']['$path']=='src/server/sprint6/ProductionPolicy.luau'
    assert node['PriceRegistry']['$path']=='src/server/sprint6/versioned/PriceRegistry.luau'
    assert node['ProductionBootstrap']['$path']=='review/sprint6-cup-inventory/Bootstrap.luau'
    assert node['Assets']['CupPendingSelection']['$path']=='review/sprint6-cup-inventory/PendingSelection.luau'
    assert node['ProductAssets']['Cup']['$path']=='review/sprint6-cup-notice-focus/Cup.client.luau'
    assert 'CupPendingSelection' not in tree['StarterPlayer']['StarterPlayerScripts']
    for mode in ('Active','Recovery'):
        assert node['Production'+mode]['$properties']['Disabled'] is True
        source=(root/node['Production'+mode]['$path']).read_text()
        assert 'local HISTORICAL_PRICE_CONTRACT_READY = false' in source
    entry=(root/tree['ServerScriptService']['CurioServer']['$path']).read_text()
    assert 'local SPRINT6_PRODUCT_CANDIDATE = false' in entry
    assert 'local SPRINT6_STUDIO_PREVIEW = false' in entry
    for name in ('Sprint6CupTemplate','CupModel','Sprint6Modules'):
        assert name not in tree['ReplicatedStorage']
print('Cup inventory product projects keep default gates and assets private')
