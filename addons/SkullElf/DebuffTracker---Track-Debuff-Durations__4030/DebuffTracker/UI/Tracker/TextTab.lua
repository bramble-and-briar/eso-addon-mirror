-- The Text & colors tab.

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

local function ColorsSection(panel, w)
    panel:Add(W.Section(panel.content, w, L("Colors")))
    panel:Add(W.Segmented(panel.content, w, nil, C.COLOR_MODES, function() return DS().colorMode end, function(v) DS().colorMode = v end))
    local function timed() return DS().colorMode ~= "solid" end
    panel:Add(W.Color(panel.content, w, L("Just applied"), function() return DS().colorFull end, function(v) DS().colorFull = v end), 30, timed)
    panel:Add(W.Color(panel.content, w, L("Half way"), function() return DS().colorMid end, function(v) DS().colorMid = v end), 30, timed)
    panel:Add(W.Color(panel.content, w, L("About to expire"), function() return DS().colorEnd end, function(v) DS().colorEnd = v end), 30, timed)
    panel:Add(W.Color(panel.content, w, L("Color"), function() return DS().colorSolid end, function(v) DS().colorSolid = v end), 30,
        function() return DS().colorMode == "solid" end)
    panel:Add(W.Color(panel.content, w, L("Text"), function() return DS().textColor end, function(v) DS().textColor = v end))
    panel:Add(W.Checkbox(panel.content, w, L("Separate timer and stack colors"), function() return DS().separateTextColors end,
        function(v) DS().separateTextColors = v end))
    local function sep() return DS().separateTextColors end
    panel:Add(W.Color(panel.content, w, L("Timer text"), function() return DS().timerColor end, function(v) DS().timerColor = v end), 30, sep)
    panel:Add(W.Color(panel.content, w, L("Stack text"), function() return DS().stackColor end, function(v) DS().stackColor = v end), 30, sep)
    local function hasCooldown()
        local tr = T().trigger
        return tr.type == "procs" or (tr.type == "combat" and tr.cooldown > 0)
    end
    panel:Add(W.Color(panel.content, w, L("Cooldown (ability timers)"), function() return DS().cooldownColor end, function(v) DS().cooldownColor = v end), 30, hasCooldown)
    local function healthBars()
        local tr = T().trigger
        if tr.type == "group" then return tr.healthVisuals and (DS().type == "bars" or DS().type == "frames") end
        return tr.type == "resource" and tr.powerType == "health" and tr.healthVisuals and DS().type == "bars"
    end
    panel:Add(W.Color(panel.content, w, L("Damage shield (health bars)"), function() return DS().shieldColor end, function(v) DS().shieldColor = v end), 30, healthBars)
    panel:Add(W.Color(panel.content, w, L("Trauma (health bars)"), function() return DS().traumaColor end, function(v) DS().traumaColor = v end), 30, healthBars)
    panel:Add(W.Color(panel.content, w, L("Can't be healed (health bars)"), function() return DS().noHealColor end, function(v) DS().noHealColor = v end), 30, healthBars)
    panel:Add(W.Checkbox(panel.content, w, L("Another bar colour while invulnerable"), function() return DS().invulnerableOn end,
        function(v) DS().invulnerableOn = v end,
        L("While the unit can't be damaged (a boss between phases, behind a shield mechanic) -- what the game's own bar shows with its \"unwavering\" overlay. A rule's colour still wins (rule: Invulnerable (health bars)).")), 26, healthBars)
    panel:Add(W.Color(panel.content, w, L("Invulnerable (health bars)"), function() return DS().invulnerableColor end, function(v) DS().invulnerableColor = v end), 30,
        function() return healthBars() and DS().invulnerableOn end)
    panel:Add(W.Checkbox(panel.content, w, L("Grey icon while on cooldown"), function() return DS().cooldownDesaturate end,
        function(v) DS().cooldownDesaturate = v end), 26, hasCooldown)
    panel:Add(W.Color(panel.content, w, L("Window background (the box around them all)"), function() return DS().background end, function(v) DS().background = v end))
    -- the window's own border
    panel:Add(W.Color(panel.content, w, L("Window border"), function() return DS().windowEdge or DT.Style.Look(DS()).windowEdge end,
        function(v) DS().windowEdge = v end), 30, function() return DS().type ~= "alert" and not D_NO_WINDOW[DS().type] end)
    panel:Add(W.Slider(panel.content, w, L("Window border thickness"), 0, 10, 1, function() return DS().windowEdgeSize end,
        function(v) DS().windowEdgeSize = v end, function(v) return v == 0 and L("Style's") or (v .. " px") end), 44,
        function() return DS().type ~= "alert" and not D_NO_WINDOW[DS().type] end)
    -- the square behind each icon (named apart from the window's background)
    panel:Add(W.Color(panel.content, w, L("Icon background (behind each icon)"), function() return DS().iconBg end,
        function(v) DS().iconBg = v end), 30, function() return DS().type == "icons" or DS().type == "heads" end)
    -- the dark strip behind each bar (Clean / Compact; Classic has none)
    panel:Add(W.Color(panel.content, w, L("Bar background (behind each bar)"), function() return DS().trackColor end,
        function(v) DS().trackColor = v end), 30, function() return DS().type == "bars" and DT.Style.Look(DS()).track end)
    panel:Add(W.Checkbox(panel.content, w, L("Border around every entry"), function() return DS().rowBorder end, function(v) DS().rowBorder = v end,
        L("One clean border around each bar / icon, as thick as \"Border thickness\" (Display tab). The target highlight and rules still colour it.")),
        26, function() return DS().type == "bars" or DS().type == "icons" or DS().type == "heads" or DS().type == "meter" end)
    panel:Add(W.Color(panel.content, w, L("Border color"), function() return DS().borderColor end, function(v) DS().borderColor = v end), 30,
        function() return DS().rowBorder and (DS().type == "bars" or DS().type == "icons" or DS().type == "heads" or DS().type == "meter") end)
    panel:Add(W.Color(panel.content, w, L("Caption"), function() return DS().meterCaptionColor end, function(v) DS().meterCaptionColor = v end), 30,
        function() return DS().type == "meter" end)
end

local function ProcColorsSection(panel, w)
    -- proc cards (My procs): the four colours of the card, and the resource % strip
    local function procIcons() return T().trigger.type == "procs" and DS().type == "icons" end
    panel:Add(W.Section(panel.content, w, L("Proc colors")), 30, procIcons)
    panel:Add(W.Color(panel.content, w, L("Full bonus / running / can proc"), function() return DS().procColorOk end, function(v) DS().procColorOk = v end), 30, procIcons)
    panel:Add(W.Color(panel.content, w, L("Partial bonus / Ultimate ready / few players"), function() return DS().procColorPart end, function(v) DS().procColorPart = v end), 30, procIcons)
    panel:Add(W.Color(panel.content, w, L("Can't proc / wasted"), function() return DS().procColorBad end, function(v) DS().procColorBad = v end), 30, procIcons)
    panel:Add(W.Color(panel.content, w, L("Buff time number (top right)"), function() return DS().procColorInfo end, function(v) DS().procColorInfo = v end), 30, procIcons)
    panel:Add(W.Checkbox(panel.content, w, L("Resource % along the bottom"), function() return DS().procPercent end, function(v) DS().procPercent = v end,
        L("The strip with your resource % on resource sets (Bahsei, Coral, MK, Pearls, Master Architect...). The gauge's colour already tells you the same.")), 26, procIcons)
    panel:Add(W.Checkbox(panel.content, w, L("Resource gauge inside the icon"), function() return DS().procGauge end, function(v) DS().procGauge = v end,
        L("The resource filling the icon and its line (where the bonus is full, or where Martial Knowledge / Pearls can proc). Off: the frame's colour still says it -- green while it runs or can proc.")), 26, procIcons)
end

local function IconSection(panel, w)
    panel:Add(W.Section(panel.content, w, L("Icon")))
    -- multiplies the icon's colours: grey darkens a too-bright icon, a colour tints it; white = as it is
    panel:Add(W.Color(panel.content, w, L("Icon tint (grey = darker; transparency = see-through)"), function() return DS().iconTint end, function(v) DS().iconTint = v end))
    panel:Add(W.Checkbox(panel.content, w, L("Use this icon for every entry"), function() return DS().forceIcon end, function(v) DS().forceIcon = v end,
        L("Shows the icon below (an ability ID or any texture path) instead of each effect's own icon.")))
    panel:Add(W.Edit(panel.content, w, L("Header / missing icon: ability ID or texture path (empty = automatic)"),
        function() return T().iconOverride end, function(v) T().iconOverride = U.Trim(v) end), 48)
end

local function BuildTextTab(panel, w)
    local tokenHelp = L("Tokens: {name} {unit} {account} {roleicon} {time} {stacks} {pct} {value} {max} {shield} {trauma} {calc} {phase} {source} {elapsed} {duration} {id}. [ ... ] shows a part only when its tokens have a value: {value}[ +{shield}]")
    panel:Add(W.Section(panel.content, w, L("Text")))
    panel:Add(W.Note(panel.content, w, tokenHelp, 34), 34)
    panel:Add(W.Edit(panel.content, w, L("Bar label"), function() return DS().labelFormat end, function(v) DS().labelFormat = v end), 48,
        function() return DS().type == "bars" end)
    -- the text centred, or above the bar
    panel:Add(W.Dropdown(panel.content, w, L("Label position"), { { "left", L("in the bar, left") }, { "center", L("in the bar, centred") },
        { "above", L("above the bar, left") }, { "aboveCenter", L("above the bar, centred") } },
        function() return DS().labelPos end, function(v) DS().labelPos = v end), 30, function() return DS().type == "bars" and not DS().vertical end)
    -- the second colour inside a bar: the end window (Global cooldown: your ping) -- here too, with the other colours
    panel:Add(W.Color(panel.content, w, L("End window colour (global cooldown: ping)"), function() return DS().zoneColor end, function(v) DS().zoneColor = v end), 30,
        function() return DS().type == "bars" and T().trigger.type == "gcd" end)
    panel:Add(W.Edit(panel.content, w, L("Label under each icon (empty = none)"), function() return DS().iconLabelFormat end, function(v) DS().iconLabelFormat = v end), 48,
        function() return DS().type == "icons" end)
    panel:Add(W.Edit(panel.content, w, L("Line format"), function() return DS().textFormat end, function(v) DS().textFormat = v end), 48,
        function() return DS().type == "text" end)
    panel:Add(W.Checkbox(panel.content, w, L("Centre the line"), function() return DS().textCenter end, function(v) DS().textCenter = v end), 26,
        function() return DS().type == "text" end)
    -- just floating text = Window background, fully transparent
    panel:Add(W.Checkbox(panel.content, w, L("Just the text (no box behind it)"), function() return (DS().background[4] or 1) <= 0.01 end, function(v)
        local b = DS().background
        DS().background = { b[1], b[2], b[3], v and 0 or 0.82 }
    end, L("The same as making the window background fully transparent (Text & colors).")), 26,
        function() return DS().type == "text" end)
    panel:Add(W.Edit(panel.content, w, L("Alert text"), function() return DS().alertFormat end, function(v) DS().alertFormat = v end), 48,
        function() return DS().type == "alert" end)
    -- bars of a value: what the number on the right says
    local function valueBar() return DS().type == "bars" and (T().trigger.type == "resource" or T().trigger.type == "group") end
    panel:Add(W.Dropdown(panel.content, w, L("Value on the bar"), C.VALUE_TEXT, function() return DS().valueText end,
        function(v) DS().valueText = v end), 30, valueBar)
    panel:Add(W.Checkbox(panel.content, w, L("Damage shield after it (+6k)"), function() return DS().valueShield end,
        function(v) DS().valueShield = v end, L("Health bars: the shield on the unit, in the shield colour.")), 26,
        function() return valueBar() and (T().trigger.type == "group" or T().trigger.powerType == "health") end)
    panel:Add(W.Dropdown(panel.content, w, L("Big numbers"), C.NUMBER_FORMATS, function() return DS().numberFormat end, function(v) DS().numberFormat = v end,
        L("How {value}, {max}, {shield} and {trauma} and the value on the bar are written.")), 30,
        function() return T().trigger.type == "resource" or T().trigger.type == "group" or T().trigger.type == "stat" end)
    panel:Add(W.Dropdown(panel.content, w, L("Time format"), C.TIME_FORMATS, function() return DS().timeFormat end, function(v) DS().timeFormat = v end))
    panel:Add(W.Dropdown(panel.content, w, L("Font"), C.FONT_FACES, function() return DS().fontFace end, function(v) DS().fontFace = v end))
    panel:Add(W.Slider(panel.content, w, L("Font size"), 0, 48, 1, function() return DS().fontSize end, function(v) DS().fontSize = v end,
        function(v) return v == 0 and L("Auto") or tostring(v) end))
    panel:Add(W.Dropdown(panel.content, w, L("Font outline"), C.FONT_EFFECTS, function() return DS().fontEffect end, function(v) DS().fontEffect = v end))
    -- with the other text settings
    panel:Add(W.Slider(panel.content, w, L("Stack count size"), 0, 48, 1, function() return DS().iconStackSize end, function(v) DS().iconStackSize = v end,
        function(v) return v == 0 and L("Auto") or tostring(v) end, L("The stack number in the icon's corner (its place: Display tab).")), 44,
        function() return DS().type == "icons" or DS().type == "heads" end)

    ColorsSection(panel, w)
    ProcColorsSection(panel, w)
    IconSection(panel, w)
end

TP.BuildTextTab = BuildTextTab
