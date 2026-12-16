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


QoL.skipChoices = {
    { name = "Travel", value = "travel" },
    { name = "Logout", value = "logout" },
}

QoL.mountChoices = {
    { name = "Use",  value = "use"  },
    { name = "Open", value = "open" },
    { name = "Talk", value = "talk" },
    { name = "Activate", value = "activate" },
}

QoL.claimChoices = {
    { name = "Tome Points",     value = "tome"      },
    { name = "Golden Pursuits", value = "golden"    },
    { name = "PvP Veterancy",   value = "veterancy" },
}

QoL.errorChoices = {
    { name = "Show",         value = "show" },
    { name = "Hide",         value = "hide" },
    { name = "List in Chat", value = "chat" },
}

local SKIP_KEYS  = { travel = "qolSkipTravel", logout = "qolSkipLogout" }
Shared.MOUNT_KEYS = { use = "qolMountUse", open = "qolMountOpen", talk = "qolMountTalk", activate = "qolMountActivate" }
local CLAIM_KEYS = { tome = "qolClaimTome", golden = "qolClaimGolden", veterancy = "qolClaimVeterancy" }

Shared.MOUNT_ACTIONS = {
    use  = SI_GAMECAMERAACTIONTYPE5,
    open = SI_GAMECAMERAACTIONTYPE13,
    talk = SI_GAMECAMERAACTIONTYPE2,
    activate = SI_BINDING_NAME_RIGHT_MOUSE_IN_WORLD,
}

