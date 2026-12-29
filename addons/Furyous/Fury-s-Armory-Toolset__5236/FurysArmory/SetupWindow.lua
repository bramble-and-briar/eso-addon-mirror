-- Fury's Armory Toolset: Set up my bases: its window, opening it and offering it. See Setup.lua.

local A = FurysArmory
local I = A.setupInner
local T, EVENTS, MAX_BUTTONS, buttons, S, SlotName = I.T, I.EVENTS, I.MAX_BUTTONS, I.buttons, I.S, I.SlotName
local IsBlankSlot, Steps, OnRestored, OnSaved, Start = I.IsBlankSlot, I.Steps, I.OnRestored, I.OnSaved, I.Start
local SetButtons, DrawBase, DrawPassives, DrawPlan, DrawDone = I.SetButtons, I.DrawBase, I.DrawPassives, I.DrawPlan, I.DrawDone
local AutoAct = I.AutoAct

local win, built, stepLabels

local MAX_STEPS = 16
local W, LEFT_W = 900, 270
local listening = false
local function ArmoryStale() return ARMORY_KEYBOARD_FRAGMENT:IsShowing() and GetInteractionType() ~= INTERACTION_ARMORY end

local function Current(steps)
    for i, step in ipairs(steps) do
        if not step.done then return i, step end
    end
    return #steps, steps[#steps]
end

local function DrawBackup()
    I.header:SetText(GetString(SI_FURYSARMORY_SETUP_S_BACKUP))
    I.body:SetText(GetString(SI_FURYSARMORY_SETUP_BACKUP_TEXT))
    I.lines:SetText("")
    SetButtons({ { text = GetString(SI_FURYSARMORY_SETUP_START), tip = GetString(SI_FURYSARMORY_SETUP_START_TIP),
        click = function() Start() I.Refresh() end } })
end

function I.Refresh()
    if not built or win:IsHidden() then return end
    -- an armory list with no armory behind it: close it, so opening it again links it back
    if ArmoryStale() and not I.busy then
        SCENE_MANAGER:Hide("armoryKeyboard")
        A.Msg(GetString(SI_FURYSARMORY_SETUP_ARMORY_REOPEN))
    end
    local steps = Steps()
    local at, step = Current(steps)
    for i = 1, MAX_STEPS do
        local label, st = stepLabels[i], steps[i]
        if st then
            local mark = st.done and "|t18:18:EsoUI/Art/Buttons/checkbox_checked.dds|t "
                or "|t18:18:EsoUI/Art/Buttons/checkbox_unchecked.dds|t "
            label:SetText(mark .. i .. ". " .. st.name)
            label:SetColor((st.done and T().GOOD or (i == at and T().TEXT or T().MUTED)):UnpackRGBA())
            label:SetHidden(false)
        else
            label:SetHidden(true)
        end
    end
    if not S() or step.key == "backup" then DrawBackup()
    elseif step.key == "early" or step.key == "base" then DrawBase(step)
    elseif step.key == "passives" then DrawPassives()
    elseif step.key == "plan" then DrawPlan()
    else DrawDone() end
    AutoAct(step)
end

local function OnArmory(_, newState)
    if newState == SCENE_FRAGMENT_SHOWN then
        zo_callLater(I.Refresh, 800)   -- the armory is busy for a moment right as it opens
    elseif newState == SCENE_FRAGMENT_HIDDEN then
        I.Refresh()
    end
end

local function SetListening(on)
    if on == listening then return end
    listening = on
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, OnRestored)
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_ARMORY_BUILD_SAVE_RESPONSE, OnSaved)
        EVENT_MANAGER:RegisterForUpdate(EVENTS, 1000, I.Refresh)
        ARMORY_KEYBOARD_FRAGMENT:RegisterCallback("StateChange", OnArmory)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_ARMORY_BUILD_RESTORE_RESPONSE)
        EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_ARMORY_BUILD_SAVE_RESPONSE)
        EVENT_MANAGER:UnregisterForUpdate(EVENTS)
        ARMORY_KEYBOARD_FRAGMENT:UnregisterCallback("StateChange", OnArmory)
    end
end

function A.SetupMoved()
    if built then A.SV().setupSpot = { x = zo_round(win:GetLeft()), y = zo_round(win:GetTop()) } end
