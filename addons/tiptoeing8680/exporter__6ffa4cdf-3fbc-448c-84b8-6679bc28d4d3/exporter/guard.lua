-- guard.lua: decides whether this add-on is allowed to run for the current account.
--
-- Console uploads are public and there is no private test channel. The ESOUI moderators
-- suggest guarding test builds so they do nothing for anyone but the author (and, here,
-- a short list of friends testing it).
--
-- BEFORE UPLOADING TO CONSOLE: put every account @handle that may use the add-on in
-- ALLOWED_DISPLAY_NAMES below, one per line. The leading "@" is optional and capitalisation
-- doesn't matter. "@CHANGE_ME" entries are ignored; if no real handle is listed, the add-on
-- is inert on console. On the PC dev client it always runs (it's only ever uploaded to console).
--
-- PRIVACY: every handle listed here ships in the uploaded file, and anyone who downloads the
-- add-on can read them. Ask your friends before adding theirs.

CompanionExport = CompanionExport or {}

if CompanionExport_MemMarks then
    CompanionExport_MemMarks.afterVendor = collectgarbage("count") -- qrencode.lua has just loaded
end

CompanionExport.ALLOWED_DISPLAY_NAMES = { -- <-- the only lines to edit
    "@meow-flash",
    "@angry_hulk9",
}

local PLACEHOLDER = "@change_me"

local function normalise(name)
    name = string.lower(name or "")
    if string.sub(name, 1, 1) ~= "@" then
        name = "@" .. name
    end
    return name
end

function CompanionExport.IsAllowed()
    if not IsConsoleUI() then
        return true
    end
    local me = normalise(GetDisplayName())
    if me == "@" or me == PLACEHOLDER then
        return false
    end
    for _, name in ipairs(CompanionExport.ALLOWED_DISPLAY_NAMES or {}) do
        local allowed = normalise(name)
        if allowed ~= PLACEHOLDER and allowed ~= "@" and allowed == me then
            return true
        end
    end
    return false
end
