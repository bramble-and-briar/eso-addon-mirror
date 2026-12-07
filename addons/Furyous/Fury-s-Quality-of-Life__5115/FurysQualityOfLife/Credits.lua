-- Fury's Quality of Life - credits
-- Every addon we took an idea from, with its authors. Shown at the end of the settings page and
-- the Start here page, and in the README and ESOUI description. Our code is written from
-- scratch; none of theirs is used.

local QOL = FurysQualityOfLife

QOL.CREDITS_INTRO = "Ideas from these addons, with thanks to their authors. Our code is written from scratch."

QOL.CREDITS = {
    { name = "DungeonOrder", by = "KrykiZZ", what = "Dungeon Finder A to Z",
      url = "https://www.esoui.com/downloads/info3701-DungeonOrder-AlphabeticalorderforDungeons.html" },
    { name = "Easy Stalking", by = "muh", what = "combat log",
      url = "https://www.esoui.com/downloads/info2332-EasyStalking-Encounterlog.html" },
    { name = "Group User ID", by = "@Jarva and @Masteroshi430", what = "@names in the group window and leaderboards",
      url = "https://www.esoui.com/downloads/info2589-GroupUserID.html" },
    { name = "Lockpick Notifier", by = "Rednas", what = "chest callout",
      url = "https://www.esoui.com/downloads/info3085-LockpickNotifier.html" },
    { name = "Who Pulled", by = "@Duesentrieb", what = "who pulled",
      url = "https://www.esoui.com/downloads/info4328-WhoPulled-ShowsWhoWasFirstToAttack.html" },
    { name = "Fancy Action Bar+", by = "Incanus, dack_janiels, nogetrandom and andy.s", what = "both bars and crux on skills",
      url = "https://www.esoui.com/downloads/info3938-FancyActionBar.html" },
    { name = "Combat Metronome", by = "Darianopolis and barny", what = "stack tracker",
      url = "https://www.esoui.com/downloads/info3987-CombatMetronomeGCDTrackerbeta.html" },
    { name = "Armory Style Manager", by = "@CyberOnEso, @Dekakaruk and loosej", what = "armory style, saved-look icons and build lock",
      url = "https://www.esoui.com/downloads/info3949-ArmoryStyleManagerforUpdate44.html" },
    { name = "AutoBind", by = "ShinyBones", what = "bind for the Set Collection",
      url = "https://www.esoui.com/downloads/info3217-AutoBind.html" },
    { name = "Advanced Game Settings", by = "@code65536", what = "hidden game settings",
      url = "https://www.esoui.com/downloads/info3173-AdvancedGameSettings.html" },
    { name = "Bandits User Interface", by = "secretrob and Hoft", what = "accept the ready check, and the pop-up and chore switches: delete mail, leave group, large group, travel to leader, friends, wayshrine, locked items, looting while sneaking, close books, open all and fillet all",
      url = "https://www.esoui.com/downloads/info1643-BanditsUserInterface.html" },
    { name = "Wizard's Wardrobe", by = "STUDLETON, ownedbynico and JN_Slevin", what = "auto eat, auto repair with kits and at merchants",
      url = "https://www.esoui.com/downloads/info3170-WizardsWardrobe.html" },
    { name = "Auto Recharge (and repair)", by = "XanDDemoX and Baertram", what = "auto charge weapons",
      url = "https://www.esoui.com/downloads/info1091-AutoRecharge.html" },
}

-- "Name by authors: what we took" lines.
function QOL.CreditLines()
    local lines = {}
    for _, credit in ipairs(QOL.CREDITS) do
        lines[#lines + 1] = credit.name .. " by " .. credit.by .. " (" .. credit.what .. ")"
    end
    return table.concat(lines, "\n")
end

-- One button per addon that opens its ESOUI page (the game asks before it opens a web page).
function QOL.CreditButtons(options)
    for _, credit in ipairs(QOL.CREDITS) do
        local function Open() RequestOpenUnsafeURL(credit.url) end
        options[#options + 1] = { type = "button", name = credit.name, width = "half", func = Open,
            tooltip = "Opens the ESOUI page of " .. credit.name .. " by " .. credit.by .. " in your web browser. The game asks first." }
    end
end
