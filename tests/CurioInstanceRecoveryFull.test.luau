-- Reuse the common test; only PR59 auto-read expectations are adapted.
-- Exact anchors and individual failed assertion text are checked to prevent silent skips.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local code = fs.readFile("tests/CurioClientRecovery.test.luau")
local function replaceOnce(source,old,new)
    local first,last=string.find(source,old,1,true)
    assert(first and not string.find(source,old,last+1,true),"shared recovery test anchor changed")
    return string.sub(source,1,first-1)..new..string.sub(source,last+1)
end
code=replaceOnce(code,[====[require("../src/shared/CurioRules")]====],[====[require("./src/shared/CurioRules")]====])
code=replaceOnce(code,[====[local source = fs.readFile(process.args[1] or "src/client/CurioClient.client.luau")]====],[====[local source = fs.readFile("src/client/CurioInstanceClient.client.luau")]====])
code=replaceOnce(code,[====[local function scenario(mode, checks, prelude)
]====],[====[-- Each entry identifies a PR59 legacy auto-read expectation, not an ignored failure.
-- Execute all preceding setup/assertions, verify the expected old assertion still matches,
-- then assert the new no-read/no-write boundary; independent focused tests cover UI state.
local changedExpectations = {
    [9]={7,"assert(not recovering and not string.find(speech.Text, \"잠들곤 했어요.\", 1, true))"},
    [18]={11,"assert(not recovering and GuiService.SelectedObject == close and transfers == 1)"},
    [117]={5,"assert(not recovering and state.phase == \"waiting\" and arrivalCalls() == 1)"},
    [118]={6,"assert(not recovering and speech.Text == \"오르골을 팔았어요!\\n산 가격: 350코인\\n판 가격: 500코인\\n번 돈: 150코인\")"},
    [122]={4,"assert(recovering and not waitingExpired)"},
    [123]={4,"assert(recovering and not waitingExpired)"},
    [127]={6,"assert(state.discovered[\"mark\"] == true)"},
    [128]={7,"assert(state.discovered[\"mark\"] == true)"},
    [129]={7,"assert(state.discovered[\"mark\"] == true)"},
    [133]={6,"assert(state.discovered[\"repair\"] == true)"},
    [134]={7,"assert(state.discovered[\"repair\"] == true)"},
    [135]={7,"assert(state.discovered[\"repair\"] == true)"},
    [136]={5,"assert(messageFocusCalls() == 1)"},
    [138]={5,"assert(messageFocusCalls() == 1)"},
    [140]={4,"assert(speech.Text == \"350코인에 산 오르골을 진열장에 넣어보세요.\")"},
    [145]={7,"assert(not recovering and string.find(speech.Text, \"희망 370\", 1, true))"},
    [147]={12,"assert(not recovering and speech.Text == original and stage.CanvasPosition == 225)"},
    [150]={4,"assert(not recovering and not waitingExpired)"},
    [170]={6,"assert(displayConfirmed and not recovering and state.displayed == 1)"},
    [172]={17,"assert(not recovering and not helpPanel.Visible and not speech.Text:find(story, 1, true))"},
    [173]={17,"assert(not recovering and not helpPanel.Visible and not speech.Text:find(story, 1, true))"},
    [174]={8,"assert(not recovering and state.version == 12 and customerStory == nil)"},
    [175]={8,"assert(not recovering and state.version == 12 and customerStory == nil)"},
    [186]={9,"assert(not recovering and customerStory and customerStory.text == story)"},
    [195]={9,"assert(not recovering and customerStory and customerStory.text == story)"},
    [204]={7,"assert(not recovering and customerStory and customerStory.text == story and state.version == 12)"},
    [205]={7,"assert(not recovering and customerStory and customerStory.text == story and state.version == 12)"},
    [206]={7,"assert(not recovering and customerStory and customerStory.text == story and state.version == 12)"},
    [207]={7,"assert(not recovering and customerStory and customerStory.text == story and state.version == 12)"},
    [208]={7,"assert(not recovering and customerStory and customerStory.text == story and state.version == 12)"},
    [209]={7,"assert(not recovering and customerStory and customerStory.text == story and state.version == 12)"},
    [210]={4,"assert(coroutine.resume(retry) and pending and recovering)"},
    [211]={2,"advance(2) assert(not recovering and customerStory == nil)"},
    [214]={9,"assert(not recovering and speech.Text == \"거래 대사\")"},
    [215]={13,"assert(customerStory and customerStory.text == story)"},
    [216]={16,"assert(customerStory == nil and state.phase == \"closed\")"},
    [217]={16,"assert(customerStory == nil and state.phase == \"closed\")"},
    [218]={13,"assert(customerStory and customerStory.text == story)"},
    [219]={16,"assert(customerStory == nil and state.phase == \"closed\")"},
    [220]={16,"assert(customerStory == nil and state.phase == \"closed\")"},
    [224]={4,"assert(state.discovered.mark and not recovering)"},
    [233]={9,"assert(not recovering and not feedback.Visible and state.discovered.mark)"},
    [245]={7,"assert(not recovering and not feedback.Visible)"},
    [246]={7,"assert(not recovering and not feedback.Visible and not state.discovered.repair)"},
    [248]={9,"assert(not recovering and state.phase == \"waiting\" and state.money == 0, \"recovery state \" .. tostring(recovering) .. \" \" .. tostring(state.phase))"},
    [249]={9,"assert(not recovering and state.phase == \"waiting\" and state.money == 0, \"recovery state \" .. tostring(recovering) .. \" \" .. tostring(state.phase))"},
}
local scenarioNumber, replacedCount = 0, 0
local function scenario(mode, checks, prelude)
    scenarioNumber += 1
]====])
code=replaceOnce(code,[====[local now, queue, count = 0, {}, 0]====],[====[local now, queue, count = 0, {}, 0
    local afterMutation, readsAfterMutation = false, 0]====])
