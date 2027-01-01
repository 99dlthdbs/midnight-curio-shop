import json
from pathlib import Path
root=Path(__file__).resolve().parent.parent
default=json.loads((root/'default.project.json').read_text())['tree']
assert default['ServerScriptService']['CurioServer']['$path']=='src/server/CurioInstanceActive.server.luau'
assert default['StarterPlayer']['StarterPlayerScripts']['CurioClient']['$path']=='src/client/CurioInstanceClient.client.luau'
assert 'StoryBook' not in default['ServerStorage']['Sprint6Candidate']
for kind in ('review','recovery-review'):
    tree=json.loads((root/('independent-product-'+kind+'.project.json')).read_text())['tree']
    node=tree['ServerStorage']['Sprint6Candidate']
    assert node['StoryBook']['$path']=='review/sprint6-independent/StoryBook.luau'
    assert node['Modules']['CurioIssuedEnvelope']['$path']=='review/sprint6-independent-server/CurioIssuedEnvelope.luau'
    assert node['Modules']['CurioRules']['$path']=='review/sprint6-independent-server/CurioRules.luau'
    assert node['PriceRulesFactory']['$path']=='review/sprint6-independent-server/PriceRulesFactory.luau'
    for mode in ('Active','Recovery'):
        assert node['Production'+mode]['$properties']['Disabled'] is True
        assert node['Production'+mode]['$path']=='review/sprint6-independent-server/Versioned'+mode+'.server.luau'
    assert node['ProductionPolicy']['$path']=='src/server/sprint6/ProductionPolicy.luau'
print('Independent project stays private and default runnable sources remain unchanged')
