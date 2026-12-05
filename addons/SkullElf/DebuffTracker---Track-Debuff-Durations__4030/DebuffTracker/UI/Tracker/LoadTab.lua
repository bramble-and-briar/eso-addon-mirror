-- The Load tab: when the tracker is on at all.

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

local function ZonesSection(panel, w, LD, SetFlag, Polarity)
    panel:Add(W.Section(panel.content, w, L("Zones (none checked = everywhere)")))
    Polarity("zones", L("The zones below:"), function() return next(LD().zoneTypes) ~= nil or #LD().zoneIds > 0 or #LD().zoneNames > 0 end)
    for _, z in ipairs(C.ZONE_TYPES) do
        local g, s = SetFlag("zoneTypes", z[1])
        panel:Add(W.Checkbox(panel.content, w / 2, z[2], g, s), 26, nil, 0)
    end
    panel:Add(W.Edit(panel.content, w, L("Zone IDs (comma separated)"), function() return U.JoinList(LD().zoneIds) end,
        function(v) LD().zoneIds = U.ParseIds(v) end), 48)
    panel:Add(W.Button(panel.content, 220, L("Add the zone I'm in"), function()
        local id = DT.Load.zone.id
        if id and id > 0 and not U.Contains(LD().zoneIds, id) then LD().zoneIds[#LD().zoneIds + 1] = id end
        UI.Changed()
    end), 28)
end

local function RoleClassSection(panel, w, LD, SetFlag, Polarity)
    panel:Add(W.Section(panel.content, w, L("Role and class (none checked = any)")))
    Polarity("roles", L("The roles below:"), function() return next(LD().roles) ~= nil end)
    for _, r in ipairs(C.ROLES) do
        local g, s = SetFlag("roles", r[1])
        panel:Add(W.Checkbox(panel.content, w, r[2], g, s))
    end
    Polarity("classes", L("The classes below:"), function() return next(LD().classes) ~= nil end)
    for _, c in ipairs(C.CLASSES) do
        local g, s = SetFlag("classes", c[1])
        local name = c[2]
        local n = GetClassName(GENDER_MALE, c[1])
        if n and n ~= "" then name = U.CleanName(n) end
        panel:Add(W.Checkbox(panel.content, w, name, g, s))
    end
end

local function GearSection(panel, w, LD, Polarity)
    panel:Add(W.Section(panel.content, w, L("Gear and characters")))
    Polarity("sets", L("The sets below:"), function() return LD().setId > 0 or #LD().setNames > 0 end)
    panel:Add(W.Edit(panel.content, w, L("Set equipped (set ID, 0 = off)"), function() return tostring(LD().setId) end,
        function(v) LD().setId = tonumber(v) or 0 end), 48)
    panel:Add(W.Checkbox(panel.content, w, L("Needs the full set (its full bonus)"), function() return LD().setFull end, function(v) LD().setFull = v end,
        L("Uses the set's own piece count: 5 for most sets, 2 for monster sets, 1 for mythics.")), 26, function() return LD().setId > 0 end)
    panel:Add(W.Slider(panel.content, w, L("Pieces needed"), 1, 12, 1, function() return LD().setPieces end, function(v) LD().setPieces = v end,
        nil, nil, function() return LD().setId == 0 or LD().setFull end))
    panel:Add(W.Checkbox(panel.content, w, L("Count the other weapon bar too"), function() return LD().setBackbar end, function(v) LD().setBackbar = v end,
        L("On: set pieces on your other bar count (a two-hander counts twice).")), 26, function() return LD().setId > 0 end)
    Polarity("skills", L("The skills below:"), function() return #LD().skills > 0 or #LD().skillNames > 0 end)
    panel:Add(W.Edit(panel.content, w, L("One of these skills slotted (IDs or names, either bar)"),
        function()
            local parts = {}
            for _, id in ipairs(LD().skills) do parts[#parts + 1] = tostring(id) end
            for _, n in ipairs(LD().skillNames) do parts[#parts + 1] = n end
            return table.concat(parts, ", ")
        end,
        function(v) LD().skills = U.ParseIds(v); LD().skillNames = U.ParseNames(v) end), 48)
    panel:Add(W.Edit(panel.content, w, L("One of these full sets worn (set names in English, comma separated)"),
        function() return table.concat(LD().setNames, ", ") end,
        function(v)
            local list = {}
            for part in tostring(v):gmatch("[^,]+") do
                local n = U.Trim(part)
                if n ~= "" then list[#list + 1] = n end
            end
            LD().setNames = list
        end, L("E.g. Roar of Alkosh. Matched in any game language when LibSets is installed (on English clients without it too). Perfected versions count.")), 48)
    Polarity("cp", L("The champion skills below:"), function() return #LD().cpSkills > 0 end)
    panel:Add(W.Edit(panel.content, w, L("One of these champion skills slotted (champion skill IDs)"),
        function() local p = {}; for _, id in ipairs(LD().cpSkills) do p[#p + 1] = tostring(id) end; return table.concat(p, ", ") end,
        function(v) LD().cpSkills = U.ParseIds(v) end, L("E.g. 51 = Expert Evasion, 52 = Slippery.")), 48)
    panel:Add(W.Edit(panel.content, w, L("Zones whose name contains (comma separated; see \"The zones below\" above)"),
        function() return U.JoinList(LD().zoneNames) end,
        function(v) LD().zoneNames = U.ParseNames(v) end), 48)
    Polarity("bosses", L("The bosses below:"), function() return #LD().bossNames > 0 end)
    panel:Add(W.Edit(panel.content, w, L("A boss whose name contains (comma separated)"),
        function() return U.JoinList(LD().bossNames) end,
        function(v) LD().bossNames = U.ParseNames(v) end), 48)
    Polarity("characters", L("The characters below:"), function() return #LD().characters > 0 end)
    panel:Add(W.Edit(panel.content, w, L("These characters (comma separated, empty = all)"),
        function() return U.JoinList(LD().characters) end,
        function(v)
            local list = {}
            for part in tostring(v):gmatch("[^,]+") do
                local n = U.Trim(part)
                if n ~= "" then list[#list + 1] = n end
            end
            LD().characters = list
        end), 48)
end

local function BuildLoadTab(panel, w)
    local function LD() return T().load end
    local function SetFlag(setName, key) return function() return LD()[setName][key] == true end, function(v) LD()[setName][key] = v or nil end end
    -- "Only when / Never when" for a list (HyperTools' "!" prefix, as a plain switch). Shown once the
    -- list has something in it.
    local function Polarity(group, label, used)
        panel:Add(W.Segmented(panel.content, w, label, C.LOAD_POLARITY,
            function() return LD().never[group] and "never" or "only" end,
            function(v) LD().never[group] = (v == "never") or nil end), 50, used)
    end

    panel:Add(W.Section(panel.content, w, L("When this tracker is active")))
    UI.loadStatus = W.Label(panel.content, "", "ZoFontGame", { 0.62, 0.88, 0.80, 1 })
    UI.loadStatus:SetDimensions(w, 24)
    UI.loadStatus:SetVerticalAlignment(TEXT_ALIGN_TOP)
    -- long reasons wrap onto a second line instead of being cut
    UI.loadStatus.autoHeight = function()
        local h = math.max(24, W.TextHeight(UI.loadStatus:GetText(), w, "game", UI.loadStatus))
        UI.loadStatus:SetDimensions(w, h)
        return h
    end
    panel:Add(UI.loadStatus, 24)
    -- re-checked every second while the editor is open (combat, zone, boss can change any time)
    function UI.RefreshLoadStatus()
        local t = UI.Current()
        if not t then UI.loadStatus:SetText(""); return end
        local ok, reason = DT.Load.Check(t, DT.Load.Context())
        if ok then
            UI.loadStatus:SetText(L("Active right now"))
            UI.loadStatus:SetColor(0.62, 0.88, 0.80, 1)
        else
            local text = L("Not active right now: <<1>>", reason or "?")
            if DT.editorPreview or DT.testMode then text = text .. L(" (sample data still shows it)") end
            UI.loadStatus:SetText(text)
            UI.loadStatus:SetColor(0.9, 0.6, 0.4, 1)
        end
        -- re-flow the tab if the status needs more (or fewer) lines than before
        local h = UI.loadStatus.autoHeight()
        if h ~= UI.loadStatus.lastHeight then
            UI.loadStatus.lastHeight = h
            if not panel.scroll:IsHidden() then panel:Layout() end
        end
    end
    W.Register(UI.RefreshLoadStatus, "load status")
    panel:Add(W.Segmented(panel.content, w, L("Combat"), C.COMBAT_LOAD, function() return LD().combat end, function(v) LD().combat = v end))
    panel:Add(W.Slider(panel.content, w, L("Stay shown after combat"), 0, 30, 1, function() return LD().combatLinger end,
        function(v) LD().combatLinger = v end, function(v) return v <= 3 and L("3 s (usual)") or string.format("%d s", v) end,
        L("How long it stays after the fight ends. Up to 3 s it's the usual grace (the game's combat state flickers mid-fight).")), 44,
        function() return LD().combat == "in" end)
    panel:Add(W.Segmented(panel.content, w, L("Group"), C.GROUP_LOAD, function() return LD().group end, function(v) LD().group = v end))
    -- boss fights / trash: per tracker rather than a profile swap mid-instance (nothing rebuilds, a boss frame
    -- blinking out doesn't throw every window around)
    panel:Add(W.Segmented(panel.content, w, L("Fights"), C.FIGHT_LOAD,
        function() return LD().bossOnly and "boss" or (LD().trashOnly and "trash" or "any") end,
        function(v) LD().bossOnly, LD().trashOnly = v == "boss", v == "trash" end), 50)
    panel:Add(W.Checkbox(panel.content, w, L("Hide while I'm dead"), function() return LD().hideDead end, function(v) LD().hideDead = v end))
    panel:Add(W.Segmented(panel.content, w, L("Werewolf form"), C.WEREWOLF_LOAD, function() return LD().werewolf end, function(v) LD().werewolf = v end), 50)

    ZonesSection(panel, w, LD, SetFlag, Polarity)
    RoleClassSection(panel, w, LD, SetFlag, Polarity)
    GearSection(panel, w, LD, Polarity)
end

TP.BuildLoadTab = BuildLoadTab