Shared.CLAIM_EVENTS = {
    "EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED",
    "EVENT_TIMED_ACTIVITIES_UPDATED",
    "EVENT_TIMED_ACTIVITY_SYSTEM_STATUS_UPDATED",
    "EVENT_PROMOTIONAL_EVENTS_ACTIVITY_PROGRESS_UPDATED",
    "EVENT_PROMOTIONAL_EVENTS_CAMPAIGNS_UPDATED",
    "EVENT_PROMOTIONAL_EVENTS_REWARDS_CLAIMED",
    "EVENT_REWARD_TRACK_PROGRESS_GAINED",
    "EVENT_REWARD_TRACK_UPDATE_RECEIVED",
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

local function ChecklistGet(choices, keys)
    local sv = Shared.SV()
    local values = {}
    for i = 1, #choices do
        local value = choices[i].value
        if sv[keys[value]] then values[#values + 1] = value end
    end
    return values
end

local function ChecklistSet(values, keys)
    local sv = Shared.SV()
    local set = {}
    if type(values) == "table" then
        for i = 1, #values do set[values[i]] = true end
    end
    for value, key in pairs(keys) do
        sv[key] = set[value] == true
    end
end

local function ChecklistDefault(choices, keys)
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
    local defaults = self.defaults

    local function MountOff() return not Shared.SV().qolStayMounted end

    local confirmations = {
        {
            type    = "checklist",
            name    = "Skip Confirmations",
            choices = self.skipChoices,
            default = ChecklistDefault(self.skipChoices, SKIP_KEYS),
            details = function()
                return "Skips the \"Are you sure?\" pop-up when you:\n" .. ME:Bullets({
                       "Travel: travel or recall to a wayshrine",
                       "Logout: log out from the menu",
                   }) .. "\n\nIf you don't have enough " .. ME:GameIcon("gold") .. "gold for a recall, it still asks.\n\n" .. ME:DefaultTip("None")
            end,
            getFunc = function() return ChecklistGet(QoL.skipChoices, SKIP_KEYS) end,
            setFunc = function(values)
                ChecklistSet(values, SKIP_KEYS)
                QoL:Refresh()
            end,
        },
    }
    if ME.InstantConfirm then confirmations[#confirmations + 1] = ME.InstantConfirm:Option() end

    local mounts = {
        {
            type    = "toggle",
            name    = "Stay Mounted",
            preset  = "YES_NO",
            default = defaults.qolStayMounted,
            tooltip = "Stops things you ride past, like chests and doors, from knocking you off your mount when you press interact.\n\n"
                   .. "Pressing " .. ME:ActionButton("GAMEPAD_JUMP_OR_INTERACT", "A") .. " jumps instead, and the prompt says \"" .. Shared.BLOCKED_TEXT .. "\"\n\n" .. ME:DefaultTip("No"),
            getFunc = function() return Shared.SV().qolStayMounted end,
            setFunc = function(val)
                Shared.SV().qolStayMounted = val
                QoL:Refresh()
            end,
        },
        {
            type     = "checklist",
            name     = "Allow While Mounted",
            choices  = self.mountChoices,
            default  = ChecklistDefault(self.mountChoices, Shared.MOUNT_KEYS),
            details  = "Prompts that still work while you're riding:\n" .. ME:Bullets({
                        "Use: things you use, like levers and shrines",
                        "Open: things you open, like doors",
                        "Talk: characters you can talk to",
                        "Activate: prompts that say Activate",
                    }) .. "\n\n" .. ME:DefaultTip("None"),
            disabled = MountOff,
            getFunc  = function() return ChecklistGet(QoL.mountChoices, Shared.MOUNT_KEYS) end,
            setFunc  = function(values) ChecklistSet(values, Shared.MOUNT_KEYS) end,
        },
        {
            type    = "toggle",
            name    = "Riding Reminder",
            preset  = "YES_NO",
            default = defaults.qolRidingReminder,
            tooltip = function()
                return "Tells you in chat when your daily " .. ME:GameIcon("riding") .. "riding lesson is ready. It stops once your riding is maxed.\n\n" .. ME:DefaultTip("No")
            end,
            getFunc = function() return Shared.SV().qolRidingReminder end,
            setFunc = function(val)
                Shared.SV().qolRidingReminder = val
                QoL:Refresh()
            end,
        },
    }

    local claims = {
        {
            type    = "checklist",
            name    = "Rewards",
            choices = self.claimChoices,
            default = ChecklistDefault(self.claimChoices, CLAIM_KEYS),
            details = function()
                return "Claims these rewards for you as soon as they're ready:\n" .. ME:Bullets({
                       ME:GameIcon("tomes") .. "Tome Points: finished Tamriel Tomes activities",
                       ME:GameIcon("golden") .. "Golden Pursuits: finished activities, milestones and the final reward",
                       ME:GameIcon("veteran") .. "PvP Veterancy: your veterancy rank rewards",
                   }) .. "\n\nGolden Pursuits rewards where you pick an item are left for you. If a PvP Veterancy claim fails, it tries again at your next rank.\n\n"
                   .. ME:DefaultTip("None")
            end,
            getFunc = function() return ChecklistGet(QoL.claimChoices, CLAIM_KEYS) end,
            setFunc = function(values)
                ChecklistSet(values, CLAIM_KEYS)
                Shared.vetBlocked = nil
                QoL:Refresh()
            end,
        },
    }

    local luaErrors = {
        {
            type    = "dropdown",
            name    = "Errors",
            choices = self.errorChoices,
            default = defaults.qolLuaErrors,
            tooltip = "What happens when an add-on has a Lua error, the pop-up with a code you sometimes see:\n" .. ME:Bullets({
                        "Show: the error window pops up like normal",
                        "Hide: error windows never show",
                        "List in Chat: no window, each error is listed in chat once",
                    }) .. "\n\nWith List in Chat, highlight an error in text chat and press " .. ME:ActionButton("UI_SHORTCUT_PRIMARY", "A") .. " " .. Shared.ERROR_KEYBIND .. " to read it.\n\n"
                    .. ME:DefaultTip("Show"),
            getFunc = function() return Shared.SV().qolLuaErrors end,
            setFunc = function(val)
                Shared.SV().qolLuaErrors = val
                QoL:Refresh()
            end,
        },
    }

    local fishing = {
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

    local options = {
        Page("Confirmations", "confirmations", "Skips \"Are you sure?\" pop-ups and their countdowns.", confirmations),
        Page("Mounts", "mounts", "Keeps you on your mount and reminds you about riding lessons.", mounts),
        Page("Fishing", "fishing", "Picks the right bait for each fishing hole.", fishing),
        Page("Auto Claim", "claims", "Claims rewards for you as soon as they're ready.", claims),
    }
    if ME.AutoConsume and type(ME.AutoConsume.SubmenuOption) == "function" then
        options[#options + 1] = ME.AutoConsume:SubmenuOption()
    end
    if ME.AccountSettings and type(ME.AccountSettings.SubmenuOption) == "function" then
        options[#options + 1] = ME.AccountSettings:SubmenuOption()
    end
    options[#options + 1] = Page("Lua Errors", "luaErrors", "What happens when an add-on has a Lua error, the pop-up with a code you sometimes see.", luaErrors)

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
