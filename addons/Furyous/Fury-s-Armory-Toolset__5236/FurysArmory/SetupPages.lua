-- Fury's Armory Toolset: Set up my bases: what each step shows. See Setup.lua.

local A = FurysArmory
local I = A.setupInner
local T, MAX_BUTTONS, buttons, autoFailed, S, CooldownLeft = I.T, I.MAX_BUTTONS, I.buttons, I.autoFailed, I.S, I.CooldownLeft
local ArmoryOpen, SlotName, IsBlankSlot, CurseSource = I.ArmoryOpen, I.SlotName, I.IsBlankSlot, I.CurseSource
local SpentChampion, MakePlan, PassiveSlots, NextPassive = I.SpentChampion, I.MakePlan, I.PassiveSlots, I.NextPassive
local BaseLines, Restore, SaveBase = I.BaseLines, I.Restore, I.SaveBase

local CURE_SEARCH = GetString(SI_FURYSARMORY_VAMPIRE_WEREWOLF_CURE)
local function Hex(color) return "|c" .. color:ToHex() end
local function Paint(text, color) return Hex(color) .. text .. "|r" end

local function ClearPoints()
    if I.busy or I.job then return end
    local text = GetString(SI_FURYSARMORY_SETUP_CLEAR_ASK)
    if SpentChampion() > 0 then
        text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_CLEAR_ASK_CP), LibFury.Num(GetChampionRespecCost()))
    end
    T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE), text, GetString(SI_FURYSARMORY_SETUP_CLEAR_YES), function()
        if I.busy or I.job then return end
        I.busy, I.job = "clear", {}
        I.ClearNext()
    end)
end

-- Starting, and the variation of what you had on. With oneBase an unfinished guide is put aside and
-- comes back when this one base is done (s.resume).
-- The slot a carried curse is saved to first: a blank one, else the build loaded last, else the last.
local function EarlySlot(c)
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if IsBlankSlot(b) then return b end
    end
    local builds = 0
    if c.lastArmory then builds = GetNumUnlockedArmoryBuilds() end
    for b = 1, builds do
        if SlotName(b) == c.lastArmory then return b end
    end
    return GetNumUnlockedArmoryBuilds()
end

local function Start(oneBase)
    local c = A.Char()
    local old = c.setup
    local s = { started = true, passDone = {}, passSkip = {} }
    c.setup = s
    if oneBase and old then
        if old.oneBase then
            s.resume = old.resume
        elseif old.started and not old.finished then
            s.resume = old
        end
        if old.oneBase then old.resume = nil end
    end
    A.BackupArmory(true)
    A.ArmoryToVariations()
    if oneBase then
        local now = A.Capture()
        for id, var in pairs(c.vars) do
            local snap = var.snap
            if snap and not snap.partial and not snap.hubGear and not snap.anyBase and #A.Changes(snap, now) == 0 then
                s.beforeId = id
                break
            end
        end
    end
    if not s.beforeId then
        -- what you have on now, every passive included
        -- an earlier "Before base setup" is never replaced (a second run would overwrite it with a
        -- character that has no points left): the new one gets a number
        local name = GetString(SI_FURYSARMORY_SETUP_BEFORE_NAME)
        local taken = {}
        for _, var in pairs(c.vars) do taken[var.name] = true end
        local try, n = name, 1
        while taken[try] do
            n = n + 1
            try = name .. " " .. n
        end
        local id = c.nextId
        c.nextId = id + 1
        c.vars[id] = { name = try, snap = A.Capture(), at = os.time(), keep = "bag" }
        s.beforeId = id
    end
    -- a curse you carry that no armory build holds: its base comes first
    local live = GetPlayerCurseType()
    if live ~= CURSE_TYPE_NONE and not CurseSource(live) then
        s.early = { curse = live, mundus = A.LiveMundus(), slot = EarlySlot(c) }
    end
    A.RefreshWindow()
end

local function UsePlan()
    local s = S()
    s.plan = MakePlan()
    s.cleared = nil
end

-- The window
local function SetButtons(list)
    for i = 1, MAX_BUTTONS do
        local b, spec = buttons[i], list[i]
        if spec then
            b:SetText(spec.text)
            b.furyTip = spec.tip
            b.furyClick = spec.click
            b:SetEnabled(spec.enabled ~= false)
            T().FitButton(b, 120)
            b:SetHidden(false)
        else
            b:SetHidden(true)
        end
    end
    -- Buttons wrap to a new row when the row is full
    local x, y, maxW = 0, 0, I.buttonBar:GetWidth()
    for i = 1, MAX_BUTTONS do
        local b = buttons[i]
        if not b:IsHidden() then
            local w = b:GetWidth()
            if x > 0 and x + w > maxW then x, y = 0, y + 38 end
            b:ClearAnchors()
            b:SetAnchor(TOPLEFT, I.buttonBar, TOPLEFT, x, y)
            x = x + w + 8
        end
    end
