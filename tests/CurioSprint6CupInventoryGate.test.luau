local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('review/sprint6-cup-inventory/Bootstrap.luau')
local function environment(allow,price,writer,synthetic)
 local writes={}
 local function container()
  local t={children={}}
  function t:FindFirstChild(key) return self.children[key] end
  function t:WaitForChild(key) return assert(self.children[key],key) end
  return t
 end
 local function template(name)
  return {Clone=function()
   local data={Name=name,Disabled=true}
   return setmetatable({}, {__index=data,__newindex=function(_,key,value)
    data[key]=value
    if key=='Parent' then value.children[data.Name]=data; table.insert(writes,data.Name) end
   end})
  end}
 end
 local storage,replicated,server,starter,root,assets,products=container(),container(),container(),container(),container(),container(),container()
 storage.children.Sprint6Candidate=root; root.children.ProductionPolicy='policy'
 root.children.Assets=assets; root.children.ProductAssets=products; root.children.Modules=template('Modules')
 root.children.ProductionActive=template('ProductionActive');root.children.ProductionRecovery=template('ProductionRecovery')
 for _,name in {'PaperLanternModel','Candidate','PreviewDrag','CupCandidate','CupLayout','CupModel','CupPendingSelection'} do assets.children[name]=template(name) end
 for _,name in {'Cup','Lantern','Legacy','Launcher','PriceView'} do products.children[name]=template(name) end
 starter.children.CurioClient={Disabled=false}
 local services={ServerStorage=storage,ReplicatedStorage=replicated,ServerScriptService=server,
  RunService={IsStudio=function() return false end},Players={GetPlayers=function() return {} end},
  StarterPlayer={WaitForChild=function() return starter end}}
 local env={game={GetService=function(_,name) return assert(services[name],name) end},require=function()
  return {allow=function() return allow end,priceVersionReady=function() return price end,writerExclusionReady=function() return writer end}
 end}
 local code=source
 if synthetic then
  code=code:gsub('PRICE_VERSION_CONTRACT_IMPLEMENTED = false','PRICE_VERSION_CONTRACT_IMPLEMENTED = true',1)
  code=code:gsub('APPROVED_PRICE_VERSION = nil','APPROVED_PRICE_VERSION = "fixture"',1)
 end
 return luau.load(code,{environment=env})(),writes,replicated,starter
end
for _,g in {{false,true,true},{true,false,true},{true,true,false},{true,true,true}} do
 local b,w=environment(g[1],g[2],g[3],false)
 assert(not pcall(b.start,'active') and #w==0,'unapproved default must not expose any asset')
end
for _,mode in {'active','recovery'} do
 local b,w,replicated,starter=environment(true,true,true,true)
 assert(pcall(b.start,mode))
 for _,name in {'Sprint6CupTemplate','Sprint6LanternTemplate','Sprint6LegacyTemplate','CupModel','PaperLanternModel','Sprint6Modules'} do
  assert(replicated.children[name],name)
 end
 for _,name in {'CupCandidate','CupLayout','CupPendingSelection','Candidate','PreviewDrag','Sprint6PriceView','ThreeDayLauncher'} do assert(starter.children[name],name) end
 assert(starter.children.CurioClient.Disabled and #w>0)
end
print('Cup bootstrap remains closed by default and synthetic asset routing works in both modes')
