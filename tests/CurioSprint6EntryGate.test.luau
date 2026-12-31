local fs,luau=require('@lune/fs'),require('@lune/luau')
luau.load(fs.readFile('tests/CurioSprint6SpecificGate.test.luau'),{environment={require=function(n) return require(n) end}})()
for _,name in {'Cup','Lantern','Phone','Compass','Legacy','Followup'} do luau.load(fs.readFile('review/sprint6-entry-product/'..name..'.client.luau')) end
luau.load(fs.readFile('review/sprint6-entry-product/SyncBroker.luau'))
print('Item-owned entry clients compile and default trust barrier remains closed')
