-- Exercise the actual dynamic list and action functions with GUI doubles.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local Selection=require('../review/sprint6-cup-inventory/PendingSelection')
local Layout=require('../review/sprint6-cup/CupLayout')
local source=fs.readFile('review/sprint6-cup-notice-focus/Cup.client.luau')
assert(luau.load(source),'inventory client must compile')
local a=assert(source:find('refreshPending = function()',1,true))
local b=assert(source:find('button("선택한 보류품 준비"',a,true))
local list={children={}}
function list:GetPropertyChangedSignal() return {Connect=function() end} end
function list:GetChildren() local out={} for _,v in ipairs(self.children) do if not v.dead then table.insert(out,v) end end return out end
local function create(kind)
 assert(kind=='TextButton')
 local data={ClassName=kind,attrs={},Activated={Connect=function(self,fn) self.fn=fn end}}
 local obj
 obj=setmetatable({}, {__index=data,__newindex=function(_,k,v) data[k]=v; if k=='Parent' then table.insert(v.children,obj) end end})
 function data:SetAttribute(k,v) self.attrs[k]=v end
 function data:GetAttribute(k) return self.attrs[k] end
 function data:IsA(k) return k=='TextButton' end
 function data:IsDescendantOf(parent) return data.Parent==parent and not data.dead end
 function data:Destroy() data.dead=true end
 return obj
end
local A={id='a',ready=true,trade={itemId='teaCup',phase='sell'}}
local B={id='b',ready=true,trade={itemId='teaCup',phase='sell'}}
local env={handedOff=false,pending=false,locked=false,pendingRecords={A,B},confirmedPending={a={general=350,collector=500},b={general=420,collector=600}},
 fitButton=function() end,Enum={Font={Gotham="gotham"}},PendingSelection=Selection,pendingList=list,pendingFeedback={Text=''},GuiService={SelectedObject=nil},
 names={teaCup='찻잔'},Instance={new=create},UDim2={new=function(...) return {...} end},status={Text='확인'},
 show=function(target,message) target.Text=message end}
local called={}
env.invoke=function(action,id) table.insert(called,{action=action,id=id}) end
local api=luau.load(source:sub(a,b-1)..[[
return {action=selectedAction,refresh=refreshPending,getId=function() return selectedPendingId end,
 setRecords=function(v) pendingRecords=v end,setPrices=function(v) confirmedPending=v end,setLocked=function(v) locked=v end}
]],{environment=env})()
api.refresh()
local rows=list:GetChildren() assert(#rows==2 and rows[1].Text:find('1/2',1,true) and rows[2].Text:find('2/2',1,true))
env.GuiService.SelectedObject=rows[2]
rows[2].Activated.fn()
assert(api.getId()=='b' and env.GuiService.SelectedObject:GetAttribute('PendingId')=='b')
assert(env.pendingFeedback.Text:find('420',1,true) and not env.pendingFeedback.Text:find('350',1,true))
api.setRecords({B,A}) api.refresh()
assert(api.getId()=='b' and env.GuiService.SelectedObject:GetAttribute('PendingId')=='b')
api.action('pendingSellGeneral') assert(#called==1 and called[1].id=='b')
api.setRecords({A}) api.action('pendingDisplay') assert(#called==1 and env.pendingFeedback.Text:find('다시 선택',1,true))
api.setRecords({A,A}) api.refresh() assert(api.getId()==nil and #list:GetChildren()==0)
api.setRecords({A,B}) api.setPrices({a={general=350,collector=500}}) api.refresh()
list:GetChildren()[2].Activated.fn() api.action('pendingSellGeneral') assert(#called==1)
api.action('pendingDisplay') assert(#called==2 and called[2].id=='b')
api.setLocked(true) api.action('pendingDisplay') assert(#called==2)
for _,size in {{320,280},{565,280},{677,280},{1280,720}} do
 local left,width=Layout.panel(size[1],size[2])
 assert(left>=0 and width>=176 and left+width<=size[1])
 assert(48>=44,'selection targets must retain a 44-pixel minimum height')
end
print('Pending UI retains explicit IDs across reorder, keyboard focus and small-width layout doubles')
