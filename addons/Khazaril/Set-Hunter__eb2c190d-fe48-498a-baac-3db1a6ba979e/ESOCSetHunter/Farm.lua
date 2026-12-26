-- Set Hunter "Farm sets by role": recommended tank, healer and DPS sets. Pick the ones you want,
-- see how much of each you have, and queue the Dungeon Finder for every dungeon that drops them.
-- Recommendations checked December 2026 (Update 49-51 guides: Hyperioxes, SkinnyCheeks, ArzyeL, Hack the
-- Minotaur). Drop locations from UESP. Sets are found by their English names.

local SH = ESOC_SetHunter
local F = {}
SH.Farm = F

local MAX_PANEL_SETS = 6

-- dungeons: queued for the set. helmet: a monster set, whose helmet only drops on veteran.
-- from: where a set that isn't from a dungeon comes from.
local ROLES = {
    {
        key = "tank", label = "Tank sets", crafted = "Torug's Pact",
        sets = {
            { name = "Crimson Oath's Rive", dungeons = { "The Dread Cellar" }, why = "Lowers enemy armor for the whole group." },
            { name = "Turning Tide", dungeons = { "Shipwright's Regret" }, why = "Block, then bash, for Major Vulnerability." },
            { name = "Drake's Rush", dungeons = { "Black Drake Villa" }, why = "Bash to give your group Major Heroism. Best in 4-player groups." },
            { name = "Ebon Armory", dungeons = { "Crypt of Hearts I", "Crypt of Hearts II" }, why = "More health for the whole group. A good first set." },
            { name = "Leeching Plate", dungeons = { "Imperial City Prison" }, why = "Heals you when you're hit. A good first set." },
            { name = "Foolkiller's Ward", dungeons = { "The Cauldron" }, why = "Shields your group and helps you keep resources." },
            { name = "Elemental Catalyst", dungeons = { "Stone Garden" }, why = "More critical damage for the group, for elemental setups." },
            { name = "Archdruid Devyric", helmet = true, dungeons = { "Earthen Root Enclave" }, why = "Heavy attack for Major Vulnerability." },
            { name = "Tremorscale", helmet = true, dungeons = { "Volenfell" }, why = "Taunt to lower enemy armor." },
            { name = "Nazaray", helmet = true, dungeons = { "Shipwright's Regret" }, why = "Extends debuffs on enemies when you use an Ultimate." },
            { name = "Encratis's Behemoth", helmet = true, dungeons = { "Black Drake Villa" }, why = "More flame damage for the group, less flame damage taken." },
            { name = "Lord Warden", helmet = true, dungeons = { "Imperial City Prison" }, why = "More armor for the group in dangerous fights." },
            { name = "Roksa the Warped", helmet = true, dungeons = { "Bal Sunnar" }, why = "Helps with resources in long fights." },
            { name = "Powerful Assault", from = "Imperial City, Tel Var merchant", why = "More weapon and spell damage for the group." },
            { name = "Lucent Echoes", from = "Lucent Citadel trial", why = "More critical damage for the group." },
            { name = "Pearlescent Ward", from = "Dreadsail Reef trial", why = "More damage for the group, and protection when people die." },
            { name = "Saxhleel Champion", from = "Rockgrove trial", why = "Ultimates give the group Major Force." },
            { name = "Nunatak", from = "Imperial City, Memorial District", why = "Applies Major Brittle to enemies." },
        },
    },
    {
        key = "healer", label = "Healer sets", crafted = "Serpent's Disdain",
        sets = {
            { name = "Spell Power Cure", dungeons = { "White-Gold Tower" }, why = "Major Courage for the group. The first healer set to get." },
            { name = "Jorvuld's Guidance", dungeons = { "Scalecaller Peak" }, why = "Your buffs last longer." },
            { name = "Z'en's Redress", dungeons = { "Lair of Maarselok" }, why = "Enemies take more damage for each damage over time effect." },
            { name = "Gossamer", dungeons = { "Cradle of Shadows" }, why = "Protects the people you heal." },
            { name = "The Worm's Raiment", aliases = { "Worm's Raiment" }, dungeons = { "Vaults of Madness" }, why = "Magicka recovery for the group." },
            { name = "Sanctuary", dungeons = { "The Banished Cells I", "The Banished Cells II" }, why = "The group receives more healing. A good first set." },
            { name = "Ozezan the Inferno", helmet = true, dungeons = { "Scrivener's Hall" }, why = "More armor for the people you overheal." },
            { name = "Symphony of Blades", helmet = true, dungeons = { "Depths of Malatar" }, why = "Restores your group's resources." },
            { name = "Nazaray", helmet = true, dungeons = { "Shipwright's Regret" }, why = "Extends debuffs on enemies when you use an Ultimate." },
            { name = "The Blind", helmet = true, dungeons = { "Bedlam Veil" }, why = "A situational support helmet." },
            { name = "Archdruid Devyric", helmet = true, dungeons = { "Earthen Root Enclave" }, why = "Heavy attack for Major Vulnerability." },
            { name = "Sentinel of Rkugamz", helmet = true, dungeons = { "Darkshade Caverns I" }, why = "Extra healing and resources in one spot. Easy to get." },
            { name = "Powerful Assault", from = "Imperial City, Tel Var merchant", why = "More weapon and spell damage for the group." },
            { name = "Roaring Opportunist", from = "Kyne's Aegis trial", why = "Heavy attack for Major Slayer. Pairs with Jorvuld's Guidance." },
            { name = "Pillager's Profit", from = "Dreadsail Reef trial", why = "Gives the group Ultimate." },
            { name = "Vestment of Olorime", from = "Cloudrest trial", why = "Major Courage for people standing in your circle." },
            { name = "Master Architect", from = "Halls of Fabrication trial", why = "Ultimates give the group Major Slayer." },
            { name = "Xoryn's Masterpiece", from = "Lucent Citadel trial", why = "A trial support set." },
            { name = "Way of Martial Knowledge", aliases = { "Martial Knowledge" }, from = "Craglorn, or guild traders", why = "Enemies take more damage. Used in trials." },
        },
    },
    {
        key = "dps", label = "DPS sets", crafted = "Order's Wrath, Highland Sentinel, Tide-Born Wildstalker",
        sets = {
            { name = "Pillar of Nirn", dungeons = { "Falkreath Hold" }, why = "Flexible and works with most builds." },
            { name = "Aegis Caller", dungeons = { "Unhallowed Grave" }, why = "Strong area damage for melee." },
            { name = "Tzogvin's Warband", dungeons = { "Frostvault" }, why = "Critical chance and Minor Force. Good solo too." },
            { name = "Azureblight Reaper", dungeons = { "Lair of Maarselok" }, why = "Damage over time on groups of enemies. One wearer per group." },
            { name = "Runecarver's Blaze", dungeons = { "Scrivener's Hall" }, why = "For damage over time builds." },
            { name = "Storm-Cursed's Revenge", dungeons = { "Shipwright's Regret" }, why = "For lightning builds." },
            { name = "Jerensi's Bladestorm", dungeons = { "Exiled Redoubt" }, why = "Area damage with penetration." },
            { name = "Noxious Boulder", dungeons = { "Lep Seclusa" }, why = "Big burst after a heavy attack." },
            { name = "Kinras's Wrath", dungeons = { "Black Drake Villa" }, why = "Major Berserk for you, Minor Berserk for the group." },
            { name = "Sergeant's Mail", dungeons = { "Wayrest Sewers I", "Wayrest Sewers II" }, why = "The top set for heavy attack builds." },
            { name = "Burning Spellweave", dungeons = { "City of Ash I", "City of Ash II" }, why = "For flame builds. Base game." },
            { name = "Leviathan", dungeons = { "Crypt of Hearts I", "Crypt of Hearts II" }, why = "Critical chance. A good first set." },
            { name = "Selene", helmet = true, dungeons = { "Selene's Web" }, why = "Strong single target damage." },
            { name = "Zaan", helmet = true, dungeons = { "Scalecaller Peak" }, why = "Strong up close." },
            { name = "Slimecraw", helmet = true, dungeons = { "Wayrest Sewers I" }, why = "Critical chance from a single piece." },
            { name = "Nerien'eth", helmet = true, dungeons = { "Crypt of Hearts II" }, why = "For abilities that hit several times." },
            { name = "Balorgh", helmet = true, dungeons = { "March of Sacrifices" }, why = "Short bursts with a big Ultimate." },
            { name = "Maw of the Infernal", helmet = true, dungeons = { "The Banished Cells II" }, why = "For pet Sorcerers using Daedric Prey." },
            { name = "Valkyn Skoria", helmet = true, dungeons = { "City of Ash II" }, why = "Penetration from a single piece." },
            { name = "Kjalnar's Nightmare", helmet = true, dungeons = { "Unhallowed Grave" }, why = "Good damage. One wearer per group." },
            { name = "Ansuul's Torment", from = "Sanity's Edge trial", why = "A top set for any fight." },
            { name = "Sul-Xan's Torment", from = "Rockgrove trial", why = "Best when enemies die often." },
            { name = "Slivers of the Null Arca", from = "Lucent Citadel trial", why = "Top single target damage." },
            { name = "Coral Riptide", from = "Dreadsail Reef trial", why = "Strongest while your Stamina is low." },
            { name = "Whorl of the Depths", from = "Dreadsail Reef trial", why = "Best when the boss stays still." },
            { name = "Arms of Relequen", from = "Cloudrest trial", why = "Single target damage from light attacks." },
            { name = "Berserking Warrior", aliases = { "Advancing Yokeda" }, from = "Hel Ra Citadel trial", why = "Critical chance from melee attacks." },
            { name = "Deadly Strike", from = "Cyrodiil, Bruma merchant", why = "For damage over time and channelled attacks." },
        },
    },
}
F.ROLES = ROLES

