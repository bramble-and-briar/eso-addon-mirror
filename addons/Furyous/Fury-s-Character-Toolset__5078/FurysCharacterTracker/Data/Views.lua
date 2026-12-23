-- shared
-- The tabs of the board. Each names its columns by key; the columns themselves are made by the
-- files in Trackers/. To show a column on a tab, add its key here.
--   live      the tab shows timers, so it redraws once a minute while it is open
--   totals    label of the bottom row when it adds up instead of counting maxed characters
--   reads     the parts (CT.Track ids) this tab needs. 2026.12.11.03: a part is read only while a
--             tab that reads it is on (Settings > Tabs to track); see CT.Trackers.Reading.
--   summary   function(data, now) -> a line for the top of the tab (and its hover text), instead of the usual one
local CT = FurysCharacterTracker

local function Lines(groupId, ...)
    local keys = { "name", "class", "role" }
    for _, group in ipairs(CT.GROUPS) do
        if group.id == groupId then
            for _, line in ipairs(group.lines) do keys[#keys + 1] = "line." .. line.name end
        end
    end
    for _, key in ipairs({ ... }) do keys[#keys + 1] = key end
    return keys
end

CT.VIEWS = {
    { id = "overview", reads = {}, title = GetString(SI_FURYSCHARACTERTRACKER_OVERVIEW), tip = GetString(SI_FURYSCHARACTERTRACKER_EVERYTHING_AT_A_GLANCE_HOW_MANY),
      columns = { "name", "class", "role", "skillPoints", "group.weapons", "group.armor", "group.guilds", "group.world", "group.crafting",
                  "research", "companions", "riding", "achievements", "hours" } },
    { id = "class", reads = { "classLines" }, title = GetString(SI_LIBFURY_W_CLASS), tip = GetString(SI_FURYSCHARACTERTRACKER_WHO_EACH_CHARACTER_IS_LEVEL_RACE),
      columns = { "name", "class", "level", "race", "alliance", "classLine1", "classLine2", "classLine3", "classBuild", "classMaxed", "classOther" } },
    { id = "weapons", reads = { "skills" }, title = GetString(SI_FURYSCHARACTERTRACKER_WEAPONS), tip = GetString(SI_FURYSCHARACTERTRACKER_THE_RANK_OF_EVERY_WEAPON_SKILL),
      columns = Lines("weapons") },
    { id = "armor", reads = { "skills" }, title = GetString(SI_LIBFURY_W_ARMOR), tip = GetString(SI_FURYSCHARACTERTRACKER_THE_RANK_OF_THE_THREE_ARMOR),
      columns = Lines("armor") },
    { id = "guilds", reads = { "skills" }, title = GetString(SI_FURYSCHARACTERTRACKER_GUILDS_AVA), tip = GetString(SI_FURYSCHARACTERTRACKER_GUILD_AND_ALLIANCE_WAR_SKILL_LINES),
      columns = Lines("guilds") },
    { id = "world", reads = { "skills", "scribing" }, title = GetString(SI_FURYSCHARACTERTRACKER_WORLD), tip = GetString(SI_FURYSCHARACTERTRACKER_WORLD_SKILL_LINES_SUCH_AS_LEGERDEMAIN),
      columns = Lines("world", "scribing") },
    { id = "crafting", reads = { "skills" }, title = GetString(SI_FURYSCHARACTERTRACKER_CRAFTING), tip = GetString(SI_FURYSCHARACTERTRACKER_THE_RANK_OF_THE_SEVEN_CRAFTING),
      columns = Lines("crafting", "research") },
    { id = "traits", reads = { "research" }, title = GetString(SI_FURYSCHARACTERTRACKER_RESEARCH), live = true,
      tip = GetString(SI_FURYSCHARACTERTRACKER_TRAITS_KNOWN_AND_MISSING_PER_CRAFT),
      columns = { "name", "class", "role", "research.Smith", "research.Cloth", "research.Wood", "research.Jewelry", "researchSlots", "researchNext", "research" } },
    { id = "daily", reads = { "writs", "riding", "activities" }, title = GetString(SI_FURYSCHARACTERTRACKER_DAILY), live = true,
      tip = GetString(SI_FURYSCHARACTERTRACKER_WHAT_EACH_CHARACTER_CAN_STILL_DO),
      columns = { "name", "writ.Smith", "writ.Cloth", "writ.Wood", "writ.Jewelry", "writ.Alchemy", "writ.Enchant", "writ.Provis",
                  "writsDone", "ridingLesson", "researchFree", "reward.dungeon", "reward.battleground", "reward.tribute" } },
    { id = "weekly", reads = { "weekly" }, title = GetString(SI_FURYSCHARACTERTRACKER_WEEKLY), live = true, totals = GetString(SI_LIBFURY_W_THIS_ACCOUNT),
      tip = GetString(SI_FURYSCHARACTERTRACKER_THE_WEEKLY_LEADERBOARDS_WHICH_CHARACTERS_RAN),
      columns = { "name", "weekly.trial", "weekly.arena", "weekly.archiveSolo", "weekly.archiveDuo",
                  "weekly.battleground", "weekly.cyrodiil" } },
    { id = "collections", reads = { "recipes", "motifs", "scribing", "riding", "companions", "setItems", "outfitStyles", "account" }, title = GetString(SI_FURYSCHARACTERTRACKER_COLLECTIONS), tip = GetString(SI_FURYSCHARACTERTRACKER_RECIPES_FURNISHING_PLANS_MOTIFS_SCRIBING_RIDING),
      columns = { "name", "class", "role", "recipes", "plans", "motifs", "scribing", "riding", "companions", "achievements", "hours", "skillPoints" } },
    { id = "points", reads = { "skillPoints", "skills" }, title = GetString(SI_LIBFURY_W_SKILL_POINTS), tip = GetString(SI_FURYSCHARACTERTRACKER_WHERE_THE_SKILL_POINTS_STILL_TO),
      columns = { "name", "class", "skillPoints", "unspent", "shards", "shardPoints", "pubDungeons", "avaRank" } },
    { id = "wallet", reads = { "wallet", "account" }, title = GetString(SI_FURYSCHARACTERTRACKER_WALLET_CP), totals = GetString(SI_FURYSCHARACTERTRACKER_TOTAL),
      tip = GetString(SI_FURYSCHARACTERTRACKER_GOLD_TEL_VAR_ALLIANCE_POINTS_WRIT),
      columns = { "name", "class", "role", "gold", "telvar", "ap", "vouchers", "bag", "cp1", "cp2", "cp3" } },
    { id = "progress", reads = { "progress", "wallet", "skills", "research" }, title = GetString(SI_FURYSCHARACTERTRACKER_PROGRESS), totals = GetString(SI_FURYSCHARACTERTRACKER_TOTAL),
      tip = GetString(SI_FURYSCHARACTERTRACKER_WHAT_EACH_CHARACTER_GAINED_IN_THE),
      columns = { "name", "class", "delta.gold.7", "delta.gold.30", "delta.playedHours.7", "delta.playedHours.30", "delta.skillPoints.7",
                  "delta.skillPoints.30", "delta.achievementPoints.7", "delta.achievementPoints.30", "delta.research.7", "delta.research.30",
                  "trackedSince" } },
    { id = "sets", reads = { "gear" }, title = GetString(SI_FURYSCHARACTERTRACKER_ROLES_GEAR), tip = GetString(SI_FURYSCHARACTERTRACKER_YOUR_OWN_PICKS_AND_NOTE_PER),
      columns = { "name", "class", "rolePick", "dpsGear", "roleGear", "plannedRace", "wearing", "note", "updated" } },
}

CT.VIEW_BY_ID = {}
for _, view in ipairs(CT.VIEWS) do CT.VIEW_BY_ID[view.id] = view end

-- 2026.12.21.08 (one-product review, C2): with Armory Toolset installed the Class tab also shows each
-- character's Armory build (the manifest loads that addon first when it is there).
if rawget(_G, "FurysArmory") then
    for _, view in ipairs(CT.VIEWS) do
        if view.id == "class" then
            for i, key in ipairs(view.columns) do
                if key == "classBuild" then table.insert(view.columns, i + 1, "armoryBuild") break end
            end
            -- 2026.12.21.10 (Albert "yes"): Race, Alliance and Build give room to Armory build and Other class lines
            -- 2026.12.21.11 (Albert: Armory build took more than its share): Armory build and Maxed trimmed
            view.widths = { race = 76, alliance = 104, classBuild = 74, armoryBuild = 168, classMaxed = 46, classOther = 198 }
        end
    end
end
