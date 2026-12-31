-- Actual panel code with logical safe-area and focus doubles, not a Studio render.
local fs,luau=require('@lune/fs'),require('@lune/luau')
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720},{1365,768}} do
 local all={} local modal=false local selected=nil local restoredWhileVisible=false
 local function signal() return {Connect=function(self,fn) self.fn=fn end} end
 local function make(kind)
  local d={ClassName=kind,AbsolutePosition={X=0,Y=0},AbsoluteSize={X=size[1],Y=size[2]},Visible=true,Enabled=true,Active=true,Selectable=true,Activated=signal(),Destroying=signal()}
  function d:GetPropertyChangedSignal() return signal() end
  function d:IsA(k) return k==kind or (k=='GuiObject' and (kind=='Frame' or kind=='ScrollingFrame' or kind=='TextButton' or kind=='TextLabel')) or (k=='LayerCollector' and kind=='ScreenGui') end
  function d:IsDescendantOf(parent) local x=self.Parent while x do if x==parent then return true end x=x.Parent end return false end
  local x=setmetatable({}, {__index=d,__newindex=function(_,k,v) d[k]=v end}) table.insert(all,x) return x
 end
 local playerGui=make('PlayerGui') local originalGui=make('ScreenGui') originalGui.Parent=playerGui
 local original=make('TextButton') original.Parent=originalGui
 local guiService=setmetatable({}, {__index=function(_,k) if k=='SelectedObject' then return selected end end,__newindex=function(_,k,v)
  if k=='SelectedObject' then
   for _,node in all do if node.SelectionGroup and node.Visible and v==original then restoredWhileVisible=true end end
   selected=v
  end
 end})
 selected=original
 local remote={InvokeServer=function() return {ok=true,state={itemId='teaCup',version=1,phase='inspect',curioPriceRef='t'},storyToken='t'} end}
 local opener
 local sync={client=function() return remote end,watch=function() end,setModal=function(v) modal=v end,registerFollowup=function(_,fn) opener=fn return true end}
 local script={Parent={WaitForChild=function(_,name) return name end},Destroying=signal()}
 local env={game={GetService=function(_,name) if name=='Players' then return {LocalPlayer={WaitForChild=function() return playerGui end}} elseif name=='GuiService' then return guiService else return {} end end},script=script,
  require=function(name) if name=='Sprint6SyncBroker' then return sync end return {text=function() return '상태' end} end,
  Instance={new=make},UDim2={new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end,fromScale=function(x,y) return {xs=x,ys=y} end,fromOffset=function(x,y) return {xo=x,yo=y} end},
  UDim={new=function(_,v) return v end},Color3={fromRGB=function(...) return {...} end},
  Enum={ScreenInsets={CoreUISafeInsets='safe'},SafeAreaCompatibility={None='none'},SelectionBehavior={Stop='stop'},AutomaticSize={Y='Y'},SortOrder={LayoutOrder='order'},Font={Gotham='font'},TextYAlignment={Top='top'}}}
 local args=require('@lune/process').args
 luau.load(fs.readFile(args[1] or 'review/sprint6-modal-product/Followup.client.luau'),{environment=env})()
 local root,close,toggle,panel,screen,resultViewport,resultText
 for _,x in all do
  if x.SelectionGroup then root=x end
  if x.Name=='FollowupClose' then close=x end
  if x.Text=='후속 부탁 검토' then toggle=x end
  if x.ClassName=='ScrollingFrame' then panel=x end
  if x.Name=='FollowupCandidate' then screen=x end
  if x.Name=='FollowupResultViewport' then resultViewport=x end
  if x.Name=='FollowupResultText' then resultText=x end
 end
 local entryMode=args[2]=='entry'
 assert(screen.DisplayOrder==200 and screen.ScreenInsets=='safe' and screen.SafeAreaCompatibility=='none' and not root.Visible and (entryMode and toggle==nil or not entryMode and toggle.Visible))
 assert(root.Active and root.SelectionBehaviorUp=='stop' and root.SelectionBehaviorDown=='stop' and root.SelectionBehaviorLeft=='stop' and root.SelectionBehaviorRight=='stop')
 assert(close.Position.xo==-152 and close.Position.yo==4 and close.Size.xo==144 and close.Size.yo==38)
 assert(panel.Position.yo==100 and panel.Size.yo==-160 and size[2]-160>=120)
 if args[1] then
  assert(resultViewport and resultViewport.Size.yo==56 and resultViewport.AutomaticCanvasSize=='Y' and resultViewport.Active and resultViewport.Selectable)
  assert(resultText.AutomaticSize=='Y' and resultText.TextWrapped and resultText.TextScaled==false and resultText.TextSize==16)
  local long=string.rep('A long translated observation and choice. ',30)..'끝'
  resultText.Text=long assert(resultText.Text==long,'translated message must not be shortened')
  resultViewport.CanvasPosition={X=0,Y=31}
 end
 panel.CanvasPosition={X=0,Y=73}
 local function open() if entryMode then assert(opener(original)) else toggle.Activated.fn() end end
 open() assert(root.Visible and (entryMode or not toggle.Visible) and modal and selected==close)
 if args[1] then assert(resultViewport.CanvasPosition.Y==31,'updating the result must not force its scroll') end
 close.Activated.fn() assert(not root.Visible and (entryMode or toggle.Visible) and not modal and selected==original and restoredWhileVisible and panel.CanvasPosition.Y==73)
 selected=original open() original.Parent=nil close.Activated.fn() assert(selected==(entryMode and nil or toggle) and not root.Visible and not modal)
 original.Parent=originalGui selected=original open() original.AbsolutePosition={X=size[1]+10,Y=0} close.Activated.fn() assert(selected==(entryMode and nil or toggle) and not modal)
 original.AbsolutePosition={X=0,Y=0}
 original.Parent=originalGui selected=original open() local outside=make('TextButton') outside.Parent=originalGui selected=outside
 close.Activated.fn() assert(selected==outside and not modal)
 if entryMode then
  selected=outside open() outside.Parent=nil close.Activated.fn() assert(selected==original and not modal)
  -- Selection may precede the engine's scroll geometry update by a frame.
  local viewport=make('ScrollingFrame') viewport.Parent=originalGui viewport.ClipsDescendants=true
  viewport.AbsolutePosition={X=0,Y=0} viewport.AbsoluteSize={X=size[1],Y=size[2]/2}
  original.Name='FollowupEntry' original.Parent=viewport original.AbsolutePosition={X=0,Y=size[2]+10}
  selected=original open() close.Activated.fn() assert(selected==original and not modal,'selected scrolling entry should regain focus and trigger its scroll handler')
  selected=original open() viewport.Visible=false close.Activated.fn() assert(selected==nil,'hidden scrolling entry must not regain focus')
  viewport.Visible=true selected=original open() original.Selectable=false close.Activated.fn() assert(selected==nil,'disabled entry must not regain focus')
  original.Selectable=true selected=original open() viewport.AbsolutePosition={X=size[1]+1,Y=0} close.Activated.fn() assert(selected==nil,'off-screen viewport must not regain focus')
  viewport.AbsolutePosition={X=0,Y=0} selected=outside open() close.Activated.fn() assert(selected==nil,'clipped entry must not replace a different prior selection')
  original.Parent=originalGui original.Name=nil original.AbsolutePosition={X=0,Y=0}
 end
 selected=original open() screen.Parent=nil close.Activated.fn() assert(selected==nil and not modal)
end
print('Safe-area modal covers underlying UI, traps navigation and restores valid focus in doubles')
