local ME = AllinOne
local Builds = {}
ME.Builds = Builds
Builds.share = {}
local Shared = Builds.share

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON   = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_skills.dds"
local CHAT_TAG       = "Builds"
Shared.EVENT_NAME     = ME.name .. "_Builds"
Shared.STEP_MS        = 600
Shared.START_WAIT_MS  = 6000
Shared.RESULT_WAIT_MS = 8000
Shared.GEAR_STEP_MS   = 20
Shared.QUICK_MS       = 50
Shared.CONFIRM_MS     = 1500
Shared.CONFIRM_POLL_MS = 50
Shared.SHEATHE_LIMIT_MS = 2000
Shared.GEAR_WAIT      = { mythic = 2000, swap = 500 }
Shared.SESSION_MS     = 300
Shared.SCREEN_MS      = 420
Shared.PAUSE_POLL_MS  = 500
Shared.PAUSE_LIMIT_MS = 60000
Shared.MAX_CAST_RETRIES = 3
Shared.RETRY_MS       = 1000
Shared.ATTR_WAIT_S    = 10
Shared.GIVE_UP_MS     = 30000
Shared.CLEAN_NAME     = "Clean"
local RADIAL_ID      = "myextrasbuilds"
local RADIAL_NAME    = "All In One Builds"
local RADIAL_ICON    = "EsoUI/Art/Armory/buildItem_icon.dds"
Shared.MAX_NUMBER     = 20
Shared.NAME_COLOR     = "FFFFFF"
Shared.EMPTY_COLOR    = "8C8C8C"

Shared.BAR_CATEGORIES = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
Shared.BAR_NAMES      = {
    [HOTBAR_CATEGORY_PRIMARY] = "Front Bar",
    [HOTBAR_CATEGORY_BACKUP]  = "Back Bar",
}
Shared.ATTRIBUTES     = { ATTRIBUTE_HEALTH, ATTRIBUTE_MAGICKA, ATTRIBUTE_STAMINA }
Shared.ATTRIBUTE_NAMES = {
    [ATTRIBUTE_HEALTH]  = "Health",
    [ATTRIBUTE_MAGICKA] = "Magicka",
    [ATTRIBUTE_STAMINA] = "Stamina",
}

Builds.charDefaults = {
    buildsEnabled  = false,
}

Shared.loading = nil

--------------------------------------------------
-- Helpers
--------------------------------------------------
function Shared.CV()
    return ME.charVariables
end

function Shared.IsOn()
    local cv = Shared.CV()
    return cv ~= nil and cv.buildsEnabled == true
end

function Shared.Say(text)
    ME:Chat(ME:ChatPrefix(CHAT_TAG) .. text)
end

function Shared.BracketLink(link)
    return (link:gsub("^|H0:", "|H1:", 1))
end

function Shared.Plural(count, word)
    if count == 1 then return "1 " .. word end
    return count .. " " .. word .. "s"
end

function Shared.List()
    local cv = Shared.CV()
    if not cv then return {} end
    if type(cv.builds) ~= "table" then cv.builds = {} end
    return cv.builds
end

function Shared.Trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Shared.FindByName(name)
    local lower = Shared.Trim(name):lower()
    local builds = Shared.List()
    for i = 1, #builds do
        if builds[i].name:lower() == lower then return builds[i], i end
    end
    return nil
end

function Shared.IndexOf(build)
    local builds = Shared.List()
    for i = 1, #builds do
        if builds[i] == build then return i end
    end
    return nil
end

function Shared.SkillName(abilityId)
    if not abilityId or abilityId == 0 then return nil end
    local name = GetAbilityName(abilityId)
    if not name or name == "" then return nil end
    return ZO_CachedStrFormat("<<C:1>>", name)
end

function Shared.LineName(lineData)
    if not lineData then return "?" end
    return ZO_CachedStrFormat("<<C:1>>", lineData:GetName())
end

function Shared.MundusName(stone)
    return ZO_CachedStrFormat("<<C:1>>", GetString("SI_MUNDUSSTONE", stone))
end

function Shared.EnsureNumbers()
    local builds = Shared.List()
    local used = {}
    for i = 1, #builds do
        local n = builds[i].num
        if type(n) == "number" and n >= 1 and n <= Shared.MAX_NUMBER and not used[n] then
            used[n] = true
        else
            builds[i].num = nil
        end
    end
    local free = 1
    for i = 1, #builds do
        if not builds[i].num then
            while used[free] do free = free + 1 end
            if free > Shared.MAX_NUMBER then return end
            builds[i].num = free
            used[free] = true
        end
    end
