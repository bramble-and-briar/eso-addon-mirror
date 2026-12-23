local ME = AllinOne
local QoL = ME.QualityOfLife
local Shared = QoL.share

--------------------------------------------------
-- Config
--------------------------------------------------
Shared.FISHING_FEATURE = "Fishing"

local HOLE_NAMES = {
    foul = {
        "Foul Fishing Hole",
        "Foul Abyssal Fishing Hole",
        "Oily Fishing Hole",
        "Fischgrund (Brackwasser)^m",
        "abgründiger Fischgrund (Brackwasser)^m",
        "Fischgrund (Ölwasser)^m",
        "lugar de pesca de agua sucia^m",
        "lugar de pesca abisal de agua sucia^m",
        "lugar de pesca aceitoso^m",
        "trou de pêche sale^m",
        "trou de pêche sale abyssal",
        "trou de pêche huileux^m",
        "汚水の釣り穴",
        "深淵の汚水の釣り穴",
        "油の釣り穴",
        "Место для рыбалки в сточной воде",
        "Место для рыбалки в сточной воде (бездонное море)",
        "Место для рыбалки (маслянистая вода)",
        "脏水钓鱼点",
        "污秽深渊钓鱼点",
        "油污钓鱼点",
    },
    river = {
        "River Fishing Hole",
        "Fischgrund (Flusswasser)^m",
        "lugar de pesca de río^m",
        "trou de pêche de rivière^m",
        "川の釣り穴",
        "Место для рыбалки на реке",
        "河流钓鱼点",
    },
    lake = {
        "Lake Fishing Hole",
        "Fischgrund (Seewasser)^m",
        "lugar de pesca de lago^m",
        "trou de pêche lacustre^m",
        "湖の釣り穴",
        "Место для рыбалки на озере",
        "湖泊钓鱼点",
    },
    saltwater = {
        "Saltwater Fishing Hole",
        "Mystic Fishing Hole",
        "Fischgrund (Salzwasser)^m",
        "Fischgrund (Mythenwasser)^m",
        "lugar de pesca de agua salada^m",
        "lugar de pesca místico^m",
        "trou de pêche d'eau de mer^m",
        "trou de pêche mystique^m",
        "塩水の釣り穴",
        "秘術の釣り穴",
        "Место для рыбалки на море",
        "Место для рыбалки (мистическая вода)",
        "咸水钓鱼点",
        "神秘商人钓鱼点",
    },
}

local BAIT_KEYWORDS = {
    crawlers    = { "crawler" },
    fishRoe     = { "roe" },
    insectParts = { "insect" },
    shad        = { "shad" },
    guts        = { "gut" },
    minnow      = { "minnow" },
    worms       = { "worm" },
    chub        = { "chub" },
}

local BAIT_BY_INDEX = {
    [2] = "guts",
    [3] = "crawlers",
    [4] = "insectParts",
    [5] = "worms",
    [6] = "shad",
    [7] = "chub",
    [8] = "minnow",
    [9] = "fishRoe",
}

local BAIT_WATER = {
    crawlers    = "foul",
    fishRoe     = "foul",
    insectParts = "river",
    shad        = "river",
    guts        = "lake",
    minnow      = "lake",
    worms       = "saltwater",
    chub        = "saltwater",
}

local BEST_BAIT = {
    foul      = { "fishRoe", "crawlers" },
    river     = { "shad", "insectParts" },
    lake      = { "minnow", "guts" },
    saltwater = { "chub", "worms" },
}

local WATER_NAMES = {
    foul      = "Foul",
    river     = "River",
    lake      = "Lake",
    saltwater = "Saltwater",
}

local lastAction = nil
local normalized = nil

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Normalize(text)
    if type(text) ~= "string" or text == "" then return nil end
    return string.lower(zo_strformat("<<z:1>>", text))
end