code=replaceOnce(code,[====[        count += 1
        return mode(action, count)]====],[====[        count += 1
        if action == "get" then if afterMutation then readsAfterMutation += 1 end
        else afterMutation, readsAfterMutation = true, 0 end
        return mode(action, count)]====])
code=replaceOnce(code,[====[    env.advance = function(delta)]====],[====[    env.readsAfterMutation = function() return readsAfterMutation end
    env.advance = function(delta)]====])
code=replaceOnce(code,[====[    local program = prelude]====],[====[    local change = changedExpectations[scenarioNumber]
    if change then
        replacedCount += 1
        local lines={} for line in (checks.."\n"):gmatch("(.-)\n") do table.insert(lines,line) end
        assert(lines[change[1]] and string.find(lines[change[1]],change[2],1,true), "old expectation changed at case "..scenarioNumber)
        local kept={} for i=1,change[1]-1 do table.insert(kept,lines[i]) end
        local closeConditional = (scenarioNumber==186 or scenarioNumber==195 or scenarioNumber==215 or scenarioNumber==218) and "\nend\n" or "\n"
        checks=table.concat(kept,"\n") .. closeConditional .. [[
            assert(recovering and waitingExpired and not pending, "must await reconnect")
            assert(readsAfterMutation()==0, "automatic read after uncertain mutation")
            local lastConfirmed, beforeCalls = state, calls()
            advance(30)
            invoke("get") invoke("sell", "general")
            assert(calls()==beforeCalls and state==lastConfirmed, "no reads or writes before reconnect")
        ]]
    end
    local program = prelude]====])
code ..= [====[
assert(scenarioNumber==249 and replacedCount==46, "recovery scenario inventory changed")
print("Instance recovery full: 203 unchanged cases and 46 explicitly rechecked no-retry boundaries passed")
]====]
luau.load(code,{environment={require=require}})()
