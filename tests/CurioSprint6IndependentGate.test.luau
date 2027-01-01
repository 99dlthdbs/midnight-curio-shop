local fs,luau=require('@lune/fs'),require('@lune/luau')
local policy=luau.load(fs.readFile('src/server/sprint6/ProductionPolicy.luau'))()
assert(not policy.allow() and not policy.priceVersionReady() and not policy.writerExclusionReady() and policy.nextStory('musicBox',{})==nil)
for _,mode in {'Active','Recovery'} do
 local calls={}
 local env={game={GetService=function(_,name)
  table.insert(calls,name) assert(name=='ServerStorage')
  return {WaitForChild=function() return {WaitForChild=function() return 'policy' end} end}
 end},require=function() return {allow=function() return true end,priceVersionReady=function() return true end,writerExclusionReady=function() return true end} end}
 luau.load(fs.readFile('review/sprint6-independent-server/Versioned'..mode..'.server.luau'),{environment=env})()
 assert(#calls==1,'independent historical-price gate must stop before storage')
end
print('Independent candidate policy and historical-price gate remain closed')