local function Normalized()
    if normalized then return normalized end
    normalized = {}
    for water, list in pairs(HOLE_NAMES) do
        local names = {}
        for i = 1, #list do
            local name = Normalize(list[i])
            if name then names[#names + 1] = name end
        end
        normalized[water] = names
    end
    return normalized
end

local function WaterFor(holeName)
    local name = Normalize(holeName)
    if not name then return nil end
    for water, names in pairs(Normalized()) do
        for i = 1, #names do
            if string.find(name, names[i], 1, true) then return water end
        end
    end
    return nil
end

local function BaitKey(lureIndex)
    if not lureIndex or lureIndex <= 0 then return nil end
    local _, icon = GetFishingLureInfo(lureIndex)
    if type(icon) == "string" then
        local lower = string.lower(icon)
        for key, words in pairs(BAIT_KEYWORDS) do
            for i = 1, #words do
                if string.find(lower, words[i], 1, true) then return key end
            end
        end
    end
    return BAIT_BY_INDEX[lureIndex]
end

--------------------------------------------------
-- Auto Bait
--------------------------------------------------
local function PickBait(water)
    local best = BEST_BAIT[water]
    if not best then return end
    local current = GetFishingLure()
    if current and current > 0 then
        local _, _, stack = GetFishingLureInfo(current)
        if (stack or 0) > 0 and BAIT_WATER[BaitKey(current)] == water then return end
    end
    for _, wanted in ipairs(best) do
        for lureIndex = 1, GetNumFishingLures() do
            local name, icon, stack = GetFishingLureInfo(lureIndex)
            if (stack or 0) > 0 and BaitKey(lureIndex) == wanted then
                SetFishingLure(lureIndex)
                if Shared.SV().qolFishChat then
                    ME:Chat(ME:ChatPrefix(Shared.FISHING_FEATURE) .. "Using " .. ME:Icon(icon)
                        .. zo_strformat("<<1>>", name) .. " for " .. zo_strlower(WATER_NAMES[water]) .. " holes.")
                end
                return
            end
        end
    end
end

local function OnInteractShown()
    if not Shared.SV().qolFishBait then return end
    local action, holeName, _, _, info = GetGameCameraInteractableActionInfo()
    if action == lastAction then return end
    lastAction = action
    if info ~= ADDITIONAL_INTERACT_INFO_FISHING_NODE then return end
    local water = WaterFor(holeName)
    if water then PickBait(water) end
end

function Shared.HookFishing()
    if Shared.hooked.fishing or not (RETICLE and RETICLE.interact) then return end
    ZO_PreHookHandler(RETICLE.interact, "OnEffectivelyShown", OnInteractShown)
    ZO_PreHookHandler(RETICLE.interact, "OnEffectivelyHidden", function() lastAction = nil end)
    Shared.hooked.fishing = true
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function QoL:FishingOptions()
    local defaults = self.defaults

    return {
        {
            type    = "toggle",
            name    = "Auto Bait",
            preset  = "YES_NO",
            default = defaults.qolFishBait,
            tooltip = "When you look at a fishing hole, switches to the best bait you have for it:\n" .. ME:Bullets({
                        "Foul: Fish Roe, then Crawlers",
                        "River: Shad, then Insect Parts",
                        "Lake: Minnow, then Guts",
                        "Saltwater: Chub, then Worms",
                    })
                    .. "\n\nIf your bait already works there, it leaves it alone.\n\n" .. ME:DefaultTip("No"),
            getFunc = function() return Shared.SV().qolFishBait end,
            setFunc = function(val)
                Shared.SV().qolFishBait = val
                QoL:Refresh()
            end,
        },
        {
            type     = "toggle",
            name     = "Show in Chat",
            preset   = "YES_NO",
            default  = defaults.qolFishChat,
            tooltip  = "Says in chat which bait it switched to.\n\n" .. ME:DefaultTip("Yes"),
            disabled = function() return not Shared.SV().qolFishBait end,
            getFunc  = function() return Shared.SV().qolFishChat end,
            setFunc  = function(val) Shared.SV().qolFishChat = val end,
        },
    }
end
