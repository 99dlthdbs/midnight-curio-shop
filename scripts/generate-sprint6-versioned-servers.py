#!/usr/bin/env python3
"""Generate disabled alternate candidate servers with per-transaction price rules."""
import argparse,difflib
from pathlib import Path
root=Path(__file__).resolve().parent.parent
out=root/'src/server/sprint6/versioned'
def once(src,old,new):
 if src.count(old)!=1: raise ValueError('anchor: '+old[:100])
 return src.replace(old,new,1)
def generate(mode):
 src=(root/f'src/server/sprint6/durable/Production{mode}.server.luau').read_text()
 anchor='if not Policy.allow() or not Policy.priceVersionReady() or not Policy.writerExclusionReady() then return end\n'
 inject='''-- Still blocked above; these modules are private to the alternate review project.
local priceRoot = game:GetService("ServerStorage"):WaitForChild("Sprint6Candidate")
local PriceSession = require(priceRoot:WaitForChild("PriceSession"))
local PriceFactory = require(priceRoot:WaitForChild("PriceRulesFactory"))
local PriceRegistry = require(priceRoot:WaitForChild("PriceRegistry"))
'''
 src=once(src,anchor,anchor+inject)
 old='''		local decoded, progress, ledger, storyToken, deleted, issuedRecords, saved, request
        if success and value ~= nil then
            local ok, a, b, c, d, e, f, g, snapshot = pcall(function()
                local trade, trial, exhibition, token, tombstones, issuances, request = Envelope.decode(value, Rules)
                if not trade then return nil end
                return trade, trial, exhibition, token, tombstones, issuances, request, copy(value)
            end)
            if ok then decoded, progress, ledger, storyToken, deleted, issuedRecords, request, saved = a, b, c, d, e, f, g, snapshot end
        end
		if success and (value == nil or decoded ~= nil) then'''
 new='''        local registryOk, registry = pcall(PriceRegistry.versions)
        local trustOk, trusted = pcall(PriceRegistry.trustedStoreProvenance)
        local book = success and registryOk and trustOk and PriceSession.open(value, registry, Rules, PriceFactory, trusted) or nil
		local decoded, progress, ledger, storyToken, deleted, issuedRecords, saved, request
        if book and value ~= nil then
            local ok, a, b, c, d, e, f, g, snapshot = pcall(function()
                local trade, trial, exhibition, token, tombstones, issuances, request = Envelope.decode(book.source, book.rules)
                if not trade or not book.consistent(exhibition, issuances) then return nil end
                return trade, trial, exhibition, token, tombstones, issuances, request, copy(value)
            end)
            if ok then decoded, progress, ledger, storyToken, deleted, issuedRecords, request, saved = a, b, c, d, e, f, g, snapshot end
        end
		if success and book and (value == nil or decoded ~= nil) then'''
 src=once(src,old,new)
 anchor='\tif session.error then return { ok = false, message = session.error } end\n'
 inject='''    -- Reconstruct a fresh transaction context for each request. Failed attempts
    -- do not mutate the last confirmed session or its durable envelope.
    local registryOk, registry = pcall(PriceRegistry.versions)
    local trustOk, trusted = pcall(PriceRegistry.trustedStoreProvenance)
    local book = registryOk and trustOk and PriceSession.open(session.saved, registry, Rules, PriceFactory, trusted) or nil
    if not book then return {ok=false, message="가격 이력을 확인할 수 없어요. 다시 접속해 주세요."} end
    local Rules = book.rules
'''
 src=once(src,anchor,anchor+inject)
 src=once(src,'Envelope.hasCompaction(session.saved)','Envelope.hasCompaction(book.source)')
 # Advance and restart must not carry the preceding trade's price token forward.
 anchor='\tnextState.version += 1\n'
 inject='''    if (action == "next" or action == "restart") and nextState.phase == "waiting" then
        if not book.clearForNext(nextState) then session.busy=false return {ok=false,message="가격 이력을 확인할 수 없어요."} end
    end
    local nextStoryToken = session.storyToken
    if action == "start" and nextState.phase == "inspect" and (nextState.itemId == "musicBox" or nextState.itemId == "pocketWatch" or nextState.itemId == "paperLantern") then
        local issued, token = pcall(function() return HttpService:GenerateGUID(false) end)
        local versionOk, version = pcall(PriceRegistry.issue)
        if not versionOk or not issued or type(token) ~= "string" or #token == 0 or #token > 80 or not book.issue(nextState, token, version) then
            session.busy=false
            return {ok=false, state=copy(session.state), trial=publicTrial(session), message="거래 가격을 확인할 수 없어요."}
        end
        nextStoryToken=token
    elseif nextState.phase ~= "inspect" and nextState.phase ~= "negotiate" and nextState.phase ~= "counter" then
        nextStoryToken=nil
    end
'''
 src=once(src,anchor,inject+anchor)
 old='''    local nextStoryToken = session.storyToken
    if action == "start" and nextState.phase == "inspect" and (nextState.itemId == "musicBox" or nextState.itemId == "pocketWatch" or nextState.itemId == "paperLantern") then
        local issued, token = pcall(function() return HttpService:GenerateGUID(false) end)
        if not issued or type(token) ~= "string" or #token == 0 or #token > 80 then
            session.busy=false
            return {ok=false, state=copy(session.state), trial=publicTrial(session), message="손님 이야기를 준비할 수 없어요."}
        end
        nextStoryToken=token
    elseif nextState.phase ~= "inspect" and nextState.phase ~= "negotiate" and nextState.phase ~= "counter" then
        nextStoryToken=nil
    end
'''
 src=once(src,old,'')
 old='pcall(Envelope.encode, nextState, trial, Rules, session.saved, ledger, nextStoryToken, action == "compactLossless", deleted, issuedRecords, nextRequest or false)'
 new='pcall(Envelope.encode, nextState, trial, Rules, book.source, ledger, nextStoryToken, action == "compactLossless", deleted, issuedRecords, nextRequest or false)'
 src=once(src,old,new)
 anchor='''        if action == "compactLossless" then
            -- JSON length is only a conservative candidate check, not a platform capacity claim.'''
 inject='''        if not book.consistent(ledger, issuedRecords) then session.busy=false; session.error="거래 가격 이력을 확인할 수 없어요. 다시 접속해 주세요."; return {ok=false,message=session.error} end
        savedNext = book.wrap(savedNext)
        if not savedNext then session.busy=false; session.error="가격 이력을 저장할 수 없어요. 다시 접속해 주세요."; return {ok=false,message=session.error} end
'''
 src=once(src,anchor,inject+anchor)
 # Roblox callbacks are write-only: keep the handler in a local and assign once.
 src=once(src,'remote.OnServerInvoke = function(player, action, value, expectedVersion)', 'local function runConfirmedAction(player, action, value, expectedVersion)')
 # Price projection is derived only from the confirmed state and confirmed envelope.
 src += """
remote.OnServerInvoke = function(player, action, value, expectedVersion)
    local result = runConfirmedAction(player, action, value, expectedVersion)
    local session = sessions[player]
    if type(result) ~= "table" or type(result.state) ~= "table" or not session or session.error
        or not session.state or result.state.version ~= session.state.version then return result end
    local ok, registry = pcall(PriceRegistry.versions)
    local trustOk, trusted = pcall(PriceRegistry.trustedStoreProvenance)
    local book = ok and trustOk and PriceSession.open(session.saved, registry, Rules, PriceFactory, trusted) or nil
    if not book then return result end
    local prices = {revision=result.state.version, current=book.view(result.state), pending={}}
    if type(result.pending) == "table" then
        for _,record in ipairs(result.pending) do
            if type(record.id) == "string" and type(record.trade) == "table" then
                prices.pending[record.id] = book.view(record.trade)
            end
        end
    end
    if session.busy or session.error or not session.state or result.state.version ~= session.state.version then return result end
    result.prices=prices
    return result
end
"""
 return src
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for mode in ('Active','Recovery'):
 path=out/('Versioned'+mode+'.server.luau');content=generate(mode)
 if args.check:
  old=path.read_text() if path.exists() else ''
  if old!=content:
   print(''.join(difflib.unified_diff(old.splitlines(True),content.splitlines(True))))
   raise SystemExit('versioned product server stale')
 else:path.write_text(content)
if args.check: print('Versioned candidate servers match product inputs')
