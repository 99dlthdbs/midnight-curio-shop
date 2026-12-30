local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function button(name, text, callback, accent)", 1, true))
local last = assert(source:find("\nrestoredAction = function", first, true))
local captionFirst = assert(source:find("local function clue(key, name, initial, share)", last, true))
local captionLast = assert(source:find('\n\t\t\tif not quotaBlocked()', captionFirst, true))
local labels, callbacks, captions = {}, {}, {}
local env = {
    state = {phase = "inspect", discovered = {}, disclosed = {}}, actions = {}, palette = {gold = 1, cream = 2},
    Rules = require("../src/shared/CurioRules"),
    UDim2 = {new = function(...) return {...} end},
    makeButton = function(_, name, text, callback) captions[name] = text callbacks[name] = callback return {Text = text, SetAttribute = function() end} end,
    compactVisual = function(node, label) table.insert(labels, label) end,
    render = function() end, focusContent = function() end,
}
env.invoke = function(action, key) env.lastAction = action env.lastKey = key end
local create = luau.load(source:sub(first, last - 1) .. "\nreturn button", {environment = env})()
env.button = create
local addClues = luau.load(source:sub(captionFirst, captionLast - 1)
    .. "\nreturn function() return selectedClue end, function() selectedClue = nil end", {environment = env})
for _, item in {"musicBox", "pocketWatch"} do
    env.state.itemId = item
    for _, step in {"find", "share", "cancel"} do
        env.state.discovered = {mark = step ~= "find", repair = step ~= "find"}
        env.state.disclosed = {mark = step == "cancel", repair = step == "cancel"}
        table.clear(labels)
        local selected, reset = addClues()
        local verb = step == "find" and "찾기" or step == "share" and "공개" or "취소"
        assert(labels[1] == "표시\n" .. verb and labels[2] == "자국\n" .. verb)
        assert(captions.MarkTool == (step == "find" and "표시 찾기" or step == "share" and "표시 알리기" or "표시 공개 취소"))
        assert(captions.RepairTool == (step == "find" and "자국 찾기" or step == "share" and "자국 알리기" or "자국 공개 취소"))
        env.lastAction = nil
        callbacks.MarkTool()
        if step == "find" then assert(selected() == "mark" and not env.lastAction)
        else assert(env.lastAction == "disclose" and env.lastKey == "mark") end
        reset()
        env.lastAction = nil
        callbacks.RepairTool()
        if step == "find" then assert(selected() == "repair" and not env.lastAction)
        else assert(env.lastAction == "disclose" and env.lastKey == "repair") end
        reset()
    end
end
print("CurioCompactClueActions: both items, both clues and each next action passed with doubles")
