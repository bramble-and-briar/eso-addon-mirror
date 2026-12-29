-- Collects load-time garbage. The manifest lists this file three times, and the
-- game runs it once per line: after a third and two thirds of the add-on's source,
-- and as the LAST entry, before the engine loads this addon's SavedVariables.
-- Loading leaves dead main chunks and compiler temporaries in the shared Lua
-- heap. Collecting between files lets the next ones reuse that space instead of
-- growing the console Add-On Memory gauge, and the last collection does the same
-- for the saved graph, even when collection itself barely lowers the gauge.
-- Each run walks the whole shared heap, inside the 1,000 ms the engine gives
-- add-on code before it resets the allowance: hence three, and their durations.
local startMs = GetGameTimeMilliseconds()
collectgarbage("collect")
if BattleScrolls then
    ---@type number[]
    BattleScrolls.startupCollectionsMs = BattleScrolls.startupCollectionsMs or {}
    table.insert(BattleScrolls.startupCollectionsMs, GetGameTimeMilliseconds() - startMs)
end
