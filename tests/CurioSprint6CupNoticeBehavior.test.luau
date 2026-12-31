-- Run the real notice and event functions with controlled input, focus and timing.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('review/sprint6-cup-notice/Cup.client.luau')
local n=assert(source:find('local function setNotice(mode)',1,true))
local nend=assert(source:find('local layout = Instance.new',n,true))
local a=assert(source:find('requestExhibition=function()',1,true))
local b=assert(source:find('\nrefresh()\ninvoke("get")',a,true))
local event={Connect=function(self,fn) self.fn=fn end}
local activated={Connect=function(self,fn) self.fn=fn end}
local sent=0 local deferred,timers={},{}
local taskMock={defer=function(fn) table.insert(deferred,fn) end,delay=function(_,fn) table.insert(timers,fn) end,wait=function() end}
local panel={AbsolutePosition={Y=42},AbsoluteSize={Y=224},AbsoluteCanvasSize={Y=1224},CanvasPosition={X=0,Y=300}}
local view={Parent=true,AbsolutePosition={Y=742}}
local focus={IsDescendantOf=function(_,node) return node==panel end}
local gui={SelectedObject=focus}
local notice={Visible=false,Activated=activated}
local env={revealSequence=0,inputRevision=0,handedOff=false,exhibitionView=view,panel=panel,GuiService=gui,notice=notice,
 updatePanelLayout=function() end,
 exhibition={OnClientEvent=event,FireServer=function(_,action) assert(action=='view');sent+=1 end},
 exhibitionStatus={Text=''},exhibitionList={GetChildren=function() return {} end},task=taskMock,
 Vector2={new=function(x,y) return {X=x,Y=y} end}}
local code='local noticeMode\n'..source:sub(n,nend-1)..source:sub(a,b-1)..[[
return {request=requestExhibition,setRevision=function(x) inputRevision=x end, getMode=function() return noticeMode end}
]]
local api=luau.load(code,{environment=env})()
local function runDeferred() assert(#deferred>0); table.remove(deferred,1)() end
-- No intervening input still moves automatically and preserves keyboard access.
api.request() event.fn({},false,false,{}) runDeferred()
assert(sent==1 and panel.CanvasPosition.Y==1000 and gui.SelectedObject==view and not notice.Visible)
-- A user scroll wins, with an explicit reachable result control instead.
panel.CanvasPosition.Y=123 gui.SelectedObject=focus api.request() api.setRevision(1)
event.fn({},false,false,{}) runDeferred()
assert(panel.CanvasPosition.Y==123 and gui.SelectedObject==focus and notice.Visible and api.getMode()=='ready' and notice.Text=='전시 결과 보기')
gui.SelectedObject=notice activated.fn() runDeferred()
assert(not notice.Visible and panel.CanvasPosition.Y==823 and gui.SelectedObject==view)
-- A focus change, or input after the event but before layout, also leaves a notice.
panel.CanvasPosition.Y=77 gui.SelectedObject=focus api.request() gui.SelectedObject={}
event.fn({},false,false,{}) runDeferred() assert(panel.CanvasPosition.Y==77 and notice.Visible)
gui.SelectedObject=focus api.request() event.fn({},false,false,{}) api.setRevision(2) runDeferred()
assert(panel.CanvasPosition.Y==77 and notice.Visible and api.getMode()=='ready')
-- No response causes a retry control; a late update becomes explicit, not an automatic jump.
gui.SelectedObject=focus api.request() timers[#timers]()
assert(notice.Visible and api.getMode()=='waiting' and notice.Text=='전시 다시 확인')
event.fn({},false,false,{}) assert(#deferred==0 and panel.CanvasPosition.Y==77 and api.getMode()=='ready')
-- A busy update is not mistaken for a completed result.
api.request() event.fn({},false,false,false) assert(#deferred==0)
timers[#timers]() assert(api.getMode()=='waiting')
local prior=sent gui.SelectedObject=notice activated.fn() assert(sent==prior+1)
event.fn({},false,false,{}) runDeferred()
assert(not notice.Visible and gui.SelectedObject==view)
-- An unrelated update without a request never steals scroll or opens a notice.
panel.CanvasPosition.Y=10 event.fn({},false,false,{}) assert(#deferred==0 and panel.CanvasPosition.Y==10 and not notice.Visible)
print('Notice preserves user input and provides explicit keyboard-accessible result and retry paths')
