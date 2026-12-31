"""Confirm the alternate review projects retain all default release gates."""
import json
from pathlib import Path

root=Path(__file__).resolve().parent.parent
for name, mode in [('cup-product-review.project.json','active'),('cup-product-recovery-review.project.json','recovery')]:
    tree=json.loads((root/name).read_text())['tree']
    candidate=tree['ServerStorage']['Sprint6Candidate']
    assert candidate['ProductionPolicy']['$path']=='src/server/sprint6/ProductionPolicy.luau'
    assert candidate['PriceRegistry']['$path']=='src/server/sprint6/versioned/PriceRegistry.luau'
    assert candidate['ProductionBootstrap']['$path']=='src/server/sprint6/versioned/VersionedBootstrap.luau'
    for server in ('Active','Recovery'):
        assert candidate['Production'+server]['$properties']['Disabled'] is True
        source=(root/candidate['Production'+server]['$path']).read_text()
        assert 'local HISTORICAL_PRICE_CONTRACT_READY = false' in source
        assert source.index('if not Policy.allow()') < source.index('GetDataStore(')
    source=(root/tree['ServerScriptService']['CurioServer']['$path']).read_text()
    assert 'local SPRINT6_PRODUCT_CANDIDATE = false' in source
    assert 'local SPRINT6_STUDIO_PREVIEW = false' in source
    assert 'Sprint6Modules' not in tree['ReplicatedStorage']
print('Cup alternate projects preserve private server assets and closed release gates')
