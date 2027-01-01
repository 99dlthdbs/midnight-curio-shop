local fs,luau=require('@lune/fs'),require('@lune/luau')
local code=fs.readFile('tests/CurioSprint6SyncGate.test.luau')
code=code:gsub('review/sprint6%-sync%-product/Bootstrap.luau','review/sprint6-modal-product/Bootstrap.luau')
luau.load(code,{environment={require=function(n) return require(n) end}})()
for _,name in {'Cup','Followup'} do luau.load(fs.readFile('review/sprint6-modal-product/'..name..'.client.luau')) end
luau.load(fs.readFile('review/sprint6-modal-product/SyncBroker.luau'))
print('Modal client templates compile and default release gate remains closed')
