-- Optional libraries never prevent the standalone games from loading.
-- ESO's AddOnManager exposes the numeric ## AddOnVersion from the manifest.
local C=CZMiniGames
local M={}
C.Compat=M
function M.version(name)
    local am=GetAddOnManager()
    for i=1,am:GetNumAddOns() do
        if am:GetAddOnInfo(i)==name then
            return am:GetAddOnVersion(i)
        end
    end
end
function M.supports(name,minimum)
    local version=M.version(name)
    return type(version)=="number" and version>=minimum
end

-- Account-wide preferences and addon-only cosmetics are intentionally shared.
-- Match history/stats belong to the current megaserver; active match recovery
-- and collection-exchange receipts already use realm/account-specific keys.
-- Old records had no realm metadata. Import them only once, to the first
-- realm used after upgrade, and retain the original snapshot as a backup.
function M.records(sv,world)
    if type(world)~="string" or world=="" then return sv end
    if type(sv.realmRecords)~="table" then sv.realmRecords={} end
    local roots=sv.realmRecords
    if type(roots.worlds)~="table" then roots.worlds={} end
    local row=roots.worlds[world]
    if type(row)~="table" then row={};roots.worlds[world]=row end
    if not roots.legacyImportedTo then
        if type(row.stats)~="table" then row.stats=C.deepCopy(type(sv.stats)=="table" and sv.stats or {}) end
        if type(row.history)~="table" then row.history=C.deepCopy(type(sv.history)=="table" and sv.history or {}) end
        roots.legacyImportedTo=world
    end
    if type(row.stats)~="table" then row.stats={} end
    if type(row.history)~="table" then row.history={} end
    return row
end
