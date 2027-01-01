-- Server-only release barrier. No price, schedule or writer exclusion has been
-- approved. This module deliberately has no runtime setter or client input.
local Policy = {}
function Policy.allow()
    return false
end
function Policy.priceVersionReady()
    return false
end
function Policy.writerExclusionReady()
    return false
end
function Policy.nextItem(_state, _trial)
    return nil
end
-- No story issuance policy or schedule has been approved.
function Policy.nextStory(_item, _history)
    return nil
end
return Policy
