local ME = AllinOne
local Lib = LibUser562

local EVENT_NAME    = "AllinOne_WhatsNew"
local OTHER_LIBRARY = "LibGroupBroadcast"
local MESSAGE_ID    = "groupBroadcast"
local DELAY_SECONDS = 5

--------------------------------------------------
-- Whats New
--------------------------------------------------
local function Message()
    return ME:Accent("Do you use LibGroupBroadcast?") .. "\n"
        .. "If your group uses All In One, I recommend turning LibGroupBroadcast off in Add-Ons, or uninstalling it.\n"
        .. "All In One already has group ults, magicka, stamina, DPS, build sharing and multiplayer games,\n"
        .. "but they don't work while LibGroupBroadcast is on.\n\n"
        .. "After that, turn on " .. ME:Accent("Group Sharing") .. " in All In One, under Group.\n\n"
        .. "If your group doesn't use All In One, keep LibGroupBroadcast on.\n\n"
        .. "Without it, some add-ons still work, they just can't share with your group.\n"
        .. ME:TipWarn("If an add-on lists LibGroupBroadcast under Required Add-Ons, it won't load at all.") .. "\n\n"
        .. "Contact:\nXbox: " .. Lib.CONTACT.xbox .. "\nDiscord: " .. Lib.CONTACT.discord .. " (the period is part of the name)"
end

ME.whatsNew = {
    version = ME.version,
    heading = "What's New",
    message = Message,
    onlyConfirm = true,
    delay = DELAY_SECONDS,
}

function ME:MarkWhatsNewSeen()
    local sv = self.savedVariables
    if not sv then return end
    sv.whatsNewSeen = self.whatsNew.version
    sv.whatsNewMessage = MESSAGE_ID
end

--------------------------------------------------
-- Login
--------------------------------------------------
EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    local sv = ME.savedVariables
    if not sv or sv.whatsNewMessage == MESSAGE_ID then return end
    if rawget(_G, OTHER_LIBRARY) == nil then return end
    ME:ShowWhatsNew()
end)
