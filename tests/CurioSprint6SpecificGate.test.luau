local fs,luau=require('@lune/fs'),require('@lune/luau')
luau.load(fs.readFile('tests/CurioSprint6ModalGate.test.luau'),{environment={require=function(n) return require(n) end}})()
for _,name in {'Cup','Lantern','Phone','Compass','Legacy','Followup'} do luau.load(fs.readFile('review/sprint6-specific-product/'..name..'.client.luau')) end
luau.load(fs.readFile('review/sprint6-specific-product/SyncPresentation.luau'))
print('Specific summary clients compile with the closed modal bootstrap')
