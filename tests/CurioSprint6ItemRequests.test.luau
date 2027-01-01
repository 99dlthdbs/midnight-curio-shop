-- Actual request projection functions, including legacy and uncertainty states.
local fs,luau=require('@lune/fs'),require('@lune/luau')
for _,case in {{name='Compass',item='compass',clue='mark',legacy='repair'}, {name='Phone',item='deskPhone',clue='repair',legacy='mark'}} do
 local source=fs.readFile('review/sprint6-entry-product/'..case.name..'.client.luau')
 local a=assert(source:find('refreshRequest=function()',1,true))
 local b=assert(source:find('\nend\nbutton("현재 상태 확인"',a,true))+#'\nend'
 local label,button={Text=''},{ }
 local localTrade={itemId=case.item,phase='inspect',discovered={[case.clue]=true}}
 local code='local refreshRequest,requestInfo,trade,locked\n'..source:sub(a,b)..'\nreturn function(req,state,isLocked) requestInfo,trade,locked=req,state,isLocked refreshRequest() end'
 local refresh=luau.load(code,{environment={requestLabel=label,requestButton=button}})()
 local req={clue=case.clue,token='t',done=false}
 refresh(req,localTrade,false) assert(button.Visible and button.Active and label.Text:find('확인 전',1,true))
 refresh(req,localTrade,true) assert(not button.Visible and not button.Selectable)
 req.done=true refresh(req,localTrade,false) assert(not button.Visible and label.Text:find('확인됨',1,true))
 refresh({clue=case.legacy,token='t',done=false},localTrade,false)
 assert(not button.Visible and label.Text:find('확인 안 됨',1,true))
 refresh(nil,localTrade,false) assert(not button.Visible)
end
local lantern=fs.readFile('review/sprint6-entry-product/Lantern.client.luau')
assert(lantern:find('answer=clue == "seam" and "overlap" or "even"',1,true))
assert(lantern:find('answer=clue == "seam" and "apart" or "uneven"',1,true))
assert(lantern:find('invoke("reconfirmRequest",{clue=requestInfo.clue,token=requestInfo.token})',1,true))
print('Item-specific request UI preserves confirmed state and disables unknown or legacy mismatches')
