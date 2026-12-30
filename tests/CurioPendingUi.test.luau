-- Execute the real panel wiring with service and UI doubles, not a rendered Studio view.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioInstanceClient.client.luau")
local marker = assert(source:find("-- Private pending purchases;", 1, true))
local function signal()
    local callbacks = {}
    return {Connect = function(_, fn) table.insert(callbacks, fn) end, fire = function(_, ...) for _, fn in callbacks do fn(...) end end}
end
local function node(kind)
    local data = {kind=kind, children={}, Activated=signal(), SelectionGained=signal(), signals={}, attrs={}, AbsoluteContentSize={Y=0}}
    local object = {}
    return setmetatable(object, {
        __index = function(_, key)
            if key == "SetAttribute" then return function(_, name, value) data.attrs[name]=value end end
            if key == "GetAttribute" then return function(_, name) return data.attrs[name] end end
            if key == "GetPropertyChangedSignal" then return function(_, name) data.signals[name] = data.signals[name] or signal() return data.signals[name] end end
            if key == "IsDescendantOf" then return function(_, ancestor) local at=data.Parent while at do if at == ancestor then return true end at=at.Parent end return false end end
            if key == "IsA" then return function(_, class) return data.kind == class or (class == "GuiObject" and (data.kind == "TextButton" or data.kind == "Frame" or data.kind == "TextLabel" or data.kind == "ScrollingFrame")) end end
            if key == "GetChildren" then return function() return table.clone(data.children) end end
            if key == "_add" then return function(_, child) table.insert(data.children, child) end end
            if key == "_remove" then return function(_, child) for i=#data.children,1,-1 do if data.children[i] == child then table.remove(data.children,i) end end end end
            if key == "FindFirstChild" then return function(_, name) for _, child in data.children do if child.Name == name then return child end end end end
            if key == "Destroy" then return function() data.destroyed = true; if data.Parent then data.Parent:_remove(object) end end end
            return data[key]
        end,
        __newindex = function(_, key, value)
            data[key] = value
            if key == "Parent" and value and value._add then value:_add(object) end
            if data.signals[key] then data.signals[key]:fire() end
        end,
    })
end
local gui = node("ScreenGui")
local stage = node("Frame") stage.Visible = false
local close = node("TextButton") close.Visible, close.Active, close.Selectable = true, true, true
local calls = {}
local deleteCalls = {}
local deleteMode = false
local records = {
    {id="one",ready=true,trade={itemId="musicBox",phase="sell"}},
    {id="two",ready=false,trade={itemId="pocketWatch",phase="night"}},
}
local figma, selection = {pendingRecords=records}, {SelectedObject=nil}
local env = {
    task={spawn=function(fn) fn() end, defer=function(fn) fn() end}, Instance={new=node}, gui=gui, figma=figma, stage=stage, close=close,
    GuiService=selection, palette={cream=1,ink=2,muted=3}, statusMessage="", speech={Text=""},
    UDim={new=function(x,y) return {x=x,y=y} end},
    UDim2={new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end,
        fromOffset=function(x,y) return {xo=x,yo=y} end},
    Enum={SortOrder={LayoutOrder="layout"}, GuiNavigationDirection={None="none"},TextYAlignment={Top="top"}},
    state={version=7}, pending=false, recovering=false,
    setInteractive=function() end,
    invoke=function(action,id)
        if not deleteMode then table.insert(calls,{action,id}) return end
        table.insert(deleteCalls,{action,id})
        if action=="deleteList" then figma.deleteRecords={{id="private-item",item="musicBox"}} end
        if action=="deletePrepare" then figma.deleteProposal={id=id,item="musicBox",nonce="nonce",requestId="request",count=2} end
        if action=="deleteConfirm" then figma.deleteProposal=nil end
        if figma.updateDelete then figma.updateDelete() end
    end,
}
luau.load(source:sub(marker),{environment=env})()
local panel, open = gui:FindFirstChild("PendingPanel"), gui:FindFirstChild("PendingOpen")
assert(open and open.Visible and panel and not panel.Visible)
open.Activated:fire()
assert(panel.Visible)
local list=panel:FindFirstChild("PendingList")
local general, collector, display, prepare
for _,child in list:GetChildren() do
    if child:IsA("TextButton") then
        if child.Name=="pendingSellGeneral" then general=child end
        if child.Name=="pendingSellCollector" then collector=child end
        if child.Name=="pendingDisplay" then display=child end
        if child.Name=="pendingPrepare" then prepare=child end
    end