end

local function HallWay(tip)
    return { text = GetString(SI_FURYSARMORY_TRAVEL_TO_NUBER_GUILD_HALL), enabled = A.HallHere(),
             tip = GetString(A.HallHere() and tip or SI_FURYSARMORY_HALL_NA_ONLY), click = A.VisitHall }
end

-- Every way to an armory station: your armory assistant (if you have one) and the nUber guild hall.
local function ArmoryWays(specs)
    local id = A.ArmoryHelperOwned()
    if id then
        specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SUMMON_ARMORY_ASSISTANT), tip = GetString(SI_FURYSARMORY_SETUP_SUMMON_TIP),
                              click = function() A.CallAssistant(id) end }
    end
    specs[#specs + 1] = HallWay(SI_FURYSARMORY_SETUP_HALL_ARMORY_TIP)
end

local function ArmoryWhere()
    return "\n\n" .. GetString(A.HallHere() and SI_FURYSARMORY_SETUP_ARMORY_WHERE or SI_FURYSARMORY_SETUP_ARMORY_WHERE_AWAY)
end

local function LineText(list)
    local out = {}
    for _, l in ipairs(list) do
        if l.done then
            out[#out + 1] = Paint("|t18:18:EsoUI/Art/Buttons/checkbox_checked.dds|t " .. l.text, T().GOOD)
        elseif l.now then
            out[#out + 1] = Paint("|t18:18:EsoUI/Art/Buttons/checkbox_unchecked.dds|t " .. l.text, T().TEXT)
        else
            out[#out + 1] = Paint("|t18:18:EsoUI/Art/Buttons/checkbox_unchecked.dds|t " .. l.text, T().MUTED)
        end
    end
    return table.concat(out, "\n")
end

local function DrawBase(step)
    local base, early = step.base, step.key == "early"
    if early then
        I.header:SetText(step.name)
        local text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_EARLY_TEXT), A.CurseName(base.curse), base.slot, SlotName(base.slot))
        if not IsBlankSlot(base.slot) then
            text = text .. " " .. GetString(SI_FURYSARMORY_SETUP_EARLY_LOST)
        end
        I.body:SetText(text)
    else
        I.header:SetText(step.name)
        I.body:SetText(zo_strformat(GetString(SI_FURYSARMORY_SETUP_BASE_TEXT), base.slot))
    end
    local list = BaseLines(base, early)
    local now
    for _, l in ipairs(list) do if l.now then now = l break end end
    local text = LineText(list)
    if now and now.need == CURSE_TYPE_VAMPIRE then
        text = text .. "\n\n" .. GetString(SI_FURYSARMORY_SETUP_VAMP_HOW)
    elseif now and now.need == CURSE_TYPE_WEREWOLF then
        text = text .. "\n\n" .. GetString(SI_FURYSARMORY_SETUP_WW_HOW)
    end
    local specs = {}
    if now and now.key == "curse" then
        if now.src then
            if ArmoryOpen() then
                specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_BTN), now.src),
                    tip = GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_TIP),
                                      click = function() autoFailed[now.src] = nil Restore(now.src) end, enabled = not I.busy }
            else
                ArmoryWays(specs)
                text = text .. ArmoryWhere()
            end
        elseif now.cure then
            specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_OPEN_CROWN_STORE),
                tip = GetString(SI_FURYSARMORY_OPENS_THE_CROWN_STORE_SEARCHED_FOR),
                                  click = function() ShowMarketAndSearch(CURE_SEARCH, MARKET_OPEN_OPERATION_DIRECT) end }
        end
    elseif now and now.key == "mundus" and now.src then
        if ArmoryOpen() then
            specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_BTN), now.src),
                tip = GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_TIP),
                                  click = function() autoFailed[now.src] = nil Restore(now.src) end, enabled = not I.busy }
        else
            ArmoryWays(specs)
            text = text .. ArmoryWhere()
        end
    elseif now and now.key == "mundus" then
        specs[#specs + 1] = HallWay(SI_FURYSARMORY_TRAVELS_TO_FURY_S_GUILD_HALL)
    elseif now and now.key == "points" and now.src then
        if ArmoryOpen() then
            specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_BTN), now.src),
                tip = GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_TIP),
                                  click = function() autoFailed[now.src] = nil Restore(now.src) end, enabled = not I.busy }
        else
            ArmoryWays(specs)
            text = text .. ArmoryWhere()
        end
    elseif now and now.key == "points" then
        local label = GetString(SI_FURYSARMORY_SETUP_CLEAR_BTN)
        if I.job and I.job.waitUntil then label = GetString(SI_FURYSARMORY_SETUP_CLEAR_WAIT) end
        specs[#specs + 1] = { text = label, tip = GetString(SI_FURYSARMORY_SETUP_CLEAR_TIP), click = ClearPoints, enabled = not I.busy
            and not I.job }
    elseif now and now.key == "save" then
        specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVE_BTN), base.slot),
            tip = GetString(SI_FURYSARMORY_SETUP_SAVE_TIP),
                              click = function() SaveBase(base) end, enabled = not I.busy and ArmoryOpen() }
        if not ArmoryOpen() then
            ArmoryWays(specs)
            text = text .. ArmoryWhere()
        end
    end
    specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_SKIP_BASE), tip = GetString(SI_FURYSARMORY_SETUP_SKIP_BASE_TIP),
                          click = function() base.skip = true I.Refresh() end }
    I.lines:SetText(text)
    SetButtons(specs)
