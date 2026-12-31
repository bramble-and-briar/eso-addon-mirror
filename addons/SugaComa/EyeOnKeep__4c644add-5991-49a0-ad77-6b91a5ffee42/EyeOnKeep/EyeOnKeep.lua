--------------------------------------------------------------
-- EyeOnKeep.lua — v1.5.8
-- Author: SugaComa (Rik Sprint)
-- RESOURCES NOW FILTER BY HOME TERRITORY (same as keeps/outposts/towns)
--------------------------------------------------------------
local ADDON_NAME = "EyeOnKeep"
EyeOnKeep = EyeOnKeep or {}
EyeOnKeep.version = "1.5.8"
local EM = EVENT_MANAGER
local EOK_SV_VERSION = 44
local EOK_SV = nil
local _inited = false
local muted = false
local BG_CONTEXT = BGQUERY_LOCAL
local tacticalEnabled = false
local lastTacticalAdvice
local populationRequestedAt, populationReceivedAt
local tacticalPopulation, tacticalPopulationCampaign

-- SavedVars defaults
local DEFAULTS = {
    hudDefSiege = true, hudAtkSiege = true, hudBattleIntel = false, hudHoldSeconds = 20,
    hudX = 0, hudY = 50, hudTravel = false,
    hudEnabled = false, hudKeeps = true, hudScrolls = true, hudHammer = true, carrierAlerts = false,
    excludeIC = true,
    messageStyle = "immersive",
    alertMatrix = {
        keep = { true, true, true },
        outpost = { true, true, true },
        town = { true, true, true },
        resource = { true, true, true },
    },
}

--------------------------------------------------------------
-- Factions
--------------------------------------------------------------
local FACTION = {
    [ALLIANCE_ALDMERI_DOMINION] = { tag="AD", name="Dominion", color="|cFFD700", monarch="Queen Ayrenn" },
    [ALLIANCE_EBONHEART_PACT]     = { tag="EP", name="Pact",     color="|cFF2400", monarch="Jorunn the Skald-King" },
    [ALLIANCE_DAGGERFALL_COVENANT]= { tag="DC", name="Covenant",color="|c4169E1", monarch="King Emeric" },
    [ALLIANCE_NONE]               = { tag="--", name="Conflict",        color="|cFFFFFF", monarch="No ruler" },
}
local INFO_COLOR = "|c00FFCC"
local CHAT_TAG = "[EoK] "

-- Central chat output. Every EyeOnKeep line carries the same short tag so
-- narration tools such as VCAP2 can identify it reliably.
local function EmitChat(msg, force)
    if not msg or msg == "" then return end
    if muted and not force then return end

    local line = CHAT_TAG .. "|cFFFFFF" .. msg .. "|r"
    if CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
        CHAT_SYSTEM:AddMessage(line)
    else
        d(line)
    end
end

function EyeOnKeep.Chat(msg, force)
    EmitChat(msg, force == true)
end

local chat = EyeOnKeep.Chat

local function TacticalEligible()
    return tacticalEnabled and (not IsUnitGrouped("player") or IsUnitGroupLeader("player"))
end

--------------------------------------------------------------
-- Keep Types
--------------------------------------------------------------
--------------------------------------------------------------
-- Canonicalize helper
--------------------------------------------------------------
local function canon(s)
    if not s or s == "" then return "" end
    s = s:gsub("’","'"):gsub("^%s*(.-)%s*$","%1")
    return s
end


--------------------------------------------------------------
-- Territory & Classification
--------------------------------------------------------------
local HOME_KEEPS = {
    ["Castle Alessia"]=1, ["Castle Black Boot"]=1, ["Castle Bloodmayne"]=1,
    ["Castle Brindle"]=1, ["Castle Faregyl"]=1, ["Castle Roebeck"]=1,
    ["Fort Aleswell"]=3, ["Fort Ash"]=3, ["Fort Dragonclaw"]=3,
    ["Fort Glademist"]=3, ["Fort Rayles"]=3, ["Fort Warden"]=3,
    ["Arrius Keep"]=2, ["Blue Road Keep"]=2, ["Chalman Keep"]=2,
    ["Drakelowe Keep"]=2, ["Kingscrest Keep"]=2, ["Farragut Keep"]=2,
}
local OUTPOSTS = {
    ["Nikel Outpost"]=1, ["Carmala Outpost"]=1,
    ["Bleaker's Outpost"]=3, ["Winter's Peak Outpost"]=3,
    ["Sejanus Outpost"]=2, ["Harlun's Outpost"]=2,
}
local TOWNS = { ["Vlastarus"]=1, ["Bruma"]=3, ["Cropsford"]=2, }

local EMP_KEEPS = {
    ["Castle Alessia"]=true, ["Castle Roebeck"]=true,
    ["Blue Road Keep"]=true, ["Chalman Keep"]=true,
    ["Fort Aleswell"]=true, ["Fort Ash"]=true,
}
local OUTER_KEEPS = {
    ["Castle Brindle"]=true, ["Fort Dragonclaw"]=true, ["Drakelowe Keep"]=true,
}

--------------------------------------------------------------
-- Resource → Parent Keep
--------------------------------------------------------------
local TOKEN_TO_KEEP = {
    ["Alessia"]="Castle Alessia",["Black Boot"]="Castle Black Boot",["Bloodmayne"]="Castle Bloodmayne",
    ["Brindle"]="Castle Brindle",["Faregyl"]="Castle Faregyl",["Roebeck"]="Castle Roebeck",
    ["Aleswell"]="Fort Aleswell",["Ash"]="Fort Ash",["Dragonclaw"]="Fort Dragonclaw",
    ["Glademist"]="Fort Glademist",["Rayles"]="Fort Rayles",["Warden"]="Fort Warden",
    ["Arrius"]="Arrius Keep",["Blue Road"]="Blue Road Keep",["Chalman"]="Chalman Keep",
    ["Drakelowe"]="Drakelowe Keep",["Kingscrest"]="Kingscrest Keep",["Farragut"]="Farragut Keep",
}
local function stripResourceSuffix(name)
    return canon(name):gsub("%s+Farm$",""):gsub("%s+Mine$",""):gsub("%s+Lumbermill$","")
end
local function parentKeepForResource(name)
    return TOKEN_TO_KEEP[stripResourceSuffix(name)]
end

--------------------------------------------------------------
-- Helpers
--------------------------------------------------------------
local function nowMs() 
return GetFrameTimeMilliseconds() 
end
local function SafeColor(a) 
return (FACTION[a] and FACTION[a].color) or "|cFFFFFF" 
end
local function SafeName(a) 
return (FACTION[a] and FACTION[a].name) or "Unknown" 
end
-- Display only: canonical names stay intact for territory, resource and abbreviation lookup.
local function DisplayPlace(name)
    return (name:gsub("^Castle ", ""):gsub("^Fort ", ""):gsub(" Keep$", ""):gsub(" Keep ", " "):gsub(" Outpost$", ""))
end
local function FactionText(alliance)
    return SafeColor(alliance) .. SafeName(alliance) .. "|r|cFFFFFF"
end

local function SafeMonarch(a) 
return (FACTION[a] and FACTION[a].monarch) or "Unknown Ruler" 
end


local function getKeepType(keepId)
    if not keepId or keepId <= 0 or type(GetKeepType) ~= "function" then return 0 end
    return GetKeepType(keepId)
end

--------------------------------------------------------------
-- Objective classification uses API constants; display names do not determine type.
--------------------------------------------------------------
local function getObjectiveType(name, keepId)
    if not keepId or keepId <= 0 or not name or name == "?" then
        return "other"
    end

    local key = canon(name)
    local kt = getKeepType(keepId)

    if kt == KEEPTYPE_RESOURCE then return "resource" end
    if kt == KEEPTYPE_KEEP then return "keep" end
    if kt == KEEPTYPE_OUTPOST then return "outpost" end
    if kt == KEEPTYPE_TOWN then return "town" end

    return "other"
end


--------------------------------------------------------------
-- Resolve territory (home alliance)
--------------------------------------------------------------
local function resolveTerritory(name, keepId)
    local key = canon(name)
    local native = HOME_KEEPS[key] or OUTPOSTS[key] or TOWNS[key]
    if native then return native end
    local parent = parentKeepForResource(name)
    if parent then
        local pk = canon(parent)
        return HOME_KEEPS[pk] or OUTPOSTS[pk] or TOWNS[pk] or ALLIANCE_NONE
    end
    return ALLIANCE_NONE
end

--------------------------------------------------------------
-- Message Formatter
--------------------------------------------------------------
local function FormatKeepMessage(template, keepName, owner, territory, myAlliance)
    if not template then return "" end

    local parent = parentKeepForResource(keepName)
    local n = INFO_COLOR .. DisplayPlace(keepName) .. "|r|cFFFFFF"
    local p = INFO_COLOR .. (parent or keepName) .. "|r|cFFFFFF"
    local o = SafeColor(owner) .. SafeName(owner) .. "|r|cFFFFFF"
    local t = SafeColor(territory) .. SafeName(territory) .. "|r|cFFFFFF"
    local m = SafeColor(myAlliance) .. SafeName(myAlliance) .. "|r|cFFFFFF"
    local r = SafeColor(owner) .. SafeMonarch(owner) .. "|r|cFFFFFF"



    local msg = template
        :gsub("%%Kn", n)
        :gsub("%%Kp", p)
        :gsub("%%Ko", o)
        :gsub("%%Kt", t)
        :gsub("%%Km", m)
        :gsub("%%Kr", r)

    return msg .. "|r"
end

--------------------------------------------------------------
-- FILTER: ALL OBJECTS USE HOME TERRITORY (including resources!)
--------------------------------------------------------------
local function matrixAllows(otype, filterAlliance)
    if not EOK_SV or not EOK_SV.alertMatrix then return true end
    local t = EOK_SV.alertMatrix[otype]
    if not t then return true end
    local v = t[filterAlliance]
    if v == nil then return true end
    return v
end

