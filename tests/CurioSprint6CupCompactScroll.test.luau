-- Actual request/response scroll logic with controlled timing and focus doubles.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('review/sprint6-cup-compact/Cup.client.luau')
local a=assert(source:find('requestExhibition=function()',1,true))
local b=assert(source:find('\nrefresh()\ninvoke("get")',a,true))
local event={Connect=function(self,fn) self.fn=fn end}
local sent=0 local deferred,timers={},{}
local taskMock={defer=function(fn) table.insert(deferred,fn) end,delay=function(_,fn) table.insert(timers,fn) end,wait=function() end}
local panel={AbsolutePosition={Y=42},AbsoluteSize={Y=224},AbsoluteCanvasSize={Y=1224},CanvasPosition={X=0,Y=300}}
local view={Parent=true,AbsolutePosition={Y=742}}
local focus={IsDescendantOf=function(_,node) return node==panel end}
local gui={SelectedObject=focus}
local env={revealSequence=0,inputRevision=0,handedOff=false,exhibitionView=view,panel=panel,GuiService=gui,
 exhibition={OnClientEvent=event,FireServer=function(_,action) assert(action=='view');sent+=1 end},
 exhibitionStatus={Text=''},exhibitionList={GetChildren=function() return {} end},task=taskMock,
 Vector2={new=function(x,y) return {X=x,Y=y} end}}
local code=source:sub(a,b-1)..'\nreturn {request=requestExhibition,setRevision=function(x) inputRevision=x end}'
local api=luau.load(code,{environment=env})()
api.request() assert(sent==1)
event.fn({},false,false,{}) assert(#deferred==1)
table.remove(deferred,1)()
assert(panel.CanvasPosition.Y==1000 and gui.SelectedObject==view)
panel.CanvasPosition.Y=10 event.fn({},false,false,{}) assert(#deferred==0 and panel.CanvasPosition.Y==10)
-- Scrolling or moving focus while waiting must not be overridden.
gui.SelectedObject=focus api.request() api.setRevision(1) event.fn({},false,false,{})
table.remove(deferred,1)() assert(panel.CanvasPosition.Y==10 and gui.SelectedObject==focus)
api.request() gui.SelectedObject={} event.fn({},false,false,{})
table.remove(deferred,1)() assert(panel.CanvasPosition.Y==10)
-- An unanswered request expires rather than reacting to a much later update.
gui.SelectedObject=focus api.request() timers[#timers]() event.fn({},false,false,{}) assert(#deferred==0)
assert(source:find('if invoke("display") then requestExhibition()',1,true))
assert(source:find('if success and action=="pendingDisplay" then requestExhibition()',1,true))
print('Exhibition reveal follows explicit requests, preserves later scroll/focus and expires')