end

local function Build()
    if built then return end
    built = true
    win = FurysArmorySetup
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"), GetString(SI_FURYSARMORY_SETUP_CLOSE_TIP))
    local intro = win:GetNamedChild("Intro")
    stepLabels = {}
    for i = 1, MAX_STEPS do
        local label = WINDOW_MANAGER:CreateControl("FurysArmorySetupStep" .. i, win, CT_LABEL)
        label:SetFont(T().FONT_BODY)
        label:SetDimensions(LEFT_W - 10, 28)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetAnchor(TOPLEFT, intro, BOTTOMLEFT, 0, 14 + (i - 1) * 30)
        stepLabels[i] = label
    end
    I.header = WINDOW_MANAGER:CreateControl("FurysArmorySetupHeader", win, CT_LABEL)
    I.header:SetFont(T().FONT_SECTION)
    I.header:SetColor(T().BLUE:UnpackRGBA())
    -- One anchor and a width
    I.header:SetAnchor(TOPLEFT, intro, BOTTOMLEFT, LEFT_W + 10, 10)
    I.header:SetWidth(W - LEFT_W - 70)
    I.header:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    I.header:SetMaxLineCount(1)
    I.body = WINDOW_MANAGER:CreateControl("FurysArmorySetupBody", win, CT_LABEL)
    I.body:SetFont(T().FONT_BODY)
    I.body:SetColor(T().SUB:UnpackRGBA())
    I.body:SetAnchor(TOPLEFT, I.header, BOTTOMLEFT, 0, 8)
    I.body:SetWidth(W - LEFT_W - 70)
    I.lines = WINDOW_MANAGER:CreateControl("FurysArmorySetupLines", win, CT_LABEL)
    I.lines:SetFont(T().FONT_BODY)
    I.lines:SetColor(T().TEXT:UnpackRGBA())
    I.lines:SetAnchor(TOPLEFT, I.body, BOTTOMLEFT, 0, 14)
    I.lines:SetWidth(W - LEFT_W - 70)
    I.buttonBar = WINDOW_MANAGER:CreateControl("FurysArmorySetupButtons", win, CT_CONTROL)
    I.buttonBar:SetDimensions(W - LEFT_W - 70, 30)
    I.buttonBar:SetAnchor(TOPLEFT, I.lines, BOTTOMLEFT, 0, 16)
    for i = 1, MAX_BUTTONS do
        local b = T().Button("FurysArmorySetupButton" .. i, win, "", function(self) if self.furyClick then self.furyClick() end end)
        b:SetHeight(30)
        T().Tip(b, function() return b.furyTip end)
        buttons[i] = b
    end
    local close = T().Button("FurysArmorySetupLater", win, GetString(SI_FURYSARMORY_SETUP_CLOSE), function() A.HideSetup() end,
        GetString(SI_FURYSARMORY_SETUP_CLOSE_TIP))
    T().FitButton(close, 160)
    close:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -16)
    T().SkinAll(win)
    local spot = A.SV().setupSpot
    if spot then
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    end
end

-- The armory slot a new base can go into: a never saved slot first, else one holding a full build
-- (skill points spent; a base holds none). Returns slot, full (true when it holds a build).
local function UsedAsBase(b, protected)
    return (protected or A.ProtectedSlots())[b] == true
end

-- /farmory slots: what "Save as a new base" thinks of each armory slot.
function A.SlotReport()
    local protected = A.ProtectedSlots()
    for b = 1, GetNumUnlockedArmoryBuilds() do
        local what
        if IsBlankSlot(b) then what = GetString(SI_FURYSARMORY_SLOTS_BLANK)
        elseif UsedAsBase(b, protected) then what = GetString(SI_FURYSARMORY_SLOTS_USED)
        elseif A.SlotSkillPoints(b) > 0 then what = GetString(SI_FURYSARMORY_SLOTS_BUILD)
        else what = GetString(SI_FURYSARMORY_SLOTS_SPARE) end
        local mundus = A.SlotMundus(b)
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SLOTS_LINE), b, SlotName(b), A.CurseName(GetArmoryBuildCurseType(b)),
            #mundus > 0 and A.MundusText(mundus) or GetString(SI_FURYSARMORY_NONE), A.SlotSkillPoints(b), what))
    end
