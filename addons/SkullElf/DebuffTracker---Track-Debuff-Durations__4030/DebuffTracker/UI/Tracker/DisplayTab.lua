-- The Display tab: how the tracker looks (type, size, style).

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
local HeadsGuard = TP.HeadsGuard

-- "Copy the look of <tracker>" (Display tab) and "Copy look" on several selected trackers.
local function AskCopyLook(from, targets, done)
    local names = {}
    for _, t in ipairs(targets) do names[#names + 1] = t.name end
    local what = #targets == 1 and targets[1].name or L("<<1>> trackers", #targets)
    UI.ShowChoices(L("Copy from a tracker"), L("Copy from \"<<1>>\" to <<2>>:", from.name, what), {
        { L("Look (display, text & colors)"), nil, function() P.CopyLook(from, targets, false); if done then done() end; UI.Refresh() end },
        { L("Look and condition rules"), nil, function() P.CopyLook(from, targets, true); if done then done() end; UI.Refresh() end },
        { L("When it's active (combat, fights, group, zones)"), nil, function() P.CopySituation(from, targets); if done then done() end; UI.Refresh() end },
    })
end
UI.AskCopyLook = AskCopyLook

local function GroupFramesSection(panel, w, frames)
    -- Group frames
    panel:Add(W.Section(panel.content, w, L("Group frames")), 30, frames)
    panel:Add(W.Segmented(panel.content, w, L("Health colour"), C.FRAME_COLOR_BY, function() return DS().frameColorBy end, function(v) DS().frameColorBy = v end), 50, frames)
    local function byRole() return frames() and DS().frameColorBy == "role" end
    panel:Add(W.Color(panel.content, w, L("Tanks"), function() return DS().tankColor end, function(v) DS().tankColor = v end), 30, byRole)
    panel:Add(W.Color(panel.content, w, L("Healers"), function() return DS().healerColor end, function(v) DS().healerColor = v end), 30, byRole)
    panel:Add(W.Color(panel.content, w, L("Damage dealers"), function() return DS().dpsColor end, function(v) DS().dpsColor = v end), 30, byRole)
    panel:Add(W.Color(panel.content, w, L("Companions"), function() return DS().companionColor end, function(v) DS().companionColor = v end), 30, frames)
    panel:Add(W.Note(panel.content, w, L("No role picked: the Color on the Text & colors tab. \"Health\": the timer colours (Just applied / Half way / About to expire) by health left."), 34), 34, frames)
    panel:Add(W.Dropdown(panel.content, w, L("Health text"), C.FRAME_HEALTH_TEXT, function() return DS().frameHealthText end, function(v) DS().frameHealthText = v end), 30, frames)
    panel:Add(W.Checkbox(panel.content, w, L("Damage shield after the health (+6k)"), function() return DS().frameShieldText end, function(v) DS().frameShieldText = v end), 26, frames)
    -- the status written instead of the health
    for _, st in ipairs({ { "frameDeadColor", L("Dead") }, { "frameGhostColor", L("Ghost (released, running back)") },
            { "frameRezColor", L("Being resurrected") }, { "framePendingColor", L("Resurrection waiting to be accepted") },
            { "frameOfflineColor", L("Offline") } }) do
        local key = st[1]
        panel:Add(W.Color(panel.content, w, st[2], function() return DS()[key] end, function(v) DS()[key] = v end), 30, frames)
    end
    panel:Add(W.Checkbox(panel.content, w, L("Pulse while being resurrected or waiting"), function() return DS().framePulseRez end,
        function(v) DS().framePulseRez = v end, L("\"Resurrecting\" and \"Rez pending\" pulse on the frame.")), 26, frames)
    panel:Add(W.Checkbox(panel.content, w, L("Class icon"), function() return DS().frameClassIcon end, function(v) DS().frameClassIcon = v end), 26, frames)
    panel:Add(W.Checkbox(panel.content, w, L("Leader's mark"), function() return DS().frameLeader end, function(v) DS().frameLeader = v end), 26, frames)
    panel:Add(W.Checkbox(panel.content, w, L("Role icon"), function() return DS().frameRoleIcon end, function(v) DS().frameRoleIcon = v end), 26, frames)
    panel:Add(W.Slider(panel.content, w, L("Out of support range"), 0.05, 1, 0.05, function() return DS().frameRangeAlpha end, function(v) DS().frameRangeAlpha = v end,
        function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end, L("How visible a member is while too far for heals and buffs to reach.")), 44, frames)
    panel:Add(W.Checkbox(panel.content, w, L("Tooltip and group menu (right-click)"), function() return DS().frameMouse end, function(v) DS().frameMouse = v end,
        L("Hover a frame for details; right-click for the game's group menu: whisper, jump to, promote, kick or vote to kick, leave, disband. (Off: clicks go through to the game.)")), 26, frames)
    local function tips() return frames() and DS().frameMouse end
    panel:Add(W.Dropdown(panel.content, w, L("Tooltip: effects on them"), C.FRAME_TIP_EFFECTS, function() return DS().frameTipEffects end,
        function(v) DS().frameTipEffects = v end, L("All: the permanent ones (passives, food, set bonuses) first, then the timed ones, shortest first. Debuffs in red. The list keeps counting down while the mouse is on the frame.")), 30, tips)
    panel:Add(W.Checkbox(panel.content, w, L("Tooltip: their gear sets"), function() return DS().frameTipSets end, function(v) DS().frameTipSets = v end,
        L("Needs LibSetDetection (optional), and the member needs it too: it shares each player's sets with the group.")), 26, tips)
    panel:Add(W.Checkbox(panel.content, w, L("Hide the game's group frames"), function() return DS().hideGameFrames end, function(v) DS().hideGameFrames = v end,
        L("While these frames show. The game's come back when this tracker is hidden or turned off. Your target's frame stays.")), 26, frames)
end

local function WeaveStripSection(panel, w, is)
    -- Weave strip
    local weave = is("weave")
    panel:Add(W.Section(panel.content, w, L("Weave strip")), 30, weave)
    panel:Add(W.Note(panel.content, w, L("One column per skill, the newest on the right: its icon, a thin line that grows with the time lost, and the ms -- a green 0 when it's on time -- or a red letter when the light attack didn't make it. A bash-weave puts a blue B on the icon. Nothing is judged for the first moment, until its light attack had the time to land. The fight's average sits in a tile at the end."), 48), 48, weave)
    panel:Add(W.Slider(panel.content, w, L("Slots per row"), 1, 40, 1, function() return DS().columns end, function(v) DS().columns = v end), 44, weave)
    panel:Add(W.Slider(panel.content, w, L("Rows"), 1, 10, 1, function() return DS().weaveRows end, function(v) DS().weaveRows = v end), 44, weave)
    panel:Add(W.Slider(panel.content, w, L("Tile size"), 16, 120, 1, function() return DS().iconSize end, function(v) DS().iconSize = v end), 44, weave)
    panel:Add(W.Checkbox(panel.content, w, L("Skill icons"), function() return DS().weaveIcons end, function(v) DS().weaveIcons = v end), 26, weave)
    panel:Add(W.Checkbox(panel.content, w, L("The fight's average delay"), function() return DS().weaveAverage end, function(v) DS().weaveAverage = v end,
        L("In seconds, in a tile at the end of the strip. Each skill's delay counts up to 1 s; a skill without a light attack counts as 1 s.")), 26, weave)
    panel:Add(W.Slider(panel.content, w, L("Good up to"), 0, 500, 5, function() return DS().weaveGoodMs end, function(v) DS().weaveGoodMs = math.min(v, DS().weaveSlowMs - 5) end,
        function(v) return v .. " ms" end), 44, weave)
    panel:Add(W.Slider(panel.content, w, L("Slow from"), 10, 1000, 5, function() return DS().weaveSlowMs end, function(v) DS().weaveSlowMs = math.max(v, DS().weaveGoodMs + 5) end,
        function(v) return v .. " ms" end), 44, weave)
    panel:Add(W.Slider(panel.content, w, L("The line is full at"), 100, 2000, 50, function() return DS().weaveScaleMs end, function(v) DS().weaveScaleMs = v end,
        function(v) return v .. " ms" end, L("How much time lost fills the line under a skill.")), 44, weave)
    panel:Add(W.Dropdown(panel.content, w, L("Colours"), function()
        local opts = { { "", L("(pick a set...)") } }
        for _, p in ipairs(C.WEAVE_PALETTES) do opts[#opts + 1] = { p[1], p[2] } end
        return opts
    end, function() return "" end, function(v)
        for _, p in ipairs(C.WEAVE_PALETTES) do
            if p[1] == v then
                DS().weaveGoodColor, DS().weaveOkColor, DS().weaveSlowColor, DS().weaveMissColor = U.Copy(p[3][1]), U.Copy(p[3][2]), U.Copy(p[3][3]), U.Copy(p[3][4])
            end
        end
    end), 30, weave)
    panel:Add(W.Color(panel.content, w, L("Good"), function() return DS().weaveGoodColor end, function(v) DS().weaveGoodColor = v end), 30, weave)
    panel:Add(W.Color(panel.content, w, L("Okay"), function() return DS().weaveOkColor end, function(v) DS().weaveOkColor = v end), 30, weave)
    panel:Add(W.Color(panel.content, w, L("Slow"), function() return DS().weaveSlowColor end, function(v) DS().weaveSlowColor = v end), 30, weave)
    panel:Add(W.Color(panel.content, w, L("Letters (no light attack)"), function() return DS().weaveMissColor end, function(v) DS().weaveMissColor = v end), 30, weave)
end

local function OnGroupFramesSection(panel, w, onframes)
    -- On group frames
    panel:Add(W.Section(panel.content, w, L("On group frames")), 30, onframes)
    panel:Add(W.Segmented(panel.content, w, L("Show as"), C.FRAME_SHOW, function() return DS().frameShow end, function(v)
        DS().frameShow = v
        DS().frameSpot = v == "bar" and "bottom" or "right"
    end), 50, onframes)
    local function frameIcons() return onframes() and DS().frameShow ~= "bar" end
    local function frameBar() return onframes() and DS().frameShow == "bar" end
    panel:Add(W.Dropdown(panel.content, w, L("Where"), C.FRAME_SPOTS, function() return DS().frameSpot end, function(v) DS().frameSpot = v end), 30, frameIcons)
    panel:Add(W.Dropdown(panel.content, w, L("Where"), C.FRAME_BAR_SPOTS, function() return DS().frameSpot end, function(v) DS().frameSpot = v end), 30, frameBar)
    panel:Add(W.Slider(panel.content, w, L("Icon size"), 0, 80, 1, function() return DS().frameIconSize end, function(v) DS().frameIconSize = v end,
        function(v) return v == 0 and L("The frame's height") or (v .. " px") end), 44, frameIcons)
    panel:Add(W.Slider(panel.content, w, L("Bar thickness"), 1, 20, 1, function() return DS().frameBarSize end, function(v) DS().frameBarSize = v end,
        function(v) return v .. " px" end), 44, frameBar)
    panel:Add(W.Slider(panel.content, w, L("Max per member"), 1, 10, 1, function() return math.min(DS().maxShown, 10) end, function(v) DS().maxShown = v end), 44, onframes)
    panel:Add(W.Dropdown(panel.content, w, L("On which group frames"), function()
        local opts = { { "", L("The first shown") } }
        for _, t in ipairs(P.ActiveTrackers()) do
            if t.display.type == "frames" then opts[#opts + 1] = { t.id, t.name } end
        end
        return opts
    end, function() return DS().framesOf end, function(v) DS().framesOf = v end), 30, onframes)
end

local function SizeSection(panel, w, is, barsOrText, notHeads)
    panel:Add(W.Section(panel.content, w, L("Size")))
    panel:Add(W.Slider(panel.content, w, L("Width"), 80, 700, 5, function() return DS().width end, function(v) DS().width = v end), 44, barsOrText)
    panel:Add(W.Slider(panel.content, w, L("Row height"), 1, 60, 1, function() return DS().height end, function(v) DS().height = v end), 44, barsOrText)
    panel:Add(W.Slider(panel.content, w, L("Icon size"), 16, 128, 1, function() return DS().iconSize end, function(v) DS().iconSize = v end), 44,
        function() return DS().type == "icons" or DS().type == "alert" or DS().type == "heads" end)
    -- icons: stacks size and position, the space between the picture and the border
    local function icons() return DS().type == "icons" end
    local function iconLook() return DS().type == "icons" or DS().type == "heads" end
    panel:Add(W.Slider(panel.content, w, L("Icon padding"), 0, 12, 1, function() return DS().iconPadding end, function(v) DS().iconPadding = v end,
        function(v) return v == 0 and L("None") or string.format("%d px", v) end,
        L("Space between the picture and its square (Icon background, Text & colors). 0 = the picture fills it.")), 44, iconLook)
    panel:Add(W.Slider(panel.content, w, L("Trim the icon's own edge"), 0, 15, 1, function() return DS().iconTrim end, function(v) DS().iconTrim = v end,
        function(v) return v == 0 and L("None") or string.format("%d%%", v) end,
        L("Cuts this much off each side of the picture -- for icons with a dark rim drawn in. A gap between the icon and its border is Icon padding (above); set that to 0.")), 44, iconLook)
    panel:Add(W.Dropdown(panel.content, w, L("Stack count position"), C.ICON_STACK_POS, function() return DS().iconStackPos end,
        function(v) DS().iconStackPos = v end), 30, iconLook)
    panel:Add(W.Dropdown(panel.content, w, L("Icon timer"), C.ICON_TIMERS, function() return DS().iconTimer end, function(v) DS().iconTimer = v end,
        L("How an icon shows time running out: a dark sweep over it, or the icon itself emptying.")), 30, iconLook)
    panel:Add(W.Dropdown(panel.content, w, L("Timer counts down to"), C.TIMER_TO, function() return DS().timerTo end, function(v) DS().timerTo = v end,
        L("Ability timers and procs with a buff and a cooldown. Each part: the buff's time (e.g. 6 s), then the rest of the cooldown (4 s, red). Ready: the time until it can happen again (10 s), green while the buff is up, red after. A rule \"Buff is up = yes\" can colour the buff part any way you like. Cycles (Off Balance, then its immunity): each part = every phase on its own time (7, then 15); ready = one run to ready (22), the lengths taken from the game.")),
        30, function() return DS().type == "icons" or DS().type == "bars" or DS().type == "alert" end)
    panel:Add(W.Slider(panel.content, w, L("Icons per line"), 1, 20, 1, function() return DS().columns end, function(v) DS().columns = v end), 44, is("icons"))
    panel:Add(W.Slider(panel.content, w, L("Timer text: move right / left"), -50, 50, 1, function() return DS().timerOffsetX end,
        function(v) DS().timerOffsetX = v end, nil, L("Moves the time on each icon (pixels).")), 44, iconLook)
    panel:Add(W.Slider(panel.content, w, L("Timer text: move down / up"), -50, 50, 1, function() return DS().timerOffsetY end,
        function(v) DS().timerOffsetY = v end, nil, L("Positive = down.")), 44, iconLook)
    panel:Add(W.Slider(panel.content, w, L("Bars per column"), 0, 24, 1, function() return DS().barRows end, function(v) DS().barRows = v end,
        function(v) return v == 0 and L("One column") or tostring(v) end, L("A new column after this many bars (e.g. 6: a group of 12 in 6 x 2, like BuffTheGroup).")), 44,
        function() return DS().type == "bars" and not DS().vertical end)
    panel:Add(W.Slider(panel.content, w, L("Frames per column"), 0, 24, 1, function() return DS().barRows end, function(v) DS().barRows = v end,
        function(v) return v == 0 and L("One column") or tostring(v) end, L("A new column after this many frames (e.g. 6: a trial group in two columns).")), 44, is("frames"))
    panel:Add(W.Slider(panel.content, w, L("Spacing"), 0, 30, 1, function() return DS().spacing end, function(v) DS().spacing = v end), 44,
        function() return DS().type == "bars" or DS().type == "icons" or DS().type == "heads" or DS().type == "frames" or DS().type == "onframes" end)
    panel:Add(W.Slider(panel.content, w, L("Scale"), 0.5, 3, 0.05, function() return DS().scale end, function(v) DS().scale = v end,
        function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end), 44, function() return notHeads() and DS().type ~= "onframes" end)

    -- Meter: number tiles
    local meter = is("meter")
    panel:Add(W.Slider(panel.content, w, L("Tile width"), 40, 400, 2, function() return DS().meterWidth end, function(v) DS().meterWidth = v end), 44, meter)
    panel:Add(W.Slider(panel.content, w, L("Tile height"), 20, 120, 1, function() return DS().meterHeight end, function(v) DS().meterHeight = v end), 44, meter)
    panel:Add(W.Slider(panel.content, w, L("Tiles per line"), 1, 12, 1, function() return DS().columns end, function(v) DS().columns = v end,
        nil, L("Several values side by side (e.g. spell and physical resist), or set Grow to Down to stack them.")), 44, meter)
    panel:Add(W.Slider(panel.content, w, L("Space between tiles"), 0, 30, 1, function() return DS().spacing end, function(v) DS().spacing = v end), 44, meter)
    panel:Add(W.Dropdown(panel.content, w, L("Number roll"), C.METER_ANIMS, function() return DS().meterAnim end, function(v) DS().meterAnim = v end,
        L("When a value changes the number rolls to it.")), 30, meter)
    panel:Add(W.Checkbox(panel.content, w, L("Caption (PEN, POWER...)"), function() return DS().meterCaption end, function(v) DS().meterCaption = v end), 26, meter)
    panel:Add(W.Slider(panel.content, w, L("Caption size"), 0, 30, 1, function() return DS().meterCaptionSize end, function(v) DS().meterCaptionSize = v end,
        function(v) return v == 0 and L("Auto (a third of the tile height)") or (v .. " px") end, nil, function() return not DS().meterCaption end), 44, meter)
    panel:Add(W.Checkbox(panel.content, w, L("Coloured line on the left"), function() return DS().meterAccent end, function(v) DS().meterAccent = v end,
        L("Gold; recoveries in their resource colour; a rule's Color changes it.")), 26, meter)
    panel:Add(W.Checkbox(panel.content, w, L("The line fills up toward the cap"), function() return DS().meterGauge end, function(v) DS().meterGauge = v end,
        L("Values with a cap (penetration vs. the enemy's armour, crit damage vs. 125 %): the line on the left fills up as you get closer, full at the cap.")), 26, meter)
    panel:Add(W.Checkbox(panel.content, w, L("Colour by the cap (vs. my target)"), function() return DS().meterCapColors end, function(v) DS().meterCapColors = v end,
        L("Penetration and crit damage against your target: red below the cap, green at it, blue more than 10 % over it (wasted). With no target it stays white. A rule's colour wins.")), 26, meter)
end

local function LayoutSection(panel, w, notAlert, heads, windowed)
    panel:Add(W.Section(panel.content, w, L("Layout")), 30, notAlert)
    panel:Add(W.Dropdown(panel.content, w, L("Grow"), C.GROW, function() return DS().grow end, function(v) DS().grow = v end), 30, windowed)
    panel:Add(W.Dropdown(panel.content, w, L("Sort by"), C.SORTS, function() return DS().sort end, function(v) DS().sort = v; DS().sortChosen = true end), 30, notAlert)
    panel:Add(W.Checkbox(panel.content, w, L("Lock each entry's spot (leave a gap when missing)"), function() return DS().keepSlots end,
        function(v)
            local t = UI.Current()
            DS().keepSlots = v
            if v and t then
                -- a spot per listed ability, in list order, also while it's missing
                DS().sort, DS().sortChosen = "fixed", true
                local tr = t.trigger
                if tr.type == "effect" and tr.mode == "present" then tr.mode, tr.perAbility = "always", true end
            end
        end,
        L("Every listed ability keeps its own place (in the order of the list on the Trigger tab): when it's not up, its spot stays empty instead of the other entries moving. Turning it on also sets Sort by to Fixed and, for buffs / debuffs, Show to \"Always\" with one entry per ability.")), 26, windowed)
    panel:Add(W.Slider(panel.content, w, L("Max entries"), 1, 40, 1, function() return DS().maxShown end, function(v) DS().maxShown = v; DS().maxChosen = true end), 44, windowed)
    panel:Add(W.Slider(panel.content, w, L("Max icons per person"), 1, 10, 1, function() return math.min(DS().maxShown, 10) end, function(v) DS().maxShown = v end), 44, heads)
    panel:Add(W.Checkbox(panel.content, w, L("Also above my own head"), function() return DS().headSelf end, function(v) DS().headSelf = v end,
        L("Off: only other group members get icons.")), 26, heads)
    local function px(v) return v == 0 and L("None") or string.format("%+d px", v) end
    panel:Add(W.Slider(panel.content, w, L("Above heads: move right / left"), -200, 200, 1, function() return DS().headOffsetX end,
        function(v) DS().headOffsetX = v end, px,
        L("Moves this tracker's icons from the place Settings > Above heads gives them. Moved (right/left or down/up not 0), they sit there on their own and don't push the other trackers' icons up.")), 44, heads)
    panel:Add(W.Slider(panel.content, w, L("Above heads: move down / up"), -200, 200, 1, function() return DS().headOffsetY end,
        function(v) DS().headOffsetY = v end, px,
        L("Positive = down, negative = up (pixels). E.g. a smaller Frost Cloak icon under your Pearlescent Ward one: Icon size 24, move down 40.")), 44, heads)
end

local function ContentSection(panel, w, is, notHeads, windowed)
    panel:Add(W.Section(panel.content, w, L("Content")))
    panel:Add(W.Checkbox(panel.content, w, L("Header (icon, title, uptime)"), function() return DS().showHeader end, function(v) DS().showHeader = v end), 26, windowed)
    panel:Add(W.Slider(panel.content, w, L("Header text size"), 0, 48, 1, function() return DS().headerFontSize end,
        function(v) DS().headerFontSize = v end, function(v) return v == 0 and L("Style's") or tostring(v) end,
        L("The window's title. 0 = the style's own; any other size uses this tracker's font and outline (Text & colors), and the header grows to fit.")),
        44, function() return windowed() and DS().showHeader end)
    panel:Add(W.Edit(panel.content, w, L("Title (empty = tracker name)"), function() return DS().title end, function(v) DS().title = U.Trim(v) end), 48,
        function() return windowed() and DS().showHeader end)
    panel:Add(W.Checkbox(panel.content, w, L("Show combat uptime % in the header"), function() return DS().showUptime end, function(v) DS().showUptime = v end), 26,
        function() return windowed() and DS().showHeader end)
    panel:Add(W.Checkbox(panel.content, w, L("Ability icon on each bar"), function() return DS().showRowIcon end, function(v) DS().showRowIcon = v end), 26, is("bars"))
    panel:Add(W.Checkbox(panel.content, w, L("Name text"), function() return DS().showName end, function(v) DS().showName = v end), 26, is("bars"))
    panel:Add(W.Checkbox(panel.content, w, L("Timer text"), function() return DS().showTimer end, function(v) DS().showTimer = v end), 26,
        function() return DS().type ~= "text" end)
    panel:Add(W.Checkbox(panel.content, w, L("Stack count"), function() return DS().showStacks end, function(v) DS().showStacks = v end), 26,
        function() return DS().type == "bars" or DS().type == "icons" or DS().type == "heads" or DS().type == "onframes" end)
    panel:Add(W.Checkbox(panel.content, w, L("Highlight my current target"), function() return DS().highlightTarget end, function(v) DS().highlightTarget = v end), 26, notHeads)
    panel:Add(W.Checkbox(panel.content, w, L("Grey out missing / ready entries"), function() return DS().desaturateInactive end, function(v) DS().desaturateInactive = v end), 26)
    panel:Add(W.Slider(panel.content, w, L("Border thickness"), 0, 12, 1, function() return DS().borderSize end, function(v) DS().borderSize = v end,
        function(v) return v == 0 and L("None") or string.format("%d px", v) end,
        L("The coloured border: target highlight, glow rules and a proc's state. 0 = no plain outline (a highlight, glow or rule colour still shows 1 px).")), 44, function() return DS().type ~= "text" and DS().type ~= "alert" end)
    panel:Add(W.Checkbox(panel.content, w, L("Game ability frame on proc icons"), function() return DS().gameFrame end, function(v) DS().gameFrame = v end,
        L("The action bar's own frame around proc icons (My procs), tinted by state.")), 26, function() return DS().type == "icons" end)
    panel:Add(W.Checkbox(panel.content, w, L("Proc details on icons"), function() return DS().procCards end, function(v) DS().procCards = v end,
        L("Resource sets (Bahsei's Mania, Coral Riptide...): your resource as a gauge inside the icon (green at or below the line, red above it), a line where the bonus is full, the bonus as the big number and the resource % along the bottom -- green when the bonus is full, gold when partial. Roaring Opportunist: the Major Slayer the game would give right now (top right, blue; green at the maximum) and how many players have your Slayer, you included (bottom left, gold when fewer than half the group). Running procs get a green frame.")),
        26, function() return DS().type == "icons" end)
    -- the proc cards' corner numbers (Roaring Opportunist: the Slayer time top right, the players bottom left)
    local function cards() return DS().type == "icons" and DS().procCards and TR().type == "procs" end
    local function px(v) return v == 0 and L("Auto") or (v .. " px") end
    local function mv(v) return v .. " px" end
    panel:Add(W.Checkbox(panel.content, w, L("Players icon before the count"), function() return DS().procAlliesIcon end, function(v) DS().procAlliesIcon = v end), 26, cards)
    for _, o in ipairs({ { "procInfoSize", L("Buff time (top right): size"), 0, 48, px }, { "procInfoX", L("Buff time: move left / right"), -150, 150, mv },
            { "procInfoY", L("Buff time: move up / down"), -150, 150, mv }, { "procAlliesSize", L("Players (bottom left): size"), 0, 48, px },
            { "procAlliesX", L("Players: move left / right"), -150, 150, mv }, { "procAlliesY", L("Players: move up / down"), -150, 150, mv } }) do
        local key = o[1]
        panel:Add(W.Slider(panel.content, w, o[2], o[3], o[4], 1, function() return DS()[key] end, function(v) DS()[key] = v end, o[5]), 44, cards)
    end
    panel:Add(W.Checkbox(panel.content, w, L("Keep the window visible when empty"), function() return DS().showEmpty end, function(v) DS().showEmpty = v end,
        L("Keeps the window's header on screen when nothing is shown, so it doesn't pop in and out with every fight. Needs the header: without one there's nothing to keep, and the empty window hides.")), 26, windowed)
    panel:Add(W.Checkbox(panel.content, w, L("Pulse when about to expire"), function() return DS().blink end, function(v) DS().blink = v end), 26)
    panel:Add(W.Slider(panel.content, w, L("Pulse in the last"), 0.5, 15, 0.5, function() return DS().blinkThreshold end, function(v) DS().blinkThreshold = v end,
        function(v) return string.format("%.1fs", v) end, nil, function() return not DS().blink end))
end

local function TransparencySection(panel, w, is)
    panel:Add(W.Section(panel.content, w, L("Transparency")))
    panel:Add(W.Slider(panel.content, w, L("Draw level (higher = on top of other trackers)"), 0, 10, 1, function() return DS().drawLevel end,
        function(v) DS().drawLevel = v end), 44, function() return DS().type ~= "heads" end)
    panel:Add(W.Slider(panel.content, w, L("Window"), 0, 1, 0.05, function() return DS().alpha end, function(v) DS().alpha = v end,
        function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end))
    panel:Add(W.Checkbox(panel.content, w, L("Vertical bars (columns)"), function() return DS().vertical end, function(v) DS().vertical = v end,
        L("Each entry becomes a column: icon at the bottom, bar filling upward, timer on top. Width = column length, row height = column thickness.")), 26, is("bars"))
    panel:Add(W.Checkbox(panel.content, w, L("Bars empty toward the right"), function() return DS().fillReverse end, function(v) DS().fillReverse = v end,
        L("Off: bars empty toward the left (default). On: they're anchored left and empty toward the right edge.")), 26, is("bars"))
    panel:Add(W.Checkbox(panel.content, w, L("Bars empty toward the middle"), function() return DS().fillCenter end, function(v) DS().fillCenter = v end,
        L("Both ends run in toward the centre (Combat Metronome's centred bar).")), 26, function() return is("bars")() and not DS().vertical end)
    panel:Add(W.Slider(panel.content, w, L("Bars"), 0, 1, 0.05, function() return DS().barAlpha end, function(v) DS().barAlpha = v end,
        function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end), 44, is("bars"))
    panel:Add(W.TextureSwatches(panel.content, w, L("Bar texture"), function() return DS().texture end, function(v) DS().texture = v end), 48, is("bars"))
end

local function BuildDisplayTab(panel, w)
    panel:Add(W.Dropdown(panel.content, w, L("Copy the look of"), function()
        local opts = { { "", L("(pick a tracker)") } }
        local me = UI.Current()
        for _, t in ipairs(P.ActiveTrackers()) do
            if not me or t.id ~= me.id then opts[#opts + 1] = { t.id, t.name } end
        end
        return opts
    end, function() return "" end, function(id)
        local src, me = P.Get(id), UI.Current()
        if src and me then AskCopyLook(src, { me }) end
    end, L("Takes size, style, colours, fonts and texts from another tracker (this tracker keeps its title). Several at once: select them in the list, then \"Copy look\".")))
    local function is(kind) return function() return DS().type == kind end end
    local function notAlert() return DS().type ~= "alert" end
    local function barsOrText() return DS().type == "bars" or DS().type == "text" or DS().type == "frames" end
    local function heads() return DS().type == "heads" end
    local function notHeads() return not D_NO_WINDOW[DS().type] end
    local function windowed() return DS().type ~= "alert" and not D_NO_WINDOW[DS().type] end

    panel:Add(W.Section(panel.content, w, L("Display")))
    local OWN_TRIGGER = { weave = "weave", frames = "group" }
    panel:Add(W.Segmented(panel.content, w, nil, C.DISPLAY_TYPES, function() return DS().type end, function(v)
        local tr = TR()
        local was = DS().type
        DS().type = v
        -- above heads can't work on enemies: pick the obvious ally scope instead of leaving it broken,
        -- and remember what it was -- trying "Above heads" and going back must not leave a tracker that
        -- watches group members instead of enemies (it then stays empty: player report)
        local placedOnAllies = v == "heads" or v == "onframes"
        local wasPlaced = was == "heads" or was == "onframes"
        if placedOnAllies and DT.Load.HeadsProblem(T()) ~= nil then
            tr.headsRestore = tr.headsRestore or { type = tr.type, scope = tr.scope }
            tr.type, tr.scope = "effect", "group"
        elseif wasPlaced and not placedOnAllies and type(tr.headsRestore) == "table" then
            if tr.type == "effect" and tr.scope == "group" then
                tr.type, tr.scope = tr.headsRestore.type or tr.type, tr.headsRestore.scope or tr.scope
            end
            tr.headsRestore = nil
        end
        -- a display made for one trigger type (the weave strip: your weaving; group frames: group members) switches
        -- the trigger to it, and back to what it was when another display is picked
        local leaving, entering = OWN_TRIGGER[was], OWN_TRIGGER[v]
        local restore = tr.ownRestore or tr.weaveRestore or tr.framesRestore      -- (older saves: one field per display)
        tr.weaveRestore, tr.framesRestore = nil, nil
        if leaving and v ~= was and type(restore) == "table" then
            if tr.type == leaving then tr.type = restore.type or tr.type end
            tr.ownRestore = nil
        end
        if entering and tr.type ~= entering then
            tr.ownRestore = { type = tr.type }
            tr.type = entering
            DS().sort, DS().showHeader = "fixed", false
        end
    end))
    panel:Add(W.Note(panel.content, w, function()
        local r = TR().headsRestore
        local scope = r and C.Label(C.SCOPES, r.scope or "enemies") or ""
        return L("|cE0A060\"Look on\" was switched from <<1>> to Group members: above heads only works on allies. Pick another display to switch it back.|r", scope)
    end, 34), 34, function() return heads() and type(TR().headsRestore) == "table" end)
    local guard, guardH, guardVisible = HeadsGuard(panel, w)
    panel:Add(guard, guardH, guardVisible)
    panel:Add(W.Note(panel.content, w, L("Each entry floats above the ally it belongs to (group members, you, or your companion). Height, distance and fading are in Settings > Above heads."), 34), 34,
        function() return heads() and not guardVisible() end)
    local frames, onframes = is("frames"), is("onframes")
    panel:Add(W.Note(panel.content, w, L("A frame per group member: health coloured by role, damage shields, trauma, the class icon and the leader's mark; dead, resurrecting and offline members say so, far ones fade. Hover for details, right-click for the group menu. Put other trackers on the frames with the \"On group frames\" display."), 48), 48, frames)
    panel:Add(W.Note(panel.content, w, L("Each entry sits on the group frame of the ally it belongs to (needs a Group frames tracker): icons beside the frame, or a thin bar along it that runs out with the effect."), 34), 34,
        function() return onframes() and not guardVisible() end)
    panel:Add(W.Segmented(panel.content, w, L("Style"), C.BAR_STYLES, function() return DS().style end, function(v) DS().style = v end), 50, windowed)

    GroupFramesSection(panel, w, frames)
    WeaveStripSection(panel, w, is)
    OnGroupFramesSection(panel, w, onframes)
    SizeSection(panel, w, is, barsOrText, notHeads)
    LayoutSection(panel, w, notAlert, heads, windowed)
    ContentSection(panel, w, is, notHeads, windowed)
    TransparencySection(panel, w, is)
end

TP.BuildDisplayTab = BuildDisplayTab
