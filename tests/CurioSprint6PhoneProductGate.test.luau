local fs,luau=require('@lune/fs'),require('@lune/luau')
local code=fs.readFile('tests/CurioSprint6CupInventoryGate.test.luau')
code=code:gsub('review/sprint6%-cup%-inventory/Bootstrap.luau','review/sprint6-phone-product/Bootstrap.luau')
code=code:gsub("'CupPendingSelection'} do assets", "'CupPendingSelection','PhoneLayout'} do assets")
code=code:gsub("'Launcher','PriceView'} do products", "'Launcher','PriceView','Phone'} do products")
code=code:gsub("'Sprint6CupTemplate','Sprint6LanternTemplate'", "'Sprint6CupTemplate','Sprint6PhoneTemplate','Sprint6LanternTemplate'")
code=code:gsub("'CupCandidate','CupLayout','CupPendingSelection','Candidate'", "'CupCandidate','CupLayout','CupPendingSelection','PhoneLayout','Candidate'")
luau.load(code,{environment={require=function(n) return require(n) end}})()
for _,name in {'Phone','Cup','Lantern','Legacy','Launcher'} do
 luau.load(fs.readFile('review/sprint6-phone-product/'..name..'.client.luau'))
end
print('Phone product client sources compile and bootstrap remains closed')
