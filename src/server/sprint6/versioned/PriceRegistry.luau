-- Server-only placeholder, not an authorization mechanism.
-- No immutable release version or issuance is approved.
local Registry={}
function Registry.versions() return {} end
function Registry.issue() return nil end
function Registry.trustedStoreProvenance() return false end
return Registry
