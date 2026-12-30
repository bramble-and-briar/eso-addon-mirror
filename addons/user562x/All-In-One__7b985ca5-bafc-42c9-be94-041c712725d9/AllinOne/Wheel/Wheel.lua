local ME = AllinOne
local WH = {}
ME.Wheel = WH
WH.featureName = "Wheel"

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_quickslot.dds"
local EMPTY_ICON   = "EsoUI/Art/Quickslots/quickslot_emptySlot.dds"
local FEATURE      = "Wheel"
local EVENT_NAME   = ME.name .. "_Wheel"

local REFORM_WINDOW_MS = 10000
local INVITE_GAP_MS    = 400
local DIFFICULTY_MS    = 250
local MAX_WW_SETUPS    = 12

WH.defaults = {
    wheelEnabled  = false,
    wheelSlots    = 8,
    wheelLocation = HOTBAR_CATEGORY_EMOTE_WHEEL,
}
local DEFAULTS = WH.defaults

local PET_ABILITIES = {
    [23304] = true, [30631] = true, [30636] = true, [30641] = true, [23319] = true, [30647] = true,
    [30652] = true, [30657] = true, [23316] = true, [30664] = true, [30669] = true, [30674] = true,
    [24613] = true, [30581] = true, [30584] = true, [30587] = true, [24636] = true, [30592] = true,
    [30595] = true, [30598] = true, [24639] = true, [30618] = true, [30622] = true, [30626] = true,
    [85982] = true, [85983] = true, [85984] = true, [85985] = true, [85986] = true, [85987] = true,
    [85988] = true, [85989] = true, [85990] = true, [85991] = true, [85992] = true, [85993] = true,
}

