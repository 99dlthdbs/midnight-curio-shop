local RotationMode = require("../src/shared/CurioRotationMode")

local function scenario()
    local bound, calls, changes = {}, {}, {}
    local eligible = true
    local env = {
        eligible = function() return eligible end,
        bindEntry = function(fn) bound.entry = fn end,
        unbindEntry = function() bound.entry = nil end,
        bindMovement = function(move, leave) bound.move, bound.leave = move, leave end,
        unbindMovement = function() bound.move, bound.leave = nil, nil end,
        rotate = function(direction) table.insert(calls, direction) end,
        changed = function(value) table.insert(changes, value) end,
    }
    local mode = RotationMode.new(env)
    return {mode = mode, bound = bound, calls = calls, changes = changes,
        setEligible = function(value) eligible = value end}
end
local a, b = scenario(), scenario()
a.mode:focus()
assert(a.bound.entry and not a.bound.move and not b.bound.entry)
assert(a.bound.entry(false) and not a.mode:isActive())
assert(a.bound.entry(true) and a.mode:isActive() and a.bound.move and a.bound.leave)
assert(a.bound.move(false, "up") and #a.calls == 0)
assert(a.bound.move(true, "up") and a.calls[1] == "up")
assert(a.bound.leave(true) and not a.mode:isActive() and not a.bound.move and a.bound.entry)
assert(a.bound.entry(true) and a.mode:isActive())
a.mode:exit()
assert(not a.mode:isActive() and a.bound.entry and not a.bound.move)
a.bound.entry(true)
a.setEligible(false)
local stale = a.bound.move
assert(not stale(true, "left") and not a.mode:isActive() and a.bound.entry and #a.calls == 1)
a.setEligible(true)
a.bound.entry(true)
a.mode:blur()
assert(not a.mode:isActive() and not a.bound.entry and not a.bound.move)
a.mode:blur()
assert(#b.calls == 0 and not b.mode:isActive())
print("CurioRotationMode: focused entry, exit, eligibility and isolation passed with doubles")
