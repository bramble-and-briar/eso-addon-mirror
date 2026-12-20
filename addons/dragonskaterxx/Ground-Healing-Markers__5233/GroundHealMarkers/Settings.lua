GroundHealMarkers = GroundHealMarkers or {}
local GHM = GroundHealMarkers

local PANEL_NAME = "GroundHealMarkersPanel"

local function SkillLabel(skill)
    local stats
    if skill == GHM.CUSTOM_SKILL then
        stats = "radius/duration below"
    elseif skill.shape == "rect" then
        stats = string.format("%gx%gm · %gs · %s", skill.width, skill.length, skill.duration, GHM.SHAPE_LABELS.rect)
    elseif skill.shape == "orb" then
        stats = string.format("%gm · %gs · %s %g m/s", skill.radius, skill.duration, GHM.SHAPE_LABELS.orb, skill.speed)
    else
        stats = string.format("%gm · %gs · %s", skill.radius, skill.duration, GHM.SHAPE_LABELS[skill.shape] or skill.shape)
    end
    local label = string.format("%s  |c999999%s|r", skill.name, stats)
    if skill.ally then label = label .. " |c66CCFF+ally|r" end
    return label
end

--[[ "Custom appearance" for one skill: its own copy of the Appearance settings,
     used instead of the main ones for this skill only (1.6.2). Its controls only
     show while the switch is on (1.6.3). ]]
local styleRefs = {} -- [skill key] = control names of its custom block

local function StyleRef(key, part) return "GroundHealMarkersStyle_" .. key .. "_" .. part end

-- the row a control sits in: LibAddonMenu puts two half-width controls in one container
local function RowOf(c)
    local p = c:GetParent()
    if p and (p:GetName() or ""):find("TwinContainer", 1, true) then return p end
    return c
end

--[[ show or hide one skill's custom settings. LibAddonMenu stacks each control under
     the one before it, so hidden rows would leave a gap: the divider after the block
     is re-anchored under the last visible row instead. ]]
function GHM.UpdateStyleVisibility(key)
    local refs = styleRefs[key]
    if not refs then return end
    local custom, endC = _G[refs.custom], _G[refs.last]
    if not custom or not endC then return end -- menu not built yet
    local s = GHM.sv and GHM.sv.skills[key]
    if not s then return end
    local show = s.customLook == true
    local lastRow = RowOf(custom)
    for _, name in ipairs(refs.rows) do
        local c = _G[name]
        if c then
            local row = RowOf(c)
            row:SetHidden(not show)
            if show then lastRow = row end
        end
    end
    endC:ClearAnchors()
    endC:SetAnchor(TOPLEFT, lastRow, BOTTOMLEFT, 0, 15)
end

function GHM.UpdateAllStyleVisibility()
    for key in pairs(styleRefs) do GHM.UpdateStyleVisibility(key) end
end

local function StyleControls(skill)
    local key = skill.key
    local function S() return GHM.sv.skills[key] end
    local function Off() return not S().enabled or not S().customLook end
    local function Get(k) return GHM.Style(skill, k) end
    local function Set(k, v, refresh)
        local s = S()
        s.style = s.style or {}
        s.style[k] = v
        if refresh then GHM.RefreshVisualSettings() end
    end
    local function Pct(name, k, max, ref, tooltip)
        return {
            type = "slider", name = name, min = 0, max = max, step = 5, width = "half", tooltip = tooltip,
            getFunc = function() return zo_round(Get(k) * 100) end,
            setFunc = function(v) Set(k, v / 100, true) end,
            disabled = Off, reference = ref,
        }
    end
    -- the first control of each row that hides
    styleRefs[key] = {
        custom = StyleRef(key, "custom"),
        rows = { StyleRef(key, "fill"), StyleRef(key, "glow"), StyleRef(key, "fade"), StyleRef(key, "bright") },
        last = StyleRef(key, "end"),
    }
    return {
        {
            type = "checkbox", name = "|cFFCC66Custom appearance|r", reference = StyleRef(key, "custom"),
            tooltip = "Gives " .. skill.name .. " its own look: its own fill, outline, line thickness, glow, size, fade-out and height " ..
                "instead of the main Appearance settings. Turning it on starts from the current main look.",
            getFunc = function() return S().customLook == true end,
            setFunc = function(v)
                GHM.SetCustomLook(key, v)
                GHM.UpdateStyleVisibility(key)
            end,
            default = false,
            disabled = function() return not S().enabled end,
        },
        Pct("Fill opacity", "fillAlpha", 100, StyleRef(key, "fill")),
        Pct("Outline opacity", "lineAlpha", 200, nil, "Solid at 100%. Above it the outline stays solid longer while it fades out."),
        Pct("Glow strength", "glowAlpha", 100, StyleRef(key, "glow")),
        {
            type = "slider", name = "Size scale (%)", min = 80, max = 120, step = 1, width = "half",
            getFunc = function() return zo_round(Get("sizeScale") * 100) end,
            setFunc = function(v) Set("sizeScale", v / 100, true) end,
            disabled = Off,
        },
        {
            type = "slider", name = "Fade out time (s)", min = 0, max = 3, step = 0.25, decimals = 2, width = "half",
            getFunc = function() return Get("fadeOutTime") end,
            setFunc = function(v) Set("fadeOutTime", v) end,
            disabled = Off, reference = StyleRef(key, "fade"),
        },
        {
            type = "slider", name = "Height above floor (cm)", min = 0, max = 50, step = 1, width = "half",
            getFunc = function() return zo_round(Get("heightOffset") * 100) end,
            setFunc = function(v) Set("heightOffset", v / 100, true) end,
            disabled = Off,
        },
        {
            type = "slider", name = "Line thickness (cm)", min = 3, max = 50, step = 1, width = "half",
            getFunc = function() return zo_round((Get("lineWidth") or 0.15) * 100) end,
            setFunc = function(v) Set("lineWidth", v / 100, true) end,
            disabled = Off,
        },
        {
            type = "checkbox", name = "Bright (additive) glow", reference = StyleRef(key, "bright"), width = "half",
            getFunc = function() return Get("additiveGlow") end,
            setFunc = function(v) Set("additiveGlow", v, true) end,
            disabled = Off,
        },
        { type = "divider", reference = StyleRef(key, "end") },
    }
