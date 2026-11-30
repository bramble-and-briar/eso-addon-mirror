local ME = MyExtras
local Lib = LibUser562

--------------------------------------------------
-- Whats New
--------------------------------------------------
local DELAY_SECONDS = 15

local function Message()
    local name = ME:Accent("MyExtras")
    local every = Lib.Warning("EVERY")
    local broadcast = Lib.Warning("LibGroupBroadcast")
    return "All your " .. name .. " settings were " .. Lib.Warning("reset to default") .. " in this update, including positions and sizes. "
        .. "Turn your features back on and move them where you want them."
        .. "\n\n" .. name .. " has " .. Lib.Warning("A LOT") .. " of features. To learn them:"
        .. "\n1. Open the main menu and choose " .. name .. ". It's right above Add-Ons."
        .. "\n2. Highlight " .. every .. " category and read its details."
        .. "\n3. Open " .. every .. " category and submenu, highlight " .. every .. " setting and read its details."
        .. "\n\nThe details explain everything."
        .. "\n\n" .. name .. " only needs " .. Lib.Warning("LibUser562") .. ". If you have other add-ons that do the same things, like group frames or a DPS meter, "
        .. "please turn them off or uninstall them so they don't clash."
        .. "\n\nGroup Sharing only works with group members who also have " .. name .. " with Group Sharing on. "
        .. "It can't work while " .. broadcast .. " is on. Your group won't see your ultimate, magicka, stamina or DPS, and you won't see theirs. "
        .. "Everything else still works."
        .. "\n\nYou shouldn't need " .. broadcast .. " anymore. Turning it off also turns off the add-ons that need it. "
        .. "If you still need it for an add-on, message me and tell me which one."
        .. "\n\nSome features haven't been fully tested yet, so if you run into any issues or have suggestions, please let me know."
        .. "\n\nXbox: " .. Lib.CONTACT.xbox .. "\nDiscord: " .. Lib.CONTACT.discord .. " (the period is part of the name)"
end

ME.whatsNew = {
    version = "15.2",
    heading = "What's New",
    message = Message,
    delay   = DELAY_SECONDS,
    onlyConfirm = true,
}

ME:StartWhatsNew()
