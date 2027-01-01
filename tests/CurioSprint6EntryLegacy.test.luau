-- Exercise the real help-panel layout and keyboard visibility with GUI doubles.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local s=fs.readFile('review/sprint6-entry-product/Legacy.client.luau')
assert(luau.load(s),'legacy item client must compile')
assert(s:find('makeButton(helpPanel,"FollowupEntry","후속 부탁 보기"',1,true))
assert(s:find('start.Position = UDim2.new(1, -14, 0, 14)',1,true) and s:find('intro.Position = UDim2.new(1, -14, 0, 70)',1,true))
assert(s:find('helpPanel.Visible = false',1,true) and s:find('open.Name, open.Text = "ExhibitionOpen", "전시 보기"',1,true))
assert(not s:find('followupEntry.Parent = gui',1,true),'entry must not float over the initial or exhibition screen')
local ea=assert(s:find('figma.followupEntry = makeButton(helpPanel',1,true))
local eb=assert(s:find('figma.followupEntry.SelectionGained:Connect',ea,true))
local callback local opened=0 local available=true local message={Text='손님 문구 보존'} local entryObject={}
local openEnv={figma={sync={openFollowup=function(origin) assert(origin==entryObject) opened+=1 return available end}},helpPanel={},helpPanelText=message,state={phase='inspect'},pending=false,recovering=false,
 makeButton=function(_,name,text,fn) assert(name=='FollowupEntry' and text=='후속 부탁 보기') callback=fn return entryObject end,updateHeaderNotice=function() end,statusMessage=''}
local getStatus=luau.load(s:sub(ea,eb-1)..'\nreturn function() return statusMessage end',{environment=openEnv})()
callback() assert(opened==1 and message.Text=='손님 문구 보존')
available=false callback() assert(opened==2 and message.Text=='손님 문구 보존' and getStatus()=='후속 부탁을 준비하고 있어요.')
local a=assert(s:find('local function resizeHelpPanel()',1,true))
local b=assert(s:find('helpPanel:GetPropertyChangedSignal("AbsoluteSize")',a,true))
local ua=assert(s:find('figma.followupEntry.SelectionGained:Connect(function()',1,true))
local ub=assert(s:find('\nlocal function resizeHelpPanel()',ua,true))
for _,width in {108,160} do
 local panel={AbsoluteSize={X=width,Y=120},AbsolutePosition={Y=20},CanvasPosition={X=0,Y=0}}
 local label={Text=string.rep('긴 손님 사연과 설명 ',12),TextSize=14,Font='font'}
 local signal={Connect=function(self,fn) self.fn=fn end}
 local entry={Text='후속 부탁 보기',TextSize=16,Font='font',Parent=panel,SelectionGained=signal,AbsoluteSize={Y=44}}
 local detail={Text='감정 정보',TextSize=14,Font='font',Parent=panel,Visible=true}
 local figma={mode=true,detailsNodes={detail},followupEntry=entry}
 local env={figma=figma,helpPanel=panel,helpPanelText=label,helpReading=true,state={phase='inspect'},pending=false,recovering=false,
  Vector2={zero={X=0,Y=0},new=function(x,y) return {X=x,Y=y} end},
  UDim2={fromOffset=function(x,y) return {X={Scale=0,Offset=x},Y={Scale=0,Offset=y}} end,new=function(xs,xo,ys,yo) return {X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end},
  TextService={GetTextSize=function(_,text,sz,_,bounds) return {Y=math.ceil(#text*sz/math.max(1,bounds.X))*18} end}}
 local resize,setFlags=luau.load(s:sub(a,b-1)..'\nreturn resizeHelpPanel,function(reading,wait,recover) helpReading=reading pending=wait recovering=recover end',{environment=env})()
 resize() assert(entry.Visible and entry.Active and entry.Selectable)
 assert(entry.Position.Y.Offset>=label.Position.Y.Offset+label.Size.Y.Offset)
 assert(entry.Position.Y.Offset>=detail.Position.Y.Offset+detail.Size.Y.Offset)
 assert(panel.CanvasSize.Y.Offset>=entry.Position.Y.Offset+entry.Size.Y.Offset)
 entry.AbsolutePosition={Y=panel.AbsolutePosition.Y+entry.Position.Y.Offset-panel.CanvasPosition.Y}
 luau.load(s:sub(ua,ub-1),{environment=env})() signal.fn()
 assert(panel.CanvasPosition.Y>0 and panel.CanvasPosition.Y<=panel.CanvasSize.Y.Offset-panel.AbsoluteSize.Y)
 setFlags(false,false,false) resize() assert(not entry.Visible and not entry.Selectable)
 setFlags(true,true,false) resize() assert(not entry.Visible and not entry.Selectable)
 setFlags(true,false,true) resize() assert(not entry.Visible and not entry.Selectable)
 env.state.phase='waiting' setFlags(true,false,false) resize() assert(not entry.Visible)
end
for _,name in {'Cup','Lantern','Phone','Compass'} do
 local item=fs.readFile('review/sprint6-entry-product/'..name..'.client.luau')
 assert(item:find('followupEntry=button("후속 부탁 보기"',1,true) and item:find('followupEntry.Name="FollowupEntry"',1,true))
 assert(item:find('followupEntry.Visible,followupEntry.Active,followupEntry.Selectable=ready,ready,ready',1,true))
 assert(item:find((name=='Cup' or name=='Lantern') and 'place(x)' or 'x.Parent=panel',1,true))
end
local overlay=fs.readFile('review/sprint6-entry-product/Followup.client.luau')
assert(not overlay:find('후속 부탁 검토',1,true) and not overlay:find('local toggle=',1,true))
print('Legacy entry follows help content and focus; other entries belong to item lists')