end


-- the "Toggle all skills" button at the top of Skills (1.6.5, one button since 1.6.6)
function GHM.SetAllSkillsEnabled(on)
    local function Set(skill)
        local s = GHM.sv.skills[skill.key]
        if s then s.enabled = on end
    end
    for _, group in ipairs(GHM.SKILL_GROUPS) do
        for _, skill in ipairs(group.skills) do Set(skill) end
    end
    if GHM.CUSTOM_SKILL then Set(GHM.CUSTOM_SKILL) end
    -- redraw the menu so every checkbox (and what it greys out) shows the new state
    if CALLBACK_MANAGER and GHM.settingsPanel then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", GHM.settingsPanel)
    end
end

function GHM.AnySkillEnabled()
    for _, group in ipairs(GHM.SKILL_GROUPS) do
        for _, skill in ipairs(group.skills) do
            local s = GHM.sv.skills[skill.key]
            if s and s.enabled then return true end
        end
    end
    local c = GHM.CUSTOM_SKILL and GHM.sv.skills[GHM.CUSTOM_SKILL.key]
    return c and c.enabled or false
end

-- redraw the settings (checkboxes, greyed-out state, the Memory numbers)
function GHM.RefreshSettingsPanel()
    if CALLBACK_MANAGER and GHM.settingsPanel then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", GHM.settingsPanel)
    end
end

local function MB(bytes)
    if bytes < 100000 then return string.format("%d KB", zo_round(bytes / 1000)) end
    return string.format("%.1f MB", bytes / 1000000)
end

local KIND_LABELS = {
    { "overland", "Overland & cities" },
    { "delve", "Delves & public dungeons" },
    { "dungeon", "Group dungeons" },
    { "trial", "Trials" },
    { "arena", "Arenas" },
}
local KIND_NAMES = {
    overland = "overland", delve = "a delve or public dungeon", dungeon = "a group dungeon",
    trial = "a trial", arena = "an arena", house = "a house",
}

