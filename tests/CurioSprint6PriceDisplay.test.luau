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
assert(ui.pendingPriceText.Text:find('350',1,true) and ui.pendingPriceText.Text:find('500',1,true))
assert(ui.lowOffer.Text=='360코인 제안' and ui.fullOffer.Text=='400코인 제안')
assert(ui.generalSale.Text=='일반 손님에게 판매\n420코인' and ui.counterAccept.Active)
ui.confirmedCurrent=nil ui.confirmedPending={} runRefresh()
assert(ui.priceStatus.Text=='가격 확인 안 됨' and not ui.generalSale.Active and not ui.counterAccept.Active)
assert(ui.pendingPriceText.Text:find('가격 확인 안 됨',1,true))
assert(legacy:find('figma.priceView.saleLabel("손님에게 팔기", figma.confirmedCurrent, "general")',1,true))
assert(legacy:find('figma.priceView.saleLabel(choice[1],price,priceKind)',1,true))
assert(not legacy:find('손님에게 팔기\\n350코인',1,true))
print('Confirmed price views and generated client refresh checks passed')
