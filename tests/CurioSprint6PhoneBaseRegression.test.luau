-- Run the existing four-item server contract against the new generated candidate.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local code=fs.readFile('tests/CurioSprint6CupServer.test.luau')
code=code:gsub('review/sprint6%-cup%-server/generated/', 'review/sprint6-phone-server/generated/')
code=code:gsub('curio%-cup%-price%-v16', 'curio-phone-price-v17')
luau.load(code,{environment={require=function(n) return require(n) end}})()