-- the "Saved right now" text of the Memory section (1.6.7)
function GHM.MemoryReport()
    local s = GHM.Terrain.GetMemoryStats()
    if not s then return "" end
    local lines = {}
    for _, kl in ipairs(KIND_LABELS) do
        local e = s.by[kl[1]]
        lines[#lines + 1] = string.format("%s: |cFFFFFF%s|r  (%d zone%s)", kl[2], MB(e.bytes), e.zones, e.zones == 1 and "" or "s")
    end
    if s.by.unsorted.zones > 0 then
        lines[#lines + 1] = string.format("Saved before 1.6.7, sorted when you visit them again: |cFFFFFF%s|r  (%d zone%s)",
            MB(s.by.unsorted.bytes), s.by.unsorted.zones, s.by.unsorted.zones == 1 and "" or "s")
    end
    local pct = s.limit > 0 and zo_round(s.total * 100 / s.limit) or 0
    lines[#lines + 1] = string.format("|cFFFFFFTotal: %s of %s (%d%%)|r", MB(s.total), MB(s.limit), pct)
    local where = KIND_NAMES[s.kind or ""] or "unknown"
    local state
    if s.kind == "house" then
        state = "nothing is learned or saved in houses"
    elseif not s.learning then
        state = "|cFFAA33not learning here|r (Only learn in group instances)"
    elseif not s.saving then
        state = "learning for this visit only (saving is off)"
    else
        state = string.format("learning, %s saved (zone limit %s)", MB(s.hereBytes), MB(s.zoneCap * 23))
    end
    lines[#lines + 1] = string.format("This zone (%s): %s", where, state)
    lines[#lines + 1] = "|c999999Sizes are close estimates of the file size. Updated when you open this menu.|r"
    return table.concat(lines, "\n")
end
local function SkillControls(skill, defaults)
    local key = skill.key
    local def = defaults.skills[key]
    return {
        {
            type = "checkbox",
            name = SkillLabel(skill),
            getFunc = function() return GHM.sv.skills[key].enabled end,
            setFunc = function(v) GHM.sv.skills[key].enabled = v end,
            default = def.enabled,
            width = "half",
        },
        {
            type = "colorpicker",
            name = "Color",
            getFunc = function()
                local c = GHM.sv.skills[key].color
                return c[1], c[2], c[3], 1
            end,
            setFunc = function(r, g, b)
                GHM.sv.skills[key].color = { r, g, b }
            end,
            default = { r = def.color[1], g = def.color[2], b = def.color[3], a = 1 },
            width = "half",
            disabled = function() return not GHM.sv.skills[key].enabled end,
        },
        unpack(StyleControls(skill)),
    }
end

local function AppendAll(target, list)
    for _, c in ipairs(list) do target[#target + 1] = c end
end

local function Percent(name, field, defaults, min, max, tooltip, onSet, disabled)
    local sv = GHM.sv
    return {
        type = "slider", name = name, min = min or 0, max = max or 100, step = 5, tooltip = tooltip,
        getFunc = function() return zo_round(sv[field] * 100) end,
        setFunc = function(v) sv[field] = v / 100; if onSet then onSet() end end,
        default = defaults[field] * 100,
        disabled = disabled,
    }
end

function GHM.BuildSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end
    local sv = GHM.sv
    local defaults = GHM.BuildDefaults()
    -- the ally settings matter for guessed areas, and for shared ones drawn with "My ally settings"
    local function AllyLookOff() return not sv.showAlly and not (sv.showShared and sv.allyLook == "mine") end
    -- group sharing is off until Share.lua gets a protocol id: its settings are hidden then
    local sharingOn = GHM.Share and GHM.Share.IsOn() or false

    local panelData = {
        type = "panel",
        name = GHM.displayName,
        displayName = "|c33FF55Ground Heal Markers|r",
        author = "Ground Heal Markers",
        version = GHM.version,
        slashCommand = "/ghmsettings",
        registerForRefresh = true,
        registerForDefaults = true,
    }
    GHM.settingsPanel = LAM:RegisterAddonPanel(PANEL_NAME, panelData)
    -- custom appearance blocks start hidden for skills that have it off, and follow the Defaults button
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(panel)
        if panel == GHM.settingsPanel then GHM.UpdateAllStyleVisibility() end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
        if panel == GHM.settingsPanel then GHM.RefreshSettingsPanel() end -- fresh Memory numbers
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-RefreshPanel", function(control)
        if control == GHM.settingsPanel then GHM.UpdateAllStyleVisibility() end
    end)
    GHM.OpenSettings = function() LAM:OpenToPanel(GHM.settingsPanel) end

    local options = {
        {
            type = "description",
            text = "Draws a glowing outline on the floor where helpful area abilities are placed. The outline is the exact edge of the area.\n" ..
                "|c999999/ghm test|r circle · |c999999/ghm prayer|r · |c999999/ghm orb|r · |c999999/ghm pulse|r · " ..
                "|c999999/ghm ui|r debug panel · |c999999/ghm debug|r chat log · |c999999/ghm dots|r learned ground · |c999999/ghm lite|r lite mode · |c999999/ghm clear|r",
        },
        { type = "header", name = "General" },
        {
            type = "checkbox", name = "Enable addon",
            getFunc = function() return sv.enabled end,
            setFunc = function(v) sv.enabled = v; if not v then GHM.ClearMarkers() end end,
            default = defaults.enabled,
        },
        {
            type = "checkbox", name = "Only in group instances",
            tooltip = "Only draw areas inside group dungeons, trials and arenas. Overland, delves, public dungeons, houses, Cyrodiil and battlegrounds show nothing. (/ghm test still works anywhere.)",
            getFunc = function() return sv.groupInstancesOnly end,
            setFunc = function(v)
                sv.groupInstancesOnly = v
                if not GHM.IsActive() then GHM.ClearMarkers() end
                GHM.Terrain.RefreshSaving() -- also switches "Only learn in group instances" (Memory)
            end,
            default = defaults.groupInstancesOnly,
            disabled = function() return not sv.enabled end,
        },
        {
            type = "checkbox", name = "Lite mode",
            tooltip = "For trials, big groups and slower PCs. The same markers and features, updated less often:\n" ..
                "- markers are fitted to the ground every 2 s instead of 1 s (orbs 4 times a second instead of 10, moving 30 times a second in between)\n" ..
                "- the learned ground is recalculated less often, and group members' steps are read 2.5 times a second instead of 10\n" ..
                "- Bend over bumps is off\n" ..
                "Markers can take a moment longer to settle on ground nobody has walked yet. Also /ghm lite.",
            getFunc = function() return sv.liteMode end,
            setFunc = function(v) sv.liteMode = v; GHM.ApplyLiteMode() end,
            default = defaults.liteMode,
        },
        {
            type = "checkbox", name = "Show my own abilities",
            getFunc = function() return sv.showOwn end,
            setFunc = function(v) sv.showOwn = v end,
            default = defaults.showOwn,
        },
        {
            type = "checkbox", name = "Snap to the target under my reticle",
            tooltip = "If you are looking at a unit within range when you cast, put the circle under it (matches quickcast behaviour).",
            getFunc = function() return sv.snapToTarget end,
            setFunc = function(v) sv.snapToTarget = v end,
            default = defaults.snapToTarget,
        },
        {
            type = "checkbox", name = "Show debug panel",
            tooltip = "Small movable window that shows which tracked heals/buffs you are receiving right now, and whether you are inside each circle. Also /ghm ui.",
            getFunc = function() return sv.debugPanel end,
            setFunc = function(v) sv.debugPanel = v; GHM.UpdateDebugPanelVisibility() end,
            default = defaults.debugPanel,
        },

        { type = "header", name = "Appearance" },
        {
            type = "slider", name = "Line thickness (cm)", min = 3, max = 50, step = 1,
            tooltip = "How wide the outline is. The outline is a chain of thin solid lines lying on the ground, sharp from any angle and distance. Thin looks cleanest up close; thicker stays easier to see far away and at low angles.",
            getFunc = function() return zo_round(sv.lineWidth * 100) end,
            setFunc = function(v) sv.lineWidth = v / 100; GHM.RefreshVisualSettings() end,
            default = defaults.lineWidth * 100,
        },
        {
            type = "checkbox", name = "Dark edge on lines",
            tooltip = "A thin black border along both sides of the outline, so it stands out on bright or busy floors.",
            getFunc = function() return sv.lineDarkEdge end,
            setFunc = function(v) sv.lineDarkEdge = v; GHM.RefreshVisualSettings() end,
            default = defaults.lineDarkEdge,
        },
        Percent("Fill opacity", "fillAlpha", defaults, 0, 100, "At 0% no fill is drawn at all (the cheapest).",
            function() GHM.RefreshVisualSettings() end),
        Percent("Outline opacity", "lineAlpha", defaults, 0, 200,
            "Solid at 100%. Above it the outline stays solid longer while it fades out.",
            function() GHM.RefreshVisualSettings() end),
        Percent("Glow strength", "glowAlpha", defaults, 0, 100, "A soft halo along the outline. Off by default for a clean edge like the game's own circles.",
            function() GHM.RefreshVisualSettings() end),
        {
            type = "checkbox", name = "Bright (additive) glow",
            tooltip = "Makes the halo brighter. Only matters when Glow strength is above 0.",
            getFunc = function() return sv.additiveGlow end,
            setFunc = function(v) sv.additiveGlow = v; GHM.RefreshVisualSettings() end,
            default = defaults.additiveGlow,
        },
        {
            type = "slider", name = "Size scale (%)", min = 80, max = 120, step = 1,
            tooltip = "Fine-tune if the outline doesn't line up with the in-game effect.",
            getFunc = function() return zo_round(sv.sizeScale * 100) end,
            setFunc = function(v) sv.sizeScale = v / 100; GHM.RefreshVisualSettings() end,
            default = defaults.sizeScale * 100,
        },
        {
            type = "slider", name = "Fade out time (seconds)", min = 0, max = 3, step = 0.25, decimals = 2,
            getFunc = function() return sv.fadeOutTime end,
            setFunc = function(v) sv.fadeOutTime = v end,
            default = defaults.fadeOutTime,
        },
        {
            type = "slider", name = "Height above floor (cm)", min = 0, max = 50, step = 1,
            getFunc = function() return zo_round(sv.heightOffset * 100) end,
            setFunc = function(v) sv.heightOffset = v / 100 end,
            default = defaults.heightOffset * 100,
        },
        {
            type = "checkbox", name = "Hide behind terrain and objects",
            tooltip = "Advanced, best left off. ESO draws addon markers after the world, so walls and characters can't cover them either way; this only makes markers test against each other.",
            getFunc = function() return sv.useDepthBuffer end,
            setFunc = function(v) sv.useDepthBuffer = v; GHM.RefreshVisualSettings() end,
            default = defaults.useDepthBuffer,
        },

        { type = "header", name = "Floor & slopes" },
        {
            type = "description",
            text = "The game doesn't tell addons where the ground is, so Ground Heal Markers |c33FF55learns it|r from where you, " ..
                "your group members stand (player characters only). It is always used for casting while jumping (the floor under you) and for aiming up and down slopes. " ..
                "Below you choose how markers are drawn on slopes. " ..
                "They follow the ground better the more of an area you and your group have walked over. See |cFFCC66Memory|r below for what is learned and saved. " ..
                "|c999999/ghm dots|r shows the learned ground points, |c999999/ghm terrain|r prints stats.",
        },
        {
            type = "checkbox", name = "Tilt markers on slopes",
            tooltip = "On: each marker is one texture tilted to fit the slope under it (cheap). Off: markers are flat at the ground height of their centre. The jump and aiming fixes work either way.",
            getFunc = function() return sv.terrainFollow end,
            setFunc = function(v)
                sv.terrainFollow = v
                for _, m in ipairs(GHM.markers) do m.layoutDirty = true end
            end,
            default = defaults.terrainFollow,
        },
        {
            type = "checkbox", name = "Bend over bumps (tiles) |cFFAA33[work in progress]|r",
            tooltip = "Work in progress: may look rough in places. On bumpy ground, cut markers into small tiles that each follow the ground under them. Looks best on uneven ground but costs some performance, most with many markers down (trials). Off: one tilted texture per marker. Always off in Lite mode.",
            getFunc = function() return sv.terrainTiles end,
            setFunc = function(v)
                sv.terrainTiles = v
                for _, m in ipairs(GHM.markers) do m.layoutDirty = true end
            end,
            default = defaults.terrainTiles,
            disabled = function() return not sv.terrainFollow or sv.liteMode end,
        },
        {
            type = "dropdown", name = "Slope drawing",
            tooltip = "How markers are tilted onto slopes. Auto picks the best this client allows (check with /ghm probe). Axes: exact on any slope. Pitch: tilted up the slope, narrow columns across it. Stepped: flat tiles at their own heights (shows small steps).",
            choices = { "Auto", "Axes", "Pitch", "Stepped" },
            choicesValues = { "auto", "axes", "pitch", "stepped" },
            getFunc = function() return sv.meshMethod or "auto" end,
            setFunc = function(v)
                sv.meshMethod = v
                GHM.Mesh.ApplyMethodSetting()
            end,
            default = defaults.meshMethod,
            disabled = function() return not sv.terrainFollow end,
        },

        { type = "header", name = "Memory (learned ground)" },
        {
            type = "description",
            text = "|cFFFFFFIn short:|r the addon learns how high the ground is from where you and your group walk, so markers sit right " ..
                "on slopes, stairs and when you cast while jumping. It's saved per zone, up to the limit below (only heights, nothing personal, " ..
                "never sent anywhere), and the zones you visited longest ago are deleted when it's full. It costs almost nothing while you play. " ..
                "A big limit makes loading screens slightly longer.",
        },
        {
            type = "submenu", name = "More info: what it is, performance, limits",
            controls = {
                {
                    type = "description", title = "|cFFCC66What it is|r",
                    text = "The game only tells addons how high the ground is where a character is standing. So Ground Heal Markers " ..
                        "|c33FF55learns the ground|r from where you and your group members walk: about 10 times a second it notes the " ..
                        "height under each player character, on a 1 m grid, with up to 3 floors per spot (bridges, stairs, balconies).",
                },
                {
                    type = "description", title = "|cFFCC66What it's used for|r",
                    text = "- The height of a marker when you cast at a spot higher or lower than you (slopes, stairs, max range).\n" ..
                        "- Casting while jumping or falling: the marker lands on the floor, not in the air.\n" ..
                        "- Tilting markers on slopes and bending them over bumps (Floor & slopes).\n" ..
                        "Where nothing is learned yet, markers sit at your own height. The more you and your group have walked an area, the better it fits.",
                },
                {
                    type = "description", title = "|cFFCC66What gets saved|r",
                    text = "With |cFFFFFFRemember learned ground|r on, each zone's ground is saved in your SavedVariables file " ..
                        "(Documents\\Elder Scrolls Online\\live\\SavedVariables\\GroundHealMarkers.lua), so places you play often are " ..
                        "already mapped next time. It's only heights on a grid, nothing about you or anyone else. Houses are never saved. Nothing is sent anywhere.",
                },
                {
                    type = "description", title = "|cFFCC66Performance|r",
                    text = "- Learning: reading up to 12 positions 10 times a second plus a little math (group members 2.5 times a second in Lite mode). Too small to notice.\n" ..
                        "- Using it: heights near your markers are worked out once and kept; with people walking over a spot, it's redone " ..
                        "at most every 2.5 s (5 s in Lite mode).\n" ..
                        "- Saving: a few pieces every half second while you play, the rest when you log out or /reloadui.\n" ..
                        "- Loading screens: ESO reads the whole saved file at login and every /reloadui, and writes it at logout. " ..
                        "At a few MB that adds very little. Near 25 MB, expect slightly longer loading screens, more on slower PCs.\n" ..
                        "- Game memory: the saved file stays loaded (about its own size), and the zone you're in is unpacked around you as you move, " ..
                        "capped at 90,000 points (roughly 10-20 MB in the biggest zones). That part is freed when you leave the zone.",
                },
                {
                    type = "description", title = "|cFFCC66Limits|r",
                    text = "- Total: the |cFFFFFFSaved ground limit|r slider below. If the saved ground is over it at login or /reloadui, " ..
                        "the zones you haven't visited for the longest are deleted until it's under 80% of the limit. The zone you're in is never deleted.\n" ..
                        "- One zone: 40% of the limit (at least about 0.9 MB). A full zone keeps improving the spots it has, but stops adding new ones.\n" ..
                        "- For scale (estimates): 1 m² is about 23 bytes. A dungeon run is roughly 0.1-0.25 MB, a trial with a full group 0.25-1 MB, " ..
                        "an overland zone you quest through 0.5-2 MB.",
                },
            },
        },
        {
            type = "checkbox", name = "Remember learned ground between sessions",
            tooltip = "Saves the learned ground per zone (not in houses), so places you play often are already mapped. Off: ground is only learned for the current visit and forgotten when you leave.",
            getFunc = function() return sv.terrainSave end,
            setFunc = function(v) sv.terrainSave = v; GHM.Terrain.RefreshSaving() end,
            default = defaults.terrainSave,
        },
        {
            type = "checkbox", name = "Learn from group members",
            tooltip = "Group members' footsteps map the ground where you aren't standing (a big help in trials). Only their positions are read; nothing is sent.",
            getFunc = function() return sv.terrainFromGroup end,
            setFunc = function(v) sv.terrainFromGroup = v end,
            default = defaults.terrainFromGroup,
        },
        {
            type = "checkbox", name = "Only learn in group instances",
            tooltip = "Only learn new ground in group dungeons, trials and arenas, so overland doesn't use up the space. " ..
                "Ground already saved for other places is still used, and the jump and aiming fixes work less well where nothing is learned. " ..
                "Always on (greyed out) while General > Only in group instances is on.",
            getFunc = function() return GHM.LearnOnlyInInstances() end,
            setFunc = function(v) sv.terrainInstancesOnly = v; GHM.Terrain.RefreshSaving() end,
            default = defaults.terrainInstancesOnly,
            disabled = function() return sv.groupInstancesOnly end,
        },
        {
            type = "slider", name = "Saved ground limit (MB)", min = 1, max = 25, step = 1,
            tooltip = "How much learned ground may be saved in total. 5 MB holds many trials and dungeons. " ..
                "Bigger means fewer zones deleted, but slightly longer loading screens near the top.",
            getFunc = function() return sv.terrainMaxMB end,
            setFunc = function(v) sv.terrainMaxMB = v end,
            default = defaults.terrainMaxMB,
            warning = "Lowering it deletes the zones you visited longest ago at your next login or /reloadui.",
            disabled = function() return not sv.terrainSave end,
        },
        {
            type = "description", title = "|cFFCC66Saved right now|r",
            text = function() return GHM.MemoryReport() end,
        },
        {
            type = "button", name = "Forget this zone", width = "half",
            tooltip = "Clears the learned ground of the zone you are in (e.g. if markers sit wrong somewhere).",
            func = function() GHM.Terrain.ForgetZone(); GHM.PrintTerrainStats(); GHM.RefreshSettingsPanel() end,
        },
        {
            type = "button", name = "Forget all zones", width = "half",
            tooltip = "Clears all learned and saved ground.",
            func = function() GHM.Terrain.ForgetAll(); GHM.PrintTerrainStats(); GHM.RefreshSettingsPanel() end,
            isDangerous = true,
            warning = "Clears the learned ground of every zone.",
        },

        { type = "header", name = "Instant and moving abilities" },
        {
            type = "slider", name = "Burst display time (seconds)", min = 0.5, max = 5, step = 0.25, decimals = 2,
            tooltip = "How long instant bursts (Echoing Vigor, Combat Prayer, ...) stay on the floor.",
            getFunc = function() return sv.burstTime end,
            setFunc = function(v) sv.burstTime = v end,
            default = defaults.burstTime,
        },
        {
            type = "dropdown", name = "Combat Prayer direction fix",
            tooltip = "If /ghm prayer points sideways or behind you, change this until it points where you face.",
            choices = { "0°", "90°", "180°", "270°" }, choicesValues = { 0, 90, 180, 270 },
            getFunc = function() return sv.coneYawOffset end,
            setFunc = function(v) sv.coneYawOffset = v end,
            default = defaults.coneYawOffset,
        },
        {
            type = "slider", name = "Combat Prayer windup (seconds)", min = 0, max = 1.2, step = 0.05, decimals = 2,
            tooltip = "Combat Prayer only fires when the staff slams down (~0.65s after pressing, measured in game). Until then the rectangle follows your character's facing, shown faintly, then locks where it fired. It locks sooner if the heal lands first. 0 = no follow, place it instantly on the key press.",
            getFunc = function() return sv.prayerWindup end,
            setFunc = function(v) sv.prayerWindup = v end,
            default = defaults.prayerWindup,
        },
        {
            type = "slider", name = "Orb speed fine-tune (%)", min = 70, max = 130, step = 1,
            tooltip = "Energy Orb moves 1.5 m/s (measured in game), Mystic Orb 1.2 m/s. If the orb drifts toward the front of its circle, raise this; toward the back, lower it.",
            getFunc = function() return zo_round(sv.orbSpeedScale * 100) end,
            setFunc = function(v) sv.orbSpeedScale = v / 100 end,
            default = defaults.orbSpeedScale * 100,
        },
        {
            type = "checkbox", name = "Direction arrows on orbs",
            tooltip = "Draws arrows inside orb circles (Energy Orb, Mystic Orb) pointing the way the orb is moving. Same colour as the orb's marker, with a black outline.",
            getFunc = function() return sv.orbArrows end,
            setFunc = function(v)
                sv.orbArrows = v
                for _, m in ipairs(GHM.markers) do m.layoutDirty = true end
            end,
            default = defaults.orbArrows,
        },

        { type = "header", ghmGroupSection = true,
            name = sharingOn and "Group members' abilities" or "|c777777Group members' abilities (OFF)|r" },
        {
            type = "description",
            text = function()
                local S = GHM.Share
                local status
                if not S or not S.available then
                    status = "|cFF6666Off: " .. (S and S.status or "not loaded") .. ".|r Install LibGroupBroadcast to share."
                else
                    status = "|c66FF66Ready.|r Type /ghm share to see what was sent and received."
                end
                return "|c66CCFFShared areas are exact.|r When a group member who also has this addon (and " ..
                    "LibGroupBroadcast) places an area, their game sends its spot, size and time left to the group, " ..
                    "and yours draws it exactly where they put it, about a second after they cast. Yours go to them " ..
                    "the same way. Sharing: " .. status
            end,
        },
        {
            type = "checkbox", name = "Share my areas with my group",
            tooltip = "Sends where you place your areas to group members who have this addon. Uses about 16 bytes " ..
                "per cast on the game's group data channel, no internet.",
            getFunc = function() return sv.shareOwn end,
            setFunc = function(v) sv.shareOwn = v end,
            default = defaults.shareOwn,
        },
        {
            type = "checkbox", name = "Show areas group members share",
            getFunc = function() return sv.showShared end,
            setFunc = function(v)
                sv.showShared = v
                if not v then GHM.RemoveMarkers(function(m) return m.shared end) end
            end,
            default = defaults.showShared,
        },
        {
            type = "checkbox", name = "Guess areas of allies without the addon",
            tooltip = "The game only reports another player's area when it heals you, and never where it was placed. " ..
                "The guess starts where you stood on the first tick and narrows down as you get healed (or stop " ..
                "being healed) in other spots. Never used for group members who share their areas.",
            getFunc = function() return sv.showAlly end,
            setFunc = function(v) sv.showAlly = v; GHM.RefreshListeners() end,
            default = defaults.showAlly,
        },
        {
            type = "checkbox", name = "Group members only",
            tooltip = "Only guess areas cast by group members.",
            getFunc = function() return sv.allyGroupOnly end,
            setFunc = function(v) sv.allyGroupOnly = v end,
            default = defaults.allyGroupOnly,
            disabled = function() return not sv.showAlly end,
        },
        {
            type = "dropdown", name = "Shared areas look",
            tooltip = "As their caster set them up: the same color, fill, outline and glow they see on their own screen.\n" ..
                "My ally settings: drawn with the ally settings below, the same for everyone.",
            choices = { "As their caster set them up", "My ally settings" },
            choicesValues = { "caster", "mine" },
            getFunc = function() return sv.allyLook end,
            setFunc = function(v) sv.allyLook = v; GHM.RefreshVisualSettings() end,
            default = defaults.allyLook,
            disabled = function() return not sv.showShared end,
        },
        {
            type = "description",
            text = "|c999999Ally settings: used for shared areas when \"My ally settings\" is picked above, and for guessed areas.|r",
        },
        Percent("Ally fill opacity", "allyFillAlpha", defaults, 0, 100, nil,
            function() GHM.RefreshVisualSettings() end, AllyLookOff),
        Percent("Ally outline opacity", "allyLineAlpha", defaults, 0, 200,
            "Above 100% a second copy of the outline is drawn on top of the first, for a bolder edge.",
            function() GHM.RefreshVisualSettings() end, AllyLookOff),
        Percent("Ally marker opacity", "allyAlphaMult", defaults, 10, 100,
            "Fades all of the above together.", function() GHM.RefreshVisualSettings() end, AllyLookOff),
        {
            type = "checkbox", name = "Use each skill's own color for allies",
            tooltip = "Off: all ally markers use the ally color below, so you can tell them apart from yours.",
            getFunc = function() return sv.allyUseOwnColor end,
            setFunc = function(v) sv.allyUseOwnColor = v end,
            default = defaults.allyUseOwnColor,
            disabled = AllyLookOff,
        },
        {
            type = "colorpicker", name = "Ally color",
            getFunc = function() return sv.allyColor[1], sv.allyColor[2], sv.allyColor[3], 1 end,
            setFunc = function(r, g, b) sv.allyColor = { r, g, b } end,
            default = { r = defaults.allyColor[1], g = defaults.allyColor[2], b = defaults.allyColor[3], a = 1 },
            disabled = function() return AllyLookOff() or sv.allyUseOwnColor end,
        },

        { type = "header", name = "Skills" },
        {
            type = "button", name = "Toggle all skills",
            tooltip = "Turns every skill in the lists below off if any is on, or all of them on if all are off (Custom abilities included). Colors and custom appearance are kept.",
            func = function() GHM.SetAllSkillsEnabled(not GHM.AnySkillEnabled()) end,
        },
        {
            type = "description",
            text = "|c999999Radius · duration · shape at max rank. The real radius and duration of your own casts are read from the game when it reports them.|r",
        },
    }

    for _, group in ipairs(GHM.SKILL_GROUPS) do
        local controls = {}
        for _, skill in ipairs(group.skills) do
            AppendAll(controls, SkillControls(skill, defaults))
        end
        options[#options + 1] = { type = "submenu", name = group.name, controls = controls }
    end

    local customControls = {
        {
            type = "description",
            text = "Add any other ability by name or ID, separated by commas. Use |c999999/ghm debug|r and cast it to see its ID. Custom abilities are placed where you aim.",
        },
        {
            type = "editbox", name = "Abilities", isMultiline = true,
            getFunc = function() return sv.customAbilities end,
            setFunc = function(v) sv.customAbilities = v; GHM.ApplyCustomAbilities(v) end,
            default = defaults.customAbilities,
        },
        {
            type = "slider", name = "Radius (m)", min = 2, max = 30, step = 1,
            getFunc = function() return sv.customRadius end,
            setFunc = function(v) sv.customRadius = v end,
            default = defaults.customRadius,
        },
        {
            type = "slider", name = "Duration (s)", min = 1, max = 60, step = 1,
            getFunc = function() return sv.customDuration end,
            setFunc = function(v) sv.customDuration = v end,
            default = defaults.customDuration,
        },
    }
    AppendAll(customControls, SkillControls(GHM.CUSTOM_SKILL, defaults))
    options[#options + 1] = { type = "submenu", name = "Custom abilities", controls = customControls }

    if not sharingOn then
        -- keep the greyed-out header, hide its settings (they stay in the code for later)
        local i = 1
        while options[i] and not options[i].ghmGroupSection do i = i + 1 end
        i = i + 1
        while options[i] and options[i].type ~= "header" do table.remove(options, i) end
    end
    LAM:RegisterOptionControls(PANEL_NAME, options)
end
