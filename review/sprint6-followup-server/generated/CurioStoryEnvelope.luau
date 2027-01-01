-- Review-only v9: a story identity belongs to the same atomic trade snapshot.
local Previous=require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioRetainedEnvelope"))
local Envelope={capacity=Previous.capacity,limit=Previous.limit}
local oldMarker,marker="curio-progress-envelope-v8","curio-progress-envelope-v9"
local function copy(x)
    if type(x)~="table" then return x end
    local out={} for k,v in pairs(x) do out[k]=copy(v) end return out
end
local function valid(token,trade)
    if token==nil then return true end
    return type(token)=="string" and #token>0 and #token<=80
        and (trade.phase=="inspect" or trade.phase=="negotiate" or trade.phase=="counter")
        and (trade.itemId=="musicBox" or trade.itemId=="pocketWatch" or trade.itemId=="paperLantern" or trade.itemId=="teaCup" or trade.itemId=="deskPhone" or trade.itemId=="compass")
end
Envelope.fresh,Envelope.freshLedger,Envelope.afterLegacy,Envelope.record=Previous.fresh,Previous.freshLedger,Previous.afterLegacy,Previous.record
function Envelope.decode(raw,rules)
    local prior=copy(raw)
    local token
    if type(prior)=="table" and prior.phase==nil and prior.format==marker then
        token=prior.curioStoryToken prior.curioStoryToken=nil prior.format=oldMarker
    elseif type(prior)=="table" and prior.phase==nil and prior.curioStoryToken~=nil then
        return nil -- A previously unknown field is never claimed or overwritten.
    end
    local trade,trial,ledger=Previous.decode(prior,rules)
    if not trade or not valid(token,trade) then return nil end
    return trade,trial,ledger,token
end
function Envelope.encode(trade,trial,rules,previous,ledger,token)
    if not valid(token,trade) or (previous~=nil and not Envelope.decode(previous,rules)) then return nil end
    local prior=copy(previous)
    if type(prior)=="table" and prior.phase==nil and prior.format==marker then
        prior.format=oldMarker prior.curioStoryToken=nil
    end
    local out=Previous.encode(trade,trial,rules,prior,ledger)
    if not out then return nil end
    out.format=marker out.curioStoryToken=token
    return out
end
return Envelope
