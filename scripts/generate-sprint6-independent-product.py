#!/usr/bin/env python3
"""Derive an isolated v20 story-ledger candidate from the fixed v19 product."""
import argparse,json
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'review/sprint6-independent-server'
def once(source,old,new):
    if source.count(old)!=1: raise ValueError('anchor '+repr(old)+': '+str(source.count(old)))
    return source.replace(old,new,1)
files={}
for mode in ('Active','Recovery'):
    path=ROOT/('review/sprint6-followup-server/generated/Versioned'+mode+'.server.luau')
    s=path.read_text()
    s=once(s,'local PriceSession = require(priceRoot:WaitForChild("PriceSession"))', 'local StoryBook = require(priceRoot:WaitForChild("StoryBook"))\nlocal PriceSession = require(priceRoot:WaitForChild("PriceSession"))')
    s=once(s,'        local book = success and registryOk and trustOk and PriceSession.open(value, registry, Rules, PriceFactory, trusted) or nil', '''        local stories = success and StoryBook.open(value) or nil
        local book = stories and registryOk and trustOk and PriceSession.open(stories.source, registry, Rules, PriceFactory, trusted) or nil
        if book and not stories.audit(book.rules) then book=nil end''')
    s=once(s,'if not trade or not book.consistent(exhibition, issuances) then return nil end', 'if not trade or not book.consistent(exhibition, issuances) or not stories.matches(trade,request) then return nil end')
    s=once(s,'    local book = registryOk and trustOk and PriceSession.open(session.saved, registry, Rules, PriceFactory, trusted) or nil', '''    local stories = StoryBook.open(session.saved)
    local book = stories and registryOk and trustOk and PriceSession.open(stories.source, registry, Rules, PriceFactory, trusted) or nil
    if book and (not stories.audit(book.rules) or not stories.matches(session.state,session.request)) then book=nil end''')
    s=once(s,'    if action == "followup" and (type(value)', '''    local currentStory=stories.current()
    if action=="followup" and currentStory and currentStory.storyId~=currentStory.item..":followup" then
        return {ok=false,state=copy(session.state),trial=publicTrial(session),message="이 거래에는 이 부탁이 발급되지 않았어요."}
    end
    if currentStory and currentStory.storyId==currentStory.item..":followup" then
        if action=="answer" or action=="disclose" or action=="compassChoice" or action=="phoneChoice" then
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="발급된 사연의 부탁에서 확인해 주세요."}
        end
        if action=="negotiate" and (type(session.state.curioFollowup)~="table" or session.state.curioFollowup.choice==nil) then
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="먼저 발급된 부탁을 확인하고 선택해 주세요."}
        end
    end
    if action == "followup" and (type(value)''')
    s=once(s,'local function publicTrial(session)', '''local function independentRequest(item)
    return ({musicBox="repair",pocketWatch="mark",paperLantern="mark",teaCup="repair",deskPhone="repair",compass="mark"})[item]
end
local function publicTrial(session)''')
    s=once(s,'        local clue=requestedClue(session.trial,session.state.itemId)', '''        local clue=requestedClue(session.trial,session.state.itemId)
        if clue and currentStory and currentStory.storyId==currentStory.item..":followup" then clue=independentRequest(currentStory.item) end''')
    s=once(s,'selected ~= "paperLantern" and selected ~= "teaCup" and selected ~= "deskPhone" and selected ~= "compass"', 'selected ~= "paperLantern" and selected ~= "teaCup" and selected ~= "deskPhone" and selected ~= "compass" and selected ~= "musicBox" and selected ~= "pocketWatch"')
    s=once(s,'    local nextRequest=copy(session.request)', '''    local selectedStory
    if action=="start" then
        local selectedOk
        selectedOk,selectedStory=pcall(Policy.nextStory,nextState.itemId,stories.history())
        if not selectedOk or type(selectedStory)~="string" then
            session.busy=false
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="이 거래의 사연을 발급할 수 없어요."}
        end
        if selectedStory==nextState.itemId..":followup" then
            message=({musicBox="손님: 수리 기록을 위해 수선 자국을 확인해 주세요.",pocketWatch="손님: 닮은 시계의 표시와 필요하면 수선을 확인해 주세요.",paperLantern="손님: 수리 목록에 이음새와 필요하면 불빛을 표시해 주세요.",teaCup="손님: 잔을 전달하기 전 누수와 검토 상태를 확인해 주세요.",deskPhone="손님: 이동 전 분리 후 표시와 검토 상태를 확인해 주세요.",compass="손님: 두 방향을 비교하고 돌린 문자 도식의 바늘을 확인해 주세요."})[nextState.itemId]
        end
    end
    local nextRequest=copy(session.request)''')
    s=once(s,'        nextRequest=clue and nextStoryToken and {clue=clue,done=false,token=nextStoryToken} or nil', '''        if clue and selectedStory==nextState.itemId..":followup" then clue=independentRequest(nextState.itemId) end
        nextRequest=clue and nextStoryToken and {clue=clue,done=false,token=nextStoryToken} or nil
        if nextRequest and selectedStory==nextState.itemId..":followup" then nextRequest.curioIndependentRequest=selectedStory end''')
    s=once(s,'\tif not RunService:IsStudio() then\n\t\t-- Compare the exact encoded', '''    if action=="start" then
        if not stories.issue(nextState.itemId,selectedStory,nextStoryToken,nextState,nextRequest) then
            session.busy=false
            return {ok=false,state=copy(session.state),trial=publicTrial(session),message="이 거래의 사연을 발급할 수 없어요."}
        end
    elseif not stories.capture(nextState,nextRequest) then
        session.busy=false session.error="사연 기록을 확인할 수 없어요. 다시 접속해 주세요."
        return {ok=false,message=session.error}
    end
\tif not RunService:IsStudio() then
\t\t-- Compare the exact encoded''')
    s=once(s,'        savedNext = book.wrap(savedNext)\n        if not savedNext then', '        savedNext = book.wrap(savedNext)\n        if savedNext then savedNext=stories.wrap(savedNext) end\n        if not savedNext then')
    s=once(s,'    local book = ok and trustOk and PriceSession.open(session.saved, registry, Rules, PriceFactory, trusted) or nil', '''    local stories = StoryBook.open(session.saved)
    local book = stories and ok and trustOk and PriceSession.open(stories.source, registry, Rules, PriceFactory, trusted) or nil''')
    s=once(s,'    result.prices=prices\n    return result', '''    result.prices=prices
    local story=stories.forState(result.state)
    if story then result.story={id=story.storyId,item=story.item,token=story.token,finished=story.finished} end
    return result''')
    files['Versioned'+mode+'.server.luau']=s
