-- In-memory model only: no service, restore implementation or real backup guarantee.
local function clone(v) if type(v)~="table" then return v end local out={} for k,x in pairs(v) do out[k]=clone(x) end return out end
local function restore(backup,journal,proof)
 if type(backup)~="table" or type(journal)~="table" or type(proof)~="table"
  or type(backup.owner)~="string" or journal.owner~=backup.owner or proof.owner~=backup.owner
  or journal.authoritative~=true or proof.writerFence~=true or proof.journalStable~=true
  or type(journal.revision)~="number" or proof.revision~=journal.revision
  or type(backup.revision)~="number" or backup.revision>journal.revision
  or type(journal.deleted)~="table" or type(backup.items)~="table" or type(backup.pending)~="table"
  or type(backup.displayed)~="number" or backup.displayed~=#backup.items then return nil end
 local seen={} local count=#journal.deleted
 for k in pairs(journal.deleted) do if type(k)~="number" or k%1~=0 or k<1 or k>count then return nil end end
 for _,t in ipairs(journal.deleted) do
  if type(t)~="table" or type(t.id)~="string" or #t.id==0 or seen[t.id] then return nil end
  seen[t.id]=true
 end
 for _,r in ipairs(backup.pending) do if type(r)~="table" or seen[r.id] then return nil end end
 local out=clone(backup) local kept={} local itemIds={}
 for _,r in ipairs(out.items) do
  if type(r)~="table" or type(r.id)~="string" or itemIds[r.id] then return nil end
  itemIds[r.id]=true if not seen[r.id] then table.insert(kept,r) end
 end
 out.items=kept out.displayed=#kept
 if out.phase=="closed" and out.result=="display" and out.displayed==0 then return nil end
 return out
end
for _,item in {"musicBox","pocketWatch"} do
 local backup={owner="owner",revision=3,items={{id="deleted",item=item},{id="keep",item=item,future={unknown=true}}},pending={{id="pending",item=item}},displayed=2,money=650,day=3,future={unknown="keep"},phase="waiting"}
 local journal={owner="owner",authoritative=true,revision=5,deleted={{id="deleted"}}}
 local proof={owner="owner",writerFence=true,journalStable=true,revision=5}
 local result=assert(restore(backup,journal,proof))
 assert(#result.items==1 and result.items[1].id=="keep" and result.items[1].future.unknown and result.money==650 and result.day==3 and result.pending[1].id=="pending" and result.future.unknown=="keep")
 assert(#backup.items==2,"backup is never mutated")
 assert(not restore(backup,nil,proof))
 local bad=clone(proof) bad.writerFence=false assert(not restore(backup,journal,bad))
 bad=clone(proof) bad.journalStable=false assert(not restore(backup,journal,bad))
 bad=clone(proof) bad.revision=4 assert(not restore(backup,journal,bad))
 bad=clone(proof) bad.owner="other" assert(not restore(backup,journal,bad))
 local foreign=clone(journal) foreign.owner="other" assert(not restore(backup,foreign,proof))
 foreign=clone(journal) foreign.deleted={{id="pending"}} assert(not restore(backup,foreign,proof))
 foreign=clone(journal) foreign.deleted={{id="deleted"},{id="deleted"}} assert(not restore(backup,foreign,proof))
 local unknown=clone(backup) unknown.displayed=nil assert(not restore(unknown,journal,proof))
 local mismatch=clone(backup) mismatch.displayed=99 assert(not restore(mismatch,journal,proof))
 local duplicate=clone(backup) duplicate.items[2].id="deleted" assert(not restore(duplicate,journal,proof))
 local closed=clone(backup) closed.items={{id="deleted",item=item}} closed.displayed=1 closed.phase="closed" closed.result="display" assert(not restore(closed,journal,proof))
end
print("Separate deletion journal model: verified fence required, deleted IDs filtered, failures stop; no real backup tested")
