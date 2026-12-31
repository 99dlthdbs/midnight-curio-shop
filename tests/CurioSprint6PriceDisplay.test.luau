local fs,luau=require('@lune/fs'),require('@lune/luau')
local View=require('../src/server/sprint6/versioned/PriceView')
local legacy=fs.readFile('src/server/sprint6/versioned/VersionedLegacy.client.luau')
local lantern=fs.readFile('src/server/sprint6/versioned/VersionedLantern.client.luau')
assert(luau.load(legacy) and luau.load(lantern))
local now={base=400,mark=20,repair=-20,expected=400,general=420,collector=600}
local old={base=350,mark=20,repair=-20,expected=350,general=350,collector=500}
local data={state={version=5,disclosed={mark=false,repair=false}},pending={{id='old',trade={itemId='musicBox',disclosed={mark=false,repair=false}}}},prices={revision=5,current=now,pending={old=old}}}
local current,pending=View.read(data)
assert(current.expected==400 and pending.old.general==350)
assert(View.saleLabel('판매',current,'general')=='판매\n420코인')
assert(View.saleLabel('보관 판매',pending.old,'collector')=='보관 판매\n500코인')
assert(View.effect(-20)=='-20코인')
data.prices.revision=4 local missing,empty=View.read(data) assert(missing==nil and next(empty)==nil)
assert(View.info(missing).expected=='확인 안 됨' and View.saleLabel('판매',missing,'general')=='판매\n가격 확인 안 됨')
data.prices.revision=5 data.prices.current={base=0/0} missing=View.read(data) assert(missing==nil)
data.prices.current={base=400,mark=20,repair=-20,expected=399,general=420,collector=600} missing=View.read(data) assert(missing==nil)
-- Execute the generated lantern's actual refresh routine with UI doubles.
local start=assert(lantern:find('refresh = function()',1,true))
local stop=assert(lantern:find('-- Alternative buttons',start,true))
local function node() return {Text='',Active=true,Selectable=true,Visible=true} end
local ui={priceStatus=node(),pendingPriceText=node(),prompt=node(),one=node(),two=node(),lowOffer=node(),fullOffer=node(),generalSale=node(),collectorSale=node(),counterAccept=node(),
 confirmedCurrent=now,confirmedPending={old=old},pendingRecords={{id='old',trade={itemId='musicBox'}}},state={open=nil,found={}},trade={disclosed={}},PriceView=View}
local function runRefresh() luau.load(lantern:sub(start,stop-1)..'\nreturn refresh',{environment=ui})()() end
runRefresh()
assert(ui.priceStatus.Text:find('400',1,true) and ui.priceStatus.Text:find('420',1,true))
assert(ui.priceStatus.Text=='희망 400코인\n일반 420코인\n수집가 600코인')
assert(ui.pendingPriceText.Text:find('350',1,true) and ui.pendingPriceText.Text:find('500',1,true))
assert(ui.pendingPriceText.Text=='오르골\n일반 350코인\n수집가 500코인')
assert(ui.lowOffer.Text=='360코인 제안' and ui.fullOffer.Text=='400코인 제안')
assert(ui.generalSale.Text=='일반 손님에게 판매\n420코인' and ui.counterAccept.Active)
ui.confirmedCurrent=nil ui.confirmedPending={} runRefresh()
assert(ui.priceStatus.Text=='가격 확인 안 됨' and not ui.generalSale.Active and not ui.counterAccept.Active)
assert(ui.pendingPriceText.Text:find('가격 확인 안 됨',1,true))
ui.confirmedCurrent={base=1000000,mark=0,repair=0,expected=1000000,general=1000000,collector=1000000}
ui.pendingRecords={} runRefresh()
assert(ui.priceStatus.Text=='희망 1000000코인\n일반 1000000코인\n수집가 1000000코인')
-- Execute the exact price label setup; UIListLayout centers these children.
local first=assert(lantern:find('local priceStatus = label(',1,true))
assert(assert(lantern:find('place(preview)',1,true)) < first, 'model precedes price context')
local last=assert(lantern:find('local prompt = label(',first,true))
local labels={}
local resize
local panel={AbsoluteSize={X=600},GetPropertyChangedSignal=function(_,name) assert(name=='AbsoluteSize'); return {Connect=function(_,fn) resize=fn end} end}
local env={panel=panel,label=function(text,height) local x={Text=text,Size={Y=height},TextWrapped=true}; table.insert(labels,x); return x end,
 UDim2={new=function(xs,xo,ys,yo) return {X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end},
 Enum={AutomaticSize={Y='Y'}}}
local currentLabel,pendingLabel=luau.load(lantern:sub(first,last-1)..'\nreturn priceStatus,pendingPriceText',{environment=env})()
for _,label in {currentLabel,pendingLabel} do
 assert(label.Size.X.Scale==0.55 and label.Size.X.Offset==0 and label.TextScaled==false and label.TextSize==16 and label.AutomaticSize=='Y' and label.TextWrapped)
end
panel.AbsoluteSize.X=288 resize()
assert(currentLabel.Size.X.Scale==0.40 and pendingLabel.Size.X.Scale==0.40)
panel.AbsoluteSize.X=600 resize()
assert(currentLabel.Size.X.Scale==0.55 and pendingLabel.Size.X.Scale==0.55)
-- Synthetic 320 px viewport, 288 px panel: central 40% clears 90 px edge zones.
local smallLeft,smallRight=16+288*(1-0.40)/2,304-288*(1-0.40)/2
assert(smallLeft>90 and smallRight<230)
assert(lantern:find('layout.HorizontalAlignment = Enum.HorizontalAlignment.Center',1,true))
assert(lantern:find('gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets',1,true))
assert(lantern:find('panel.AutomaticCanvasSize = Enum.AutomaticSize.Y',1,true))
-- Approximate observed 1356 px capture: panel 141..1215, touch circles within outer 300 px.
local panelLeft,panelRight=141,1215
local priceLeft=panelLeft+(panelRight-panelLeft)*(1-0.55)/2
local priceRight=panelRight-(panelRight-panelLeft)*(1-0.55)/2
assert(priceLeft>300 and priceRight<1356-300)
assert(legacy:find('figma.priceView.saleLabel("손님에게 팔기", figma.confirmedCurrent, "general")',1,true))
assert(legacy:find('figma.priceView.saleLabel(choice[1],price,priceKind)',1,true))
assert(not legacy:find('손님에게 팔기\\n350코인',1,true))
print('Confirmed price views and generated client refresh checks passed')