end

local function DrawPassives()
    local s = S()
    I.header:SetText(GetString(SI_FURYSARMORY_SETUP_S_PASSIVES))
    local text = GetString(SI_FURYSARMORY_SETUP_PASS_TEXT)
    local nextSlot = NextPassive()
    if nextSlot then
        if s.passWait then
            text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_READING), s.passWait)
        elseif not ArmoryOpen() then
            text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_OPEN), nextSlot)
        elseif CooldownLeft() > 0 then
            text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_COOLDOWN), nextSlot)
        end
    end
    I.body:SetText(text)
    local list = {}
    for _, b in ipairs(PassiveSlots()) do
        local l = { text = SlotName(b) }
        if s.passDone[b] then
            l.done, l.text = true, zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_ROW_DONE), b, SlotName(b))
        elseif s.passSkip[b] then
            l.done, l.text = true, zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_ROW_SKIP), b, SlotName(b))
        elseif b == nextSlot then
            l.now, l.text = true, zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_ROW_NEXT), b, SlotName(b))
        else
            l.text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_PASS_ROW_WAIT), b, SlotName(b))
        end
        list[#list + 1] = l
    end
    local specs = {}
    if nextSlot and not ArmoryOpen() then
        ArmoryWays(specs)
        I.lines:SetText(LineText(list) .. ArmoryWhere())
    else
        I.lines:SetText(LineText(list))
    end
    if nextSlot and ArmoryOpen() and autoFailed[nextSlot] then
        specs[#specs + 1] = { text = zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_BTN), nextSlot),
            tip = GetString(SI_FURYSARMORY_SETUP_LOAD_SLOT_TIP),
                              click = function() autoFailed[nextSlot] = nil I.Refresh() end, enabled = not I.busy }
    end
    if nextSlot then
        specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_SKIP_BUILD), tip = GetString(SI_FURYSARMORY_SETUP_SKIP_BUILD_TIP),
                              click = function() s.passSkip[nextSlot] = true I.Refresh() end, enabled = s.passWait == nil }
    end
    SetButtons(specs)
end