local function alert(text) pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, nil, "Set Hunter: " .. text) end

-- Calls a game function that may be missing or refuse, returning nil if so.
local function safe(fn, ...)
    if not fn then return nil end
    local results = { pcall(fn, ...) }
    if not results[1] then return nil end
    return unpack(results, 2)
end

-- "Shipwright's Regret^n" and "shipwrights regret" match, and "I" and "II" stay different.
-- Plain string work, because this runs over every set in the game in one go.
local function norm(name)
    local key = string.lower(string.gsub(name or "", "%^.*$", ""))
    key = string.gsub(key, "[^%a%d ]", "")
    key = string.gsub(key, "%s+", " ")
    key = string.gsub(key, "^%s*(.-)%s*$", "%1")
    return (string.gsub(key, "^the ", ""))
end

local byName = {} -- [normal name] = one entry from the lists above
for _, role in ipairs(ROLES) do
    for _, entry in ipairs(role.sets) do byName[entry.name] = byName[entry.name] or entry end
end

---------------------------------------------------------------------------
-- What's picked, and how much of it you have
---------------------------------------------------------------------------
local setIds -- [normal name] = set ID

local function setIdFor(entry)
    if not setIds then
        local found = {}
        local setId = GetNextItemSetCollectionId()
        while setId do
            local key = norm(GetItemSetName(setId))
            found[key] = found[key] or setId
            setId = GetNextItemSetCollectionId(setId)
        end
        -- The Sticker Book may not be ready at login, so an empty index is built again next time
        if next(found) == nil then return nil end
        setIds = found
    end
    local id = setIds[norm(entry.name)]
    for _, alias in ipairs(entry.aliases or {}) do id = id or setIds[norm(alias)] end
    return id