end

function Shared.NumberIcon(build)
    if build.clean then return RADIAL_ICON end
    local n = build.num
    if type(n) ~= "number" or n < 1 or n > Shared.MAX_NUMBER then return RADIAL_ICON end
    return "AllinOne/Textures/build" .. n .. ".dds"
end

local function RadialLib()
    local lib = rawget(_G, "LibRadialMenu")
    if type(lib) == "table" and type(lib.RegisterAddon) == "function" and type(lib.RegisterEntry) == "function" then
        return lib
    end
    return nil
end

local function BuildKey(build)
    if type(build.key) ~= "string" or build.key == "" then
        build.key = string.format("%x%04x", GetTimeStamp(), math.random(0, 65535))
    end
    return build.key
end

local function FindByKey(key)
    local builds = Shared.List()
    for i = 1, #builds do
        if builds[i].key == key then return builds[i] end
    end
    return nil
end

local radialAdded = false

local function NumberEntry(n)
    return "build" .. n
end

local function FindByNumber(n)
    local builds = Shared.List()
    for i = 1, #builds do
        if builds[i].num == n then return builds[i] end
    end
    return nil
end

local function MoveWheelSlots(lib)
    local slots = type(lib.vars) == "table" and lib.vars.slots
    if type(slots) ~= "table" then return end
    for _, slot in pairs(slots) do
        if type(slot) == "table" and slot.addon == RADIAL_ID and type(slot.entry) == "string"
            and slot.entry ~= "clean" and not slot.entry:match("^build%d+$") then
            local build = FindByKey(slot.entry)
            if build and build.num then slot.entry = NumberEntry(build.num) end
        end
    end
end

function Builds:SyncRadial()
    local lib = RadialLib()
    if not lib then return end
    if not radialAdded then
        lib:RegisterAddon(RADIAL_ID, RADIAL_NAME)
        radialAdded = true
    end
    local entries = type(lib.registeredEntries) == "table" and lib.registeredEntries[RADIAL_ID]
    if type(entries) == "table" then
        for key in pairs(entries) do entries[key] = nil end
    end
    if not Shared.IsOn() then return end
    Shared.EnsureNumbers()
    MoveWheelSlots(lib)
    lib:RegisterEntry(RADIAL_ID, Shared.CLEAN_NAME, "clean", RADIAL_ICON,
        function() Builds:Load(Builds.clean) end,
        "Loads your " .. Shared.CLEAN_NAME .. " build.")
    local builds = Shared.List()
    for i = 1, #builds do
        local build = builds[i]
        local n = build.num
        if n then
            lib:RegisterEntry(RADIAL_ID, build.name, NumberEntry(n), Shared.NumberIcon(build),
                function()
                    local current = FindByNumber(n)
                    if current then
                        Builds:Load(current)
                    else
                        Shared.Say("No build " .. n .. " on this character.")
                    end
                end,
                "Loads build " .. n .. " on any character. On this character, that's " .. build.name .. ".")
        else
            local key = BuildKey(build)
            lib:RegisterEntry(RADIAL_ID, build.name, key, Shared.NumberIcon(build),
                function()
                    local current = FindByKey(key)
                    if current then
                        Builds:Load(current)
                    else
                        Shared.Say("That build is on a different character.")
                    end
                end,
                "Loads your " .. build.name .. " build.")
        end
    end
end

function Shared.RefreshPanel()
    local panel = ME.settingsPanel
    if panel and panel.RefreshPages then panel:RefreshPages() end
    Builds:SyncRadial()
end

--------------------------------------------------
-- Menu
--------------------------------------------------
local function IsOff() return not Shared.IsOn() end

local function LoadOption(build)
    return {
        type       = "button",
        name       = "Load",
        buttonText = "Load",
        disabled   = IsOff,
        tooltip    = function()
            return "Puts this build on your character.\n" .. ME:Bullets({
                    "If your CP needs a respec, it costs " .. Shared.RespecGold(),
                    "Add-ons can't change your " .. ME:GameIcon("mundus") .. "mundus stone, so you get a message when you need a different one",
                }) .. "\n\n" .. Shared.BuildDetails(build)
        end,
        func       = function() Builds:Load(build) end,
    }
end

