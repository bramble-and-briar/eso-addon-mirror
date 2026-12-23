local ME = AllinOne
local QoL = {}
ME.QualityOfLife = QoL
QoL.featureName = "Quality of Life"
QoL.share = {}
local Shared = QoL.share

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON   = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_utility.dds"
local EVENT_NAME     = ME.name .. "_QualityOfLife"
Shared.CLAIM_NAME     = EVENT_NAME .. "_Claim"
Shared.CLAIM_SOON     = EVENT_NAME .. "_ClaimSoon"
Shared.RIDING_NAME    = EVENT_NAME .. "_Riding"
Shared.CLAIM_WAIT_MS  = 5000
Shared.REWARD_WAIT_MS = 30000
Shared.CLAIM_DELAY_MS = 250
Shared.CLAIM_CHECK_MS = 1500
Shared.RIDING_MAX_MS  = 3600000
Shared.ERROR_KEEP     = 20
Shared.ERROR_FEATURE  = "Lua Errors"
Shared.ERROR_KEYBIND  = "Show Error"
Shared.BLOCKED_TEXT   = "Dismount to interact."
Shared.RIDING_FEATURE = "Riding"
Shared.CLAIM_FEATURE  = "Auto Claim"
Shared.RIDING_ICON    = "EsoUI/Art/Mounts/ridingSkill_ready.dds"
Shared.VETERAN_ICON   = "EsoUI/Art/Campaign/Gamepad/gp_campaign_menuIcon_veterancy.dds"
Shared.GOLDEN_ICON    = "EsoUI/Art/LFG/Gamepad/LFG_menuIcon_PromotionalEvents.dds"

QoL.charDefaults = {
    qolUseCharacter = false,
}

Shared.hooked      = {}
Shared.active      = false
Shared.claimWatch  = false
Shared.ridingWatch = false
Shared.ridingShown = false
Shared.printing    = false
Shared.showing     = false
Shared.claimWait   = {}
Shared.vetBlocked  = nil
Shared.seenErrors  = {}
Shared.errorList   = {}
Shared.errorOrder  = {}
Shared.nextError   = 0

--------------------------------------------------
-- Helpers
--------------------------------------------------
local GROUP_PREFIXES = {
    { "qolSkip",          "confirmations" },
    { "qolInstantConfirm", "confirmations" },
    { "qolStayMounted",   "mounts" },
    { "qolMount",         "mounts" },
    { "qolRidingReminder", "mounts" },
    { "qolFish",          "fishing" },
    { "qolClaim",         "claims" },
    { "qolLuaErrors",     "luaErrors" },
    { "questTracker",     "questTracker" },
    { "arc",              "readyCheck" },
    { "dnl",              "doNotLearn" },
    { "mi",               "missingItems" },
    { "ck",               "knowledge" },
}