envelope=(ROOT/'review/sprint6-followup-server/generated/CurioIssuedEnvelope.luau').read_text()
envelope=once(envelope,'  if not clue or (request.clue~=clue and request.clue~=mapped) or type(request.done)~="boolean"', '''  local independent=type(trade.itemId)=="string" and request.curioIndependentRequest==trade.itemId..":followup"
   and ({musicBox="repair",pocketWatch="mark",paperLantern="mark",teaCup="repair",deskPhone="repair",compass="mark"})[trade.itemId] or nil
  if not clue or (request.curioIndependentRequest~=nil and not independent) or (request.clue~=clue and request.clue~=mapped and request.clue~=independent) or type(request.done)~="boolean"''')
files['CurioIssuedEnvelope.luau']=envelope
sync=(ROOT/'review/sprint6-sync-product/SyncState.luau').read_text()
sync=once(sync,'  local s=result.state local prev=latest and latest.state', '''  local s=result.state local prev=latest and latest.state
  if result.story~=nil then
   local x=result.story
   if type(x)~="table" or type(x.item)~="string" or x.item~=s.itemId or type(x.token)~="string" or x.token~=s.curioPriceRef
    or (x.id~=x.item..":first" and x.id~=x.item..":followup") or type(x.finished)~="boolean" then uncertain=true return "unknown" end
  end
  if prev and s.version==prev.version and not equal(latest.story,result.story) then uncertain=true return "unknown" end''')