end

-- Last, a base slot (nothing spent) that no variation uses, also after a confirm. Third return: "base"
-- for such a slot.
function A.NewBaseSlot()
    local full, spare
    local protected = A.ProtectedSlots()
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if IsBlankSlot(b) then return b, false end
        if not UsedAsBase(b, protected) then
            if A.SlotSkillPoints(b) > 0 then
                full = full or b
            else
                spare = spare or b
            end
        end
    end
    if full then return full, true, "build" end
    if spare then return spare, true, "base" end
end

-- Opens the base guide for this one base (curse + mundus), then back to loading the variation.
-- Whether a full copy of the armory build of this name (lower case) is kept as a variation.
local function HasFullCopy(low)
    for _, var in pairs(A.Char().vars) do
        if var.fromArmory and var.snap and not var.snap.partial
           and (zo_strlower(var.name) == low or zo_strlower(var.name) == low .. " (armory)") then
            return true
        end
    end
    return false
end

function A.SetupOneBase(curse, mundus, loadId)
    local slot, full, kind = A.NewBaseSlot()
    if not slot then return end
    local base = { curse = curse, mundus = mundus }
    local function Go()
        Start(true)
        local s = S()
        -- one base only: no extra "your curse first" save into the same slot or for the same curse
        if s.early and (s.early.curse == curse or s.early.slot == slot) then s.early = nil end
        s.oneBase, s.loadId = true, loadId
        s.plan = { { curse = curse, mundus = mundus, slot = slot, names = { (A.Var(loadId) or {}).name } } }
        A.ShowSetup()
    end
    if full then
        local ask = kind == "base" and GetString(SI_FURYSARMORY_NEWBASE_ASK_BASE) or GetString(SI_FURYSARMORY_NEWBASE_ASK)
        local text = zo_strformat(ask, slot, SlotName(slot), A.BaseText(base))
        -- The copy kept of a full build has no passives unless that build was loaded at the armory
        -- once (A.KeepArmoryFull). Say so before it is gone.
        if kind ~= "base" and not HasFullCopy(zo_strlower(SlotName(slot))) then
            text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_NEWBASE_ASK_PASSIVES), SlotName(slot))
        end
        T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE), text, GetString(SI_FURYSARMORY_NEWBASE_BTN), Go)
    else
        Go()
    end
end

function A.ShowSetup()
    if not A.IsOn() then return end
    Build()
    -- a wait from before a reload is over
    local s = S()
    if s and not I.busy then s.passWait = nil end
    -- The guide is the only Fury's Armory Toolset window left open (a load that is running keeps its
    -- checklist)
    A.HideWalkthrough()
    A.CloseWindowKeepMouse()
    A.HideBankSide()
    A.HideSetWindows()
    A.HideCopy()
    A.HideHubImport()
    A.HideLines()
    if not A.IsLoading() then A.HideChecklist() end
    win:SetHidden(false)
    SetListening(true)
    I.Refresh()
end

-- done: the guide was finished, not just closed. Opened from Start here, that window comes back: on
-- its next step when the guide is done, else on the step it left.
function A.HideSetup(done)
    if not built then return end
    win:SetHidden(true)
    SetListening(false)
    local back = A.walkBack
    A.walkBack = nil
    if back then A.ShowWalkthrough(done == true and back + 1 or back) end
end

-- Per character, not once per PC. The first time the window opens on a character with no variations
-- yet, Start here opens. The next time (or the first time, on a character that has variations), the
-- bases guide is offered once.
function A.OfferSetup()
    local c = A.Char()
    if not c.startShown then
        c.startShown = true
        if next(c.vars or {}) == nil then
            zo_callLater(function() A.ShowWalkthrough() end, 500)
            return
        end
    end
    if c.setupOffered or c.setup then return end
    c.setupOffered = true
    A.SV().setupOffered = true
    zo_callLater(function()
        T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE), GetString(SI_FURYSARMORY_SETUP_OFFER_TEXT),
            GetString(SI_FURYSARMORY_SETUP_START),
            function() A.ShowSetup() end)
    end, 500)
end
