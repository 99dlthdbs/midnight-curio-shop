-- Render the actual event callback using GUI/model doubles; no Roblox renderer is involved.
local fs,luau,roblox=require('@lune/fs'),require('@lune/luau'),require('@lune/roblox')
local instances={}
local function create(kind)
 local data={ClassName=kind,children={},dead=false}
 local object
 object=setmetatable({}, {__index=data,__newindex=function(_,k,v)
  data[k]=v
  if k=='Parent' and v then table.insert(v.children,object) end
 end})
 function data:IsA(name) return data.ClassName==name end
 function data:GetChildren() local out={} for _,x in ipairs(data.children) do if not x.dead then table.insert(out,x) end end return out end
 function data:Destroy() data.dead=true; for _,x in ipairs(data.children) do x:Destroy() end end
 function data:GetBoundingBox() return roblox.CFrame.new() end
 table.insert(instances,object) return object
end
local ui={new=create}
local env={Instance=ui,Vector3=roblox.Vector3,CFrame=roblox.CFrame,Color3=roblox.Color3,
 Enum={Material={SmoothPlastic='plastic'},Font={Gotham='gotham'}},UDim2={new=function(...) return {...} end,fromOffset=function(...) return {...} end}}
local model=luau.load(fs.readFile('review/sprint6-cup-product/CupModel.luau'),{environment=env})()
local source=fs.readFile('review/sprint6-cup-notice-focus/Cup.client.luau')
local a=assert(source:find('exhibition.OnClientEvent:Connect(function',1,true))
local b=assert(source:find('\nrefresh()\ninvoke("get")',a,true))
local event={Connect=function(self,fn) self.fn=fn end}
local list=create('Frame') local status={Text=''}
env.fitExhibitionRow=function() end;env.CupModel=model;env.exhibition={OnClientEvent=event};env.exhibitionList=list;env.exhibitionStatus=status;env.handedOff=false
env.names={musicBox='오르골',pocketWatch='회중시계',paperLantern='종이 등',teaCup='찻잔'}
luau.load(source:sub(a,b-1),{environment=env})()
event.fn({{name='손님',item='teaCup',ordinal=1},{name='손님',item='musicBox',ordinal=1},
 {name='손님',item='paperLantern',kindOnly=true}},true,false,{{name='내 전시',item='teaCup',ordinal=2}})
local rows=list:GetChildren() assert(#rows==4 and status.Text=='전시 공개 중')
local function find(row,name) for _,x in ipairs(row:GetChildren()) do if x.Name==name then return x end end end
assert(find(rows[1],'CupThumbnail') and find(rows[4],'CupThumbnail'))
assert(not find(rows[2],'CupThumbnail') and find(rows[2],'ExhibitionLabel').Text:find('오르골',1,true))
assert(find(rows[3],'ExhibitionLabel').Text:find('이전 수량 미상',1,true))
assert(find(rows[4],'ExhibitionLabel').Text:find('#2',1,true))
assert(find(rows[1],'CupThumbnail').CurrentCamera and find(rows[4],'CupThumbnail').CurrentCamera)
event.fn({},false,false,'error') assert(#list:GetChildren()==0 and rows[1].dead and status.Text:find('확인하지 못했어요',1,true))
local count=0 for _,x in ipairs(instances) do if x.ClassName=='Model' then count+=1 end end
assert(count==2,'each cup row uses a separate model')
print('Cup exhibition rows render separate thumbnails and replace prior rows in GUI doubles')
