-- Placeholder. The LPI Companion overwrites this while it runs, so the addon can tell on each
-- UI load whether the Companion was running. Do not edit.
local c = PVPDataInsight.Companion or {}
PVPDataInsight.Companion = c
c.seen, c.running = 0, false
