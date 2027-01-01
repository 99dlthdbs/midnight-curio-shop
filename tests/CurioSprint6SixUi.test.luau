-- Exercise the actual preview resize function; actual Studio rendering remains separate.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local source=fs.readFile('review/sprint6-six-product/Cup.client.luau')
local a=assert(source:find('local function resizePreview()',1,true))
local b=assert(source:find('panel:GetPropertyChangedSignal("AbsoluteSize")',a,true))
local panel={AbsoluteSize={Y=0}} local preview={}
local resize=luau.load(source:sub(a,b-1)..'\nreturn resizePreview',{environment={panel=panel,preview=preview,UDim2={new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end}}})()
for _,height in {0,96,176,224,320,648} do
 panel.AbsoluteSize.Y=height resize()
 assert(preview.Size.yo==math.max(1,math.min(230,height-16)))
 if height>16 then assert(preview.Size.yo<=height-16) end
end
local compass=fs.readFile('review/sprint6-six-product/Compass.client.luau')
for _,text in {'"compassOpen"','"compassInspect","lid"','"compassInspect","needle"','answer="same"','answer="different"','"compassChoice","tell"','"compassChoice","together"','"disclose","mark"'} do
 assert(compass:find(text,1,true),text)
end
assert(not compass:find('phoneDisconnect',1,true) and not compass:find('phoneChoice',1,true))
print('Six-item preview bounds and compass client action wiring passed in doubles')
