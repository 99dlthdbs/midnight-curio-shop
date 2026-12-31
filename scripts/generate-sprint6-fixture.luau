-- Build-only transforms. Output stays in the isolated temporary build directory.
local fs=require("@lune/fs")
local process=require("@lune/process")
local function replace(source, old, new)
 local at=source:find(old, 1, true)
 assert(at, "fixture source anchor missing: "..old)
 return source:sub(1,at-1)..new..source:sub(at+#old)
end
local function fixture(path)
 local s=fs.readFile(path)
 if path:find("CurioRules.luau",1,true) then
  s=replace(s, 's.itemId ~= "musicBox" and s.itemId ~= "pocketWatch"', 's.itemId ~= "musicBox" and s.itemId ~= "pocketWatch" and s.itemId ~= "paperLantern"')
 elseif path:find("CurioPersistentEnvelope.luau",1,true) then
  s=replace(s, '{"musicBox", "pocketWatch"}', '{"musicBox", "pocketWatch", "paperLantern"}')
  s=replace(s, 'id == "musicBox" or id == "pocketWatch"', 'id == "musicBox" or id == "pocketWatch" or id == "paperLantern"')
 elseif path:find("CurioInstanceEnvelope.luau",1,true) then
  s=replace(s, 'r.item ~= "musicBox" and r.item ~= "pocketWatch"', 'r.item ~= "musicBox" and r.item ~= "pocketWatch" and r.item ~= "paperLantern"')
  s=replace(s, 'item ~= "musicBox" and item ~= "pocketWatch"', 'item ~= "musicBox" and item ~= "pocketWatch" and item ~= "paperLantern"')
 elseif path:find("CurioPendingEnvelope.luau",1,true) then
  s=replace(s, 'r.origin.itemId ~= "musicBox" and r.origin.itemId ~= "pocketWatch"', 'r.origin.itemId ~= "musicBox" and r.origin.itemId ~= "pocketWatch" and r.origin.itemId ~= "paperLantern"')
 elseif path:find("CurioPendingActions.luau",1,true) then
  s=replace(s, 'state.itemId ~= "musicBox" and state.itemId ~= "pocketWatch"', 'state.itemId ~= "musicBox" and state.itemId ~= "pocketWatch" and state.itemId ~= "paperLantern"')
 elseif path:find("CurioStoryEnvelope.luau",1,true) then
  s=replace(s, 'trade.itemId=="musicBox" or trade.itemId=="pocketWatch"', 'trade.itemId=="musicBox" or trade.itemId=="pocketWatch" or trade.itemId=="paperLantern"')
 elseif path:find("CurioIssuedEnvelope.luau",1,true) then
  s=replace(s, 'e.item~="musicBox" and e.item~="pocketWatch"', 'e.item~="musicBox" and e.item~="pocketWatch" and e.item~="paperLantern"')
 elseif path:find("CurioInstanceActive.server.luau",1,true) or path:find("CurioInstanceRecovery.server.luau",1,true) then
  s=replace(s, '{musicBox = 0, pocketWatch = 0}, {musicBox = 0, pocketWatch = 0}', '{musicBox = 0, pocketWatch = 0, paperLantern = 0}, {musicBox = 0, pocketWatch = 0, paperLantern = 0}')
  s=replace(s, '{"musicBox", "pocketWatch"}', '{"musicBox", "pocketWatch", "paperLantern"}')
  s=replace(s, 'session.exhibitionLedger.types.pocketWatch or #session.exhibitionLedger.instances.records', 'session.exhibitionLedger.types.pocketWatch or session.exhibitionLedger.types.paperLantern or #session.exhibitionLedger.instances.records')
  s=replace(s, 'nextState.itemId == "musicBox" or nextState.itemId == "pocketWatch"', 'nextState.itemId == "musicBox" or nextState.itemId == "pocketWatch" or nextState.itemId == "paperLantern"')
 end
 return s
end

local dir=assert(process.args[1])
for _,path in {
 "src/shared/CurioRules.luau", "src/server/CurioPersistentEnvelope.luau",
 "src/server/CurioInstanceEnvelope.luau", "src/server/CurioPendingEnvelope.luau",
 "src/server/CurioPendingActions.luau", "src/server/CurioStoryEnvelope.luau",
 "src/server/CurioIssuedEnvelope.luau", "src/server/CurioInstanceActive.server.luau",
 "src/server/CurioInstanceRecovery.server.luau"
} do
 local name=path:match("([^/]+)$")
 local source=fixture(path)
 if name=="CurioRules.luau" then
  source=replace(source, 'return Rules.itemId(state) == "pocketWatch" and "오래된 회중시계" or "오르골"', 'return Rules.itemId(state) == "paperLantern" and "종이 등" or (Rules.itemId(state) == "pocketWatch" and "오래된 회중시계" or "오르골")')
  source=replace(source, 'return true, value.clue == "mark" and "발견! 도감과 같은 표시예요." or "발견! 고친 자국이 세 줄이에요."', 'return true, Rules.itemId(state) == "paperLantern" and (value.clue == "mark" and "발견! 이음새가 겹쳐 있어요." or "발견! 빛이 고르게 나와요.") or (value.clue == "mark" and "발견! 도감과 같은 표시예요." or "발견! 고친 자국이 세 줄이에요.")')
 end
 fs.writeFile(dir.."/"..name,source)
end