local function OverviewOption(build)
    return {
        type       = "button",
        name       = "Overview",
        buttonText = "Overview",
        disabled   = IsOff,
        tooltip    = "Shows everything saved in this build on one screen.",
        func       = function() Builds:ShowOverview(build) end,
    }
end

local function BuildPage(build)
    if build.clean then
        return {
            type     = "submenu",
            name     = Shared.CLEAN_NAME,
            icon     = RADIAL_ICON,
            disabled = IsOff,
            tooltip  = function() return Shared.BuildDetails(build) end,
            options  = {
                {
                    type       = "button",
                    name       = "Load",
                    buttonText = "Load",
                    disabled   = IsOff,
                    tooltip    = function() return Shared.BuildDetails(build) end,
                    func       = function() Builds:Load(build) end,
                },
                OverviewOption(build),
            },
        }
    end
    return {
        type     = "submenu",
        name     = function() return build.name end,
        icon     = function() return Shared.NumberIcon(build) end,
        disabled = IsOff,
        tooltip  = function() return Shared.BuildDetails(build) end,
        options  = {
            LoadOption(build),
            {
                type       = "button",
                name       = "Save",
                buttonText = "Save",
                disabled   = IsOff,
                confirm    = function() return "Replace " .. build.name .. " with your current setup?" end,
                tooltip    = function()
                    return "Replaces this build with what you have on now.\n\n"
                        .. "Your stats are saved too, buffs and food included, so save:\n"
                        .. ME:Bullets({ "Out of combat", ME:GameIcon("food") .. "With your usual food on" })
                end,
                func       = function() Builds:Overwrite(build) end,
            },
            {
                type     = "editbox",
                name     = "Rename",
                disabled = IsOff,
                tooltip  = "Changes this build's name.",
                getFunc  = function() return build.name end,
                setFunc  = function(val) Builds:Rename(build, val) end,
            },
            {
                type       = "button",
                name       = "Delete",
                buttonText = "Delete",
                disabled   = IsOff,
                confirm    = function() return "Delete " .. build.name .. "? This can't be undone." end,
                tooltip    = "Deletes this build for good.\n\n" .. ME:TipWarn("This can't be undone."),
                func       = function() Builds:Delete(build) end,
            },
            OverviewOption(build),
            {
                type       = "button",
                name       = "Share",
                buttonText = "Share",
                disabled   = IsOff,
                tooltip    = "Sends this build to everyone in your group who has " .. ME:Brand("All In One") .. ".\n\n"
                    .. "They find it in " .. ME:TipName("Builds → Shared Builds") .. ".",
                func       = function() if ME.SharedBuilds then ME.SharedBuilds:ShareBuild(build) end end,
            },
        },
    }
end

local function ClassMarkup(classId)
    if not (classId and classId ~= 0 and ZO_GetGamepadClassIcon) then return "" end
    local icon = ZO_GetGamepadClassIcon(classId)
    if not icon or icon == "" then return "" end
    return "|c" .. ME:ClassHex(classId) .. zo_iconFormatInheritColor(icon, 36, 36) .. "|r "
end