--------------------------------------------------------------
-- LEXICON (Token Reference) for building messages below
-- ------------------------------------------------------------
-- These tokens are replaced dynamically in alert message templates.
-- Use them inside any string passed to FormatKeepMessage().
--
--  %Kn = Keep or Resource name               (e.g. "Alessia Farm")
--  %Ko = Current owner alliance              (e.g. "Ebonheart Pact")
--  %Kt = Territory or home alliance          (e.g. "Aldmeri Dominion")
--  %Km = My alliance                         (e.g. "Daggerfall Covenant")
--  %Ka = Attacker or extra info (flex token)
--  %Ks = Keep Attacker (who has siege up)
--  %Kr = Monarch name of owner (e.g. "Queen Ayrenn")
--
--  Color Codes:
--    Applied automatically per faction:
--      AD = |cFFD700  (gold)
--      EP = |cFF2400  (red)
--      DC = |c4169E1  (blue)
--      Neutral/Conflict = |cFFFFFF
--
--  Example Templates:
--    "%Kn is under attack: defend %Km lands!"
--    "%Ko have captured %Kn in the name of %Kr."
--    "Disruption reported at %Kn: %Ko are defending."
--
--  ⚙️ Expansion Ideas:
--    %Kp = Parent keep (for resources)
--    %Kc = Campaign name
--    %Ki = Keep ID
--    %Kb = Battle state (Under Attack / Captured / Defended)
-- ------------------------------------------------------------
--------------------------------------------------------------
-- styles NOW WITH ABBREVIATIONS
--------------------------------------------------------------
local ABBR = {
    keep = {
        ["Castle Alessia"]      = "LESSY", ["Castle Black Boot"] = "BB", ["Castle Bloodmayne"] = "BM",
        ["Castle Brindle"]      = "BRIN", ["Castle Faregyl"]    = "FARE", ["Castle Roebeck"]    = "ROE",
        ["Fort Aleswell"]       = "ALES", ["Fort Ash"]         = "ASH", ["Fort Dragonclaw"]   = "DRAGON",
        ["Fort Glademist"]      = "GLADE", ["Fort Rayles"]      = "RAYLES", ["Fort Warden"]       = "WARDEN",
        ["Arrius Keep"]         = "ARRY", ["Blue Road Keep"]   = "BRK", ["Chalman Keep"]      = "CHAL",
        ["Drakelowe Keep"]      = "DRAKE", ["Kingscrest Keep"]  = "KINGS", ["Farragut Keep"]     = "FARRA",
    },
    resource = {
		["Castle Alessia Farm"] = "LESSY FARM", ["Castle Alessia Mine"] = "LESSY MINE", ["Castle Alessia Lumbermill"] = "LESSY LUMB",
		["Castle Black Boot Farm"] = "BB FARM", ["Castle Black Boot Mine"] = "BB MINE", ["Castle Black Boot Lumbermill"] = "BB LUMB",
		["Castle Bloodmayne Farm"] = "BM FARM", ["Castle Bloodmayne Mine"] = "BM MINE", ["Castle Bloodmayne Lumbermill"] = "BM LUMB",
		["Castle Brindle Farm"] = "BRIN FARM", ["Castle Brindle Mine"] = "BRIN MINE", ["Castle Brindle Lumbermill"] = "BRIN LUMB",
		["Castle Faregyl Farm"] = "FARE FARM", ["Castle Faregyl Mine"] = "FARE MINE", ["Castle Faregyl Lumbermill"] = "FARE LUMB",
		["Castle Roebeck Farm"] = "ROE FARM", ["Castle Roebeck Mine"] = "ROE MINE", ["Castle Roebeck Lumbermill"] = "ROE LUMB",
		["Fort Aleswell Farm"] = "ALES FARM", ["Fort Aleswell Mine"] = "ALES MINE", ["Fort Aleswell Lumbermill"] = "ALES LUMB",
		["Fort Ash Farm"] = "ASH FARM", ["Fort Ash Mine"] = "ASH MINE", ["Fort Ash Lumbermill"] = "ASH LUMB",
		["Fort Dragonclaw Farm"] = "DRAGON FARM", ["Fort Dragonclaw Mine"] = "DRAGON MINE", ["Fort Dragonclaw Lumbermill"] = "DRAGON LUMB",
		["Fort Glademist Farm"] = "GLADE FARM", ["Fort Glademist Mine"] = "GLADE MINE", ["Fort Glademist Lumbermill"] = "GLADE LUMB",
		["Fort Rayles Farm"] = "RAYLES FARM", ["Fort Rayles Mine"] = "RAYLES MINE", ["Fort Rayles Lumbermill"] = "RAYLES LUMB",
		["Fort Warden Farm"] = "WARDEN FARM", ["Fort Warden Mine"] = "WARDEN MINE", ["Fort Warden Lumbermill"] = "WARDEN LUMB",
		["Arrius Keep Farm"] = "ARRY FARM", ["Arrius Keep Mine"] = "ARRY MINE", ["Arrius Keep Lumbermill"] = "ARRY LUMB",
		["Blue Road Keep Farm"] = "BRK FARM", ["Blue Road Keep Mine"] = "BRK MINE", ["Blue Road Keep Lumbermill"] = "BRK LUMB",
		["Chalman Keep Farm"] = "CHAL FARM", ["Chalman Keep Mine"] = "CHAL MINE", ["Chalman Keep Lumbermill"] = "CHAL LUMB",
		["Drakelowe Keep Farm"] = "DRAKE FARM", ["Drakelowe Keep Mine"] = "DRAKE MINE", ["Drakelowe Keep Lumbermill"] = "DRAKE LUMB",
		["Kingscrest Keep Farm"] = "KINGS FARM", ["Kingscrest Keep Mine"] = "KINGS MINE", ["Kingscrest Keep Lumbermill"] = "KINGS LUMB",
		["Farragut Keep Farm"] = "FARRA FARM", ["Farragut Keep Mine"] = "FARRA MINE", ["Farragut Keep Lumbermill"] = "FARRA LUMB",

    },
    outpost = {
        ["Nikel Outpost"]       = "NIK", ["Carmala Outpost"]  = "CARM",
        ["Bleaker's Outpost"]   = "BLEAKERS", ["Winter's Peak Outpost"] = "WINTERS",
        ["Sejanus Outpost"]     = "SEJ", ["Harlun's Outpost"] = "HARLUN",
    },
    town = {
        ["Vlastarus"]           = "VLAST", ["Bruma"]            = "BRUMA", ["Cropsford"]        = "CROPS",
    },
    alliance = {
        [ALLIANCE_ALDMERI_DOMINION] = "AD",
        [ALLIANCE_EBONHEART_PACT]   = "EP",
        [ALLIANCE_DAGGERFALL_COVENANT] = "DC",
        [ALLIANCE_NONE]             = "--",
    }
}

local function getAbbr(name, otype)
    name = canon(name)
    if ABBR[otype] and ABBR[otype][name] then
        return ABBR[otype][name]
    end
    local parent = parentKeepForResource(name)
    if parent and ABBR.keep[parent] then
        return ABBR.keep[parent] ..
            (name:find("Farm") and "F" or name:find("Mine") and "M" or "L")
    end
    return name:sub(1, 3):upper()
end


--------------------------------------------------------------
-- MESSAGE STYLE SYSTEM (Immersive / Compact / Quick)
--------------------------------------------------------------
local STYLE = "immersive"

--------------------------------------------------------------
-- UNDER ATTACK (Colour-aware for all styles)
--------------------------------------------------------------
local function ChatPlace(name, kind)
    return INFO_COLOR .. (STYLE == "quick" and getAbbr(name, kind) or DisplayPlace(name)) .. "|r|cFFFFFF"
end

local function sayUnderAttack(name, owner, territory, kind, myAlliance)
    if not matrixAllows(kind, territory) then return end
    local place, faction = ChatPlace(name, kind), FactionText(owner)
    local message
    if STYLE ~= "immersive" then
        message = faction .. " under attack at " .. place .. "."
    elseif kind == "resource" then
        message = owner == myAlliance and ("Defend " .. place .. ", protect the supply line.")
            or (faction .. " under attack at " .. place .. ".")
    elseif kind == "town" then
        message = owner == myAlliance and ("Defend " .. place .. ", hold the town.")
            or (faction .. " under attack at " .. place .. ".")
    elseif owner == myAlliance and territory == myAlliance then
        message = "Defend " .. place .. ", our lands are under attack."
    elseif owner == myAlliance then
        message = "Hold " .. place .. ", our territory is under attack."
    elseif territory == myAlliance then
        message = "Reclaim " .. place .. ", the " .. faction .. " are under attack."
    else
        message = faction .. " under attack at " .. place .. "."
    end
    chat(message)
end

local function sayResolution(name, oldOwner, owner, territory, kind, myAlliance)
    if not matrixAllows(kind, territory) then return end
    local place, faction = ChatPlace(name, kind), FactionText(owner)
    local message
    if STYLE ~= "immersive" then
        message = faction .. " take " .. place .. "."
    elseif kind == "resource" then
        message = faction .. " now control " .. place .. (owner == myAlliance
            and ", securing the supply line." or ", changing the supply line.")
    elseif owner == territory then
        message = faction .. " reclaim " .. place .. "."
    elseif owner == myAlliance then
        message = faction .. " take " .. place .. ", our territory expands."
    elseif territory == myAlliance then
        message = place .. " lost, the " .. faction .. " now hold our lands."
    elseif oldOwner == myAlliance then
        message = place .. " lost, the " .. faction .. " take control."
    else
        message = faction .. " take " .. place .. "."
    end
    chat(message)
end

--------------------------------------------------------------
--------------------------------------------------------------
-- State Machine
--------------------------------------------------------------
-- Siege intelligence uses current ownership; homeland is only a wording/filter input.
local STATE, OBJECTIVES, RESOURCE_PARENTS = {}, {}, {}
local activeCampaign, scanNumber = nil, 0
local trackingSuspended = false
local function InCyrodiil()
    return IsInCyrodiil() and not IsInImperialCity() and not IsActiveWorldBattleground()
end

local hammerCampaign, hammerSpawnedAt, hammerRevealSeen, hammerReveal
local hammerObjective

local function ResetHammerTracking(campaign)
    hammerCampaign = campaign
    hammerSpawnedAt, hammerRevealSeen, hammerReveal, hammerObjective = nil, nil, nil, nil
end

local function TrackHammer(artifactId)
    if trackingSuspended or not InCyrodiil()
        or GetDaedricArtifactVisualType(artifactId) ~= DAEDRIC_ARTIFACT_VISUAL_TYPE_VOLENDRUNG then return false end
    local campaign = GetCurrentCampaignId()
    if not campaign or campaign <= 0 then return false end
    if hammerCampaign ~= campaign then ResetHammerTracking(campaign) end
    return true
end

local function OnHammerSpawned(_, artifactId)
    if not TrackHammer(artifactId) or hammerSpawnedAt or hammerRevealSeen then return end
    hammerSpawnedAt = nowMs()
    chat("Volendrung spawned. Location hidden.")
end

local function ValidMapPoint(x, y)
    return type(x) == "number" and type(y) == "number" and x > 0 and x < 1 and y > 0 and y < 1
end