local function DrawPlan()
    local s = S()
    I.header:SetText(GetString(SI_FURYSARMORY_SETUP_S_PLAN))
    local plan = MakePlan()
    if #plan == 0 then
        I.body:SetText(GetString(SI_FURYSARMORY_SETUP_PLAN_NONE))
        I.lines:SetText("")
        SetButtons({})
        return
    end
    I.body:SetText(GetString(SI_FURYSARMORY_SETUP_PLAN_TEXT))
    local rows = {}
    for _, base in ipairs(plan) do
        local who = base.suggested and GetString(SI_FURYSARMORY_SETUP_PLAN_SUGGESTED) or table.concat(base.names, ", ")
        if base.slot then
            rows[#rows + 1] = zo_strformat(GetString(SI_FURYSARMORY_SETUP_PLAN_ROW), A.BaseText(base), base.slot, SlotName(base.slot), who)
        else
            rows[#rows + 1] = Paint(zo_strformat(GetString(SI_FURYSARMORY_SETUP_PLAN_NOSLOT), A.BaseText(base), who), T().WARN)
        end
    end
    I.lines:SetText(table.concat(rows, "\n"))
    SetButtons({
        { text = GetString(SI_FURYSARMORY_SETUP_USE_BASES), tip = GetString(SI_FURYSARMORY_SETUP_USE_BASES_TIP),
            click = function() UsePlan() I.Refresh() end },
        { text = s.keep and GetString(SI_FURYSARMORY_SETUP_KEEP_ON) or GetString(SI_FURYSARMORY_SETUP_KEEP_OFF),
          tip = s.keep and GetString(SI_FURYSARMORY_SETUP_KEEP_ON_TIP) or GetString(SI_FURYSARMORY_SETUP_KEEP_OFF_TIP),
          click = function() s.keep = not s.keep or nil I.Refresh() end },
    })
end

-- One base made from the checklist is done: the guide it put aside comes back, with that base ticked
-- when it was in its plan
local function Finish(s)
    s.finished = true
    local old = s.resume
    if not (s.oneBase and old) then return end
    s.resume = nil
    local made = s.plan and s.plan[1]
    if made and made.made then
        for _, base in ipairs(old.plan or {}) do
            if base.curse == made.curse and A.BaseText(base) == A.BaseText(made) then
                base.slot, base.made = made.slot, made.made
            elseif base.slot == made.slot and not base.made then
                base.slot = nil   -- its slot now holds the new base: left out, as a skipped base is
            end
        end
        if old.early and old.early.slot == made.slot and not old.early.made then old.early = nil end
    end
    A.Char().setup = old
end

local function DrawDone()
    local s = S()
    I.header:SetText(GetString(SI_FURYSARMORY_SETUP_S_DONE))
    local skipped = {}
    for _, base in ipairs(s.plan or {}) do
        if base.slot and not base.made then skipped[#skipped + 1] = A.BaseText(base) end
    end
    local text = GetString(SI_FURYSARMORY_SETUP_DONE_TEXT)
    if #skipped > 0 then
        text = text .. "\n\n" .. zo_strformat(GetString(SI_FURYSARMORY_SETUP_DONE_SKIPPED), table.concat(skipped, "; "))
    end
    I.body:SetText(text)
    I.lines:SetText("")
    local specs = {}
    -- One new base made from the load checklist: back to that load
    if s.oneBase and s.loadId and A.Var(s.loadId) then
        specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_NEWBASE_LOAD),
            tip = zo_strformat(GetString(SI_FURYSARMORY_NEWBASE_LOAD_TIP), A.Var(s.loadId).name),
                              click = function() local loadId = s.loadId Finish(s) A.walkBack = nil A.HideSetup() A.TryLoad(loadId) end }
    end
    if s.beforeId and A.Var(s.beforeId) then
        specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_LOAD_BEFORE), tip = GetString(SI_FURYSARMORY_SETUP_LOAD_BEFORE_TIP),
                              click = function() A.Load(s.beforeId) end }
    end
    specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_FINISH), tip = GetString(SI_FURYSARMORY_SETUP_FINISH_TIP),
                          click = function() Finish(s) A.HideSetup(true) end }
    specs[#specs + 1] = { text = GetString(SI_FURYSARMORY_SETUP_START_OVER), tip = GetString(SI_FURYSARMORY_SETUP_START_OVER_TIP),
                          click = function()
                              T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE), GetString(SI_FURYSARMORY_SETUP_START_OVER_ASK),
                                  GetString(SI_FURYSARMORY_SETUP_START_OVER), function()
                                  A.Char().setup = nil
                                  I.Refresh()
                              end)
                          end }
    SetButtons(specs)
end

-- The armory opened or the step changed: what the addon can do by itself now.
local function AutoAct(step)
    local s = S()
    if not s or I.busy or I.job or not ArmoryOpen() then return end
    if step.key == "passives" then
        local b = NextPassive()
        if b and not autoFailed[b] and not s.passWait and CooldownLeft() == 0 and not ZO_ARMORY_MANAGER:IsBuildOperationInProgress() then
            s.passWait = b
            Restore(b)
            if I.busy ~= "restore" then s.passWait = nil end
        end
    elseif step.key == "base" or step.key == "early" then
        for _, l in ipairs(BaseLines(step.base, step.key == "early")) do
            if l.now and (l.key == "curse" or l.key == "mundus" or l.key == "points") and l.src and not autoFailed[l.src] then
                Restore(l.src)
            end
        end
    end
end

I.Start, I.SetButtons, I.DrawBase, I.DrawPassives, I.DrawPlan = Start, SetButtons, DrawBase, DrawPassives, DrawPlan
I.DrawDone, I.AutoAct = DrawDone, AutoAct