local function OtherCharacters()
    local raw = AllinOne_CharVars
    local profile = type(raw) == "table" and raw.Default
    local account = type(profile) == "table" and profile[GetDisplayName()]
    if type(account) ~= "table" then return {} end
    local current = GetCurrentCharacterId()
    local list = {}
    for i = 1, GetNumCharacters() do
        local name, _, _, classId, _, _, id = GetCharacterInfo(i)
        if id and id ~= current then
            local data = account[id]
            local builds = type(data) == "table" and data.builds
            if type(builds) == "table" and #builds > 0 then
                list[#list + 1] = { name = zo_strformat("<<1>>", name), classId = classId, builds = builds }
            end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

local function OtherBuildPage(character, build)
    local function Details()
        local text = "From " .. ME:Accent(character.name) .. "."
        local saved = Shared.BuildDetails(build)
        if saved ~= "" then text = text .. "\n" .. saved end
        return text
    end
    return {
        type     = "submenu",
        name     = function() return tostring(build.name) end,
        icon     = RADIAL_ICON,
        disabled = IsOff,
        tooltip  = Details,
        options  = {
            {
                type       = "button",
                name       = "Overview",
                buttonText = "Overview",
                disabled   = IsOff,
                tooltip    = function() return "Shows everything saved in this build on one screen.\n\n" .. Details() end,
                func       = function() Builds:ShowOverview(build) end,
            },
            {
                type       = "button",
                name       = "Share",
                buttonText = "Share",
                disabled   = IsOff,
                tooltip    = "Sends this build to everyone in your group who has " .. ME:Brand("All In One") .. ".\n\n"
                    .. "They find it in " .. ME:TipName("Builds → Shared Builds") .. ".",
                func       = function() if ME.SharedBuilds then ME.SharedBuilds:ShareBuild(build) end end,
            },
        },
    }
end

local function CharacterPage(character)
    local count = #character.builds
    return {
        type     = "submenu",
        name     = ClassMarkup(character.classId) .. character.name,
        disabled = IsOff,
        tooltip  = character.name .. " has " .. Shared.Plural(count, "saved build") .. ".",
        options  = function()
            local options = {}
            for i = 1, #character.builds do
                options[#options + 1] = OtherBuildPage(character, character.builds[i])
            end
            return options
        end,
    }
end

local function OtherCharactersOption()
    return {
        type     = "submenu",
        name     = "Other Characters",
        icon     = SUBMENU_ICON,
        disabled = IsOff,
        tooltip  = "Builds saved on your other characters. Open one to see its " .. ME:TipName("Overview") .. " or " .. ME:TipName("Share") .. " it with your group.\n\n"
            .. ME:Bullets({
                "You can't load them here, since they're for another character",
                "They update when you log out of that character, or type /reloadui on it",
            }),
        options  = function()
            local options = {}
            local list = OtherCharacters()
            if #list == 0 then
                options[1] = { type = "header", name = "None of your other characters have saved builds yet." }
            end
            for i = 1, #list do options[#options + 1] = CharacterPage(list[i]) end
            return options
        end,
    }
end

function Builds:PageOptions()
    local options = {
        {
            type    = "toggle",
            name    = "Enabled",
            preset  = "YES_NO",
            default = Builds.charDefaults.buildsEnabled,
            tooltip = "Lets you save and load builds.\n\n" .. ME:DefaultTip("No"),
            getFunc = function() return Shared.IsOn() end,
            setFunc = function(val)
                Shared.CV().buildsEnabled = val
                Shared.RefreshPanel()
            end,
        },
        {
            type     = "editbox",
            name     = "Save New Build",
            disabled = IsOff,
            tooltip  = function()
                return "Type a name to save what you have on now as a new build.\n\n"
                    .. "Your stats are saved too, buffs and food included, so save:\n"
                    .. ME:Bullets({ "Out of combat", ME:GameIcon("food") .. "With your usual food on" })
            end,
            getFunc  = function() return "" end,
            setFunc  = function(val) Builds:SaveNew(val) end,
        },
        { type = "header", name = "Builds" },
    }
    options[#options + 1] = BuildPage(Builds.clean)
    Shared.EnsureNumbers()
    local builds = Shared.List()
    for i = 1, #builds do
        options[#options + 1] = BuildPage(builds[i])
    end
    options[#options + 1] = OtherCharactersOption()
    if ME.SharedBuilds then options[#options + 1] = ME.SharedBuilds:MenuOption() end
    return options
end

function Builds:GetOptions()
    if not self.submenu then
        self.submenu = {
            type    = "submenu",
            name    = "Builds",
            icon    = SUBMENU_ICON,
            tooltip = function()
                return "Save as many builds as you want, no extra Armory slots needed. Each build has your:\n" .. ME:Bullets({
                        "Skills on both bars",
                        "Attributes",
                        "CP (champion points)",
                        "Gear",
                        "Quickslots",
                    }) .. "\n\nYou can also:\n" .. ME:Bullets({
                        "Load builds from the quickslot wheel, if you have LibRadialMenu",
                        "Save a build from the Armory",
                        "Share builds with your group, and see theirs in " .. ME:TipName("Shared Builds"),
                        "See your other characters' builds in " .. ME:TipName("Other Characters"),
                    }) .. "\n\n" .. ME.SAVED_CHARACTER_TIP
            end,
            options = function() return Builds:PageOptions() end,
        }
    end
    return { self.submenu }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function Builds:Init()
    Shared.CompactAll()
    self.clean = Shared.CleanBuild()
    self:SyncRadial()
    Shared.WatchArmory()
end

function Builds:OnPlayerActivated()
    self:SyncRadial()
end

function Builds:OnReset()
    local cv = Shared.CV()
    if not cv then return end
    for key, value in pairs(self.charDefaults) do cv[key] = value end
end
