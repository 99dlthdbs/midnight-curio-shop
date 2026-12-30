local fs,luau = require('@lune/fs'),require('@lune/luau')
local src=fs.readFile('src/client/CurioInstanceClient.client.luau')
local a=assert(src:find('function figma.customerContext',1,true))
local b=assert(src:find('setInteractive = function()',a,true))
local model={figma={}} luau.load(src:sub(a,b-1),{environment=model})()
local first=assert(src:find('local start = makeButton(gui, "OpenAppraisal"',1,true))
local last=assert(src:find('\n-- The shop remains visible:',first,true))
local function dim(xs,xo,ys,yo) return {X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end
local function signal() return {Connect=function() end} end
local function node(text) return {Text=text,TextSize=16,Font='font',AbsoluteSize={X=0},GetPropertyChangedSignal=function() return signal() end} end
for _,width in {565,677,1280} do
 for _,item in {'musicBox','pocketWatch'} do
  for day=1,3 do
   local button,label,limits=nil,nil,{}
   local env={gui={},palette={cream='cream'},rounded=function() end,makeButton=function(_,_,v) button=node(v) return button end,
    textLabel=function(_,_,v) label=node(v) return label end,Instance={new=function() local x={} table.insert(limits,x) return x end},
    Vector2={new=function(x,y) return {X=x,Y=y} end},UDim2={new=dim},TextService={GetTextSize=function(_,text,size,_,bounds)
      local lines=0 for line in (text..'\n'):gmatch('(.-)\n') do lines+=math.max(1,math.ceil(utf8.len(line)*size/bounds.X)) end return {Y=lines*20}
    end}}
   local resize=luau.load(src:sub(first,last-1)..'\nreturn resizeIntro',{environment=env})()
   label.Text=model.figma.customerContext({phase='waiting',itemId=item},{status='active',day=day})..'\n'..day..'일 · 손님 2/3 · 판매 2/2'
   local lw=math.min(width*label.Size.X.Scale,limits[2].MaxSize.X)
   local bw=math.min(width*button.Size.X.Scale,limits[1].MaxSize.X)
   label.AbsoluteSize.X=lw resize()
   assert(label.Size.Y.Offset>=env.TextService:GetTextSize(label.Text,16,'font',{X=lw-12}).Y+12)
   assert(label.Position.Y.Offset>=button.Position.Y.Offset+button.Size.Y.Offset and bw>=44 and button.Size.Y.Offset>=44)
   assert(lw<=width*0.5 and bw<=width*0.5)
  end
 end
end
print('Customer context: entry layout size doubles passed at 565, 677 and PC; engine render untested')