local GROUPS = {
    { id = "allinone_group",    name = "Group",    order = 20, icon = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_groups.dds" },
    { id = "allinone_instance", name = "Instance", order = 30, icon = "EsoUI/Art/Journal/Gamepad/gp_questTypeIcon_groupDungeon.dds" },
    { id = "allinone_travel",   name = "Travel",   order = 40, icon = "EsoUI/Art/Collections/PrimaryHouse.dds" },
    { id = "allinone_gear",     name = "Gear",     order = 50, icon = "EsoUI/Art/Inventory/inventory_tabIcon_repair_over.dds" },
    { id = "allinone_other",    name = "Other",    order = 60, icon = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_misc.dds" },
    { id = "allinone_ww",       name = "Wizard's Wardrobe", order = 70, icon = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_combat.dds" },
}

local reform = { members = nil, time = 0, leader = nil, leaderTime = 0 }

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Lib()
    return LibUser562
end

local function SV()
    return ME.savedVariables or DEFAULTS
end

local speaker = FEATURE

local function Say(text)
    ME:Chat(ME:ChatPrefix(speaker) .. text)
end

local function InGroup()
    return IsUnitGrouped("player")
end

local function IsLeader()
    return IsUnitGroupLeader("player")
end

local function CharRoot()
    local cv = ME.charVariables
    if not cv then return nil end
    if type(cv.wheelSlotData) ~= "table" then
        cv.wheelSlotData = type(cv.wheelSlots) == "table" and cv.wheelSlots or {}
    end
    cv.wheelSlots = nil
    return cv.wheelSlotData
end

local function AccountRoot()
    local sv = ME.savedVariables
    if not sv then return nil end
    if type(sv.wheelSlotData) ~= "table" then
        sv.wheelSlotData = type(sv.wheelSlots) == "table" and sv.wheelSlots or {}
    end
    if type(sv.wheelSlots) ~= "number" then sv.wheelSlots = DEFAULTS.wheelSlots end
    return sv.wheelSlotData
end

local function SlotCount()
    AccountRoot()
    return tonumber(SV().wheelSlots) or DEFAULTS.wheelSlots
end

local function OnOff(on)
    return on and ME:TipGood("On") or "Off"
end

local function RefreshPanel()
    local panel = ME.settingsPanel
    if panel and panel.RefreshPages then panel:RefreshPages() end
end

--------------------------------------------------
-- Group Actions
--------------------------------------------------
local function LeaveGroup()
    if not InGroup() then Say("You're not in a group.") return end
    GroupLeave()
end

local function InviteNext(index)
    local members = reform.members
    if not members or index > #members then
        reform.members = nil
        return
    end
    GroupInviteByName(members[index])
    zo_callLater(function() InviteNext(index + 1) end, INVITE_GAP_MS)
end

local function ReformNow()
    if not (InGroup() and IsLeader()) then return end
    local me = GetUnitDisplayName("player")
    local members = {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        local name = tag and GetUnitDisplayName(tag)
        if name and name ~= "" and name ~= me then members[#members + 1] = name end
    end
    if #members == 0 then
        ME:Chat(ME:ChatPrefix(reform.speaker or FEATURE) .. "There's no one else in your group.")
        return
    end
    reform.members = members
    reform.time = GetGameTimeMilliseconds()
    GroupDisband()
end

local function ReformGroup()
    if not InGroup() then Say("You're not in a group.") return end
    if not IsLeader() then Say("Only the group leader can reform the group.") return end
    reform.speaker = speaker
    ZO_Dialogs_ShowPlatformDialog(EVENT_NAME .. "_Reform")
end

local function ReadyCheck()
    if not InGroup() then Say("You're not in a group.") return end
    ZO_SendReadyCheck()
end

local function TravelToLeader()
    if not InGroup() then Say("You're not in a group.") return end
    if IsLeader() then Say("You're the group leader.") return end
    local tag = GetGroupLeaderUnitTag()
    local canJump = tag and tag ~= "" and CanJumpToGroupMember(tag)
    if not canJump then Say("Can't travel to your group leader right now.") return end
    JumpToGroupLeader()
end

local function ToggleHidePlayers()
    local DT = ME.DungeonsTrials
    if not (DT and DT.SetHiding) then return end
    local on = not DT:IsHiding()
    DT:SetHiding(on)
    Say(ME:TipName("Hide Players") .. " " .. OnOff(on) .. ".")
end

local function ToggleGroupFinder()
    local GF = ME.GroupFinder
    if not (GF and GF.SetEnabled) then return end
    local on = not GF:IsEnabled()
    GF:SetEnabled(on)
    Say(ME:TipName("Group Finder") .. " " .. OnOff(on) .. ".")
end

--------------------------------------------------
-- Instance Actions
--------------------------------------------------
local function LeaveInstance()
    if not CanExitInstanceImmediately() then Say("You're not in an instance you can leave.") return end
    ExitInstanceImmediately()
end

local function CanChangeMode()
    local canChange, reason = CanPlayerChangeGroupDifficulty()
    if canChange then return true end
    local text = GetString("SI_GROUPDIFFICULTYCHANGEREASON", reason)
    if text == nil or text == "" then text = "Can't change dungeon mode right now." end
    Say(text)
    return false
end

local function SetMode(veteran)
    if not CanChangeMode() then return end
    SetVeteranDifficulty(veteran)
end

local function ResetInstance()
    if not CanChangeMode() then return end
    local veteran = IsGroupUsingVeteranDifficulty()
    SetVeteranDifficulty(not veteran)
    zo_callLater(function() SetVeteranDifficulty(veteran) end, DIFFICULTY_MS)
    Say("Instance reset.")
end

--------------------------------------------------
-- Travel Actions
--------------------------------------------------
local function TravelHome(outside)
    local houseId = GetHousingPrimaryHouse()
    if not houseId or houseId == 0 then
        Say("You don't have a primary home. Set one in Collections > Housing.")
        return
    end
    if IsUnitInCombat("player") then Say("Can't travel home in combat.") return end
    RequestJumpToHouse(houseId, outside == true)
end

--------------------------------------------------
-- Other Actions
--------------------------------------------------
local function DespawnPets()
    local removed = 0
    for i = 1, GetNumBuffs("player") do
        local _, _, _, buffSlot, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        if PET_ABILITIES[abilityId] then
            CancelBuff(buffSlot)
            removed = removed + 1
        end
    end
    if removed == 0 then Say("You don't have a pet out.") end
end

local function TogglePerformance()
    local PF = ME.Performance
    if not (PF and PF.SetShown) then return end
    local on = not PF:IsShown()
    PF:SetShown(on)
    Say(ME:TipName("Performance") .. " " .. OnOff(on) .. ".")
end

local function Wardrobe()
    local ww = rawget(_G, "WizardsWardrobe")
    if type(ww) == "table" and type(ww.LoadSetupCurrent) == "function" then return ww end
    return nil
end

local function WardrobeSetups()
    local ww = Wardrobe()
    if not ww then return 0 end
    if type(ww.GetSetupsAmount) == "function" then
        local ok, amount = pcall(ww.GetSetupsAmount)
        if ok and type(amount) == "number" then return amount end
    end
    return 8
end

--------------------------------------------------
-- Commands
--------------------------------------------------
local ACTIONS = {
    reform        = ReformGroup,
    leader        = TravelToLeader,
    leaveInstance = LeaveInstance,
    resetInstance = ResetInstance,
    normal        = function() SetMode(false) end,
    veteran       = function() SetMode(true) end,
    pets          = DespawnPets,
}

function WH:RunAction(id, feature)
    local action = ACTIONS[id]
    if not action then return end
    speaker = feature or FEATURE
    local ok, err = pcall(action)
    speaker = FEATURE
    if not ok then error(err, 0) end
end

--------------------------------------------------
-- Entries
--------------------------------------------------
local function Entry(groupId, id, name, icon, callback, description, available)
    Lib():WheelEntry(groupId, id, {
        name        = name,
        icon        = icon,
        callback    = callback,
        description = description,
        available   = available,
    })
end

local function TurnName(feature, isOn)
    return function() return "Turn " .. feature .. (isOn() and " Off" or " On") end
end

function WH:RegisterEntries()
    local lib = Lib()
    if not (lib and lib.WheelEntry) then return end
    for _, group in ipairs(GROUPS) do lib:WheelGroup(group.id, group.name, group.icon, group.order) end

    local G = "allinone_group"
    Entry(G, "leavegroup", "Leave Group", "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_quit.dds", LeaveGroup,
        "Leaves your group.")
    Entry(G, "reformgroup", "Reform Group", "EsoUI/Art/LFG/Gamepad/LFG_menuIcon_currentGroup.dds", ReformGroup,
        "Breaks up your group and invites everyone back. Asks first.\n\nOnly works if you're the group leader.")
    Entry(G, "readycheck", "Ready Check", "EsoUI/Art/HUD/Gamepad/gp_radialIcon_accept_down.dds", ReadyCheck,
        "Starts a ready check for your group.")
    Entry(G, "travelleader", "Travel to Group Leader", "EsoUI/Art/Compass/groupLeader.dds", TravelToLeader,
        "Travels to your group leader.")
    Entry(G, "hideplayers", TurnName("Hide Players", function() return ME.DungeonsTrials and ME.DungeonsTrials:IsHiding() end),
        "/esoui/art/dye/dyes_tabicon_player_over.dds", ToggleHidePlayers,
        function() return "Turns " .. ME:TipName("Hide Players") .. " on or off." end)
    Entry(G, "groupfinder", TurnName("Group Finder", function() return ME.GroupFinder and ME.GroupFinder:IsEnabled() end),
        "EsoUI/Art/LFG/Gamepad/LFG_menuIcon_groupFinder.dds", ToggleGroupFinder,
        function() return "Turns " .. ME:TipName("Group Finder") .. " on or off." end)

    local I = "allinone_instance"
    Entry(I, "leaveinstance", "Leave Instance", "/esoui/art/guild/gamepad/gp_guild_menuicon_leaveguild.dds", LeaveInstance,
        "Takes you out of the dungeon, trial or arena you're in.")
    Entry(I, "resetinstance", "Reset Instance", "EsoUI/Art/Icons/mapKey/mapKey_dungeon.dds", ResetInstance,
        "Resets the dungeon so it starts over next time you go in.\n\n" .. ME:TipWarn("You need to be outside the dungeon, and be the group leader if you're in a group."))
    Entry(I, "modenormal", "Dungeon Mode: Normal", "/esoui/art/lfg/gamepad/lfg_activityicon_normaldungeon.dds", function() SetMode(false) end,
        "Sets your dungeon mode to Normal.")
    Entry(I, "modeveteran", "Dungeon Mode: Vet", "/esoui/art/lfg/gamepad/lfg_activityicon_veterandungeon.dds", function() SetMode(true) end,
        "Sets your dungeon mode to Veteran.")

    local T = "allinone_travel"
    Entry(T, "home", "Primary Residence", "/esoui/art/icons/poi/poi_group_house_owned.dds", function() TravelHome(false) end,
        "Travels inside your primary residence.")
    Entry(T, "homeoutside", "Outside Primary Residence", "/esoui/art/icons/poi/poi_group_house_unowned.dds", function() TravelHome(true) end,
        "Travels to the front door of your primary residence.")

    local R = "allinone_gear"
    Entry(R, "repair", "Repair Gear", "EsoUI/Art/Inventory/inventory_tabIcon_repair_over.dds",
        function() if ME.Gear and ME.Gear.RepairNow then ME.Gear:RepairNow() end end,
        function() return "Repairs all the gear you're wearing, using your " .. ME:GameIcon("repairkit") .. "repair kits." end)
    Entry(R, "recharge", "Recharge Weapons", "EsoUI/Art/Inventory/inventory_tabIcon_soulgem_over.dds",
        function() if ME.Gear and ME.Gear.RechargeNow then ME.Gear:RechargeNow() end end,
        function() return "Recharges the weapons you're wearing, using your " .. ME:GameIcon("soulgem") .. "filled soul gems." end)

    local O = "allinone_other"
    Entry(O, "reloadui", "Reload UI", "EsoUI/Art/Login/Gamepad/loading-Ouroboros.dds", function() ReloadUI("ingame") end,
        "Reloads your UI.")
    Entry(O, "despawnpets", "Despawn Pets", "/esoui/art/treeicons/gamepad/gp_store_indexicon_vanitypets.dds", DespawnPets,
        "Despawns your combat pets.")
    Entry(O, "performance", TurnName("Performance", function() return ME.Performance and ME.Performance:IsShown() end),
        "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_infoAndPluginBars.dds", TogglePerformance,
        function() return "Shows or hides " .. ME:TipName("Performance") .. ", your FPS and ping on screen." end)

    local W = "allinone_ww"
    for n = 1, MAX_WW_SETUPS do
        Entry(W, "setup" .. n, "Setup " .. n, "AllinOne/Textures/Builds/build" .. n .. ".dds",
            function() local ww = Wardrobe() if ww then ww.LoadSetupCurrent(n, false) end end,
            "Loads setup " .. n .. " from the page you have open in Wizard's Wardrobe.",
            function() return Wardrobe() ~= nil and n <= WardrobeSetups() end)
    end
    Entry(W, "previous", "Previous Setup", "EsoUI/Art/Buttons/large_leftArrow_over.dds",
        function() local ww = Wardrobe() if ww and ww.LoadSetupAdjacent then ww.LoadSetupAdjacent(-1) end end,
        "Loads the setup before the one you're using in Wizard's Wardrobe.",
        function() return Wardrobe() ~= nil end)
    Entry(W, "next", "Next Setup", "EsoUI/Art/Buttons/large_rightArrow_over.dds",
        function() local ww = Wardrobe() if ww and ww.LoadSetupAdjacent then ww.LoadSetupAdjacent(1) end end,
        "Loads the setup after the one you're using in Wizard's Wardrobe.",
        function() return Wardrobe() ~= nil end)
end

--------------------------------------------------
-- Reform Events
--------------------------------------------------
local function OnMemberLeft(_, _, reason, isLocalPlayer, isLeader, displayName)
    if reason ~= GROUP_LEAVE_REASON_DISBAND or not isLeader then return end
    local now = GetGameTimeMilliseconds()
    if isLocalPlayer then
        if reform.members and now - reform.time < REFORM_WINDOW_MS then
            zo_callLater(function() InviteNext(1) end, INVITE_GAP_MS)
        else
            reform.members = nil
        end
    else
        reform.leader, reform.leaderTime = displayName, now
    end
end

local function OnInvite(_, _, inviterDisplayName)
    if not reform.leader or inviterDisplayName ~= reform.leader then return end
    if GetGameTimeMilliseconds() - reform.leaderTime > REFORM_WINDOW_MS then return end
    reform.leader = nil
    AcceptGroupInvite()
end

local function RegisterDialog()
    ZO_Dialogs_RegisterCustomDialog(EVENT_NAME .. "_Reform", {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title       = { text = "Reform Group" },
        mainText    = { text = "Break up your group and invite everyone back?" },
        buttons     = {
            { text = SI_DIALOG_CONFIRM, callback = ReformNow },
            { text = SI_DIALOG_CANCEL },
        },
    })
end

--------------------------------------------------
-- Host
--------------------------------------------------
local host = {
    Title        = function() return "All In One" end,
    IsOn         = function() return SV().wheelEnabled == true end,
    Slots        = SlotCount,
    Location     = function() return SV().wheelLocation end,
    Account      = AccountRoot,
    Character    = CharRoot,
}

--------------------------------------------------
-- Settings
--------------------------------------------------
local function IsOff() return SV().wheelEnabled ~= true end

local function IconText(icon, text)
    return zo_iconTextFormat(icon, 32, 32, text)
end

local function SlotEntry(slot)
    local lib = Lib()
    local key, isChar = lib:WheelSlot(slot)
    return lib:WheelFind(key), isChar
end

local function Assign(slot, key)
    Lib():WheelSetSlot(slot, key)
    local window = LibUser562 and LibUser562.window
    if window and window.PopPage then window.PopPage() end
    RefreshPanel()
end

local CHAR_NOTE = "Only this character has it in this slot. Your other characters keep their own."

local function WheelSample(slot)
    return function() return Lib():WheelSlotCount(), slot end
end

local function PickerOptions(slot)
    local lib = Lib()
    local sample = WheelSample(slot)
    local current = SlotEntry(slot)
    local currentKey = current and current.key
    local options = {
        {
            type    = "button",
            name    = IconText(EMPTY_ICON, "Empty"),
            tooltip     = "Clears this slot.",
            sampleWheel = sample,
            func        = function() Assign(slot, nil) end,
        },
    }
    for _, group in ipairs(lib:WheelGroups()) do
        options[#options + 1] = { type = "header", name = group.name }
        for _, entry in ipairs(group.entries) do
            local key = entry.key
            local name = lib:WheelEntryName(entry)
            if key == currentKey then name = ME:TipGood(name) end
            local tip = lib:WheelEntryDescription(entry)
            if entry.perCharacter then tip = tip .. "\n\n" .. CHAR_NOTE end
            if key == currentKey then tip = tip .. "\n\n" .. ME:TipGood("In this slot now.") end
            options[#options + 1] = {
                type        = "button",
                name        = IconText(lib:WheelEntryIcon(entry), name),
                tooltip     = tip,
                sampleWheel = sample,
                func        = function() Assign(slot, key) end,
            }
        end
    end
    return options
end

local function SlotOption(slot)
    return {
        type    = "submenu",
        name    = function()
            local entry = SlotEntry(slot)
            return "Slot " .. slot .. ": " .. (entry and Lib():WheelEntryName(entry) or "Empty")
        end,
        icon    = function()
            local entry = SlotEntry(slot)
            return entry and Lib():WheelEntryIcon(entry) or EMPTY_ICON
        end,
        tooltip = function()
            local entry, isChar = SlotEntry(slot)
            local pick = "Press " .. ME:ActionButton("UI_SHORTCUT_PRIMARY", "A") .. " to pick what goes in this slot."
            if not entry then return "This slot is empty.\n\n" .. pick end
            local text = Lib():WheelEntryDescription(entry)
            if isChar then text = text .. "\n\n" .. CHAR_NOTE end
            return text .. "\n\n" .. pick
        end,
        sampleWheel = WheelSample(slot),
        disabled    = IsOff,
        options     = function() return PickerOptions(slot) end,
    }
end

local mainCache = {}

local function MainOptions()
    local count = Lib():WheelSlotCount()
    if mainCache.count == count then return mainCache.options end
    local options = {
        {
            type    = "toggle",
            name    = "Enabled",
            preset  = "YES_NO",
            default = DEFAULTS.wheelEnabled,
            tooltip = "Adds your own page to the quickslot wheel.\n\n"
                   .. "Every slot starts empty. Pick what goes in each slot below. Builds only go on the character that picked them, everything else is shared by all your characters.\n\n"
                   .. ME:DefaultTip("No"),
            getFunc = function() return SV().wheelEnabled end,
            setFunc = function(val)
                SV().wheelEnabled = val
                Lib():WheelRefresh()
            end,
        },
        {
            type     = "dropdown",
            name     = "Wheel Location",
            choices  = function() return Lib():WheelLocations() end,
            default  = DEFAULTS.wheelLocation,
            tooltip  = function()
                return "Where your page shows when you switch pages on the quickslot wheel. The wheel still opens on "
                    .. GetString("SI_HOTBARCATEGORY", HOTBAR_CATEGORY_QUICKSLOT_WHEEL) .. " first.\n\n"
                    .. ME:DefaultTip("After " .. GetString("SI_HOTBARCATEGORY", HOTBAR_CATEGORY_EMOTE_WHEEL))
            end,
            disabled = IsOff,
            getFunc  = function() return SV().wheelLocation end,
            setFunc  = function(val)
                SV().wheelLocation = val
                Lib():WheelRefresh()
            end,
        },
        {
            type     = "slider",
            name     = "Slots",
            min      = LibUser562.WHEEL_MIN_SLOTS, max = LibUser562.WHEEL_MAX_SLOTS, step = 1,
            default  = DEFAULTS.wheelSlots,
            sampleWheel = function() return Lib():WheelSlotCount() end,
            tooltip  = "How many slots your page on the quickslot wheel has, from 1 to 16. Slot 1 is at the top, then they go clockwise.\n\n"
                    .. ME:TipWarn("Lowering it hides the last slots, it doesn't clear them. Raise it again to get them back.") .. "\n\n"
                    .. ME:DefaultTip(DEFAULTS.wheelSlots),
            disabled = IsOff,
            getFunc  = SlotCount,
            setFunc  = function(val)
                AccountRoot()
                SV().wheelSlots = val
                Lib():WheelRefresh()
                RefreshPanel()
            end,
        },
        { type = "header", name = "Your Slots" },
    }
    for slot = 1, count do options[#options + 1] = SlotOption(slot) end
    mainCache.count, mainCache.options = count, options
    return options
end

function WH:GetOptions()
    if not self.submenu then
        self.submenu = {
            type    = "submenu",
            name    = "Wheel",
            icon    = SUBMENU_ICON,
            tooltip = function()
                return "Adds your own page to the quickslot wheel, so you can do things with one button, like:\n"
                    .. ME:Bullets({ "Leave your group or instance", "Travel home", "Load a build" }) .. "\n\n"
                    .. "Hold " .. ME:ActionButton("ACTION_BUTTON_9", "UP") .. " to open the quickslot wheel, "
                    .. "then switch pages until you see All In One."
            end,
            options = MainOptions,
        }
    end
    return { self.submenu }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function WH:Init()
    local lib = Lib()
    if not (lib and lib.WheelHost) then return end
    lib:WheelHost(host)
    self:RegisterEntries()
    RegisterDialog()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GROUP_MEMBER_LEFT, OnMemberLeft)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GROUP_INVITE_RECEIVED, OnInvite)
end

function WH:OnReset()
    local lib = Lib()
    if lib and lib.WheelRefresh then lib:WheelRefresh() end
end

ME:RegisterFeature(WH)
