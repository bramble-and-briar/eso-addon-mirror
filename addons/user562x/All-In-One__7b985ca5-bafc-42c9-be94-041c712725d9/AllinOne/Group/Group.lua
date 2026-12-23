local ME = AllinOne
local DT = {}
ME.DungeonsTrials = DT
DT.featureName = "Dungeons & Trials"

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_trials.dds"

DT.charDefaults = {
    dungeonsUseCharacter = false,
}

DT.defaults = {
    dungeonsHidePlayers  = false,
    dungeonsHideDungeons = true,
    dungeonsHideTrials   = true,
    dungeonsSortFinder   = false,
}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local GROUP_PREFIXES = {
    { "dungeonsHide",       "hidePlayers" },
    { "dungeonsSortFinder", "dungeonFinder" },
    { "trialTimer",         "trialTimer" },
    { "groupFinder",        "groupFinder" },
}

local function GroupFor(key)
    for i = 1, #GROUP_PREFIXES do
        local prefix = GROUP_PREFIXES[i][1]
        if string.sub(key, 1, #prefix) == prefix then return GROUP_PREFIXES[i][2] end
    end
    return nil
end

local baseDefaults = DT.defaults
local scope = ME:NewScope("dungeonsCharSettings", "dungeonsUseCharacter")
DT.scope = scope
DT.defaults = scope.defaults
scope:AddDefaults(baseDefaults, GroupFor)

function DT:UsesCharacterSettings(group)
    return scope:UsesCharacter(group)
end

local function SV()
    return scope:Settings()
end

function DT:Settings()
    return SV()
end

function DT:AddDefaults(list)
    scope:AddDefaults(list, GroupFor)
end

function DT:RefreshAll()
    self:Apply()
    self:HookFinder()
    if ME.TrialTimer then ME.TrialTimer:Refresh() end
    if ME.GroupFinder then ME.GroupFinder:Refresh(false) end
end

function DT:CharacterOption(group)
    return ME:CharacterOption(scope, group, function() DT:RefreshAll() end)
end

function DT:SavedTip(group)
    return ME:SavedTip(scope, group)
end

--------------------------------------------------
-- Settings
--------------------------------------------------
local function AddCharacterOption(submenu, group)
    return ME:ScopedPage(submenu, scope, group, function() DT:RefreshAll() end)
end

local function Page(name, group, description, options)
    return AddCharacterOption({
        type    = "submenu",
        name    = name,
        tooltip = description,
        options = options,
    }, group)
end

function DT:GetOptions()
    local options = {}
    local function Add(page)
        if page then options[#options + 1] = page end
    end
    local function AddFeature(feature)
        if feature and type(feature.GetOptions) == "function" then
            local pages = feature:GetOptions()
            for p = 1, #pages do Add(pages[p]) end
        end
    end

    AddFeature(ME.GroupShare)

    Add({ type = "header", name = "Finding a Group" })
    if ME.GroupFinder then Add(AddCharacterOption(ME.GroupFinder:SubmenuOption(), "groupFinder")) end
    Add(Page("Dungeon Finder", "dungeonFinder", "Sorts the dungeons in the Dungeon Finder.", self:FinderOptions()))
    if ME.AutoReadyCheck and ME.QualityOfLife then
        Add(ME.QualityOfLife:AddCharacterOption(ME.AutoReadyCheck:SubmenuOption(), "readyCheck"))
    end

    Add({ type = "header", name = "In a Group" })
    AddFeature(ME.GroupFrames)

    Add({ type = "header", name = "Dungeons & Trials" })
    Add(Page("Hide Players", "hidePlayers", "Hides your group's characters in dungeons and trials, so you only see yourself.", self:HidePlayersOptions()))
    if ME.TrialTimer then Add(AddCharacterOption(ME.TrialTimer:SubmenuOption(), "trialTimer")) end

    Add({ type = "header", name = "Combat" })
    AddFeature(ME.Meter)

    return {
        {
            type    = "submenu",
            name    = "Group",
            icon    = SUBMENU_ICON,
            tooltip = "Grouping, dungeons and trials:\n" .. ME:Bullets({
                "Checks the Group Finder for you",
                "Sorts the Dungeon Finder",
                "Accepts queues and ready checks",
                "Your own group frames",
                "Shares ults and more with your group",
                "Hides other players",
                "Times your trials and Infinite Archive runs",
                "Shows your DPS and HPS",
            }),
            options = options,
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function DT:Init()
    self:HookFinder()
end

function DT:OnPlayerActivated()
    self:HookFinder()
    self:Apply(true)
end

function DT:ResetSkipKeys()
    return scope:ResetSkipKeys()
end

function DT:OnReset()
    scope:ResetCharacter()
    self:RefreshAll()
end

ME:RegisterFeature(DT)