local SHORT = {
    ["Bruma"]="Bruma", ["Vlastarus"]="Vlastarus", ["Cropsford"]="Cropsford",
    ["Castle Alessia"]="Alessia", ["Castle Black Boot"]="Black Boot", ["Castle Bloodmayne"]="Bloodmayne",
    ["Castle Brindle"]="Brindle", ["Castle Faregyl"]="Faregyl", ["Castle Roebeck"]="Roebeck",
    ["Fort Aleswell"]="Aleswell", ["Fort Ash"]="Ash", ["Fort Dragonclaw"]="Dragonclaw",
    ["Fort Glademist"]="Glademist", ["Fort Rayles"]="Rayles", ["Fort Warden"]="Warden",
    ["Arrius Keep"]="Arrius", ["Blue Road Keep"]="Blue Rd", ["Chalman Keep"]="Chalman",
    ["Drakelowe Keep"]="Drakelowe", ["Farragut Keep"]="Farragut", ["Kingscrest Keep"]="Kingscrest",
    ["Bleaker's Outpost"]="Bleakers", ["Carmala Outpost"]="Carmala", ["Harlun's Outpost"]="Harluns",
    ["Nikel Outpost"]="Nikel", ["Sejanus Outpost"]="Sejanus", ["Winter's Peak Outpost"]="Winters",
}
local function Short(name)
    local key = canon(name):gsub("%^.*$", "")
    return SHORT[key] or key
end

-- Cache only static local pins. Never change the player's map.
local sites, sitesReady, retryAt
local function OnCyroMap()
    local map = GetCurrentMapIndex()
    if map and map == GetCyrodiilMapIndex() then return true end
    sites = nil
    return false
end

