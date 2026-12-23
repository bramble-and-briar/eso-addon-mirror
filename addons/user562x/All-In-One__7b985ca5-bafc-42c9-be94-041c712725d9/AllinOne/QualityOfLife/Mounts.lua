local ME = AllinOne
local QoL = ME.QualityOfLife
local Shared = QoL.share

--------------------------------------------------
-- Config
--------------------------------------------------
QoL.mountChoices = {
    { name = "Use",  value = "use"  },
    { name = "Open", value = "open" },
    { name = "Talk", value = "talk" },
    { name = "Activate", value = "activate" },
}

Shared.MOUNT_KEYS = { use = "qolMountUse", open = "qolMountOpen", talk = "qolMountTalk", activate = "qolMountActivate" }

Shared.MOUNT_ACTIONS = {
    use  = SI_GAMECAMERAACTIONTYPE5,
    open = SI_GAMECAMERAACTIONTYPE13,
    talk = SI_GAMECAMERAACTIONTYPE2,
    activate = SI_BINDING_NAME_RIGHT_MOUSE_IN_WORLD,
}

--------------------------------------------------
-- Stay Mounted
--------------------------------------------------
local function MountAllowed()
    local action = GetGameCameraInteractableActionInfo()
    if type(action) ~= "string" or action == "" then return false end
    local sv = Shared.SV()
    for value, key in pairs(Shared.MOUNT_KEYS) do
        if sv[key] and Shared.MOUNT_ACTIONS[value] and action == GetString(Shared.MOUNT_ACTIONS[value]) then return true end
    end
    return false
end

local function BlockInteract()
    if not Shared.SV().qolStayMounted or not IsMounted() then return false end
    return not MountAllowed()
end

function Shared.HookMount()
    if Shared.hooked.mount or not RETICLE then return end
    if type(RETICLE.GetInteractPromptVisible) ~= "function" or type(RETICLE.UpdateInteractText) ~= "function" then return end
    ZO_PreHook(RETICLE, "GetInteractPromptVisible", function()
        return BlockInteract()
    end)
    ZO_PostHook(RETICLE, "UpdateInteractText", function(self)
        if not (self.interact and not self.interact:IsHidden()) then return end
        if not BlockInteract() then return end
        if self.additionalInfo then
            self.additionalInfo:SetHidden(false)
            self.additionalInfo:SetText(Shared.BLOCKED_TEXT)
        end
        if self.interactKeybindButton then
            self.interactKeybindButton:SetEnabled(false)
        end
    end)
    Shared.hooked.mount = true
end

--------------------------------------------------
-- Riding Reminder
--------------------------------------------------
local function RidingLeft()
    if not GetRidingStats then return false end
    local inventory, inventoryMax, stamina, staminaMax, speed, speedMax = GetRidingStats()
    return (inventory or 0) < (inventoryMax or 0)
        or (stamina or 0) < (staminaMax or 0)
        or (speed or 0) < (speedMax or 0)
end

local function Announce(text)
    ME:Chat(ME:ChatPrefix(Shared.RIDING_FEATURE) .. text)
end

function Shared.CurrencyIcon(currency)
    if not currency then return "" end
    local data = rawget(_G, "ZO_CURRENCIES_DATA")
    local entry = type(data) == "table" and data[currency]
    if type(entry) == "table" and type(entry.keyboardTexture) == "string" and entry.keyboardTexture ~= "" then
        return ME:Icon(entry.keyboardTexture)
    end
    local ok, icon = pcall(ZO_Currency_GetPlatformFormattedCurrencyIcon, currency)
    if ok and type(icon) == "string" and icon ~= "" then return icon .. " " end
    return ""
end

function QoL:CheckRiding()
    EVENT_MANAGER:UnregisterForUpdate(Shared.RIDING_NAME)
    if not (Shared.active and Shared.ridingWatch and GetTimeUntilCanBeTrained) or not RidingLeft() then
        Shared.ridingShown = false
        return
    end
    local wait = GetTimeUntilCanBeTrained() or 0
    if wait <= 0 then
        if not Shared.ridingShown then
            Shared.ridingShown = true
            Announce(ME:Icon(Shared.RIDING_ICON) .. "Lesson ready.")
        end
        return
    end
    Shared.ridingShown = false
    EVENT_MANAGER:RegisterForUpdate(Shared.RIDING_NAME, zo_min(wait + 1000, Shared.RIDING_MAX_MS), function()
        QoL:CheckRiding()
    end)
end

local function OnRidingImproved()
    Shared.ridingShown = false
    zo_callLater(function() QoL:CheckRiding() end, 1000)
end

function QoL:WatchRiding(on)
    if on == Shared.ridingWatch then
        if on then self:CheckRiding() end
        return
    end
    Shared.ridingWatch = on
    if on then
        EVENT_MANAGER:RegisterForEvent(Shared.RIDING_NAME, EVENT_RIDING_SKILL_IMPROVEMENT, OnRidingImproved)
        self:CheckRiding()
    else
        EVENT_MANAGER:UnregisterForEvent(Shared.RIDING_NAME, EVENT_RIDING_SKILL_IMPROVEMENT)
        EVENT_MANAGER:UnregisterForUpdate(Shared.RIDING_NAME)
        Shared.ridingShown = false
    end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function QoL:MountOptions()
    local defaults = self.defaults

    local function MountOff() return not Shared.SV().qolStayMounted end

    return {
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
            default  = Shared.ChecklistDefault(self.mountChoices, Shared.MOUNT_KEYS),
            details  = "Prompts that still work while you're riding:\n" .. ME:Bullets({
                        "Use: things you use, like levers and shrines",
                        "Open: things you open, like doors",
                        "Talk: characters you can talk to",
                        "Activate: prompts that say Activate",
                    }) .. "\n\n" .. ME:DefaultTip("None"),
            disabled = MountOff,
            getFunc  = function() return Shared.ChecklistGet(QoL.mountChoices, Shared.MOUNT_KEYS) end,
            setFunc  = function(values) Shared.ChecklistSet(values, Shared.MOUNT_KEYS) end,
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
end