files['SyncState.luau']=sync
follow=(ROOT/'review/sprint6-entry-product/Followup.client.luau').read_text()
follow=once(follow,' locked=state.phase~="inspect" or type(token)~="string" or token~=state.curioPriceRef or not descriptions[state.itemId]', ''' local selected=type(state.itemId)=="string" and type(r.story)=="table" and r.story.id==state.itemId..":followup" and r.story.item==state.itemId and r.story.token==token
 locked=state.phase~="inspect" or type(token)~="string" or token~=state.curioPriceRef or not descriptions[state.itemId] or not selected''')
follow=once(follow,' if locked then result.Text="현재 감정 중인 거래에서 다시 확인해 주세요."', ' if locked then result.Text="발급된 후속 사연을 확인할 수 없어요."')
files['Followup.client.luau']=follow
for name in ('Cup','Lantern','Phone','Compass'):
    s=(ROOT/('review/sprint6-entry-product/'+name+'.client.luau')).read_text()
    original={'Cup':'손님: 친구와 함께 쓰던 잔이에요. 물이 새는지 살펴봐 주세요.','Lantern':'손님: 종이 등을 함께 살펴봐 주세요.','Phone':'손님: 벨 그림 표시가 전원 없이도 켜지는지 궁금해요. 남겨진 말을 찾고 싶어요.','Compass':'손님: 동생과 산책할 길을 정하려는데 기억하는 방향이 달라요. 두 방향을 비교해 주세요.'}[name]
    alternate_text={'Cup':'손님: 잔을 전달하기 전에 누수와 검토 상태를 확인해 주세요.','Lantern':'손님: 수리 목록에 이음새와 필요하면 불빛을 표시해 주세요.','Phone':'손님: 이동 전 분리 후 표시와 검토 상태를 확인해 주세요.','Compass':'손님: 두 방향을 비교하고 돌린 문자 도식의 바늘을 확인해 주세요.'}[name]
    if name in ('Phone','Compass'):
        s=once(s,'label("'+original+'",72)', 'local customerLabel=label("'+original+'",72)')
        s=once(s,'    local ready=trade.phase=="inspect" and not locked and not busy', '''    local story=type(result.story)=="table" and result.story or nil
    local alternate=type(trade.itemId)=="string" and story and story.id==trade.itemId..":followup" and story.token==trade.curioPriceRef
    customerLabel.Text=alternate and "'''+alternate_text+'''" or "'''+original+'''"
    followupStatus.Text=alternate and ("발급 사연: 후속 부탁 · "..Presentation.text(trade)) or (story and "발급 사연: 첫 감정" or "사연 발급 기록 확인 안 됨")
    local ready=alternate and trade.phase=="inspect" and not locked and not busy''')
    else:
        declaration='local status, gui, refresh, refreshPending, requestExhibition, followupStatus, followupEntry' if name=='Cup' else 'local status, actionStatus, markDisclosure, shadeDisclosure, followupStatus, followupEntry, requestInfo, requestLabel, requestButton'
        s=once(s,declaration,declaration+', customerLabel')
        height='56' if name=='Cup' else '32'
        s=once(s,'label("'+original+'", '+height+')', 'customerLabel=label("'+original+'", '+height+')')
        s=once(s,'        local ready=trade.phase=="inspect" and not locked and not pending', '''        local story=type(result.story)=="table" and result.story or nil
        local alternate=type(trade.itemId)=="string" and story and story.id==trade.itemId..":followup" and story.token==trade.curioPriceRef
        if customerLabel then customerLabel.Text=alternate and "'''+alternate_text+'''" or "'''+original+'''" end
        if followupStatus then followupStatus.Text=alternate and ("발급 사연: 후속 부탁 · "..Presentation.text(trade)) or (story and "발급 사연: 첫 감정" or "사연 발급 기록 확인 안 됨") end
        local ready=alternate and trade.phase=="inspect" and not locked and not pending''')
    files[name+'.client.luau']=s