end
assert(general and collector and display and prepare)
assert(general.Size.yo==44 and prepare.Size.yo==44)
general.Activated:fire() collector.Activated:fire() display.Activated:fire()
assert(#calls==3 and calls[1][1]=="pendingSellGeneral" and calls[1][2]=="one")
assert(calls[2][1]=="pendingSellCollector" and calls[3][1]=="pendingDisplay")
prepare.Activated:fire()
assert(#calls==3, "not-ready item must not send an action")
records[2].ready=true figma.updatePending()
for _,child in list:GetChildren() do if child.Name=="pendingPrepare" then prepare=child end end
prepare.Activated:fire()
assert(#calls==4 and calls[4][1]=="pendingPrepare" and calls[4][2]=="two")
figma.carryActive=true figma.updatePending()
assert(not open.Visible and not panel.Visible, "other pending items must stay hidden while current item is carried")
figma.carryActive=false figma.updatePending()
assert(open.Visible)
assert(source:find('invoke("carryDay", "confirm-close")',1,true))
assert(source:find("남은 손님 없이 마감 확인",1,true))
assert(source:find('button("RestartCarry", "다음 3일 시작", function() invoke("restart") end',1,true))
assert(source:find('if not figma.carryActive then button("Hold"',1,true))
figma.pendingRecords={} figma.updatePending()
assert(not open.Visible and not panel.Visible)
print("Pending UI: private item IDs, selection actions and readiness guards passed with doubles")
-- Private deletion requires an explicit selection, impact screen and separate confirmation.
deleteMode=true
local deleteOpen=gui:FindFirstChild("DeleteOpen") local deletePane=gui:FindFirstChild("DeletePanel")
deleteOpen.Activated:fire()
local cancel=deletePane:FindFirstChild("DeleteCancel") local confirm=deletePane:FindFirstChild("DeleteConfirm")
local impact=deletePane:FindFirstChild("DeleteImpact") local deleteList=deletePane:FindFirstChild("DeleteList")
assert(deletePane.Visible and not confirm.Visible and deleteCalls[1][1]=="deleteList")
confirm.Activated:fire() assert(#deleteCalls==1,"no deletion before selection and review")
local choice=deleteList:FindFirstChild("DeleteChoice") assert(choice and choice.Text:find("private-item",1,true))
choice.Activated:fire()
assert(deleteCalls[2][1]=="deletePrepare" and deleteCalls[2][2]=="private-item" and confirm.Visible)
assert(impact.Text:find("private-item",1,true) and impact.Text:find("복구할 수 없습니다",1,true) and impact.Text:find("비교",1,true) and selection.SelectedObject==cancel)
cancel.Activated:fire() assert(not deletePane.Visible and #deleteCalls==2)
deleteOpen.Activated:fire() choice=deleteList:FindFirstChild("DeleteChoice") choice.Activated:fire()
assert(figma.deleteProposal and deletePane.Visible)
local beforeSwitch=#deleteCalls
stage.Visible=true
assert(#deleteCalls==beforeSwitch, "entering trade must not send a deletion")
assert(not deleteOpen.Visible and not deletePane.Visible and figma.deleteProposal==nil and selection.SelectedObject==close)
local n=#deleteCalls deleteOpen.Activated:fire() assert(#deleteCalls==n, "hidden deletion control must not invoke")
stage.Visible=false assert(deleteOpen.Visible)
deleteOpen.Activated:fire() choice=deleteList:FindFirstChild("DeleteChoice") choice.Activated:fire()
confirm.Activated:fire()
local request=deleteCalls[#deleteCalls] assert(request[1]=="deleteConfirm" and request[2].id=="private-item" and request[2].nonce=="nonce" and request[2].requestId=="request")
print("Delete UI: owner selection, impact, cancel and separate confirmation passed with doubles")