local function GroupFor(key)
    for i = 1, #GROUP_PREFIXES do
        local prefix = GROUP_PREFIXES[i][1]
        if string.sub(key, 1, #prefix) == prefix then return GROUP_PREFIXES[i][2] end
    end
    return nil
end

local scope = ME:NewScope("qolCharSettings", "qolUseCharacter")
QoL.scope = scope
QoL.defaults = scope.defaults

function QoL:UsesCharacterSettings(group)
    return scope:UsesCharacter(group)
end

function Shared.SV()
    return scope:Settings()
end

function QoL:Settings()
    return Shared.SV()
end

function QoL:AddDefaults(list)
    scope:AddDefaults(list, GroupFor)
end

local BASE_DEFAULTS = {
    qolSkipTravel     = false,
    qolSkipLogout     = false,
    qolStayMounted    = false,
    qolMountUse       = false,
    qolMountOpen      = false,
    qolMountTalk      = false,
    qolMountActivate  = false,
    qolRidingReminder = false,
    qolFishBait       = false,
    qolFishChat       = true,
    qolClaimTome      = false,
    qolClaimGolden    = false,
    qolClaimVeterancy = false,
    qolLuaErrors      = "show",
}
QoL:AddDefaults(BASE_DEFAULTS)

function QoL:CharacterOption(group)
    return ME:CharacterOption(scope, group, function() QoL:RefreshAll() end)
end

function QoL:SavedTip(group)
    return ME:SavedTip(scope, group)
end

function Shared.ChecklistGet(choices, keys)
    local sv = Shared.SV()
    local values = {}
    for i = 1, #choices do
        local value = choices[i].value
        if sv[keys[value]] then values[#values + 1] = value end
    end
    return values
end

function Shared.ChecklistSet(values, keys)
    local sv = Shared.SV()
    local set = {}
    if type(values) == "table" then
        for i = 1, #values do set[values[i]] = true end
    end
    for value, key in pairs(keys) do
        sv[key] = set[value] == true
    end
end

function Shared.ChecklistDefault(choices, keys)
    local values = {}
    for i = 1, #choices do
        local value = choices[i].value
        if QoL.defaults[keys[value]] then values[#values + 1] = value end
    end
    return values
end

--------------------------------------------------
-- Apply
--------------------------------------------------
function QoL:Refresh()
    local sv = Shared.SV()
    if sv.qolSkipTravel then Shared.HookTravel() end
    if sv.qolSkipLogout then Shared.HookLogout() end
    if sv.qolStayMounted then Shared.HookMount() end
    if sv.qolFishBait then Shared.HookFishing() end
    if sv.qolLuaErrors ~= "show" then Shared.HookErrors() end
    self:WatchClaims(sv.qolClaimTome == true or sv.qolClaimGolden == true or sv.qolClaimVeterancy == true)
    self:WatchRiding(sv.qolRidingReminder == true)
end

function QoL:RefreshAll()
    self:Refresh()
    if ME.QuestTracker then ME.QuestTracker:Apply() end
    if ME.AutoReadyCheck then ME.AutoReadyCheck:Refresh() end
    if ME.InstantConfirm then ME.InstantConfirm:Refresh() end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
local function Page(name, group, description, options)
    local page = { type = "submenu", name = name, tooltip = description, options = options }
    if group then return QoL:AddCharacterOption(page, group) end
    return page
end

function QoL:AddCharacterOption(submenu, group)
    return ME:ScopedPage(submenu, scope, group, function() QoL:RefreshAll() end)
end

function QoL:GetOptions()
    local options = {
        Page("Confirmations", "confirmations", "Skips \"Are you sure?\" pop-ups and their countdowns.", self:ConfirmationOptions()),
        Page("Mounts", "mounts", "Keeps you on your mount and reminds you about riding lessons.", self:MountOptions()),
        Page("Fishing", "fishing", "Picks the right bait for each fishing hole.", self:FishingOptions()),
        Page("Auto Claim", "claims", "Claims rewards for you as soon as they're ready.", self:ClaimOptions()),
    }
    if ME.AutoConsume and type(ME.AutoConsume.SubmenuOption) == "function" then
        options[#options + 1] = ME.AutoConsume:SubmenuOption()
    end
    if ME.AccountSettings and type(ME.AccountSettings.SubmenuOption) == "function" then
        options[#options + 1] = ME.AccountSettings:SubmenuOption()
    end
    options[#options + 1] = Page("Lua Errors", "luaErrors", "What happens when an add-on has a Lua error, the pop-up with a code you sometimes see.", self:ErrorOptions())

    return {
        {
            type    = "submenu",
            name    = "Quality of Life",
            icon    = SUBMENU_ICON,
            tooltip = "Small things that make the game easier:\n" .. ME:Bullets({
                "Skips confirmation pop-ups",
                "Keeps you on your mount",
                "Reminds you about riding lessons",
                "Picks the right fishing bait",
                "Claims rewards for you",
                "Uses your food and boosts for you",
                "Keeps your game Options the same on all your characters",
                "Controls Lua error pop-ups",
            }),
            options = options,
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function QoL:Init()
    self:Refresh()
end

function QoL:OnPlayerActivated()
    Shared.active = true
    self:Refresh()
end

function QoL:ResetSkipKeys()
    return scope:ResetSkipKeys()
end

function QoL:OnReset()
    scope:ResetCharacter()
    self:RefreshAll()
end