legacy=(ROOT/'review/sprint6-entry-product/Legacy.client.luau').read_text()
legacy=once(legacy,'    local ready=helpReading and state and state.phase=="inspect" and not pending and not recovering', '    local ready=figma.storyId==((state and state.itemId or "")..":followup") and helpReading and state and state.phase=="inspect" and not pending and not recovering')
legacy=once(legacy,'        local ready=enabled and helpReading and state and state.phase=="inspect" and true or false', '        local ready=figma.storyId==((state and state.itemId or "")..":followup") and enabled and helpReading and state and state.phase=="inspect" and true or false')
legacy=once(legacy,'\tif result.state then state = result.state end', '''\tif result.state then
        state = result.state
        local story=type(result.story)=="table" and result.story or nil
        figma.storyId=story and story.item==state.itemId and story.token==state.curioPriceRef and story.id or nil
    end''')
legacy=once(legacy,'.. (customerStory and ("\\n\\n손님: " .. customerStory.text) or "")', '.. (customerStory and figma.storyId~=((state.itemId or "")..":followup") and ("\\n\\n손님: " .. customerStory.text) or "")')
legacy=once(legacy,'\tif state.phase ~= "inspect" then helpText = "손님: " .. customerStory.text end', '''\tif state.phase ~= "inspect" then
        if figma.storyId==((state.itemId or "")..":followup") then helpText="손님: 발급된 후속 부탁의 결과를 확인해 주세요."
        else helpText = "손님: " .. customerStory.text end
    end''')
legacy=once(legacy,'\tif state.phase=="inspect" then helpText ..= "\\n\\n후속 부탁은 아래에서 열어요." end', '''\tif state.phase=="inspect" then
        if figma.storyId==((state.itemId or "")..":followup") then
            local storyText=state.itemId=="pocketWatch" and "닮은 시계의 표시와 필요하면 수선을 확인해 주세요." or "수리 기록을 위해 수선 자국을 확인해 주세요."
            helpText ..= "\\n\\n손님: "..storyText.."\\n발급 사연: 후속 부탁. 아래에서 열어요."
        elseif figma.storyId==((state.itemId or "")..":first") then helpText ..= "\\n\\n발급 사연: 첫 감정."
        else helpText ..= "\\n\\n사연 발급 기록 확인 안 됨." end
    end''')
files['Legacy.client.luau']=legacy
for source,target in [('entry-product-review.project.json','independent-product-review.project.json'),('entry-product-recovery-review.project.json','independent-product-recovery-review.project.json')]:
    data=json.loads((ROOT/source).read_text())
    node=data['tree']['ServerStorage']['Sprint6Candidate']
    node['StoryBook']={'$path':'review/sprint6-independent/StoryBook.luau'}
    node['Modules']['CurioIssuedEnvelope']['$path']='review/sprint6-independent-server/CurioIssuedEnvelope.luau'
    for mode in ('Active','Recovery'): node['Production'+mode]['$path']='review/sprint6-independent-server/Versioned'+mode+'.server.luau'
    for name in ('Cup','Lantern','Phone','Compass','Legacy','Followup'): node['ProductAssets'][name]['$path']='review/sprint6-independent-server/'+name+'.client.luau'
    node['ProductAssets']['SyncState']['$path']='review/sprint6-independent-server/SyncState.luau'
    files['../../'+target]=json.dumps(data,ensure_ascii=False,indent=2)+'\n'
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
OUT.mkdir(parents=True,exist_ok=True)
for name,data in files.items():
    path=OUT/name
    if args.check:
        if not path.exists() or path.read_text()!=data: raise SystemExit('stale: '+str(path))
    else: path.write_text(data)
if args.check: print('Independent server candidate matches fixed v19 sources')
