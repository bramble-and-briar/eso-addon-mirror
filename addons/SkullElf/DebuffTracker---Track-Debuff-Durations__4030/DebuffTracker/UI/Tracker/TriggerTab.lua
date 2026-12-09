-- The Trigger tab: what the tracker follows.

local DT = DebuffTracker
local UI = DT.UI
local W = UI.W
local U = DT.Util
local C = DT.Const
local S = DT.Schema
local P = DT.Profiles
local D_NO_WINDOW = DT.Displays.NO_WINDOW
local L = DT.L
local WM = WINDOW_MANAGER
local TP = UI.TrackerPage
local T, TR, DS, TriggerIndex = TP.T, TP.TR, TP.DS, TP.TriggerIndex
local AbilityListEditor, Sounds = TP.AbilityListEditor, TP.Sounds

------------------------------------------------------------------------------
-- Tabs
------------------------------------------------------------------------------

-- Warning shown when an "above heads" tracker looks at units the game has no position for.
local function HeadsGuard(panel, w)
    local box = WM:CreateControl(nil, panel.content, CT_CONTROL)
    box:SetDimensions(w, 60)
    local bg = W.Backdrop(box, { 0.32, 0.18, 0.07, 0.6 }, { 0.92, 0.58, 0.26, 1 }, 1)
    bg:SetAnchorFill()
    local text = W.Label(box, L("Above heads only works on allies: group members, you, or your companion. The game gives addons no position for enemies."),
        "ZoFontGameSmall", { 1, 0.82, 0.62, 1 })
    text:SetAnchor(LEFT, box, LEFT, 10, 0)
    text:SetDimensions(w - 210, 52)
    local fix = W.FlatButton(box, 180, 28, L("Use group members"), function()
        local t = UI.Current()
        if t then t.trigger.type = "effect"; t.trigger.scope = "group"; UI.Changed() end
    end, L("Switch this tracker to look on your group members"))
    fix:SetAnchor(RIGHT, box, RIGHT, -10, 0)
    local HEADS_TEXT = L("Above heads only works on allies: group members, you, or your companion. The game gives addons no position for enemies.")
    local FRAMES_TEXT = L("On group frames only works on allies: group members, you, or your companion -- a frame is a group member.")
    return box, 60, function()
        local problem = DT.Load.HeadsProblem(T()) ~= nil
        if problem then text:SetText(DS().type == "onframes" and FRAMES_TEXT or HEADS_TEXT) end
        return problem
    end
end

