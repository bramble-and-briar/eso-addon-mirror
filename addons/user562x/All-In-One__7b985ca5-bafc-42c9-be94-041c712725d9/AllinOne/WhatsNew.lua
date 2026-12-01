local ME = AllinOne
local Lib = LibUser562

--------------------------------------------------
-- Whats New
--------------------------------------------------
local DELAY_SECONDS = 15

local function Message()
    local name = ME:Accent("All In One")
    local every = Lib.Warning("EVERY")
    local broadcast = Lib.Warning("LibGroupBroadcast")
    return Lib.Warning("MyExtras is now called All In One.") .. " Same add-on, new name."
        .. "\n\n" .. Lib.Warning("AutoConsume") .. " and " .. Lib.Warning("VerticalBuffsDebuffs") .. " are now part of " .. name .. ". "
        .. "AutoConsume is in Quality of Life, and VerticalBuffsDebuffs is in HUD as Buffs & Debuffs. "
        .. "If you have either of those add-ons installed, " .. Lib.Warning("uninstall them") .. ", or they'll run twice."
        .. "\n\nBecause of the name change, all your " .. name .. " settings were " .. Lib.Warning("reset to default")
        .. ", including positions, sizes and saved builds. "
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
    version = "16",
    heading = "What's New",
    message = Message,
    delay   = DELAY_SECONDS,
    onlyConfirm = true,
}

ME:StartWhatsNew()
