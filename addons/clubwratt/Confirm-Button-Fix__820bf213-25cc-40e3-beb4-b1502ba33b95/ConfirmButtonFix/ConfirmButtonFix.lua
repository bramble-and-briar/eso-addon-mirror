-- ConfirmButtonFix.lua: the add-on's table and its log line; the two parts follow in their own files.
--
-- The gamepad UI's confirm buttons stop working when the game no longer trusts them, which an
-- add-on's own prompt or hook can bring about. Two parts keep them trusted:
--   ConfirmButtonFixPromptButtons.lua   a prompt's untrusted buttons are thrown away when it
--                                       closes, whichever add-on showed it
--   ConfirmButtonFixListing.lua         the guild trader's "begin a listing" function stays the
--                                       game's own under TSC Price Fetcher's hook
--   ConfirmButtonFixDialog.lua          the game's dialog function stays its own under an add-on's
--                                       wrapper (Dolgubon's Lazy Writ Crafter), where it loads first
local NAME = "ConfirmButtonFix"

local ConfirmButtonFix = {
    name = NAME,
    promptButtons = nil,    -- set by ConfirmButtonFixPromptButtons.lua
    listing = nil,          -- set by ConfirmButtonFixListing.lua
    dialog = nil,           -- set by ConfirmButtonFixDialog.lua
}

local logger = nil

---A line for LibConsoleLogger's buffer, where that library is installed; never to chat.
function ConfirmButtonFix.Log(fmt, ...)
    if logger == nil then
        local lib = rawget(_G, "LibConsoleLogger")
        local ok, made = false, nil
        if type(lib) == "table" and type(lib.For) == "function" then
            ok, made = pcall(lib.For, lib, NAME)
        end
        logger = ok and type(made) == "table" and type(made.Buffer) == "function" and made or false
    end
    if logger then
        pcall(logger.Buffer, logger, string.format(fmt, ...))
    end
end

---@return string what both parts have done, for another add-on or a test to read
function ConfirmButtonFix.StateText()
    local parts = {}
    for _, key in ipairs({ "promptButtons", "listing", "dialog" }) do
        local part = ConfirmButtonFix[key]
        parts[#parts + 1] = key .. ": " .. (type(part) == "table" and part.StateText() or "not loaded")
    end
    return table.concat(parts, "; ")
end

_G[NAME] = ConfirmButtonFix
