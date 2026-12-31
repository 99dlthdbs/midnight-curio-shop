-- Review-only v10: represent exactly equal pending snapshots by reference.
-- This is reversible, not an assertion that any particular stored value becomes smaller.
local Previous=require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioStoryEnvelope"))
local Envelope={capacity=Previous.capacity,limit=Previous.limit}
local marker="curio-progress-envelope-v10"
local function copy(x)
    if type(x)~="table" then return x end
    local out={} for k,v in pairs(x) do out[k]=copy(v) end return out
end
local function same(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function expand(raw)
    if type(raw)~="table" or raw.format~=marker or type(raw.source)~="table"
        or raw.source.format~="curio-progress-envelope-v9" or type(raw.refs)~="table" then return nil end
    local source=copy(raw.source)
    if type(source.exhibition)~="table" or type(source.exhibition.pending)~="table" then return nil end
    local rows=source.exhibition.pending.records
    if type(rows)~="table" then return nil end
    local count=#raw.refs
    local seen={}
    for k in pairs(raw.refs) do if type(k)~="number" or k%1~=0 or k<1 or k>count then return nil end end
    for _,index in ipairs(raw.refs) do
        if type(index)~="number" or index%1~=0 or index<1 or seen[index] or type(rows[index])~="table"
            or type(rows[index].origin)~="table" or rows[index].trade~=nil then return nil end
        seen[index]=true
        rows[index].trade=copy(rows[index].origin)
    end
    return source
end
Envelope.fresh,Envelope.freshLedger,Envelope.afterLegacy,Envelope.record=Previous.fresh,Previous.freshLedger,Previous.afterLegacy,Previous.record
function Envelope.decode(raw,rules)
    local ok,trade,trial,ledger,token=pcall(function()
        local prior=raw
        if type(raw)=="table" and raw.phase==nil and raw.format==marker then
            prior=expand(raw) if not prior then return nil end
        end
        return Previous.decode(prior,rules)
    end)
    if not ok then return nil end
    return trade,trial,ledger,token
end
function Envelope.encode(trade,trial,rules,previous,ledger,token,forceCompact)
    if previous~=nil and not Envelope.decode(previous,rules) then return nil end
    local wasWrapped=type(previous)=="table" and previous.phase==nil and previous.format==marker
    if wasWrapped and forceCompact then return nil end -- already represented, no duplicate write
    local prior=wasWrapped and expand(previous) or previous
    local out=Previous.encode(trade,trial,rules,prior,ledger,token)
    if not out then return nil end
    if not wasWrapped and not forceCompact then return out end
    if type(out.exhibition)~="table" or type(out.exhibition.pending)~="table" then return nil end
    local rows=out.exhibition.pending.records
    if type(rows)~="table" then return nil end
    local refs={}
    for index,row in ipairs(rows) do
        if type(row)=="table" and type(row.origin)=="table" and type(row.trade)=="table" and same(row.origin,row.trade) then
            table.insert(refs,index) row.trade=nil
        end
    end
    if forceCompact and #refs==0 then return nil end
    local wrapped=wasWrapped and copy(previous) or {}
    wrapped.format,wrapped.source,wrapped.refs=marker,out,refs
    return wrapped
end
return Envelope
