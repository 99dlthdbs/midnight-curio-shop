-- Execute each actual entry focus handler with a scrolled item panel.
local fs,luau=require('@lune/fs'),require('@lune/luau')
for _,name in {'Cup','Lantern','Phone','Compass'} do
 local s=fs.readFile('review/sprint6-entry-product/'..name..'.client.luau')
 local a=assert(s:find('followupEntry.SelectionGained:Connect(function()',1,true))
 local b=assert(s:find('\nend)',a,true))+#'\nend)'
 local signal={Connect=function(self,fn) self.fn=fn end}
 local entry={Visible=true,AbsolutePosition={Y=260},AbsoluteSize={Y=48},SelectionGained=signal}
 local panel={AbsolutePosition={Y=60},AbsoluteSize={Y=100},AbsoluteCanvasSize={Y=600},CanvasPosition={X=0,Y=0}}
 luau.load(s:sub(a,b),{environment={followupEntry=entry,panel=panel,Vector2={new=function(x,y) return {X=x,Y=y} end}}})()
 signal.fn() assert(panel.CanvasPosition.Y==148,name..' must reveal a focused entry')
 entry.AbsolutePosition.Y=40 signal.fn() assert(panel.CanvasPosition.Y==128,name..' must reveal an entry above the viewport')
 entry.Visible=false local before=panel.CanvasPosition.Y signal.fn() assert(panel.CanvasPosition.Y==before)
end
print('All item entry controls scroll into view on keyboard selection')