local function Sites()
    local now = nowMs()
    if sites and (sitesReady or now < retryAt) then return sites end
    sites, sitesReady, retryAt = {}, true, now + 2000
    for _, id in ipairs(OBJECTIVES) do
        local kind = GetKeepType(id)
        if kind == KEEPTYPE_KEEP or kind == KEEPTYPE_OUTPOST or kind == KEEPTYPE_TOWN then
            local pin,x,y = GetKeepPinInfo(id,BG_CONTEXT)
            if pin and pin ~= MAP_PIN_TYPE_INVALID and ValidMapPoint(x,y) then
                sites[#sites+1] = {id=id,kind=kind,x=x,y=y,name=GetKeepName(id)}
            else
                sitesReady = false
            end
        end
    end
    sitesReady = sitesReady and #sites > 0
    return sites
end

local function Nearest(x,y,keepsOnly)
    local best,dist,second
    for _,s in ipairs(Sites()) do
        if not keepsOnly or s.kind == KEEPTYPE_KEEP then
            local d = (x-s.x)^2 + (y-s.y)^2
            if not dist or d < dist then
                best,dist,second = s,d,dist
            elseif not second or d < second then second = d end
        end
    end
    return best,dist,second
end

local function GetObjectiveLandmark(reveal)
    if not OnCyroMap() or not IsObjectiveObjectVisible(reveal.keepId, reveal.objectiveId, reveal.context) then return end
    local pinType, x, y = GetObjectivePinInfo(reveal.keepId, reveal.objectiveId, reveal.context)
    if not pinType or pinType == MAP_PIN_TYPE_INVALID or not ValidMapPoint(x, y) then return end
    local best = Nearest(x,y,true)
    return best and best.name, x, y
end

local function AnnounceHammerReveal()
    if not hammerReveal or hammerCampaign ~= GetCurrentCampaignId() then return end
    local landmark = GetObjectiveLandmark(hammerReveal)
    if landmark then
        chat("Volendrung visible near " .. landmark .. ".")
    elseif nowMs() >= hammerReveal.deadline then
        chat("Volendrung revealed. Check the Cyrodiil map.")
    else
        return
    end
    hammerReveal = nil
end

local function OnHammerStateChanged(_, keepId, objectiveId, context, _, state, _, _, _, artifactId, lastState)
    if not IsLocalBattlegroundContext(context) or not TrackHammer(artifactId) then return end
    if state == OBJECTIVE_CONTROL_STATE_UNKNOWN then
        if lastState ~= OBJECTIVE_CONTROL_STATE_UNKNOWN then ResetHammerTracking(hammerCampaign) end
    else
        hammerObjective = { keepId = keepId, objectiveId = objectiveId, context = context }
        if lastState == OBJECTIVE_CONTROL_STATE_UNKNOWN and not hammerRevealSeen then
            hammerRevealSeen = true
            hammerReveal = hammerObjective
            hammerReveal.deadline = nowMs() + 6000
            AnnounceHammerReveal()
        end
    end
end

-- Announce actual coronations, never infer them from six-keep ownership.
local lastCoronationKey, lastCoronationAt = nil, 0
local function OnCoronation(_, campaignId, characterName, alliance, displayName)
    if trackingSuspended or not InCyrodiil() or campaignId ~= GetCurrentCampaignId()
        or alliance ~= GetUnitAlliance("player") then return end
    local name = characterName
    if type(name) ~= "string" or name == "" then name = displayName end
    if type(name) ~= "string" or name == "" then return end
    local key = tostring(campaignId) .. ":" .. tostring(alliance) .. ":" .. name
    local now = nowMs()
    if key == lastCoronationKey and now - lastCoronationAt < 10000 then return end
    lastCoronationKey, lastCoronationAt = key, now
    if zo_strformat then name = zo_strformat("<<1>>", name) end
    chat(SafeColor(alliance) .. name .. "|r|cFFFFFF crowned Emperor in the name of "
        .. SafeColor(alliance) .. SafeMonarch(alliance) .. "|r|cFFFFFF!")
end

local function BuildObjectiveIndex()
    sites = nil
    OBJECTIVES, RESOURCE_PARENTS = {}, {}
    local seen = {}
    for index = 1, GetNumKeeps() do
        local id, context = GetKeepKeysByIndex(index)
        if IsLocalBattlegroundContext(context) and not seen[id] then
            seen[id] = true
            local name = GetKeepName(id)
            local kind = getObjectiveType(name, id)
            if kind ~= "other" then OBJECTIVES[#OBJECTIVES + 1] = id end
            if kind == "keep" then
                for _, resourceType in ipairs({ RESOURCETYPE_FOOD, RESOURCETYPE_ORE, RESOURCETYPE_WOOD }) do
                    local resourceId = GetResourceKeepForKeep(id, resourceType)
                    if resourceId and resourceId > 0 then RESOURCE_PARENTS[resourceId] = id end
                end
            end
        end
    end
end

local function ReadState(id)
    local name = GetKeepName(id)
    if not name or name == "" then return end
    local kind = getObjectiveType(name, id)
    if kind == "other" then return end
    local parent = RESOURCE_PARENTS[id]
    local territory = resolveTerritory(parent and GetKeepName(parent) or name, parent or id)
    return name, GetKeepAlliance(id, BG_CONTEXT), GetKeepUnderAttack(id, BG_CONTEXT), territory, kind
end

local function NewState(owner, under)
    return { owner = owner, under = under, since = under and nowMs() or nil, siege = {}, announcedSiege = {},
        lastSiegeAt = -math.huge, flagThreats = {} }
end

local function SaySiege(name, owner, territory, kind, counts)
    if not matrixAllows(kind, territory) then return end
    local words = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
        "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty" }
    local forces = {}
    for alliance = 1, NUM_ALLIANCES do
        if counts[alliance] and counts[alliance] > 0 then
            local count = STYLE == "immersive" and words[counts[alliance]] or nil
            local faction = STYLE == "immersive" and SafeName(alliance) or FACTION[alliance].tag
            forces[#forces + 1] = (count or tostring(counts[alliance])) .. " " .. SafeColor(alliance) .. faction .. "|r|cFFFFFF"
        end
    end
    local report = table.concat(forces, " and ") .. " siege attacking."
    local place = INFO_COLOR .. DisplayPlace(name) .. "|r|cFFFFFF"
    if STYLE == "quick" then
        chat(INFO_COLOR .. getAbbr(name, kind) .. "|r: " .. report)
    elseif STYLE == "compact" then
        chat(place .. ": " .. report)
    elseif owner == GetUnitAlliance("player") then
        local order = territory == GetUnitAlliance("player") and "Defend " or "Hold "
        chat(order .. place .. ", " .. report)
    elseif territory == GetUnitAlliance("player") then
        chat("Reclaim " .. place .. ", " .. report)
    else
        chat(FactionText(owner) .. " hold " .. place .. ", " .. report)
    end
end

local function CheckHammerAtAttackedKeep(id, st, name)
    if muted then return end
    if not st.under or not IsKeepTravelBlockedByDaedricArtifact(id) then
        st.hammerAlliance = nil
        return
    end

    local alliance = ALLIANCE_NONE
    if hammerObjective and hammerCampaign == activeCampaign then
        local holdingAlliance = GetCarryableObjectiveHoldingAllianceInfo(
            hammerObjective.keepId, hammerObjective.objectiveId, hammerObjective.context)
        if FACTION[holdingAlliance] then alliance = holdingAlliance end
    end
    if st.hammerAlliance == alliance then return end

    local now = nowMs()
    st.hammerReportedAt = st.hammerReportedAt or {}
    local lastReport = st.hammerReportedAt[alliance]
    if lastReport and now - lastReport < 60000 then return end

    local message = "Volendrung blocking travel at " .. ChatPlace(name, "keep")
    if alliance ~= ALLIANCE_NONE then
        message = message .. " (" .. FACTION[alliance].tag .. " holds it)"
    end
    chat(message .. ".")
    st.hammerAlliance, st.hammerReportedAt[alliance] = alliance, now
end

local function CheckSiege(id, st, name, owner, territory, kind)
    if kind ~= "keep" then return end
    st.rawSiege, st.rawAt = st.rawSiege or {}, scanNumber
    local counts, freshFaction, growth = {}, false, false
    if not FACTION[owner] or owner == ALLIANCE_NONE then
        st.siege, st.announcedSiege = {}, {}
        return
    end
    for alliance = 1, NUM_ALLIANCES do
        if alliance ~= owner then
            local count = GetNumSieges(id, BG_CONTEXT, alliance)
            st.rawSiege[alliance] = count
            count = count or 0
            if count > 0 then
                counts[alliance] = count
                if not st.siege[alliance] then freshFaction = true end
                if count >= (st.announcedSiege[alliance] or count) + 2 then growth = true end
            else
                st.announcedSiege[alliance] = nil
            end
        end
    end
    local now = nowMs()
    if freshFaction or (growth and now - st.lastSiegeAt >= 10000) then
        SaySiege(name, owner, territory, kind, counts)
        st.announcedSiege = {}
        for alliance, count in pairs(counts) do st.announcedSiege[alliance] = count end
        st.lastSiegeAt = now
    end
    st.siege = counts
    CheckHammerAtAttackedKeep(id, st, name)
end

local function HandleUpdate(id, ownerOverride, oldOwner, attackOverride)
    if not InCyrodiil() then return end
    local name, owner, under, territory, kind = ReadState(id)
    if not name then return end
    if ownerOverride ~= nil then owner = ownerOverride end
    if attackOverride ~= nil then under = attackOverride end
    local st = STATE[id]
    if not st then
        st = NewState(oldOwner or owner, false)
        STATE[id] = st
    end
    local playerAlliance = GetUnitAlliance("player")
    local changedOwner = owner ~= st.owner
    if changedOwner then
        if owner == ALLIANCE_NONE then
            if matrixAllows(kind, territory) then chat("Control of " .. ChatPlace(name, kind) .. " is disputed.") end
        else
            sayResolution(name, st.owner, owner, territory, kind, playerAlliance)
        end
        st.siege, st.announcedSiege, st.flagThreats = {}, {}, {}
    end
    if under and not st.under and not changedOwner then
        sayUnderAttack(name, owner, territory, kind, playerAlliance)
    elseif not under and st.under and not changedOwner then
        if matrixAllows(kind, territory) then
            local message = FactionText(owner) .. " hold " .. INFO_COLOR .. DisplayPlace(name) .. "|r"
            if kind == "resource" then message = message .. ", securing the supply line." else message = message .. "." end
            chat(message)
        end
    end
    if under and (not st.under or changedOwner) then st.since = nowMs() end
    if not under then st.since = nil end
    st.owner, st.under = owner, under
    CheckSiege(id, st, name, owner, territory, kind)
end

local function ResetTracking()
    STATE, activeCampaign, scanNumber = {}, GetCurrentCampaignId(), 0
    if hammerCampaign ~= activeCampaign then ResetHammerTracking(activeCampaign) end
    BuildObjectiveIndex()
    -- Snapshot existing owners without inventing captures. Siege is checked on the next scan.
    for _, id in ipairs(OBJECTIVES) do
        local name, owner, under = ReadState(id)
        if name then STATE[id] = NewState(owner, under) end
    end
end

local function EnsureContext()
    if trackingSuspended or not InCyrodiil() then return false end
    if activeCampaign ~= GetCurrentCampaignId() then ResetTracking() end
    return true
end

local function OnKeepUnderAttackChanged(_, id, context, under)
    if IsLocalBattlegroundContext(context) and EnsureContext() then HandleUpdate(id, nil, nil, under) end
end
local function OnKeepOwnerChanged(_, id, context, owner, oldOwner)
    if IsLocalBattlegroundContext(context) and EnsureContext() then HandleUpdate(id, owner, oldOwner) end
end
local function OnKeepResourceUpdate(_, id)
    if EnsureContext() then HandleUpdate(id) end
end
local function OnObjectiveControlState(_, id, objectiveId, context, objectiveName, objectiveType, controlEvent, controlState)
    if not IsLocalBattlegroundContext(context) or not EnsureContext() then return end
    local name, owner, under, territory, kind = ReadState(id)
    if not name or (kind ~= "resource" and kind ~= "town") then return end
    local st = STATE[id] or NewState(owner, under)
    STATE[id] = st
    if controlEvent == OBJECTIVE_CONTROL_EVENT_ASSAULTED or controlEvent == OBJECTIVE_CONTROL_EVENT_UNDER_ATTACK then
        local alreadyThreatened = next(st.flagThreats) ~= nil
        if not alreadyThreatened then st.flagSince = nowMs() end
        st.flagThreats[objectiveId] = true
        if not alreadyThreatened and not st.under then
            sayUnderAttack(name, owner, territory, kind, GetUnitAlliance("player"))
        end
    elseif controlEvent == OBJECTIVE_CONTROL_EVENT_CAPTURED or controlEvent == OBJECTIVE_CONTROL_EVENT_RECAPTURED
        or controlEvent == OBJECTIVE_CONTROL_EVENT_FULLY_HELD or controlEvent == OBJECTIVE_CONTROL_EVENT_DEACTIVATED then
        st.flagThreats[objectiveId] = nil
    end
    -- Objective capture is not necessarily whole-town ownership. The owner event handles that.
end

local function OnTacticalPopulationReady()
    if not populationRequestedAt or not TacticalEligible() or not InCyrodiil()
        or tacticalPopulationCampaign ~= GetCurrentCampaignId() then return end
    tacticalPopulation = nil
    for index = 1, GetNumSelectionCampaigns() do
        if GetSelectionCampaignId(index) == tacticalPopulationCampaign then
            local population = {}
            for alliance = 1, NUM_ALLIANCES do
                local tier = GetSelectionCampaignPopulationData(index, alliance)
                if type(tier) ~= "number" or tier < CAMPAIGN_POP_LOW or tier > CAMPAIGN_POP_FULL then return end
                population[alliance] = tier
            end
            tacticalPopulation = population
            populationReceivedAt = nowMs()
            return
        end
    end
end

local function TacticalPopulationPressure(alliance)
    local now = nowMs()
    local campaignId = GetCurrentCampaignId()
    if not campaignId or campaignId <= 0 then return false end
    if tacticalPopulationCampaign ~= campaignId then
        tacticalPopulation, lastTacticalAdvice = nil, nil
        tacticalPopulationCampaign = campaignId
    end
    if not populationRequestedAt or now - populationRequestedAt >= 60000 then
        populationRequestedAt = now
        QueryCampaignSelectionData()
    end
    if not tacticalPopulation or now - populationReceivedAt > 120000 then return false end
    for enemy, tier in pairs(tacticalPopulation) do
        if enemy ~= alliance and tier - tacticalPopulation[alliance] >= 2 then return true end
    end
    return false
end

local function CountFriendlyLinks(keeps, alliance)
    local links = {}
    for index = 1, GetNumKeepTravelNetworkLinks(BG_CONTEXT) do
        local first, second = GetKeepTravelNetworkLinkEndpoints(index, BG_CONTEXT)
        if first and first > 0 and second and second > 0 then
            local a = GetKeepTravelNetworkNodeKeepId(first, BG_CONTEXT)
            local b = GetKeepTravelNetworkNodeKeepId(second, BG_CONTEXT)
            if keeps[a] and keeps[b] then
                if keeps[a].owner == alliance then links[b] = (links[b] or 0) + 1 end
                if keeps[b].owner == alliance then links[a] = (links[a] or 0) + 1 end
            end
        end
    end
    return links
end

local function UpdateTacticalAdvice()
    if not TacticalEligible() then
        lastTacticalAdvice = nil
        return
    end

    local alliance = GetUnitAlliance("player")
    if not FACTION[alliance] or alliance == ALLIANCE_NONE then return end
    local solo = not IsUnitGrouped("player")
    local pressured = TacticalPopulationPressure(alliance)
    local keeps, expectedHomes, knownHomes = {}, 0, 0
    for _, homeAlliance in pairs(HOME_KEEPS) do
        if homeAlliance == alliance then expectedHomes = expectedHomes + 1 end
    end
    for _, id in ipairs(OBJECTIVES) do
        local name = GetKeepName(id)
        local homeAlliance = HOME_KEEPS[canon(name)]
        local state = STATE[id]
        if homeAlliance and state and FACTION[state.owner] then
            keeps[id] = { name = name, home = homeAlliance, owner = state.owner, under = state.under,
                siege = state.siege }
            if homeAlliance == alliance then knownHomes = knownHomes + 1 end
        end
    end
    if knownHomes < expectedHomes then return end

    local links = CountFriendlyLinks(keeps, alliance)
    local best
    for id, keep in pairs(keeps) do
        local friendly = keep.owner == alliance
        local home = keep.home == alliance
        local friendlySiege = keep.siege[alliance] ~= nil
        local friendlyLinks = links[id] or 0
        local priority, action, reason
        if home and friendly and (keep.under or next(keep.siege)) then
            priority, action, reason = 4, "Defend", "a home keep is under pressure."
        elseif home and not friendly then
            priority, action, reason = 3, "Retake", "your alliance has lost a home keep."
            if friendlySiege then
                action, reason = "Join the retake at", "your alliance has siege deployed."
            end
        elseif not friendly and keep.owner ~= ALLIANCE_NONE and friendlyLinks > 0
            and (friendlySiege or (not solo and not pressured)) then
            priority, action, reason = 2, "Push", friendlySiege and "your alliance has siege on the front line."
                or "it has a Transitus link to a friendly keep."
        elseif friendly and (home or keep.under) then
            priority, action, reason = 1, "Hold", pressured and "an enemy alliance has a higher campaign population tier."
                or "there is no supported push on the map."
        end

        local support = (friendlySiege and 1 or 0)
        if priority and (not best or priority > best.priority
            or (priority == best.priority and (friendlyLinks > best.links
                or (friendlyLinks == best.links and (support > best.support
                    or (support == best.support and id < best.id)))))) then
            best = { id = id, name = keep.name, priority = priority, links = friendlyLinks,
                support = support, action = action, reason = reason }
        end
    end

    if best and best.action == "Retake" and (solo or pressured) then
        local target, targetName
        for id, parent in pairs(RESOURCE_PARENTS) do
            if parent == best.id and (not target or id < target) then
                local owner, name = GetKeepAlliance(id, BG_CONTEXT), GetKeepName(id)
                if owner ~= alliance and owner ~= ALLIANCE_NONE and FACTION[owner] and name and name ~= "" then
                    target, targetName = id, name
                end
            end
        end
        if target then
            best.reason = "secure a resource for the retake of " .. best.name .. "."
            best.id, best.name, best.action = target, targetName, "Take"
        else
            best.action, best.reason = "Rally for", "it is a lost home keep with no friendly siege reported."
        end
    end

    local key = best and (best.action .. ":" .. best.id)
    if key and key ~= lastTacticalAdvice and not muted then
        chat("Tactical: " .. best.action .. " " .. best.name .. ". " .. best.reason)
        lastTacticalAdvice = key
    elseif not key then
        lastTacticalAdvice = nil
    end
end

-- Optional Cyrodiil overlay. Reuse the two-second siege scan, never change
-- the player's map and never write carrier identities to saved variables.
local Intel = { carriers = {}, pickups = {}, rows = {}, origins = {}, scrollHolds = {} }
local HOLDER_GAP_MS = 10000

function Intel.Reset()
    Intel.visibleSites = nil
    Intel.origins = {}
    Intel.scrollHolds = {}
    sites, Intel.snapshot, Intel.icons = nil, nil, nil
    Intel.carriers, Intel.pickups = {}, {}
    Intel.previewUntil = nil
    if Intel.panel then Intel.panel:SetHidden(true) end
end

local function Bearing(dx, dy)
    if dx * dx + dy * dy < 0.00000025 then return "" end
    local x, y = math.abs(dx), math.abs(dy)
    local vertical = dy > 0 and "S" or "N"
    local horizontal = dx > 0 and "E" or "W"
    if x < y * 0.4142 then return vertical end
    if y < x * 0.4142 then return horizontal end
    return vertical .. horizontal
end

-- Both pins use the same north-up Cyrodiil map. The third return is
-- facing, which must never rotate a world compass bearing.
local function PlayerMapPoint()
    if not OnCyroMap() then return end
    local x, y, _, shown, symbolic = GetMapPlayerPosition("player")
    if shown and not symbolic and ValidMapPoint(x, y) then return x, y end
end

local function CleanName(value)
    if type(value) ~= "string" then return end
    value = value:gsub("%^.*$", ""):match("^%s*(.-)%s*$")
    if value ~= "" then return value end
end

local function CurrentHolder(keep, id, context)
    local character, account = GetCarryableObjectiveHoldingCharacterInfo(keep, id, context)
    if IsCarryableObjectiveCarriedByLocalPlayer(keep, id, context) then
        return CleanName(GetUnitDisplayName("player")) or CleanName(GetUnitName("player"))
            or CleanName(account) or CleanName(character)
    end
    return CleanName(account) or CleanName(character)
end

local function ArtifactKey(name)
    return (CleanName(name) or ""):lower():gsub("^elder scroll of ", ""):gsub("^scroll of ", "")
end

-- Bridge the interval between a pickup and the next scan. A drop ends
-- the previous hold even if the same alliance picks it up before polling.
local function RememberPickup(name, alliance, state, holder)
    local key = ArtifactKey(name)
    if key == "" then return end
    local held = state == OBJECTIVE_CONTROL_STATE_FLAG_HELD
    local remembered = Intel.scrollHolds[key]
    if remembered and (not held or (holder and holder ~= remembered.name)
        or (alliance and alliance ~= ALLIANCE_NONE and alliance ~= remembered.alliance)) then
        Intel.scrollHolds[key] = nil
    end
    for id, entry in pairs(Intel.carriers) do
        if ArtifactKey(entry.name) == key and (not held or (holder and holder ~= entry.holder)
            or (alliance and alliance ~= ALLIANCE_NONE and alliance ~= entry.alliance)) then
            Intel.carriers[id] = nil
        end
    end
    if not held then
        Intel.pickups[key] = nil
    elseif holder then
        Intel.pickups[key] = {name=holder, alliance=alliance, time=nowMs()}
    end
end

function Intel.OnArtifact(_, name, _, character, alliance, _, state, campaign, account)
    if trackingSuspended or not InCyrodiil() or campaign ~= GetCurrentCampaignId() then return end
    RememberPickup(name, alliance, state, CleanName(account) or CleanName(character))
end

function Intel.OnObjective(_, keep, id, context, name, _, state, original, alliance)
    if trackingSuspended or not InCyrodiil() or not IsLocalBattlegroundContext(context) then return end
    if original and original ~= ALLIANCE_NONE then Intel.origins[keep .. "/" .. id] = original end
    local holder
    if state == OBJECTIVE_CONTROL_STATE_FLAG_HELD then
        holder = CurrentHolder(keep, id, context)
    else
        local old = Intel.carriers[keep .. "/" .. id]
        if old then
            local oldKey = ArtifactKey(old.name)
            Intel.scrollHolds[oldKey],Intel.pickups[oldKey] = nil,nil
        end
        Intel.carriers[keep .. "/" .. id] = nil
    end
    RememberPickup(name, alliance, state, holder)
end

function Intel.OnHammer(_, keep, id, context, event, state, alliance, _, _, artifact)
    if GetDaedricArtifactVisualType(artifact) == DAEDRIC_ARTIFACT_VISUAL_TYPE_VOLENDRUNG then
        Intel.OnObjective(nil, keep, id, context, "Volendrung", event, state, nil, alliance)
    end
end

local function ReadCarriers(now)
    local current, rows = {}, {}
    local playerX, playerY = PlayerMapPoint()
    for index = 1, GetNumObjectives() do
        local keep, id, context = GetObjectiveIdsForIndex(index)
        if IsLocalBattlegroundContext(context) then
            local name, kind, state = GetObjectiveInfo(keep, id, context)
            local scroll = kind == OBJECTIVE_ARTIFACT_DEFENSIVE or kind == OBJECTIVE_ARTIFACT_OFFENSIVE
            if scroll and state and state ~= OBJECTIVE_CONTROL_STATE_FLAG_HELD then
                local dropped = ArtifactKey(name)
                Intel.scrollHolds[dropped],Intel.pickups[dropped] = nil,nil
            end
            local hammer = kind == OBJECTIVE_DAEDRIC_WEAPON and
                ((hammerObjective and hammerObjective.keepId == keep and hammerObjective.objectiveId == id)
                    or string.find(string.lower(name or ""), "volendrung", 1, true))
            if (scroll or hammer) and state == OBJECTIVE_CONTROL_STATE_FLAG_HELD then
                local key = keep .. "/" .. id
                local last = Intel.carriers[key]
                local holder = CurrentHolder(keep, id, context)
                local alliance = GetCarryableObjectiveHoldingAllianceInfo(keep, id, context)
                local artifact = ArtifactKey(hammer and "Volendrung" or name)
                if last and ArtifactKey(last.name) ~= artifact then last = nil end
                local pickup = Intel.pickups[artifact]
                Intel.pickups[artifact] = nil
                -- Cache only identity, never a position. A local objective may
                -- disappear for a scan or return under another keep key.
                local saved = scroll and Intel.scrollHolds[artifact]
                if saved and (now-saved.time > HOLDER_GAP_MS or saved.campaign ~= activeCampaign) then
                    saved = nil
                end
                if pickup and now-pickup.time > HOLDER_GAP_MS then pickup = nil end
                local known = alliance and alliance ~= ALLIANCE_NONE
                if scroll and not known then
                    if pickup and pickup.alliance and pickup.alliance ~= ALLIANCE_NONE then
                        alliance = pickup.alliance
                    elseif saved and (not holder or holder == saved.name) then
                        alliance = saved.alliance
                    end
                end
                if not holder and pickup and pickup.alliance == alliance then
                    holder = pickup.name
                end
                if last and alliance ~= last.alliance then last = nil end
                if saved and saved.alliance ~= alliance then saved = nil end
                if not holder and saved then holder = saved.name end
                if not holder or holder == "" then holder = last and last.holder end
                if last and holder ~= last.holder then last = nil end
                local resumed = saved and saved.name == holder
                if scroll and artifact ~= "" then
                    if holder and (known or pickup or resumed) then
                        Intel.scrollHolds[artifact] = {name=holder,alliance=alliance,campaign=activeCampaign,
                            time=known and now or (pickup and pickup.time or saved.time)}
                    else
                        Intel.scrollHolds[artifact] = nil
                    end
                end
                local entry = last or {keepId = keep, objectiveId = id, context = context}
                if scroll then
                    entry.role = kind == OBJECTIVE_ARTIFACT_DEFENSIVE and "DEF" or "ATK"
                    local origin = GetArtifactScrollObjectiveOriginalOwningAlliance and GetArtifactScrollObjectiveOriginalOwningAlliance(keep,id,context)
                    if origin and origin ~= ALLIANCE_NONE then Intel.origins[key] = origin end
                    entry.origin = Intel.origins[key]
                end
                entry.holder, entry.alliance = holder, alliance
                entry.name = hammer and "Volendrung" or (name or ""):gsub("%^.*$", "")
                entry.hammer = hammer and true or false
                entry.bearing, entry.travel = "", nil
                local place, x, y = GetObjectiveLandmark(entry)
                if ValidMapPoint(x, y) then
                    if playerX then
                        entry.bearing = Bearing(x - playerX, y - playerY)
                        if entry.bearing == "" then entry.bearing = "Here" end
                    end
                    entry.location = place and ("Near " .. Short(place)) or "Landmark unavailable"
                    if EOK_SV.hudTravel and entry.time and now - entry.time <= 5000 then
                        local travel = Bearing(x - entry.x, y - entry.y)
                        if travel ~= "" then
                            entry.travel = "Moving " .. travel
                        end
                    end
                    entry.position, entry.x, entry.y, entry.time = place, x, y, now
                elseif OnCyroMap() and entry.position and entry.time and now - entry.time <= 60000 then
                    entry.location = "Last near " .. Short(entry.position) .. " (" .. math.floor((now-entry.time)/1000) .. "s)"
                else
                    entry.position,entry.time = nil,nil
                    entry.location = "Location unavailable"
                end
                if not last and not resumed and holder and EOK_SV.carrierAlerts then
                    chat(SafeColor(alliance) .. holder .. "|r carries " .. entry.name .. ".")
                end
                current[key] = entry
                if (scroll and EOK_SV.hudScrolls) or (hammer and EOK_SV.hudHammer) then
                    rows[#rows + 1] = entry
                end
            end
        end
    end
    for key, pickup in pairs(Intel.pickups) do
        if now - pickup.time > HOLDER_GAP_MS then Intel.pickups[key] = nil end
    end
    for key, saved in pairs(Intel.scrollHolds) do
        if now - saved.time > HOLDER_GAP_MS then Intel.scrollHolds[key] = nil end
    end
    Intel.carriers = current
    table.sort(rows, function(a,b)
        if a.hammer ~= b.hammer then return not a.hammer end
        return a.name < b.name
    end)
    return rows
end

local function HoldSeconds(value)
    return math.max(5, math.min(60, 5 * math.floor((tonumber(value) or 20) / 5 + 0.5)))
end

-- Keep the site visible through brief flag changes. Refresh the owner and
-- siege readings while held. Never retain old counts, pins or carriers.
local function AttackedKeeps(now)
    local rows = {}
    local previous = Intel.visibleSites or {}
    local hold = HoldSeconds(EOK_SV.hudHoldSeconds) * 1000
    for id, st in pairs(STATE) do
        local active = st.under or next(st.flagThreats)
        local quietAt
        if not active and previous[id] then
            quietAt = previous[id].quietAt or now
            if now - quietAt >= hold then quietAt = nil end
        end
        local kind = (active or quietAt) and GetKeepType(id)
        if kind == KEEPTYPE_KEEP or kind == KEEPTYPE_OUTPOST or kind == KEEPTYPE_TOWN then
            local counts, total = {}, nil
            if st.owner and st.owner ~= ALLIANCE_NONE then
                total = 0
                for a=1,NUM_ALLIANCES do
                    local n
                    if a ~= st.owner and st.rawSiege and st.rawAt == scanNumber then
                        n = st.rawSiege[a]
                    else
                        n = GetNumSieges(id,BG_CONTEXT,a)
                    end
                    if type(n) == "number" and n >= 0 then counts[a] = n end
                    if a ~= st.owner and total then total = counts[a] and total + n end
                end
            end
            local elapsed = math.max(0,math.floor((now-(st.since or st.flagSince or now))/1000))
            rows[#rows+1] = {id=id,kind=kind,name=Short(GetKeepName(id)),alliance=st.owner,quietAt=quietAt,
                count=total or -1,siege=counts,duration=string.format("%02d:%02d",math.floor(elapsed/60),elapsed%60)}
        end
    end
    table.sort(rows,function(a,b)
        if a.quietAt or b.quietAt then
            if not a.quietAt then return true end
            if not b.quietAt then return false end
            return previous[a.id].slot < previous[b.id].slot
        end
        if a.count ~= b.count then return a.count > b.count end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    Intel.visibleSites = {}
    for slot=1,math.min(3,#rows) do
        local k = rows[slot]
        Intel.visibleSites[k.id] = {slot=slot,quietAt=k.quietAt}
    end
    while #rows > 3 and rows[#rows].quietAt do table.remove(rows) end
    return rows
end

local function Label(parent, x, y, width, font, right)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    label:SetWidth(width)
    label:SetFont(font)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    if right then label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT) end
    return label
end

local function Backdrop(parent, r,g,b,a)
    local box = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    box:SetCenterColor(r,g,b,a)
    box:SetEdgeColor(0,0,0,0)
    return box
end

local WIDTH = 468
local function EnsurePanel()
    if Intel.panel then return end
    local root = WINDOW_MANAGER:CreateTopLevelWindow("EyeOnKeepIntel")
    root:SetMouseEnabled(false)
    root:SetHidden(true)
    local fragment = ZO_SimpleSceneFragment:New(root)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    local panel = Backdrop(root, 0.042,0.055,0.074,0.91)
    panel:SetAnchor(TOPLEFT,root,TOPLEFT,0,0)
    panel:SetWidth(WIDTH)
    Label(panel,14,6,280,"ZoFontGamepad27"):SetText("|cE7D8ADEYE ON KEEP|r")
    Intel.zone = Label(panel,296,9,158,"ZoFontGamepad25",true)
    Intel.panel, Intel.root = panel, root
end

-- Percentages describe travel within the usable area. Size the unscaled
-- anchor to the scaled panel so a taller list still fits at the bottom.
local function Position(height)
    local w, h = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    local pad = 36
    local scale = math.min(0.95, (w - 2*pad)/WIDTH, (h - 2*pad)/height)
    local width, scaledHeight = WIDTH*scale, height*scale
    local function offset(span, value)
        return pad + math.max(0,span-2*pad) * math.max(0,math.min(100,value)) / 100
    end
    Intel.panel:SetHeight(height)
    Intel.panel:SetScale(scale)
    Intel.root:SetDimensions(width,scaledHeight)
    Intel.root:ClearAnchors()
    Intel.root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,
        offset(w-width,EOK_SV.hudX or 0),offset(h-scaledHeight,EOK_SV.hudY or 50))
end

-- Lighter HUD colours keep faction text legible against a dark background.
local HUD_COLORS = {
    [ALLIANCE_ALDMERI_DOMINION] = "|cFFDB57",
    [ALLIANCE_EBONHEART_PACT] = "|cFF7575",
    [ALLIANCE_DAGGERFALL_COVENANT] = "|c75B9FF",
}
local AD,DC,EP = ALLIANCE_ALDMERI_DOMINION,ALLIANCE_DAGGERFALL_COVENANT,ALLIANCE_EBONHEART_PACT
local battleOrder = {AD,DC,EP}
local art = "EsoUI/Art/MapPins/AvA_"
local factionArt = {[AD]="Aldmeri",[DC]="Daggerfall",[EP]="Ebonheart"}
local scrollArt = {
    DEF = {[AD]="mnem",[DC]="almaruma",[EP]="chim"},
    ATK = {[AD]="altadoon",[DC]="nimohk",[EP]="ghartok"},
}

-- Trial radius in full Cyrodiil map units. Indices live for one snapshot only.
local BATTLE_RADIUS = 0.02
local function Snapshot()
    local near,field = {},{}
    local num = GetNumKillLocations()
    if not num or num == 0 then return near,field end
    Sites()
    if not sitesReady then return near,field end
    for i=1,num do
        local pin,x,y = GetKillLocationPinInfo(i)
        if pin and pin ~= MAP_PIN_TYPE_INVALID and ValidMapPoint(x,y) then
            local s,d,second = Nearest(x,y)
            local b = {pin=pin,d=d,counts={},name=Short(s.name),x=x,y=y}
            local valid = false
            for _,a in ipairs(battleOrder) do
                local n = GetNumKillLocationAllianceKills(i,a)
                if type(n) == "number" and n >= 0 then b.counts[a],valid = n,true end
            end
            if valid then
                if d <= BATTLE_RADIUS^2 and (not second or second-d > 0.000001) then
                    local old = near[s.id]
                    if not old or d < old.d then
                        b.more = old ~= nil
                        near[s.id] = b
                    else
                        old.more = true
                    end
                elseif d > BATTLE_RADIUS^2 then
                    b.name = Bearing(x-s.x,y-s.y) .. " of " .. b.name
                    field[#field+1] = b
                end
            end
        end
    end
    table.sort(field,function(a,b) return a.x < b.x or (a.x == b.x and a.y < b.y) end)
    return near,field
end

local function Battles(now)
    if not OnCyroMap() or not GetNumKillLocations or not GetKillLocationPinInfo or not GetNumKillLocationAllianceKills then
        Intel.snapshot = nil
        return {},{}
    end
    local snap = Intel.snapshot
    if not snap or snap.index ~= sites or (sites and not sitesReady and now >= retryAt) or now >= snap.nextRead then
        local near,field = Snapshot()
        snap = {index=sites,near=near,field=field,nextRead=now+6000}
        Intel.snapshot = snap
    end
    return snap.near,snap.field
end

-- Resolve inventory art once per activation. No inventory changes or dependencies.
local function SiegeIcons()
    if Intel.icons then return Intel.icons end
    local icons = {}
    Intel.icons = icons
    if GetBagSize and GetItemType and GetItemInfo then
        for slot=0,GetBagSize(BAG_BACKPACK)-1 do
            local item,kind = GetItemType(BAG_BACKPACK,slot)
            if item == ITEMTYPE_SIEGE and kind then
                if kind == SPECIALIZED_ITEMTYPE_SIEGE_OIL then icons.def = GetItemInfo(BAG_BACKPACK,slot)
                elseif kind == SPECIALIZED_ITEMTYPE_SIEGE_BALLISTA or kind == SPECIALIZED_ITEMTYPE_SIEGE_TREBUCHET then
                    icons.atk = GetItemInfo(BAG_BACKPACK,slot)
                end
                if icons.def and icons.atk then break end
            end
        end
    end
    return icons
end

local function Paint(a,value)
    if value == nil or value == "" then return "" end
    return (HUD_COLORS[a] or "|cFFFFFF") .. value .. "|r"
end

-- Pooled cards use the same cells for every row type.
local function Row(index,y)
    local r = Intel.rows[index]
    if not r then
        local box = Backdrop(Intel.panel,0.08,0.10,0.14,0.95)
        r = {box=box,labels={},icons={}}
        Intel.rows[index] = r
    end
    r.box:ClearAnchors()
    r.box:SetAnchor(TOPLEFT,Intel.panel,TOPLEFT,14,y)
    r.box:SetHidden(false)
    if r.divider then r.divider:SetHidden(true) end
    for _,v in pairs(r.labels) do v:SetHidden(true) end
    for _,v in pairs(r.icons) do v:SetHidden(true) end
    return r
end

local function Cell(r,key,x,y,w,text,right,size)
    local font = "ZoFontGamepad"..(size or 27)
    local v = r.labels[key]
    if not v then
        v = Label(r.box,x,y,w,font,right)
        r.labels[key] = v
    end
    v:ClearAnchors()
    v:SetAnchor(TOPLEFT,r.box,TOPLEFT,x,y)
    v:SetWidth(w)
    v:SetFont(font)
    v:SetHorizontalAlignment(right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
    v:SetText(text)
    v:SetHidden(false)
    return v
end

local function Icon(r,key,x,y,size,path)
    local v = r.icons[key]
    if not v then
        v = WINDOW_MANAGER:CreateControl(nil,r.box,CT_TEXTURE)
        r.icons[key] = v
    end
    v:ClearAnchors()
    v:SetAnchor(TOPLEFT,r.box,TOPLEFT,x,y)
    v:SetDimensions(size,size)
    v:SetTexture(path)
    v:SetHidden(false)
end

local function DrawSite(r,k)
    local a,sv = k.alliance,EOK_SV
    local variant = factionArt[a] or "neutral"
    local texture = "largeKeep_"..variant
    if k.kind == KEEPTYPE_OUTPOST then texture = "outpost_"..variant:lower()
    elseif k.kind == KEEPTYPE_TOWN then texture = "town_"..(factionArt[a] or "Neutral") end
    Icon(r,1,1,0,36,art..texture..".dds")
    Cell(r,"main",38,1,122,k.name ~= "" and Paint(a,k.name) or "#"..k.id)
    Cell(r,"metric",355,1,80,k.quietAt and "|cB6BFCARecent|r" or k.duration,true,k.quietAt and 25 or 27)
    if not HUD_COLORS[a] then
        Cell(r,"def",164,2,180,"Disputed",false,25)
    else
        local icons = (sv.hudDefSiege or sv.hudAtkSiege) and SiegeIcons()
        if sv.hudDefSiege and sv.hudAtkSiege then
            if not r.divider then
                r.divider = Backdrop(r.box,0.85,0.88,0.95,0.5)
                r.divider:SetDimensions(1,24)
                r.divider:SetAnchor(TOPLEFT,r.box,TOPLEFT,233,6)
            end
            r.divider:SetHidden(false)
        end
        if sv.hudDefSiege then
            if icons.def then Icon(r,2,164,3,30,icons.def)
            else Cell(r,"oil",161,2,38,"DEF",false,25) end
            Cell(r,"def",icons.def and 195 or 201,1,30,Paint(a,k.siege[a]),false)
        end
        if sv.hudAtkSiege then
            if icons.atk then Icon(r,3,248,3,30,icons.atk)
            else Cell(r,"weapon",245,2,38,"ATK",false,25) end
            local i = 0
            for other=1,NUM_ALLIANCES do
                if other ~= a then
                    Cell(r,"atk"..i,(icons.atk and 280 or 285)+i*38,1,31,Paint(other,k.siege[other]),false)
                    i = i+1
                end
            end
        end
    end
    return 36
end

local function DrawBattle(r,b,attached)
    local texture = b.pin and ZO_MapPin and ZO_MapPin.GetStaticPinTexture and ZO_MapPin.GetStaticPinTexture(b.pin)
    Icon(r,1,attached and 35 or 2,0,33,texture or art.."3Way.dds")
    Cell(r,"main",attached and 71 or 38,1,157,(attached and "" or b.name)..(b.more and " +" or ""),false,25)
    Cell(r,"kills",198,1,51,"|cD0D8E2Kills|r",false,25)
    for i,a in ipairs(battleOrder) do
        local n = b.counts[a]
        Cell(r,"battle"..i,250+(i-1)*63,0,58,Paint(a,n and n>999 and "999+" or n),true)
    end
    return 33
end

local function DrawCarrier(r,c)
    local start,top = 38,1
    local bearing = c.bearing and c.bearing ~= ""
    local finish = bearing and 334 or 434
    local scale = GetUIGlobalScale()
    if c.hammer then
        Icon(r,1,1,0,36,art.."daedricArtifact_volendrung_"..(factionArt[c.alliance] or "neutral"):lower()..".dds")
    else
        local symbol = scrollArt[c.role][c.origin]
        if symbol then Icon(r,1,1,0,36,art.."artifact_"..symbol..".dds") end
        -- Align the original and holding alliances vertically, even when they match.
        local origin = factionArt[c.origin] and FACTION[c.origin].tag or "?"
        local runner = factionArt[c.alliance] and FACTION[c.alliance].tag or "?"
        Cell(r,"origin",38,2,36,Paint(c.origin,origin),false,25)
        Cell(r,"role",76,2,43,Paint(c.origin,c.role),false,25)
        local title = CleanName(c.name) or "Elder Scroll"
        local titleWidth = finish-122
        local heading = Cell(r,"scroll",122,1,titleWidth,Paint(c.origin,title))
        -- Keep the same title when the compass temporarily disappears.
        if heading:GetStringWidth(title)/scale > 334-122-4 then
            local short = title:gsub("^Elder Scroll of ",""):gsub("^Scroll of ","")
            heading:SetText(Paint(c.origin,short))
        end
        Cell(r,"runner",38,34,36,Paint(c.alliance,runner),false,25)
        start,top,finish = 76,33,434
    end
    if bearing then
        Icon(r,2,338,3,30,"EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_mapAndCompass.dds")
        Cell(r,"metric",368,1,66,c.bearing,true)
    end
    local finish = bearing and 334 or 434
    local name = c.holder or "Carrier unknown"
    local label = Cell(r,"detail",start,top,finish-start,Paint(c.alliance,name))
    local location = c.location or ""
    local width = math.ceil(label:GetStringWidth(name)/scale)+8
    local locWidth = math.ceil(label:GetStringWidth(location)/scale)+8
    local height = top+35
    if location ~= "" then
        if width+locWidth <= finish-start then
            label:SetWidth(width)
            Cell(r,"location",start+width,top,finish-start-width,location,true)
        else
            Cell(r,"location",6,top+33,428,location,true)
            height = height+32
        end
    end
    if c.travel then
        Cell(r,"travel",6,height-2,428,c.travel,true,25)
        height = height+30
    end
    return height
end

function Intel.Update()
    local sv,now = EOK_SV,nowMs()
    local preview = Intel.previewUntil and now < Intel.previewUntil
    local live = InCyrodiil() and not trackingSuspended
    if not live or not sv.hudEnabled or not sv.hudKeeps or Intel.siteCampaign ~= activeCampaign then
        Intel.visibleSites = nil
        Intel.siteCampaign = activeCampaign
    end
    local carriers,keeps,near,field = {},{},{},{}
    if live and (sv.carrierAlerts or (sv.hudEnabled and (sv.hudScrolls or sv.hudHammer))) then
        carriers = ReadCarriers(now)
    else
        Intel.carriers,Intel.pickups,Intel.scrollHolds = {},{},{}
    end
    if preview then
        keeps = {
            {id=1,kind=KEEPTYPE_KEEP,name="Blue Rd",alliance=EP,siege={[EP]=4,[AD]=12,[DC]=3},duration="01:17"},
            {id=2,kind=KEEPTYPE_OUTPOST,name="Nikel",alliance=DC,siege={[DC]=8,[AD]=3,[EP]=0},duration="00:46"},
            {id=3,kind=KEEPTYPE_TOWN,name="Bruma",alliance=AD,siege={[AD]=2,[EP]=9,[DC]=4},duration="02:12"},
        }
        near[1] = {name="Blue Rd",counts={[AD]=24,[DC]=16,[EP]=38}}
        near[4] = {name="Sejanus",counts={[AD]=1,[DC]=0,[EP]=5}}
        field[1] = {name="NW of Brindle",counts={[AD]=12,[DC]=7,[EP]=26}}
        carriers = {
            {name="Elder Scroll of Alma Ruma",role="DEF",origin=DC,alliance=AD,holder="@Runner",location="Near Ash",bearing="Here"},
            {hammer=true,alliance=EP,holder="@Sample",location="Near Nikel",bearing="NW",travel=sv.hudTravel and "Moving W" or nil},
        }
    elseif live and sv.hudEnabled then
        if sv.hudKeeps then keeps = AttackedKeeps(now) end
        if sv.hudBattleIntel then near,field = Battles(now) else Intel.snapshot = nil end
    else
        Intel.snapshot = nil
    end

    local index,y,used = 0,42,{}
    local function draw(fn,value,attached)
        EnsurePanel()
        index = index+1
        if attached then y = y-2 end
        local row = Row(index,y)
        local height = fn(row,value,attached)
        row.box:SetDimensions(WIDTH-28,height)
        y = y+height+4
    end
    if preview or (sv.hudEnabled and live) then
        for i,k in ipairs(keeps) do
            used[k.id] = true
            if i <= 3 then
                draw(DrawSite,k)
                if near[k.id] then draw(DrawBattle,near[k.id],true) end
            end
        end
        for _,c in ipairs(carriers) do draw(DrawCarrier,c) end
        local extra = {}
        for id,b in pairs(near) do
            if not used[id] then extra[#extra+1] = b end
        end
        table.sort(extra,function(a,b) return a.name < b.name end)
        local limit = #field > 0 and 2 or 3
        local shown = math.min(#extra,limit)
        for i=1,shown do draw(DrawBattle,extra[i]) end
        for i=1,math.min(#field,3-shown) do draw(DrawBattle,field[i]) end
        local more = math.max(0,#keeps-3)+math.max(0,#extra+#field-3)
        if index > 0 then
            Intel.zone:SetText(preview and "|cFFDB57PREVIEW|r" or (more>0 and "+"..more.." more" or "|cB6BFCACyrodiil|r"))
            Position(y+8)
        end
    end
    for i=index+1,#Intel.rows do Intel.rows[i].box:SetHidden(true) end
    if Intel.panel then Intel.panel:SetHidden(index==0) end
end

function Intel.Settings(panel, lib)
    panel:AddSetting({type=lib.ST_SECTION, label="Cyrodiil HUD"})
    local function toggle(key,label,tip)
        panel:AddSetting({type=lib.ST_CHECKBOX, label=label, tooltip=tip, default=DEFAULTS[key],
            getFunction=function() return EOK_SV[key] end,
            setFunction=function(value)
                EOK_SV[key] = value
                if EnsureContext() then Intel.Update() else Intel.Reset() end
            end})
    end
    toggle("hudEnabled","Show Cyrodiil HUD","Show active objectives at your chosen position. Hidden when quiet. Chat alerts are independent.")
    local function slider(key,label,tip)
        panel:AddSetting({type=lib.ST_SLIDER,label=label,tooltip=tip,
            min=0,max=100,step=1,unit="%",format="%.0f",default=DEFAULTS[key],
            getFunction=function() return EOK_SV[key] or DEFAULTS[key] end,
            setFunction=function(value)
                EOK_SV[key] = math.max(0,math.min(100,math.floor(value+0.5)))
                if Intel.panel then Position(Intel.panel:GetHeight()) end
            end})
    end
    slider("hudX","Horizontal Position","0% left, 50% centre, 100% right. Return to gameplay to see the change.")
    slider("hudY","Vertical Position","0% top, 50% middle, 100% bottom. The panel stays inside the screen as it grows.")
    panel:AddSetting({type=lib.ST_BUTTON,label="Preview HUD Position",buttonText="Preview",
        tooltip="Return to gameplay within 30 seconds to see sample site, battle and carrier cards, even outside Cyrodiil. The live display resumes automatically.",
        clickHandler=function()
            local deadline = nowMs()+30000
            Intel.previewUntil = deadline
            Intel.Update()
            zo_callLater(function()
                if Intel.previewUntil ~= deadline then return end
                Intel.previewUntil = nil
                if EnsureContext() then Intel.Update() else Intel.Reset() end
            end,30000)
        end})
    panel:AddSetting({type=lib.ST_BUTTON,label="Reset HUD Position",buttonText="Reset",
        tooltip="Restore the left middle position for this profile.",
        clickHandler=function()
            EOK_SV.hudX, EOK_SV.hudY = DEFAULTS.hudX, DEFAULTS.hudY
            if Intel.panel then Position(Intel.panel:GetHeight()) end
            if panel.selected and panel.UpdateControls then panel:UpdateControls() end
        end})
    toggle("hudKeeps","Keeps, Outposts and Towns","Show up to three attacked sites ranked by hostile siege. The timer starts at first observation.")
    panel:AddSetting({type=lib.ST_SLIDER,label="Siege Card Hold",default=DEFAULTS.hudHoldSeconds,
        tooltip="Keep a site visible after its attack flag clears. Active attacks take priority. Siege counts and ownership still update.",
        min=5,max=60,step=5,unit="s",format="%.0f",
        getFunction=function() return HoldSeconds(EOK_SV.hudHoldSeconds) end,
        setFunction=function(value) EOK_SV.hudHoldSeconds = HoldSeconds(value) end})
    toggle("hudDefSiege","Defensive Siege","Oil or DEF shows the owner's siege in its colour. Gold AD, red EP, blue DC.")
    toggle("hudAtkSiege","Attacking Siege","Ballista, trebuchet or ATK shows separate siege numbers for the other two alliances. A blank reading is unavailable.")
    toggle("hudBattleIntel","Battle Intelligence","Crossed swords show kills credited at one map marker. Gold AD, blue DC, red EP. A named row is a separate fight near that landmark. + means more markers nearby. Kills do not show player numbers or who won.")
    toggle("hudScrolls","Elder Scroll Carriers","Top line shows the scroll's original alliance, type and name. The line below shows the carrier's alliance and name. The compass points from you to the scroll.")
    toggle("hudHammer","Volendrung Wielder","Show the wielder and the compass bearing from you to the visible hammer. Here means the pin is very close.")
    toggle("hudTravel","Show Carrier Travel","Add Moving and a compass direction below the location when a carrier moves. The upper bearing always points from you to the objective.")
    toggle("carrierAlerts","Announce Carriers in Chat","Report observed holders with the usual [EoK] tag for VCAP+. Independent of HUD visibility. Respects /eyemute.")
end


local function Scan()
    if not EnsureContext() then return end
    AnnounceHammerReveal()
    scanNumber = scanNumber + 1
    for _, id in ipairs(OBJECTIVES) do
        local kind = GetKeepType(id)
        if kind == KEEPTYPE_KEEP or scanNumber % 5 == 0
            or (EOK_SV.hudEnabled and EOK_SV.hudKeeps and (kind == KEEPTYPE_TOWN or kind == KEEPTYPE_OUTPOST)) then
            HandleUpdate(id)
        end
    end
    UpdateTacticalAdvice()
    Intel.Update()
end
local function ActivateTracking()
    Intel.Reset()
    trackingSuspended = false
    EM:UnregisterForUpdate(ADDON_NAME .. "_Scan")
    STATE, activeCampaign = {}, nil
    if not InCyrodiil() then
        ResetHammerTracking()
        lastTacticalAdvice, tacticalPopulation = nil, nil
        return
    end
    ResetTracking()
    EM:RegisterForUpdate(ADDON_NAME .. "_Scan", 2000, Scan)
end
local function DeactivateTracking()
    Intel.Reset()
    trackingSuspended = true
    ResetHammerTracking()
    lastTacticalAdvice, tacticalPopulation = nil, nil
    EM:UnregisterForUpdate(ADDON_NAME .. "_Scan")
    STATE, activeCampaign = {}, nil
end


--------------------------------------------------------------
-- Settings Menu
--------------------------------------------------------------
local function BuildSettingsMenu()
    local LHA = LibHarvensAddonSettings
    if not LHA then
        chat("Settings unavailable, LibHarvensAddonSettings is missing.", true)
        return
    end
    if not EOK_SV.alertMatrix then
        EOK_SV.alertMatrix = {
            keep = { true, true, true },
            outpost = { true, true, true },
            town = { true, true, true },
            resource = { true, true, true },
        }
    end
    local panel = LHA:AddAddon(ADDON_NAME, { allowDefaults = true, allowRefresh = true })
    if not panel then return end

    local factions = { "Aldmeri Dominion", "Ebonheart Pact", "Daggerfall Covenant" }
    local types = { "keep", "outpost", "town", "resource" }

    for _, typ in ipairs(types) do
        local typeKey = typ
        panel:AddSetting({ type = LHA.ST_SECTION, label = string.upper(typeKey) .. " Alerts (by home territory)" })
        for i = 1, 3 do
            local allianceIndex = i
            panel:AddSetting({
                type = LHA.ST_CHECKBOX,
                label = factions[allianceIndex],
                tooltip = "Alert when " .. typeKey .. " in " .. factions[allianceIndex] .. " home territory is attacked",
                getFunction = function() return EOK_SV.alertMatrix[typeKey][allianceIndex] ~= false end,
                setFunction = function(v)
                    if not EOK_SV.alertMatrix[typeKey] then EOK_SV.alertMatrix[typeKey] = {} end
                    EOK_SV.alertMatrix[typeKey][allianceIndex] = v
                end,
            })
        end
    end

    Intel.Settings(panel,LHA)
    EyeOnKeep_Framework:AddProfileControls(panel)
    EyeOnKeep_Framework:AddFooter(panel)
end


--------------------------------------------------------------
-- Slash Commands
--------------------------------------------------------------

SLASH_COMMANDS["/eyemute"] = function()
    muted = not muted
    chat("Alerts " .. (muted and "|cFF4444muted|r" or "|c00FF00resumed|r") .. ".", true)
    if not muted then lastTacticalAdvice = nil end
end

SLASH_COMMANDS["/eoktactical"] = function()
    tacticalEnabled = not tacticalEnabled
    lastTacticalAdvice = nil
    local status = tacticalEnabled and "on" or "off"
    local paused = tacticalEnabled and (not InCyrodiil() or not TacticalEligible())
    chat("Tactical mode " .. status .. (paused and ". Advice requires Cyrodiil and solo play or crown." or "."), true)
    if TacticalEligible() and EnsureContext() then Scan() end
end

--------------------------------------------------------------
-- Init
--------------------------------------------------------------

--------------------------------------------------------------
-- Init function
--------------------------------------------------------------
local function EyeOnKeep_Init()
    if _inited then return end
    _inited = true

    -- 🔧 Create SavedVars FIRST
    EOK_SV = EyeOnKeep_Framework:NewAccountWide("EyeOnKeep_SV", EOK_SV_VERSION, nil, DEFAULTS)

    -- 🔧 Restore saved message style (fallback = immersive)
    STYLE = EOK_SV.messageStyle or "immersive"

    -- 🔧 Style command (persistent)
    SLASH_COMMANDS["/eokstyle"] = function(arg)
        arg = (arg or ""):lower()
        if arg == "compact" or arg == "quick" or arg == "immersive" then
            STYLE = arg
            EOK_SV.messageStyle = STYLE
            chat("Message style: |cFFFF00" .. arg:upper() .. "|r", true)
        else
            chat("Current: |cFFFF00" .. STYLE:upper() ..
                 "|r  |cFFFFFF/eokstyle immersive | compact | quick|r", true)
        end
    end


    --------------------------------------------------------------
    -- Register Core Events
    --------------------------------------------------------------
    if EVENT_KILL_LOCATIONS_UPDATED then
        EM:RegisterForEvent(ADDON_NAME.."_Battles",EVENT_KILL_LOCATIONS_UPDATED,function()
            Intel.snapshot = nil
        end)
    end
    EM:RegisterForEvent(ADDON_NAME.."_Pickup", EVENT_ARTIFACT_CONTROL_STATE, Intel.OnArtifact)
    EM:RegisterForEvent(ADDON_NAME.."_ScrollHolder", EVENT_ARTIFACT_SCROLL_STATE_CHANGED, Intel.OnObjective)
    EM:RegisterForEvent(ADDON_NAME.."_HammerHolder", EVENT_DAEDRIC_ARTIFACT_OBJECTIVE_STATE_CHANGED, Intel.OnHammer)
    EM:RegisterForEvent(ADDON_NAME.."_HammerSpawn", EVENT_DAEDRIC_ARTIFACT_OBJECTIVE_SPAWNED_BUT_NOT_REVEALED, OnHammerSpawned)
    EM:RegisterForEvent(ADDON_NAME.."_HammerState", EVENT_DAEDRIC_ARTIFACT_OBJECTIVE_STATE_CHANGED, OnHammerStateChanged)
    EM:RegisterForEvent(ADDON_NAME.."_Coronation", EVENT_CORONATE_EMPEROR_NOTIFICATION, OnCoronation)
    EM:RegisterForEvent(ADDON_NAME.."_Attack", EVENT_KEEP_UNDER_ATTACK_CHANGED, OnKeepUnderAttackChanged)
    EM:RegisterForEvent(ADDON_NAME.."_Owner", EVENT_KEEP_ALLIANCE_OWNER_CHANGED, OnKeepOwnerChanged)
    EM:RegisterForEvent(ADDON_NAME.."_Objective", EVENT_OBJECTIVE_CONTROL_STATE, OnObjectiveControlState)
    EM:RegisterForEvent(ADDON_NAME.."_Resource", EVENT_KEEP_RESOURCE_UPDATE, OnKeepResourceUpdate)
    EM:RegisterForEvent(ADDON_NAME.."_TacticalPopulation", EVENT_CAMPAIGN_SELECTION_DATA_CHANGED, OnTacticalPopulationReady)

    
    --------------------------------------------------------------
    -- Zone-scoped event tracking and two-second siege scan
    --------------------------------------------------------------
    EM:RegisterForEvent(ADDON_NAME.."_Activated", EVENT_PLAYER_ACTIVATED, ActivateTracking)
    EM:RegisterForEvent(ADDON_NAME.."_Deactivated", EVENT_PLAYER_DEACTIVATED, DeactivateTracking)
    EM:RegisterForEvent(ADDON_NAME.."_Campaign", EVENT_CURRENT_CAMPAIGN_CHANGED, ActivateTracking)
    EM:RegisterForEvent(ADDON_NAME.."_KeepsReady", EVENT_KEEPS_INITIALIZED, function()
        -- Refreshing the keep list alone does not end a scroll hold.
        if not trackingSuspended and InCyrodiil() and activeCampaign and activeCampaign == GetCurrentCampaignId() then
            Intel.snapshot = nil
            ResetTracking()
        else
            ActivateTracking()
        end
    end)
    EM:RegisterForEvent(ADDON_NAME.."_KeepReady", EVENT_KEEP_INITIALIZED, function()
        if InCyrodiil() then BuildObjectiveIndex() end
    end)
    ActivateTracking()

    --------------------------------------------------------------
    -- Settings Menu
    --------------------------------------------------------------
    BuildSettingsMenu()

    --------------------------------------------------------------
    -- Startup Message
    --------------------------------------------------------------
    local myAlliance = GetUnitAlliance("player") or ALLIANCE_NONE
    local f = FACTION[myAlliance] or FACTION[ALLIANCE_NONE]
    local campaign = "Unknown Campaign"
    if GetCurrentCampaignId and GetCampaignName then
        local id = GetCurrentCampaignId()
        if id and id > 0 then campaign = GetCampaignName(id) or campaign end
    end
    chat(string.format("%sEyeOnKeep|r ready, watching %s%s|r for the %s%s|r.",
        FACTION[1].color, INFO_COLOR, campaign, f.color, f.name))
end

--------------------------------------------------------------
-- On Load
--------------------------------------------------------------
local function OnAddonLoaded(_, addon)
    if addon ~= ADDON_NAME then return end
    EM:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    EyeOnKeep_Init()
end
EM:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)