end

local function picks()
    local sv = SH.internal.sv
    sv.farmPicks = sv.farmPicks or {}
    return sv.farmPicks
end

function F.IsPicked(entry) return SH.internal ~= nil and picks()[entry.name] == true end

function F.SetPicked(entry, on) picks()[entry.name] = on and true or nil end

-- Picked sets in list order. One that's in two roles counts once.
function F.Picked()
    local list, seen = {}, {}
    for _, role in ipairs(ROLES) do
        for _, entry in ipairs(role.sets) do
            if F.IsPicked(entry) and not seen[entry.name] then
                seen[entry.name] = true
                list[#list + 1] = byName[entry.name]
            end
        end
    end
    return list
end

function F.Progress(entry)
    local setId = setIdFor(entry)
    if not setId then return nil end
    local total = GetNumItemSetCollectionPieces(setId) or 0
    if total == 0 then return nil end
    return GetNumItemSetCollectionSlotsUnlocked(setId) or 0, total
end

-- True while the dungeon can still give you something new. Shoulders don't drop there, so a monster
-- set is finished with its dungeon once all its helmets are collected.
function F.StillDrops(entry)
    local have, total = F.Progress(entry)
    if not have then return true end
    if have >= total then return false end
    if not entry.helmet then return true end
    local setId = setIdFor(entry)
    local helmets = 0
    for index = 1, total do
        local pieceId = GetItemSetCollectionPieceInfo(setId, index)
        local link = GetItemSetCollectionPieceItemLink(pieceId, LINK_STYLE_DEFAULT, ITEM_TRAIT_TYPE_NONE)
        if GetItemLinkEquipType(link) == EQUIP_TYPE_HEAD then
            helmets = helmets + 1
            if not IsItemSetCollectionPieceUnlocked(pieceId) then return true end
        end
    end
    return helmets == 0
end

local function sourceText(entry)
    if entry.dungeons then return table.concat(entry.dungeons, ", ") end
    return entry.from
end

local function progressText(entry)
    local have, total = F.Progress(entry)
    return have and (have .. "/" .. total) or "?"
end

function F.TooltipFor(entry)
    local lines = { entry.why, "From: " .. sourceText(entry) }
    if entry.helmet then lines[#lines + 1] = "The helmet drops from the last boss on veteran only. Shoulders come from the Undaunted for keys." end
    local have, total = F.Progress(entry)
    if have then
        lines[#lines + 1] = "Sticker Book: " .. have .. " of " .. total .. " pieces"
    else
        lines[#lines + 1] = "Not found in your Sticker Book, so progress can't be shown."
    end
    if not entry.dungeons then lines[#lines + 1] = "This isn't a dungeon set, so it's tracked but not queued." end
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Queueing
---------------------------------------------------------------------------
-- The dungeons to run for the picked sets, and how many picked helmets need veteran instead.
function F.WantedDungeons(veteran)
    local wanted, names, helmetsLeftOut = {}, {}, 0
    for _, entry in ipairs(F.Picked()) do
        if entry.dungeons and F.StillDrops(entry) then
            if entry.helmet and not veteran then
                helmetsLeftOut = helmetsLeftOut + 1
            else
                for _, name in ipairs(entry.dungeons) do
                    local key = norm(name)
                    if not wanted[key] then
                        wanted[key] = true
                        names[#names + 1] = name
                    end
                end
            end
        end
    end
    return wanted, names, helmetsLeftOut
end

local function roleName()
    local role = safe(GetSelectedLFGRole)
    if role == nil then return nil end
    if role == LFG_ROLE_TANK then return "Tank" end
    if role == LFG_ROLE_HEAL then return "Healer" end
    if role == LFG_ROLE_DPS then return "Damage" end
    return nil
end

local function countText(count, one, many) return count .. " " .. (count == 1 and one or many) end

-- Ticks the dungeons in the game's own Dungeon Finder, which knows the locked ones, then queues.
-- If the game won't let an add-on start the queue, they stay ticked so you can press Queue.
function F.Queue(veteran)
    if safe(IsCurrentlySearchingForGroup) then
        alert("you're already in a queue. Leave it first.")
        return 0
    end
    local mode = veteran and "veteran" or "normal"
    local wanted, names, helmetsLeftOut = F.WantedDungeons(veteran)
    if #names == 0 then
        if helmetsLeftOut > 0 then
            alert("monster helmets only drop on veteran. Use Queue veteran.")
        elseif #F.Picked() == 0 then
            alert("pick some sets first")
        else
            alert("nothing left to queue for. Your picked sets are complete or don't come from dungeons.")
        end
        return 0
    end

    local activityType = veteran and LFG_ACTIVITY_MASTER_DUNGEON or LFG_ACTIVITY_DUNGEON
    local zones, activities, known = {}, {}, {}
    for index = 1, safe(GetNumActivitiesByType, activityType) or 0 do
        local activityId = safe(GetActivityIdByTypeAndIndex, activityType, index)
        local key = activityId and norm(safe(GetActivityName, activityId))
        if key and wanted[key] then
            known[key] = true
            activities[#activities + 1] = activityId
            local zoneId = safe(GetActivityZoneId, activityId)
            if zoneId and zoneId ~= 0 then zones[zoneId] = true end
        end
    end

    local manager = ZO_ACTIVITY_FINDER_ROOT_MANAGER
    local locations = manager and safe(manager.GetLocationsData, manager, activityType) or {}
    local ticked = 0
    if #locations > 0 then
        pcall(manager.ClearSelections, manager)
        for _, location in ipairs(locations) do
            local zoneId = location.GetZoneId and safe(location.GetZoneId, location)
            if zoneId and zones[zoneId] and not safe(location.IsLocked, location) then
                pcall(manager.SetLocationSelected, manager, location, true)
                ticked = ticked + 1
            end
        end
        if ticked > 0 then pcall(manager.StartSearch, manager) end
    end
    if ticked == 0 then
        -- Nothing could be ticked in the finder's own list, so queue by activity, as Skill Point Finder does
        safe(ClearActivityFinderSearch)
        for _, activityId in ipairs(activities) do
            local collectible = safe(GetRequiredActivityCollectibleId, activityId) or 0
            local owned = collectible == 0 or safe(IsCollectibleUnlocked, collectible) == true
            if owned and safe(DoesPlayerMeetActivityLevelRequirements, activityId) then
                safe(AddActivityFinderSpecificSearchEntry, activityId)
                ticked = ticked + 1
            end
        end
        if ticked > 0 then
            local result = safe(StartActivityFinderSearch)
            if result ~= nil and result ~= ACTIVITY_QUEUE_RESULT_SUCCESS then pcall(ZO_AlertEvent, EVENT_ACTIVITY_QUEUE_RESULT, result) end
        end
    end

    -- A dungeon the game doesn't list by that name is a fault in this add-on's list, so say which one
    local unknown = {}
    for _, name in ipairs(names) do
        if not known[norm(name)] then unknown[#unknown + 1] = name end
    end
    local unknownText = #unknown > 0 and ("Not found in the Dungeon Finder: " .. table.concat(unknown, ", ")) or nil

    if ticked == 0 then
        if #unknown == #names then
            alert(unknownText)
            return 0
        end
        alert("none of those dungeons are open to you on " .. mode .. " right now. You may need the DLC, a higher level, or to be group leader.")
        return 0
    end
    local skipped = #names - #unknown - ticked
    zo_callLater(function()
        local text
        if safe(IsCurrentlySearchingForGroup) then
            local role = roleName()
            text = "queued for " .. countText(ticked, mode .. " dungeon", mode .. " dungeons") .. (role and (" as " .. role) or "")
        else
            text = countText(ticked, mode .. " dungeon is", mode .. " dungeons are") .. " ticked in the Dungeon Finder. Open it and press Queue"
        end
        if skipped > 0 then text = text .. ". " .. skipped .. " not open to you" end
        if unknownText then text = text .. ". " .. unknownText end
        if helmetsLeftOut > 0 then text = text .. ". " .. countText(helmetsLeftOut, "helmet needs", "helmets need") .. " veteran" end
        alert(text)
    end, 1500)
    return ticked
end

---------------------------------------------------------------------------
-- Side panel and settings
---------------------------------------------------------------------------
function F.PanelLines()
    local I = SH.internal
    if not I or not I.opts.showFarm then return {} end
    local lines, shown, hidden, complete = {}, 0, 0, {}
    for _, entry in ipairs(F.Picked()) do
        local have, total = F.Progress(entry)
        if have and have >= total then
            complete[#complete + 1] = entry.name
        elseif shown < MAX_PANEL_SETS then
            shown = shown + 1
            lines[#lines + 1] = I.Colour("E8C866", entry.name) .. I.Colour("A0A0A0", "  " .. progressText(entry))
            local source = sourceText(entry)
            if entry.helmet and entry.dungeons then
                source = source .. (F.StillDrops(entry) and " (veteran)" or " (shoulders: Undaunted keys)")
            end
            lines[#lines + 1] = I.Colour("A0A0A0", source)
        else
            hidden = hidden + 1
        end
    end
    if shown == 0 and #complete == 0 then return {} end
    if hidden > 0 then lines[#lines + 1] = I.Colour("A0A0A0", "+" .. hidden .. " more sets") end
    if #complete > 0 then lines[#lines + 1] = I.Colour("66DD66", "Complete: " .. table.concat(complete, ", ")) end
    table.insert(lines, 1, I.Colour("66DD66", "Farming"))
    return lines
end

function F.StatusText()
    if not SH.internal then return "" end
    local count = #F.Picked()
    if count == 0 then return "No sets picked. Open Tank, Healer or DPS sets below." end
    local _, normal = F.WantedDungeons(false)
    local _, veteran = F.WantedDungeons(true)
    return countText(count, "set", "sets") .. " picked. To run: " .. #normal .. " on normal, " .. #veteran .. " on veteran."
end

local function dungeonList(veteran)
    local _, names, helmetsLeftOut = F.WantedDungeons(veteran)
    local text = #names > 0 and table.concat(names, ", ") or "No dungeons to queue for."
    if helmetsLeftOut > 0 then text = text .. "\nMonster helmets only drop on veteran." end
    return text .. "\nQueue as any role you can play. The same sets drop whatever your role, so you can farm tank gear as DPS."
end

function F.SettingsRows(LHAS, redraw, panelRow)
    local rows = {}
    local function add(row) rows[#rows + 1] = row end
    local function changed() SH.Refresh(); redraw() end
    local function noPicks() return SH.internal == nil or next(picks()) == nil end

    add({ type = LHAS.ST_SECTION, label = "Farm sets by role" })
    add({ type = LHAS.ST_LABEL, label = function() return F.StatusText() end })
    add({
        type = LHAS.ST_BUTTON, label = "Queue for my sets (normal)", buttonText = "Queue normal",
        tooltip = function() return dungeonList(false) end, disable = noPicks,
        clickHandler = function() F.Queue(false) end,
    })
    add({
        type = LHAS.ST_BUTTON, label = "Queue for my sets (veteran)", buttonText = "Queue veteran",
        tooltip = function() return dungeonList(true) end, disable = noPicks,
        clickHandler = function() F.Queue(true) end,
    })
    if panelRow then add(panelRow) end
    add({
        type = LHAS.ST_BUTTON, label = "Clear picked sets", buttonText = "Clear picks",
        tooltip = "Unticks every tank, healer and DPS set. Your list and saved builds aren't touched.",
        disable = noPicks,
        clickHandler = function() SH.internal.sv.farmPicks = {}; changed() end,
    })
    for _, role in ipairs(ROLES) do
        add({ type = LHAS.ST_SECTION, label = role.label })
        add({
            type = LHAS.ST_BUTTON, label = "Pick every dungeon set", buttonText = "Pick all",
            tooltip = "Ticks every set below that drops in a dungeon, including monster helmets.",
            clickHandler = function()
                for _, entry in ipairs(role.sets) do
                    if entry.dungeons then F.SetPicked(entry, true) end
                end
                changed()
            end,
        })
        for _, entry in ipairs(role.sets) do
            add({
                type = LHAS.ST_CHECKBOX, default = false,
                label = entry.name .. (entry.helmet and " helmet" or "") .. " (" .. sourceText(entry) .. ")",
                tooltip = function() return F.TooltipFor(entry) end,
                getFunction = function() return F.IsPicked(entry) end,
                setFunction = function(value) F.SetPicked(entry, value); changed() end,
            })
        end
        add({ type = LHAS.ST_LABEL, label = "Crafted, add from Add a crafted set: " .. role.crafted })
    end
    return rows
end

function F.ResetForTest() setIds = nil end