-- Plain-language summary of a tracker's load conditions ("in combat, boss fights only").
local function LoadSummary(t)
    local ld, parts = t.load, {}
    if ld.combat == "in" then parts[#parts + 1] = L("in combat") elseif ld.combat == "out" then parts[#parts + 1] = L("out of combat") end
    if ld.bossOnly then parts[#parts + 1] = L("during boss fights") end
    if ld.trashOnly then parts[#parts + 1] = L("outside boss fights") end
    if next(ld.zoneTypes) then
        local z = {}
        for _, o in ipairs(C.ZONE_TYPES) do if ld.zoneTypes[o[1]] then z[#z + 1] = o[2] end end
        parts[#parts + 1] = table.concat(z, "/")
    end
    if #ld.zoneIds > 0 or #ld.zoneNames > 0 then parts[#parts + 1] = L("in chosen zones") end
    if ld.group ~= "any" then parts[#parts + 1] = C.Label(C.GROUP_LOAD, ld.group) end
    if next(ld.roles) then parts[#parts + 1] = L("for some roles") end
    if next(ld.classes) then parts[#parts + 1] = L("for some classes") end
    if ld.setId > 0 then parts[#parts + 1] = L("with a set equipped") end
    if #ld.characters > 0 then parts[#parts + 1] = L("on some characters") end
    return parts
end
UI.LoadSummary = LoadSummary

-- "Only during boss fights" left on while the tracker looks at something other than bosses: the
-- classic reason a tracker "works in dungeons but not in the overworld".
local function BossOnlyMismatch(t)
    local tr = t.trigger
    return t.load.bossOnly and not (tr.type == "effect" and tr.scope == "boss")
end

local function LoadBanner(panel, w)
    local box = WM:CreateControl(nil, panel.content, CT_CONTROL)
    box:SetDimensions(w, 36)
    local bg = W.Backdrop(box, { 0.10, 0.14, 0.16, 0.9 }, { 0.30, 0.42, 0.46, 1 }, 1)
    bg:SetAnchorFill()
    local text = W.Label(box, "", "ZoFontGameSmall", { 0.75, 0.88, 0.92, 1 })
    text:SetAnchor(LEFT, box, LEFT, 10, 0)
    text:SetDimensions(w - 330, 32)
    local change = W.FlatButton(box, 120, 26, L("Load tab..."), function() UI.SelectTab(5) end, L("Change when this tracker runs"))
    change:SetAnchor(RIGHT, box, RIGHT, -6, 0)
    local fix = W.FlatButton(box, 180, 26, L("Not just boss fights"), function()
        local t = UI.Current()
        if t then t.load.bossOnly = false; UI.Changed() end
    end, L("Turn off \"Only during boss fights\""))
    fix:SetAnchor(RIGHT, change, LEFT, -6, 0)
    W.Register(function()
        local t = UI.Current()
        if not t then return end
        local mismatch = BossOnlyMismatch(t)
        fix:SetHidden(not mismatch)
        if mismatch then
            text:SetText(L("|cFFB070Only during boss fights is on|r, so this won't run on trash or in the overworld."))
            text:SetColor(1, 0.85, 0.7, 1)
            bg:SetEdgeColor(0.92, 0.58, 0.26, 1)
        else
            text:SetText(L("Runs only: <<1>>", table.concat(LoadSummary(t), ", ")))
            text:SetColor(0.75, 0.88, 0.92, 1)
            bg:SetEdgeColor(0.30, 0.42, 0.46, 1)
        end
    end, "load banner")
    return box, 36, function()
        local t = UI.Current()
        return t ~= nil and (#LoadSummary(t) > 0)
    end
end

-- "My procs" lists: what this tracker shows right now (with "Own tracker" / "Hide") and what's hidden.
local function ProcRowsEditor(panel, width, hiddenList)
    local container = WM:CreateControl(nil, panel.content, CT_CONTROL)
    container:SetDimensions(width, 10)
    local empty = W.Label(container, "", "ZoFontGameSmall", { 0.6, 0.6, 0.6, 1 })
    empty:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
    empty:SetDimensions(width, 22)
    local list = W.NewList(container, width, 34, function(p)
        local r = {}
        r.control = WM:CreateControl(nil, p, CT_CONTROL)
        r.control:SetDimensions(width, 32)
        r.bg = W.Backdrop(r.control, { 0.09, 0.1, 0.11, 0.9 }, { 0.22, 0.24, 0.27, 1 }, 1)
        r.bg:SetAnchorFill()
        r.icon = W.Texture(r.control, nil, 26, 26)
        r.icon:SetAnchor(LEFT, r.control, LEFT, 4, 0)
        r.label = W.Label(r.control, "", "ZoFontGame")
        r.label:SetAnchor(LEFT, r.icon, RIGHT, 8, 0)
        r.label:SetDimensions(width - 250, 26)
        r.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        r.right = W.FlatButton(r.control, 80, 24, hiddenList and L("Show") or L("Hide"), function()
            local tr = TR()
            if hiddenList then U.RemoveValue(tr.procHidden, r.key)
            elseif not U.Contains(tr.procHidden, r.key) then tr.procHidden[#tr.procHidden + 1] = r.key end
            UI.Changed()
        end, hiddenList and L("Show it in this tracker again") or L("Don't show it in this tracker"))
        r.right:SetAnchor(RIGHT, r.control, RIGHT, -4, 0)
        r.own = W.FlatButton(r.control, 110, 24, L("Own tracker"), function()
            local e = DT.Procs.Get(r.key)
            local t = UI.Current()
            if not e or not t then return end
            local tr = TR()
            if not U.Contains(tr.procHidden, r.key) then tr.procHidden[#tr.procHidden + 1] = r.key end
            local nt = P.AddTracker(DT.Procs.TrackerFor(e, t.display))
            UI.selectedId = nt.id
            UI.Refresh()
            UI.Message(L("Own tracker"), L("\"<<1>>\" now has its own tracker (and is hidden in \"<<2>>\"). Place it with \"Move windows\".", nt.name, t.name))
        end, L("Give it its own tracker so you can place and style it separately"))
        r.own:SetAnchor(RIGHT, r.right, LEFT, -6, 0)
        return r
    end)
    list.control:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
    local function Refresh()
        local tr = TR()
        local items = {}
        if tr.type == "procs" then
            if hiddenList then
                for _, k in ipairs(tr.procHidden) do
                    local e = DT.Procs.Get(k)
                    if e then items[#items + 1] = { entry = e } end
                end
            else
                for _, c in ipairs(DT.Procs.Candidates(tr)) do items[#items + 1] = c end
            end
        end
        list:Set(items, function(r, it)
            local e = it.entry
            r.key = e.k
            r.icon:SetTexture(DT.Procs.Icon(e))
            local timing = {}
            if (e.d or 0) > 0 then timing[#timing + 1] = L("<<1>>s active", e.d) end
            if (e.cd or 0) > 0 then timing[#timing + 1] = L("<<1>>s cooldown", e.cd) end
            if e.on == "power" then timing[#timing + 1] = L("calculated value") end
            if e.count then timing[#timing + 1] = L("counts procs") end
            r.label:SetText(string.format("%s  |c888888%s|r", DT.Procs.DisplayName(e), table.concat(timing, ", ")))
            r.own:SetHidden(hiddenList == true)
        end)
        local n = list.count
        empty:SetHidden(n > 0)
        empty:SetText(hiddenList and L("Nothing hidden.") or (DT.Procs.HasLibSets()
            and L("Nothing right now: equip a full set with a known proc, or pick synergies / passives below.")
            or L("Nothing right now: equip a full set with a known proc, or pick synergies / passives below (without LibSets only the sets whose set ID the catalogue knows are recognised).")))
        container:SetHeight(n > 0 and list:Height() or 22)
    end
    W.Register(Refresh, hiddenList and "hidden procs" or "current procs")
    Refresh()
    return container, function()
        local tr = TR()
        if tr.type ~= "procs" then return 22 end
        local n = hiddenList and #tr.procHidden or #DT.Procs.Candidates(tr)
        return n > 0 and n * 34 or 22
    end
end

-- "Fill from the proc catalogue": search by name, pick one, copy its timing into this timer.
local function CatalogueFill()
    UI.Prompt(L("Proc catalogue"), L("Type part of a set, synergy, passive or champion skill name (e.g. spellweave)."), "", function(q)
        local found = DT.Procs.Search(q, 13)
        if #found == 0 then UI.Message(L("Proc catalogue"), L("Nothing matches \"<<1>>\".", q)) return end
        local choices = {}
        for i = 1, math.min(12, #found) do
            local e = found[i]
            choices[#choices + 1] = { DT.Procs.DisplayName(e) .. "  |c888888" .. C.Label(C.PROC_KINDS, e.t) .. "|r", DT.Procs.Icon(e), function()
                local t = UI.Current()
                if not t then return end
                if e.on == "power" then
                    UI.Message(L("Proc catalogue"), L("\"<<1>>\" is a calculated value, not a timer: use the \"My procs\" tracker or \"Own tracker\" from it.", e.k))
                    return
                end
                DT.Procs.FillTrigger(TR(), e)
                if t.name == L("Ability timer") or t.name == S.TRACKER_DEFAULTS.name then t.name = DT.Procs.DisplayName(e) end
                if t.iconOverride == "" then t.iconOverride = DT.Procs.Icon(e) end
                local _, setId = DT.Procs.HasFull(e)
                if setId and DT.Procs.IsGear(e) and t.load.setId == 0 then t.load.setId, t.load.setFull = setId, true end
                UI.Changed()
            end }
        end
        UI.ShowChoices(L("Proc catalogue"), #found > 12 and L("More than 12 match: type more to narrow it down.") or L("Pick one:"), choices)
    end)
end

-- "Trigger 1 | Trigger 2 | ... | + Add trigger | Remove": several triggers feed one tracker.
local function TriggerPicker(panel, w)
    local row = WM:CreateControl(nil, panel.content, CT_CONTROL)
    row:SetDimensions(w, 30)
    local buttons = {}
    local bw = 92
    for i = 0, 4 do
        local b = W.FlatButton(row, bw, 28, i == 0 and L("Main") or L("Trigger <<1>>", i + 1), function()
            UI.triggerFor, UI.triggerIndex = T().id, i
            UI.Refresh()
        end, i == 0 and L("The tracker's main trigger") or L("An extra trigger: its entries show in this tracker too"))
        b:SetAnchor(LEFT, row, LEFT, i * (bw + 4), 0)
        buttons[i] = b
    end
    local add = W.FlatButton(row, 110, 28, L("+ Add trigger"), function()
        local t = UI.Current()
        if not t or #t.extraTriggers >= 4 then return end
        local copy = U.Copy(t.trigger)
        copy.abilityIds, copy.names = {}, {}
        t.extraTriggers[#t.extraTriggers + 1] = S.NormalizeTrigger(copy)
        UI.triggerFor, UI.triggerIndex = t.id, #t.extraTriggers
        UI.Changed()
    end, L("Add another trigger to this tracker, e.g. a buff's duration plus a cooldown timer from another ability"))
    add:SetAnchor(LEFT, row, LEFT, 5 * (bw + 4), 0)
    local remove = W.FlatButton(row, 80, 28, L("Remove"), function()
        local t, i = UI.Current(), TriggerIndex()
        if t and i > 0 then
            table.remove(t.extraTriggers, i)
            UI.triggerIndex = 0
            UI.Changed()
        end
    end, L("Remove the selected extra trigger"), { 1, 0.45, 0.45, 1 })
    remove:SetAnchor(LEFT, add, RIGHT, 6, 0)
    W.Register(function()
        local t = T()
        local n, sel = #(t.extraTriggers or {}), TriggerIndex()
        for i = 0, 4 do
            local b = buttons[i]
            b:SetHidden(i > n or n == 0)
            local on = i == sel
            b.bg:SetCenterColor(on and C.GOLD_BG[1] or 0.12, on and C.GOLD_BG[2] or 0.13, on and C.GOLD_BG[3] or 0.15, 1)
            b.bg:SetEdgeColor(on and C.GOLD[1] or 0.32, on and C.GOLD[2] or 0.34, on and C.GOLD[3] or 0.38, 1)
        end
        add:ClearAnchors()
        add:SetAnchor(LEFT, row, LEFT, n == 0 and 0 or (n + 1) * (bw + 4), 0)
        add:SetHidden(n >= 4)
        remove:SetHidden(sel == 0)
    end, "trigger picker")
    return row, 30
end

local function ms(v) return string.format("%d ms", v) end

local function ProcsSection(panel, w, isProcs)
    -- My procs
    panel:Add(W.Section(panel.content, w, L("My procs")), 30, isProcs)
    local function procsOnly() return isProcs() and #TR().procOnly > 0 end
    local function procsAll() return isProcs() and #TR().procOnly == 0 end
    panel:Add(W.Note(panel.content, w, function() return L("This tracker shows one proc only: <<1>>. It appears with the full set (or while the skill is picked / slotted).", table.concat(TR().procOnly, ", ")) end, 34), 34, procsOnly)
    panel:Add(W.Button(panel.content, 220, L("Show all my procs instead"), function() TR().procOnly = {}; UI.Changed() end), 28, procsOnly)
    panel:Add(W.Note(panel.content, w, L("Every proc you have, from the built-in catalogue: gear procs when the FULL set is worn (both bars count, a two-hander counts twice), plus the synergies, passives and champion skills you pick below. Each shows its active time, its cooldown (greyed) and \"ready\"."), 50), 50, procsAll)
    local function noLibSets() return isProcs() and not DT.Procs.HasLibSets() end
    panel:Add(W.Note(panel.content, w, L("|cFF9060LibSets isn't installed.|r The sets whose set ID the catalogue knows (about 100, from ExoY's ProcSet Timer) work without it; install LibSets for every other set proc. Synergies, class passives and champion skills always work."), 34), 34, noLibSets)
    for _, kind in ipairs(C.PROC_KINDS) do
        if C.GEAR_PROC_KINDS[kind[1]] then
            panel:Add(W.Checkbox(panel.content, w, kind[2], function() return not U.Contains(TR().procKindsOff, kind[1]) end, function(v)
                local tr = TR()
                if v then U.RemoveValue(tr.procKindsOff, kind[1])
                elseif not U.Contains(tr.procKindsOff, kind[1]) then tr.procKindsOff[#tr.procKindsOff + 1] = kind[1] end
            end), 26, procsAll)
        end
    end
    panel:Add(W.Dropdown(panel.content, w, L("Icon of gear procs"), { { "set", L("The set's icon") }, { "proc", L("The proc's effect icon") } },
        function() return TR().procIcon end, function(v) TR().procIcon = v end,
        L("The set's icon: its own helmet / weapon. Crafted and overland sets have no look of their own, so they show the piece you're wearing.")), 30, isProcs)
    panel:Add(W.Checkbox(panel.content, w, L("Show procs that are ready"), function() return TR().procReady end, function(v) TR().procReady = v end,
        L("Off: only active procs and cooldowns are shown.")), 26, isProcs)
    panel:Add(W.Checkbox(panel.content, w, L("Buff times from the game (like ExoY's)"), function() return TR().procGameDurations end,
        function(v) TR().procGameDurations = v end,
        L("The active part of each proc is how long its buff lasts in the game (read from the game, so it follows patches), then the cooldown. Off: the catalogue's times (from Cooldowns).")), 26, isProcs)
    panel:Add(W.Checkbox(panel.content, w, L("Touch of Z'en: count on the boss"), function() return TR().procZenBoss end,
        function(v) TR().procZenBoss = v end,
        L("With exactly one boss, your DoTs are counted on that boss even when you look at an add (like ExoY's \"focus on boss\"). Otherwise on your target.")), 26, isProcs)
    panel:Add(W.Section(panel.content, w, L("Shown now")), 30, isProcs)
    local cur, curH = ProcRowsEditor(panel, w, false)
    panel:Add(cur, curH, isProcs)
    panel:Add(W.Section(panel.content, w, L("Hidden here")), 30, function() return procsAll() and #TR().procHidden > 0 end)
    local hid, hidH = ProcRowsEditor(panel, w, true)
    panel:Add(hid, hidH, function() return procsAll() and #TR().procHidden > 0 end)
    for _, kind in ipairs(C.PROC_KINDS) do
        if not C.GEAR_PROC_KINDS[kind[1]] then
            panel:Add(W.Section(panel.content, w, kind[2]), 30, procsAll)
            if kind[1] == "champion" then
                panel:Add(W.Note(panel.content, w, L("Champion skills show only while slotted."), 20), 20, procsAll)
            end
            for _, e in ipairs(DT.Procs.All()) do
                if e.t == kind[1] then
                    panel:Add(W.Checkbox(panel.content, w, DT.Procs.DisplayName(e), function() return U.Contains(TR().procPicked, e.k) end, function(v)
                        local tr = TR()
                        if v then
                            if not U.Contains(tr.procPicked, e.k) then tr.procPicked[#tr.procPicked + 1] = e.k end
                        else
                            U.RemoveValue(tr.procPicked, e.k)
                        end
                    end, e.note), 26, procsAll)
                end
            end
        end
    end
end


local function StatSection(panel, w)
    -- stats (Core/Stats.lua)
    local function isStat() return TR().type == "stat" end
    panel:Add(W.Section(panel.content, w, L("Stat")), 30, isStat)
    panel:Add(W.Dropdown(panel.content, w, L("Stat"), C.STATS, function() return TR().stat end, function(v) TR().stat = v end,
        L("\"vs. my target\": your character sheet value plus what the debuffs on your target add (Major / Minor Breach, Crusher, Alkosh, Crimson Oath, Runic Sunder, Tremorscale, Crystal Weapon, poisons, Force of Nature...). The cap it's compared with is set in Settings.")), 30, isStat)
    do
        local statOps = { { "none", L("Always show") } }
        for _, o in ipairs(C.OPERATORS) do statOps[#statOps + 1] = { o[1], L("Only when <<1>>", o[2]) } end
        panel:Add(W.Dropdown(panel.content, w, L("Show"), statOps, function() return TR().statOp end, function(v) TR().statOp = v end), 30, isStat)
    end
    panel:Add(W.Edit(panel.content, w, L("Value"), function() return tostring(TR().statValue) end,
        function(v) TR().statValue = tonumber(v) or TR().statValue end, L("E.g. 18200 for the penetration cap.")), 48,
        function() return isStat() and TR().statOp ~= "none" end)
    panel:Add(W.Edit(panel.content, w, L("Label (Meter display; empty = the stat's name)"), function() return TR().label end,
        function(v) TR().label = U.Trim(v) end, L("The small caption above the number, e.g. PEN or Spell resist.")), 48, isStat)
    panel:Add(W.Slider(panel.content, w, L("Decimals"), -1, 2, 1, function() return TR().statDecimals end, function(v) TR().statDecimals = v end,
        function(v) return v < 0 and L("Auto") or tostring(v) end), 44, isStat)
    panel:Add(W.Note(panel.content, w, L("Texts: {value} the value, {max} the cap, {pct} % of the cap, {detail} what your target's debuffs add. Rules: Conditions tab \"My penetration vs. the enemy\" / \"Penetration missing to the cap\" work on any tracker."), 48), 48, isStat)
end


local function CombatStateSection(panel, w)
    local function isCombatState() return TR().type == "combatState" end
    panel:Add(W.Section(panel.content, w, L("Combat state")), 30, isCombatState)
    panel:Add(W.Note(panel.content, w, L("One entry: this text while you're in combat, the other out of it. Rules: \"I'm in combat\" = yes / no for the colours (and a sound when a fight starts). {elapsed} in the text = time in this fight."), 48), 48, isCombatState)
    panel:Add(W.Edit(panel.content, w, L("In combat"), function() return TR().combatOnText end, function(v) TR().combatOnText = v end), 48, isCombatState)
    panel:Add(W.Edit(panel.content, w, L("Out of combat"), function() return TR().combatOffText end, function(v) TR().combatOffText = v end), 48, isCombatState)
end


local function GcdSection(panel, w)
    local function isGcd() return TR().type == "gcd" end
    local function gcdTick() return isGcd() and TR().gcdTick end
    local function gcdTock() return isGcd() and TR().gcdTock end
    panel:Add(W.Section(panel.content, w, L("Global cooldown")), 30, isGcd)
    panel:Add(W.Note(panel.content, w, L("One bar for each global cooldown: the skill you used (its name and icon), a cast or channel for its whole length, a heavy attack, a roll dodge, a synergy or item. The bright end of the bar is your ping -- press your next skill or light attack when the bar reaches it and it lands the moment the cooldown ends. Rules: \"Global cooldown: what\" (skill / cast / channel / heavy / dodge / other) and \"still casting\" for colours; \"Time remaining\" < 0.1 for a light-attack cue."), 80), 80, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("Heavy attacks too"), function() return TR().gcdHeavy end, function(v) TR().gcdHeavy = v end), 30, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("Casts for their whole cast time"), function() return TR().gcdCasts end, function(v) TR().gcdCasts = v end,
        L("Off: a cast shows just the 1 s cooldown (Global Cooldown Monitor, GCD Bar).")), 30, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("Channels for their whole length"), function() return TR().gcdChannels end, function(v) TR().gcdChannels = v end,
        L("Off: a channel shows just the 1 s cooldown (GCD Bar).")), 30, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("Cooldowns without a skill too"), function() return TR().gcdOther end, function(v) TR().gcdOther = v end,
        L("Roll dodge, breaking free, synergies, items, companions, mounting -- and what's left of the cooldown when a cast is blocked or fails (\"Blocked\", \"Target dead\"...). Combat Metronome: \"Track all GCDs\".")), 30, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("Mounting: with the mount's name"), function() return TR().gcdMountName end, function(v) TR().gcdMountName = v end,
        nil, function() return not TR().gcdOther end), 30, isGcd)
    panel:Add(W.Dropdown(panel.content, w, L("Name, icon and time on"), { { "all", L("every bar") }, { "timed", L("casts and channels only") } },
        function() return TR().gcdNames end, function(v) TR().gcdNames = v end,
        L("\"casts and channels only\" is Combat Metronome's default: an instant skill's bar is just the bar.")), 30, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("...and on heavy attacks"), function() return TR().gcdHeavyNames end, function(v) TR().gcdHeavyNames = v end,
        nil, function() return not TR().gcdHeavy end), 30, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("Show my ping at the end of the bar"), function() return TR().gcdPing end, function(v) TR().gcdPing = v end,
        L("The window to queue your next input: anything pressed in it lands as the cooldown ends.")), 30, isGcd)
    panel:Add(W.Slider(panel.content, w, L("Most ping shown (ms)"), 0, 500, 10, function() return TR().gcdMaxPing end, function(v) TR().gcdMaxPing = v end,
        nil, nil, function() return not TR().gcdPing end), 44, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("Ping on heavy attacks too"), function() return TR().gcdHeavyPing end, function(v) TR().gcdHeavyPing = v end,
        nil, function() return not TR().gcdPing end), 30, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("Ping on cooldowns without a skill too"), function() return TR().gcdOtherPing end, function(v) TR().gcdOtherPing = v end,
        nil, function() return not TR().gcdPing end), 30, isGcd)
    panel:Add(W.Color(panel.content, w, L("Ping window colour"), function() return DS().zoneColor end, function(v) DS().zoneColor = v end,
        function() return not TR().gcdPing end), 30, isGcd)
    panel:Add(W.Slider(panel.content, w, L("Instant skills: add"), -500, 500, 5, function() return TR().gcdAdjust end, function(v) TR().gcdAdjust = v end,
        ms, L("Make bars longer or shorter if they end before / after you can act again (Combat Metronome: GCD adjust).")), 44, isGcd)
    panel:Add(W.Slider(panel.content, w, L("Casts and channels: add"), -500, 500, 5, function() return TR().gcdCastAdjust end, function(v) TR().gcdCastAdjust = v end,
        ms, L("Combat Metronome: global ability cast adjust (its default is 25).")), 44, isGcd)
    panel:Add(W.Slider(panel.content, w, L("Heavy attacks: add"), -500, 500, 5, function() return TR().gcdHeavyAdjust end, function(v) TR().gcdHeavyAdjust = v end,
        ms, nil, function() return not TR().gcdHeavy end), 44, isGcd)
    panel:Add(W.Slider(panel.content, w, L("After a channel over 1 s: add"), 0, 500, 10, function() return TR().gcdChannelExtra end, function(v) TR().gcdChannelExtra = v end,
        ms, L("Time for the light attack after a channel (Global Cooldown Monitor uses 100).")), 44, isGcd)
    panel:Add(W.Edit(panel.content, w, L("Per skill: add (ID=ms, ID=ms...)"), function()
        local parts = {}
        for _, a in ipairs(TR().gcdAbilityAdjust or {}) do parts[#parts + 1] = string.format("%d=%d", a.id, a.ms) end
        return table.concat(parts, ", ")
    end, function(v)
        local list = {}
        for id, n in tostring(v or ""):gmatch("(%d+)%s*=%s*(%-?%d+)") do list[#list + 1] = { id = tonumber(id), ms = tonumber(n) } end
        TR().gcdAbilityAdjust = list
    end, L("A skill's ID (Search / Recorder) and the ms to add to its bar, e.g. 63046=40. Added to the general adjustment, like Combat Metronome's ability adjusts.")), 48, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("Keep the empty bar between cooldowns"), function() return TR().gcdIdle end, function(v) TR().gcdIdle = v end), 30, isGcd)
    -- the metronome
    panel:Add(W.Section(panel.content, w, L("Metronome sounds")), 30, isGcd)
    panel:Add(W.Checkbox(panel.content, w, L("\"Tick\""), function() return TR().gcdTick end, function(v) TR().gcdTick = v end,
        L("A sound at the start (or the middle, or just before the end) of each skill's bar.")), 30, isGcd)
    panel:Add(W.Dropdown(panel.content, w, L("Tick sound"), Sounds, function() return TR().gcdTickSound end, function(v) TR().gcdTickSound = v end), 30, gcdTick)
    panel:Add(W.Dropdown(panel.content, w, L("Tick at"), { { "start", L("the start") }, { "mid", L("the middle") }, { "end", L("before the end") } },
        function() return TR().gcdTickAt end, function(v) TR().gcdTickAt = v end), 30, gcdTick)
    panel:Add(W.Slider(panel.content, w, L("Tick: offset"), -1000, 2000, 10, function() return TR().gcdTickOffset end, function(v) TR().gcdTickOffset = v end,
        ms, nil, function() return TR().gcdTickAt == "end" end), 44, gcdTick)
    panel:Add(W.Slider(panel.content, w, L("Tick: before the end"), 0, 2000, 10, function() return TR().gcdTickBeforeEnd end, function(v) TR().gcdTickBeforeEnd = v end,
        ms, nil, function() return TR().gcdTickAt ~= "end" end), 44, gcdTick)
    panel:Add(W.Checkbox(panel.content, w, L("\"Tock\""), function() return TR().gcdTock end, function(v) TR().gcdTock = v end,
        L("A sound when each skill ends (+ offset; a negative offset plays it before the end).")), 30, isGcd)
    panel:Add(W.Dropdown(panel.content, w, L("Tock sound"), Sounds, function() return TR().gcdTockSound end, function(v) TR().gcdTockSound = v end), 30, gcdTock)
    panel:Add(W.Slider(panel.content, w, L("Tock: offset"), -1000, 2000, 10, function() return TR().gcdTockOffset end, function(v) TR().gcdTockOffset = v end, ms), 44, gcdTock)
    local function anySound() return isGcd() and (TR().gcdTick or TR().gcdTock) end
    panel:Add(W.Checkbox(panel.content, w, L("Play it even when the next skill already started"), function() return TR().gcdTockForce end, function(v) TR().gcdTockForce = v end,
        L("Combat Metronome: force 'tock'.")), 30, anySound)
    panel:Add(W.Checkbox(panel.content, w, L("On heavy attacks too"), function() return TR().gcdSoundHeavy end, function(v) TR().gcdSoundHeavy = v end), 30, anySound)
    panel:Add(W.Checkbox(panel.content, w, L("On skills over 1 s too"), function() return TR().gcdSoundLong end, function(v) TR().gcdSoundLong = v end), 30, anySound)
    panel:Add(W.Checkbox(panel.content, w, L("Out of combat too"), function() return TR().gcdSoundOOC end, function(v) TR().gcdSoundOOC = v end), 30, anySound)
    panel:Add(W.Slider(panel.content, w, L("Loudness (times played)"), 1, 30, 1, function() return TR().gcdVolume end, function(v) TR().gcdVolume = v end), 44, anySound)
end


local function TickSection(panel, w)
    local function isTick() return TR().type == "tick" end
    panel:Add(W.Section(panel.content, w, L("Resource tick")), 30, isTick)
    panel:Add(W.Note(panel.content, w, L("Your resources come back in steps every 2 seconds. One entry fills up toward the next step of this resource (a bar is full when it lands); it starts after the first step is seen. Texts: {fill} how far (73%), {gain} \"+amount\" for a moment after a step, {value} the resource now, {time} time to the next step. Rules: \"Progress to the next tick\", \"Seconds since the last tick\" (a sound or a pulse on every step), \"Regen per tick\" (0 = none, e.g. while blocking), \"Dodge fatigue stacks on me\"."), 64), 64, isTick)
    panel:Add(W.Dropdown(panel.content, w, L("Resource"), C.TICK_POWER_TYPES, function() return TR().powerType end, function(v) TR().powerType = v end), 30, isTick)
    panel:Add(W.Checkbox(panel.content, w, L("Also while it's full"), function() return TR().tickShowFull end, function(v) TR().tickShowFull = v end,
        L("Off: hidden while the resource is full (nothing to wait for).")), 30, isTick)
end


local function WeaveSection(panel, w)
    -- Weaving (Core/Weave.lua)
    local function isWeave() return TR().type == "weave" end
    panel:Add(W.Section(panel.content, w, L("Weaving")), 30, isWeave)
    panel:Add(W.Note(panel.content, w, L("One entry per skill you cast: the time lost between the end of your previous skill (its cast, or the 1 s global cooldown) and this one, and whether a light attack went in between. Best shown as a Weave strip (Display tab). Texts {delay} (ms), {avgdelay} (the fight's average, s), {weave} (the letter); rules \"Weave delay\", \"Light attack\", \"Bash-cancelled\", \"Average weave delay\". /dt weave hides / shows, /dt weave reset clears."), 64), 64, isWeave)
    panel:Add(W.Edit(panel.content, w, L("Letter: no light attack pressed"), function() return TR().weaveTextMissed end, function(v) TR().weaveTextMissed = v end), 48, isWeave)
    panel:Add(W.Edit(panel.content, w, L("Letter: pressed, but it vanished"), function() return TR().weaveTextVanished end, function(v) TR().weaveTextVanished = v end,
        L("The light attack was pressed but never registered -- usually the skill came too fast after it.")), 48, isWeave)
    panel:Add(W.Edit(panel.content, w, L("Letter: queued, never landed"), function() return TR().weaveTextQueued end, function(v) TR().weaveTextQueued = v end,
        L("The game queued the light attack but it didn't hit -- out of range, or the enemy died.")), 48, isWeave)
    panel:Add(W.Edit(panel.content, w, L("Letter: bash-cancelled"), function() return TR().weaveTextBashed end, function(v) TR().weaveTextBashed = v end), 48, isWeave)
    panel:Add(W.Checkbox(panel.content, w, L("More latency tolerance"), function() return TR().weaveLatency end, function(v) TR().weaveLatency = v end,
        L("A light attack counts when it lands within 1.6 s of the press instead of 1 s. For a high ping.")), 26, isWeave)
    panel:Add(W.Checkbox(panel.content, w, L("Only skills that went off"), function() return TR().weaveConfirm end, function(v) TR().weaveConfirm = v end,
        L("A skill counts once the game reports it from you (not when the key is pressed): presses that did nothing are left out.")), 26, isWeave)
    panel:Add(W.Checkbox(panel.content, w, L("A heavy attack between skills isn't delay"), function() return TR().weaveHeavyBreaks end, function(v) TR().weaveHeavyBreaks = v end,
        L("For heavy-attack builds: after a heavy attack the next skill starts a new count instead of showing the time as lost.")), 26, isWeave)
end


local function GroupSection(panel, w)
    -- Group members (Core/Group.lua): shown by the Group frames display, or as bars / icons like any entries
    local function isGroup() return TR().type == "group" end
    panel:Add(W.Section(panel.content, w, L("Group members")), 30, isGroup)
    panel:Add(W.Note(panel.content, w, L("One entry per member of your group -- offline and dead ones too -- with their health, damage shield, trauma, role, class and whether they lead, are dead, being resurrected or out of range. Show them as Group frames (Display tab), or as bars / icons. Rules: \"Unit is dead\", \"Being resurrected\", \"Unit is offline\", \"Group leader\", \"Unit role is\", \"Ally in support range\", \"Resource %\" (health)."), 64), 64, isGroup)
    panel:Add(W.Dropdown(panel.content, w, L("Order"), C.GROUP_SORTS, function() return TR().groupSort end, function(v) TR().groupSort = v end), 30, isGroup)
    panel:Add(W.Dropdown(panel.content, w, L("Names"), C.GROUP_NAMES, function() return TR().groupNames end, function(v) TR().groupNames = v end,
        L("What {unit} shows. {account} is always the @account name.")), 30, isGroup)
    panel:Add(W.Checkbox(panel.content, w, L("Me too"), function() return TR().groupSelf end, function(v) TR().groupSelf = v end), 26, isGroup)
    panel:Add(W.Checkbox(panel.content, w, L("Companions"), function() return TR().groupCompanions end, function(v) TR().groupCompanions = v end,
        L("Group members' companions, after the players (and yours when you're not grouped, with the next option).")), 26, isGroup)
    panel:Add(W.Checkbox(panel.content, w, L("Show me when not grouped"), function() return TR().groupSolo end, function(v) TR().groupSolo = v end,
        L("Off: nothing shows while you're solo.")), 26, isGroup)
    panel:Add(W.Checkbox(panel.content, w, L("Show shields, trauma and can't be healed"), function() return TR().healthVisuals end,
        function(v) TR().healthVisuals = v end), 26, isGroup)
end


local function ResourceSection(panel, w, isResource)
    panel:Add(W.Section(panel.content, w, L("Resource")), 30, isResource)
    panel:Add(W.Dropdown(panel.content, w, L("Unit"), C.RESOURCE_UNITS, function() return TR().unit end, function(v) TR().unit = v end), 30, isResource)
    panel:Add(W.Dropdown(panel.content, w, L("Resource"), C.POWER_TYPES, function() return TR().powerType end, function(v) TR().powerType = v end), 30, isResource)
    panel:Add(W.Checkbox(panel.content, w, L("Show shields, trauma and can't be healed"), function() return TR().healthVisuals end,
        function(v) TR().healthVisuals = v end,
        L("Health only. On bars: a damage shield as a light layer from the empty end, trauma (health that has to be healed away first, shown purple after the health you can use) and a dark tint while the game marks the unit as not healable (the darkened health bar). Texts {shield} and {trauma}; rules \"Damage shield\", \"Trauma\", \"Can't be healed\".")),
        30, function() return isResource() and TR().powerType == "health" end)
    local opsWithNone = { { "none", L("Always show") } }
    for _, o in ipairs(C.OPERATORS) do opsWithNone[#opsWithNone + 1] = { o[1], L("Only when % <<1>>", o[2]) } end
    panel:Add(W.Dropdown(panel.content, w, L("Show"), opsWithNone, function() return TR().thresholdOp end, function(v) TR().thresholdOp = v end), 30, isResource)
    panel:Add(W.Slider(panel.content, w, L("Threshold"), 0, 100, 1, function() return TR().threshold end, function(v) TR().threshold = v end,
        function(v) return v .. "%" end, nil, function() return TR().thresholdOp == "none" end), 44, isResource)
    panel:Add(W.Dropdown(panel.content, w, L("Timer text shows"), C.CALC_MODES, function() return TR().calc end, function(v) TR().calc = v end,
        L("A value calculated from the %, e.g. a set's bonus from missing stamina, or seconds of a buff from your ultimate. Also available as {calc} in texts.")), 30, isResource)
    local function calcMissing() return isResource() and TR().calc == "missing" end
    local function calcDivide() return isResource() and TR().calc == "divide" end
    panel:Add(W.Edit(panel.content, w, L("Full value (at the most missing)"), function() return tostring(TR().calcScalar) end,
        function(v) TR().calcScalar = tonumber(v) or TR().calcScalar end, L("E.g. Coral Riptide: 1200 (x missing stamina), Bahsei's Mania: 30.")), 48, calcMissing)
    panel:Add(W.Slider(panel.content, w, L("Counted from"), 1, 100, 1, function() return TR().calcStart end, function(v) TR().calcStart = v end,
        function(v) return v .. "%" end), 44, calcMissing)
    panel:Add(W.Slider(panel.content, w, L("No more below"), 0, 100, 1, function() return TR().calcCap end, function(v) TR().calcCap = v end,
        function(v) return v .. "%" end, L("Below this % the value stops growing (e.g. 50%).")), 44, calcMissing)
    panel:Add(W.Edit(panel.content, w, L("Divide the % by"), function() return tostring(TR().calcDiv) end,
        function(v) TR().calcDiv = tonumber(v) or TR().calcDiv end, L("E.g. 2.8 for War Machine: seconds of Major Slayer from your ultimate %.")), 48, calcDivide)
    panel:Add(W.Slider(panel.content, w, L("Decimals"), 0, 2, 1, function() return TR().calcDecimals end, function(v) TR().calcDecimals = v end), 44,
        function() return isResource() and TR().calc ~= "none" end)
end

local function BuildTriggerTab(panel, w)
    local function isEffect() return TR().type == "effect" end
    local function isCombat() return TR().type == "combat" end
    local function isResource() return TR().type == "resource" end
    local function isProcs() return TR().type == "procs" end
    local function isToggle() return TR().type == "toggle" end
    local function hasAbilities() return TR().type == "effect" or TR().type == "combat" or TR().type == "toggle" end

    local banner, bannerH, bannerVisible = LoadBanner(panel, w)
    panel:Add(banner, bannerH, bannerVisible)
    panel:Add(W.Section(panel.content, w, L("What to track")))
    panel:Add(TriggerPicker(panel, w))
    panel:Add(W.Segmented(panel.content, w, nil, C.TRIGGER_TYPES, function() return TR().type end, function(v)
        -- a toggle shows on AND off unless told otherwise
        if v == "toggle" and TR().type ~= "toggle" then TR().mode = "always" end
        -- ticks: stamina (Miat's default) unless a Resource tracker already picked magicka / health
        if v == "tick" and TR().type ~= "tick" and not (TR().type == "resource" and C.Find(C.TICK_POWER_TYPES, TR().powerType)) then
            TR().powerType = "stamina"
        end
        TR().type = v
    end))
    panel:Add(W.Note(panel.content, w, L("Abilities: add by ID, or type an effect name to match it by name. Morphs and ranks of common debuffs are matched automatically."), 34), 34, hasAbilities)
    local abl, ablH = AbilityListEditor(panel, w)
    panel:Add(abl, ablH, hasAbilities)
    -- toggles: Power Overload, toggle skills, werewolf form
    panel:Add(W.Section(panel.content, w, L("Toggle")), 30, isToggle)
    panel:Add(W.Note(panel.content, w, L("Skills you switch on and off (Power Overload, other toggles): on or off, read from your action bars -- the skill must be slotted. Add it by name (part of the name is enough: \"overload\") or by ID. Type \"werewolf\" for werewolf form. Rules: \"Is active\" = yes when on."), 48), 48, isToggle)
    panel:Add(W.Dropdown(panel.content, w, L("Show"), C.TOGGLE_MODES, function() return TR().mode end, function(v) TR().mode = v end,
        L("On and off: the icon is always there (greyed / your colour while off). Only while on / off: it appears only then.")), 30, isToggle)

    local guard, guardH, guardVisible = HeadsGuard(panel, w)
    panel:Add(guard, guardH, guardVisible)
    panel:Add(W.Section(panel.content, w, L("Where")), 30, isEffect)
    panel:Add(W.Dropdown(panel.content, w, L("Look on"), C.SCOPES, function() return TR().scope end, function(v) TR().scope = v end,
        L("All enemies: every enemy you've seen get the effect (great for raid debuffs). Bosses/target/me/group: read directly from those units.")), 30, isEffect)
    panel:Add(W.Dropdown(panel.content, w, L("Which one"), function()
        local boss = TR().scope == "boss"
        local opts = { { 0, boss and L("All bosses") or L("All group members") } }
        for i = 1, boss and 6 or 12 do
            opts[#opts + 1] = { i, boss and L("Boss <<1>>", i) or L("Group member <<1>>", i) }
        end
        return opts
    end, function() return TR().unitIndex end, function(v) TR().unitIndex = v end,
        L("Follow one specific boss or group slot instead of all of them.")), 30,
        function() return isEffect() and (TR().scope == "boss" or TR().scope == "group") end)
    panel:Add(W.Slider(panel.content, w, L("Minimum enemy difficulty (trials)"), 0, 4, 1, function() return TR().minDifficulty end,
        function(v) TR().minDifficulty = v end,
        function(v) return ({ [0] = L("Any"), L("1+ (normal)"), "2+", "3+", L("4 (deadly)") })[v] or tostring(v) end,
        L("In trials only: hide enemies below this difficulty. An enemy's difficulty is learned the first time it's your target or a boss.")), 44,
        function() return isEffect() and TR().scope == "enemies" end)
    panel:Add(W.Dropdown(panel.content, w, L("Cast by"), C.SOURCES, function() return TR().source end, function(v) TR().source = v end), 30, isEffect)
    panel:Add(W.Dropdown(panel.content, w, L("Effect type"), C.EFFECT_TYPES, function() return TR().effectType end, function(v) TR().effectType = v end), 30, isEffect)
    panel:Add(W.Dropdown(panel.content, w, L("Show"), C.MODES, function() return TR().mode end, function(v) TR().mode = v end,
        L("While active: only present effects. While missing: only units/abilities without it. Always: both (lit vs grey). Cycle: one entry per unit showing the first listed ability that's active, else 'ready'.")), 30, isEffect)
    panel:Add(W.Slider(panel.content, w, L("Show it again when this much is left"), 0, 30, 0.5, function() return TR().showBefore end,
        function(v) TR().showBefore = v end, function(v) return v == 0 and L("Only when it's off") or string.format("%.1fs", v) end,
        L("E.g. 2: the icon comes back 2 s before the effect runs out, with its time left, so you can reapply it in time. Rules see that time (\"Time remaining <= 2\": a colour), and 0 once it's off.")), 44,
        function() return isEffect() and TR().mode == "missing" end)
    panel:Add(W.Note(panel.content, w, L("Cycle: one entry per unit. It shows the first ability in your list that's active on that unit (e.g. Off Balance, then Off Balance Immunity) and \"ready\" when none is. Use the \"Cycle step\" rule to colour each step."), 34), 34,
        function() return isEffect() and TR().mode == "cycle" end)
    -- BuffTheGroup: the cycle's cooldown step, "only DPS", the % of the group
    panel:Add(W.Slider(panel.content, w, L("Then a cooldown before \"ready\""), 0, 120, 0.5, function() return TR().cooldownAfter end,
        function(v) TR().cooldownAfter = v end, function(v) return v == 0 and L("Off") or string.format("%.1fs", v) end,
        L("For buffs that can't be applied again right away (e.g. Pillager's Profit): after the effect, the entry counts down this cooldown (counted from when the effect started), then shows \"ready\". Cycle step = one after your listed abilities.")), 44,
        function() return isEffect() and TR().mode == "cycle" end)
    panel:Add(W.Edit(panel.content, w, L("...or as long as this ability lasts (ID)"), function() return TR().cooldownAfterId > 0 and tostring(TR().cooldownAfterId) or "" end,
        function(v) TR().cooldownAfterId = math.floor(tonumber(v) or 0) end,
        L("The cooldown is read from the game: how long this ability lasts (Pillager's Profit Cooldown: 172056). Used when the slider above is Off.")), 48,
        function() return isEffect() and TR().mode == "cycle" and TR().cooldownAfter == 0 end)
    panel:Add(W.Section(panel.content, w, L("Only these roles (none checked = everyone)")), 30,
        function() return isEffect() and TR().scope == "group" end)
    for _, r in ipairs(C.ROLES) do
        local key = r[1]
        panel:Add(W.Checkbox(panel.content, w, r[2], function() return TR().unitRoles[key] == true end,
            function(v) TR().unitRoles[key] = v or nil end, L("Group members with this role in the group finder (e.g. only DPS).")), 26,
            function() return isEffect() and TR().scope == "group" end)
    end
    panel:Add(W.Checkbox(panel.content, w, L("Nothing to show: keep one entry"), function() return TR().idleEntry end,
        function(v) TR().idleEntry = v end,
        L("When there is nothing to show (no target, a dead target, no enemy being fought, nobody has it), the first listed ability stays on screen instead of disappearing. On All enemies a cycle shows it as \"ready\"; on your target it's the plain icon while you have no target (your colour rules still apply). For a single icon, e.g. Off Balance. It still follows the Load tab (\"Only in combat\" hides it out of combat).")), 26, isEffect)
    panel:Add(W.Checkbox(panel.content, w, L("One entry: how many have it (%)"), function() return TR().summary end,
        function(v) TR().summary = v end,
        L("Instead of an entry per unit: one entry with the % (and number) of the listed units that have it, timed by the one running out first. Use it with Show = Cycle or Always so the units without it count too. {pct} and {value}/{max} in the label.")), 26, isEffect)
    panel:Add(W.Note(panel.content, w, L("All enemies + missing: one entry for every enemy you or your group hit in the last 10 seconds (or that hit you) that doesn't have it. For bosses only, pick Bosses."), 34), 34,
        function() return isEffect() and TR().scope == "enemies" and (TR().mode == "missing" or TR().mode == "always") end)
    panel:Add(W.Checkbox(panel.content, w, L("One entry per listed ability (checklist)"), function() return TR().perAbility end,
        function(v) TR().perAbility = v end, L("Each ability gets its own entry, so you can see exactly which ones are missing.")), 26, isEffect)
    panel:Add(W.Dropdown(panel.content, w, L("Stacks show"), { { "effect", L("The effect's own stacks") }, { "mydots", L("How many of my DoTs are on the unit") } },
        function() return TR().stacksFrom end, function(v) TR().stacksFrom = v end,
        L("\"My DoTs\": for effects whose strength depends on your damage-over-time effects on the enemy, like Touch of Z'en (the game reports no stacks for it).")), 30, isEffect)
    panel:Add(W.Slider(panel.content, w, L("Show at most"), 0, 20, 1, function() return TR().stacksMax end, function(v) TR().stacksMax = v end,
        function(v) return v == 0 and L("No limit") or tostring(v) end, L("E.g. 5 for Touch of Z'en (it counts up to 5 DoTs).")), 44, isEffect)
    panel:Add(W.Slider(panel.content, w, L("Minimum stacks"), 0, 20, 1, function() return TR().minStacks end, function(v) TR().minStacks = v end,
        function(v) return v == 0 and L("Any") or tostring(v) end), 44, isEffect)

    -- "keep it shown after it ends": effects shown while active, and ability timers
    local function canLinger() return (isEffect() and TR().mode == "present") or isCombat() end
    panel:Add(W.Slider(panel.content, w, L("Keep it shown after it ends"), 0, 30, 0.5, function() return TR().linger end,
        function(v) TR().linger = v end, function(v) return v == 0 and L("Off") or string.format("%.1fs", v) end,
        L("When it runs out, the entry stays (red, counting up: +1.2s) so you see it just ended -- e.g. YOUR taunt fell off this enemy. Different from \"missing\": it only follows what this tracker showed.")), 44, canLinger)
    panel:Add(W.Checkbox(panel.content, w, L("Also when it ends early (removed, overwritten)"), function() return TR().lingerEarly end,
        function(v) TR().lingerEarly = v end, L("Off: only when it ran out on its own. An enemy that dies is always removed at once.")), 26,
        function() return canLinger() and TR().linger > 0 end)
    panel:Add(W.Checkbox(panel.content, w, L("...counted from when it would have ended"), function() return TR().lingerToDue end,
        function(v) TR().lingerToDue = v end,
        L("Like Untaunted: when another tank takes your enemy, your ended taunt stays until your taunt would have run out, plus the time above.")), 26,
        function() return canLinger() and TR().linger > 0 and TR().lingerEarly end)
    panel:Add(W.Checkbox(panel.content, w, L("Keep it while that enemy still shows another entry here"), function() return TR().lingerUnit end,
        function(v) TR().lingerUnit = v end,
        L("Like Untaunted: an enemy's ended entries stay while another entry of this tracker is still running on it (Taunt ended, Taunt Immunity still on), and all go together.")), 26,
        function() return canLinger() and TR().linger > 0 end)

    panel:Add(W.Section(panel.content, w, L("Timer")), 30, isCombat)
    panel:Add(W.Note(panel.content, w, L("Ability timers start from an action (a cast, hit or proc) and run for the duration you set. To follow a buff or debuff that's actually on a unit (like Off Balance and its immunity), use Buff / debuff instead."), 34), 34, isCombat)
    panel:Add(W.Button(panel.content, 260, L("Fill from the proc catalogue..."), CatalogueFill,
        L("Over 200 set procs, monster sets, mythics, synergies, passives and champion skills with their timings")), 28, isCombat)
    panel:Add(W.Dropdown(panel.content, w, L("Started by"), C.START_ON, function() return TR().startOn end, function(v) TR().startOn = v end,
        L("An action / proc: a combat event of the abilities above. A buff on me: the buff's own duration and stacks are used, and it ends when the buff fades.")), 30, isCombat)
    local function onAction() return isCombat() and TR().startOn ~= "effect" end
    panel:Add(W.Dropdown(panel.content, w, L("Triggered by"), C.COMBAT_SOURCES, function() return TR().combatSource end, function(v) TR().combatSource = v end), 30, onAction)
    panel:Add(W.Dropdown(panel.content, w, L("Event"), C.COMBAT_RESULTS, function() return TR().combatResult end, function(v) TR().combatResult = v end), 30, onAction)
    panel:Add(W.Checkbox(panel.content, w, L("Count procs instead of timing them"), function() return TR().count end, function(v) TR().count = v end,
        L("Shows how many times it happened this fight (as stacks), e.g. Pearls of Ehlnofey.")), 26, onAction)
    local function timed() return isCombat() and not TR().count end
    panel:Add(W.Slider(panel.content, w, L("Active part"), 0, 120, 0.5, function() return TR().duration end, function(v) TR().duration = v end,
        function(v) if v == 0 then return L("None") end return string.format("%.1fs", v) end,
        L("How long the effect lasts after it starts (e.g. a set's 10 second buff). With \"A buff on me\" the buff's own time is used when it has one.")), 44, timed)
    panel:Add(W.Checkbox(panel.content, w, L("Take the time from the event (hit value)"), function() return TR().durationFromHit end,
        function(v) TR().durationFromHit = v end,
        L("Some events carry their own length in milliseconds (e.g. how long a Sul-Xan soul stays). When there is one it's used instead of the active part above.")), 26, onAction)
    panel:Add(W.Slider(panel.content, w, L("Cooldown in seconds (counted from the start)"), 0, 300, 0.5, function() return TR().cooldown end, function(v) TR().cooldown = v end,
        function(v) if v == 0 then return L("None") end return string.format("%.1fs", v) end,
        L("Seconds until it can happen again, counted from the moment it fired (the slider and the typed number are the same thing: 45 = 45 seconds). E.g. a 10 s buff with a 45 s cooldown: 10 s active, then 35 s greyed out, then \"ready\".")), 44, timed)
    panel:Add(W.Note(panel.content, w, L("Only for Conditions rules: the timer goes active (Step 1) -> cooldown (Step 2) -> ready (Step 0). E.g. a rule \"Step = 0 -> Play sound\" plays a sound when it's ready again."), 34), 34,
        function() return timed() and TR().cooldown > 0 end)
    panel:Add(W.Slider(panel.content, w, L("Ignore repeats within"), 0, 5, 0.1, function() return TR().minInterval end, function(v) TR().minInterval = v end,
        function(v) return string.format("%.1fs", v) end, L("One action can fire several events; repeats inside this window are ignored.")), 44, onAction)
    panel:Add(W.Checkbox(panel.content, w, L("Separate timer per target"), function() return TR().perTarget end, function(v) TR().perTarget = v end), 26,
        function() return onAction() and not TR().count end)
    panel:Add(W.Checkbox(panel.content, w, L("Restart when it fires again"), function() return TR().restartOnRefresh end, function(v) TR().restartOnRefresh = v end,
        L("Off: it's a cooldown -- ignored until the timer (and its cooldown) runs out.")), 26, timed)
    panel:Add(W.Checkbox(panel.content, w, L("Show \"Ready\" when not running"), function() return TR().showReady end, function(v) TR().showReady = v end), 26, isCombat)
    panel:Add(W.Edit(panel.content, w, L("Cooldown length from these abilities' events (IDs, optional)"),
        function() local p = {}; for _, id in ipairs(TR().cooldownIds) do p[#p + 1] = tostring(id) end; return table.concat(p, ", ") end,
        function(v) TR().cooldownIds = U.ParseIds(v) end,
        L("Some stacking sets announce their cooldown as a separate effect; its length (hit value) is used as the cooldown.")), 48, timed)
    panel:Add(W.Edit(panel.content, w, L("End the active part early on these abilities (IDs, optional)"),
        function() local p = {}; for _, id in ipairs(TR().endIds) do p[#p + 1] = tostring(id) end; return table.concat(p, ", ") end,
        function(v) TR().endIds = U.ParseIds(v) end, L("E.g. a set whose buff is consumed by a hit (Turning Tide).")), 48, timed)
    panel:Add(W.Button(panel.content, 160, L("Test fire"), function()
        local t = UI.Current()
        local i, tr = TriggerIndex(), TR()
        if t and tr.abilityIds[1] then DT.Combat.Fire(i > 0 and (t.id .. "#x" .. i) or t.id, tr.abilityIds[1]) end
    end, L("Start the timer now (needs at least one ability)")), 28, onAction)

    ProcsSection(panel, w, isProcs)
    StatSection(panel, w)
    CombatStateSection(panel, w)
    GcdSection(panel, w)
    TickSection(panel, w)
    WeaveSection(panel, w)
    GroupSection(panel, w)
    ResourceSection(panel, w, isResource)
end

TP.HeadsGuard, TP.BuildTriggerTab = HeadsGuard, BuildTriggerTab
