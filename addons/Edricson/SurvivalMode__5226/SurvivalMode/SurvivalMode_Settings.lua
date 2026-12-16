-- SurvivalMode_Settings.lua
-- Builds the LibAddonMenu-2.0 settings panel.

SurvivalMode = SurvivalMode or {}
local RN = SurvivalMode

local Settings = {}
RN.Settings = Settings

Settings.panelId = "SurvivalModePanel"

-- Friendly display order/labels for all 5 diseases — all are auto-wired
-- with a real trigger (frostbite/heatstroke via temperature exposure,
-- mageBane/fightersBane/thiefsBane via typed combat damage taken).
local ROLLABLE_DISEASES = {
    { id = "frostbite",  label = "Frostbite (sustained cold)" },
    { id = "heatstroke", label = "Heatstroke (sustained heat)" },
    { id = "mageBane", label = "Mage's Bane (magic/fire/cold/shock damage taken)" },
    { id = "fightersBane", label = "Fighter's Bane (physical damage taken)" },
    { id = "thiefsBane", label = "Thief's Bane (poison/disease damage taken)" },
}

function Settings.Initialize(sv)
    Settings.sv = sv

    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "Survival Mode",
        displayName = "Survival Mode",
        author = "Edricson",
        version = RN.VERSION,
        registerForRefresh = true,
        registerForDefaults = true,
    }
    Settings.panelData = panelData  -- exposed for /healersguide slash command
    Settings.panelControl = LAM:RegisterAddonPanel(Settings.panelId, panelData)

    local PREVIEW_MODE_LABELS = {
        always = "While the food is digesting",
        few    = "A few seconds after eating",
        off    = "Off",
    }
    local PREVIEW_LABEL_TO_MODE = {}
    for mode, label in pairs(PREVIEW_MODE_LABELS) do PREVIEW_LABEL_TO_MODE[label] = mode end

    -- Difficulty presets (0.28.0). Each one overwrites the settings listed in
    -- its button tooltip; everything else (colours, toggles, base decay
    -- minutes, emotes...) is left alone. "Normal" matches the shipped defaults.
    local DIFFICULTY_PRESETS = {
        Easy = {
            drainMultiplier = 0.75, combatDrainMultiplier = 1.25, swimmingDrainMultiplier = 1.25,
            foodCreditCap = 8, fullnessThresholdPercent = 80, fullnessEfficiencyPercent = 40,
            qualities = { white = 0.7, green = 0.85, blue = 1.0, purple = 1.2, gold = 1.4 },
            seatedSeconds = 30, sleepSeconds = 0,
        },
        Normal = {
            drainMultiplier = 1.25, combatDrainMultiplier = 1.5, swimmingDrainMultiplier = 1.5,
            foodCreditCap = 5, fullnessThresholdPercent = 70, fullnessEfficiencyPercent = 25,
            qualities = { white = 0.6, green = 0.8, blue = 1.0, purple = 1.15, gold = 1.25 },
            seatedSeconds = 60, sleepSeconds = 0,
        },
        Hard = {
            drainMultiplier = 1.75, combatDrainMultiplier = 2.0, swimmingDrainMultiplier = 2.0,
            foodCreditCap = 3, fullnessThresholdPercent = 60, fullnessEfficiencyPercent = 10,
            qualities = { white = 0.5, green = 0.75, blue = 1.0, purple = 1.1, gold = 1.2 },
            seatedSeconds = 120, sleepSeconds = 90,
        },
    }

    local function ApplyDifficultyPreset(name)
        local preset = DIFFICULTY_PRESETS[name]
        if not preset then return end
        local st = sv.settings
        st.drainMultiplier           = preset.drainMultiplier
        st.combatDrainMultiplier     = preset.combatDrainMultiplier
        st.swimmingDrainMultiplier   = preset.swimmingDrainMultiplier
        st.foodCreditCap             = preset.foodCreditCap
        st.fullnessThresholdPercent  = preset.fullnessThresholdPercent
        st.fullnessEfficiencyPercent = preset.fullnessEfficiencyPercent
        st.foodScalingEnabled        = true
        st.foodQualityMultipliers    = { white = preset.qualities.white, green = preset.qualities.green,
                                         blue = preset.qualities.blue, purple = preset.qualities.purple,
                                         gold = preset.qualities.gold }
        st.restSeatedEmoteSeconds    = preset.seatedSeconds
        st.restSeatedWorldSeconds    = preset.seatedSeconds
        st.restSleepSeconds          = preset.sleepSeconds
        CHAT_SYSTEM:AddMessage("|c88CCFF[Survival Mode]|r " .. name .. " difficulty preset applied.")
        -- Make the open settings panel show the new slider values.
        if Settings.panelControl and CALLBACK_MANAGER then
            pcall(function() CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", Settings.panelControl) end)
        end
    end

    local function PresetButton(name, summary)
        return {
            type = "button",
            name = "Apply preset: " .. name,
            tooltip = summary .. " Overwrites: overall/combat/swimming drain, flat meal cap, fullness threshold and restore-when-full, quality multipliers, sitting and sleeping recovery times. Nothing else changes. If the sliders below don't update, close and reopen the settings.",
            func = function() ApplyDifficultyPreset(name) end,
        }
    end

    local optionsTable = {
        { type = "header", name = "Survival Mode" },
        {
            type = "checkbox",
            name = "Enable the addon",
            tooltip = "True master switch for the entire addon's simulation — takes priority over both toggles below. When OFF: hunger/thirst/fatigue stop decaying, food/drink/water no longer restores them, no new disease can be contracted, no active disease can progress or self-cure, curing a disease with an ingredient stops working too, the status bar hides, and any visible disease overlay tints clear immediately. Nothing is uninstalled or lost — your current needs/disease state is just frozen in place until you turn this back on.",
            getFunc = function() return sv.settings.masterEnabled end,
            setFunc = function(value)
                sv.settings.masterEnabled = value
                if value then
                    -- Re-enabling: restore the status bar (respecting the
                    -- separate showStatusBar preference) and repaint any
                    -- diseases that were already active so their overlay
                    -- tints reappear immediately instead of waiting for the
                    -- next severity change.
                    if RN.StatusBar and RN.StatusBar.SetShown then
                        RN.StatusBar.SetShown(sv.settings.showStatusBar)
                    end
                    if RN.StatusIconsTransparency and RN.StatusIconsTransparency.SetShown then
                        RN.StatusIconsTransparency.SetShown(sv.settings.statusIconsTransparencyEnabled)
                    end
                    if RN.StatusBars and RN.StatusBars.SetShown then
                        RN.StatusBars.SetShown(sv.settings.statusBarsEnabled)
                    end
                    if RN.Overlay and RN.Overlay.RefreshAll then
                        RN.Overlay.RefreshAll(sv)
                    end
                else
                    -- Disabling: hide the status bar and clear every disease
                    -- overlay outright, regardless of showStatusBar, so there's
                    -- no leftover UI implying the system is still running.
                    if RN.StatusBar and RN.StatusBar.SetShown then
                        RN.StatusBar.SetShown(false)
                    end
                    if RN.StatusIconsTransparency and RN.StatusIconsTransparency.SetShown then
                        RN.StatusIconsTransparency.SetShown(false)
                    end
                    if RN.StatusBars and RN.StatusBars.SetShown then
                        RN.StatusBars.SetShown(false)
                    end
                    if RN.Overlay and RN.Overlay.ClearDisease then
                        for diseaseId in pairs(RN.Diseases) do
                            RN.Overlay.ClearDisease(diseaseId)
                        end
                    end
                end
            end,
            default = true,
        },
        {
            type = "checkbox",
            name = "Enable needs tracking",
            tooltip = "Independent of \"Enable the disease system\" below — turning this off doesn't touch disease contraction, progression, self-cure, or curing in any way. When OFF (and \"Enable the addon\" above stays on): hunger, thirst and fatigue stop decaying, and food/drink/water consumption no longer restores them — they're frozen at whatever they were, not reset to anything.",
            getFunc = function() return sv.settings.needsSystemEnabled end,
            setFunc = function(value) sv.settings.needsSystemEnabled = value end,
            default = true,
        },
        {
            type = "checkbox",
            name = "Use icon-based status display",
            tooltip = "Shows a second, icon-based status window alongside the text status window above (not instead of it — toggle \"Show needs status window\" separately if you want just one). Fixed icons for all 3 needs and all 5 diseases, always in the same position, where TRANSPARENCY (not color) indicates severity — fully transparent means a need is satisfied or a disease isn't present, fully opaque means a need is completely empty or a disease is Severe. Position is drag-movable in-game, independent of the text window's position.",
            getFunc = function() return sv.settings.statusIconsTransparencyEnabled end,
            setFunc = function(value)
                sv.settings.statusIconsTransparencyEnabled = value
                if RN.StatusIconsTransparency and RN.StatusIconsTransparency.SetShown then
                    RN.StatusIconsTransparency.SetShown(value and sv.settings.masterEnabled ~= false)
                end
            end,
            default = false,
        },
        {
            type = "slider", name = "Icon status display size", min = 0.5, max = 2.0, step = 0.05, decimals = 2,
            tooltip = "Scales the entire icon-based status window (icons and their spacing together) up or down. 1.0 = default size.",
            getFunc = function() return sv.settings.statusIconsTransparencyScale end,
            setFunc = function(value)
                sv.settings.statusIconsTransparencyScale = value
                if RN.StatusIconsTransparency and RN.StatusIconsTransparency.ApplyDisplaySettings then
                    RN.StatusIconsTransparency.ApplyDisplaySettings(sv)
                end
            end,
            default = 1.0,
        },
        {
            type = "slider", name = "Icon status display max opacity", min = 0.2, max = 1.0, step = 0.05, decimals = 2,
            tooltip = "Caps how opaque an icon can get even at its worst (a completely empty need or a Severe disease). This multiplies on top of the normal transparency-by-severity effect rather than replacing it — at 0.5, for example, a Severe disease renders at half the opacity it normally would, and everything below Severe scales down proportionally with it. 1.0 = default (full opacity at worst).",
            getFunc = function() return sv.settings.statusIconsTransparencyMaxOpacity end,
            setFunc = function(value)
                sv.settings.statusIconsTransparencyMaxOpacity = value
                if RN.StatusIconsTransparency and RN.StatusIconsTransparency.ApplyDisplaySettings then
                    RN.StatusIconsTransparency.ApplyDisplaySettings(sv)
                end
            end,
            default = 1.0,
        },
        {
            type = "slider", name = "Disease overlay max opacity", min = 0.1, max = 1.0, step = 0.05, decimals = 2,
            tooltip = "Caps how strong the full-screen disease tint can get, even at Severe. This scales the existing per-severity ceilings (Mild/Moderate/Severe each already fade in to a different strength) proportionally down together, rather than replacing them individually — at 0.5, for example, Severe renders at half its normal strength, and Mild/Moderate scale down right along with it. 1.0 = default (unscaled). Mirrors the same overlay opacity slider added to Frostfall's hot/cold screen effect.",
            getFunc = function() return sv.settings.diseaseOverlayMaxOpacity end,
            setFunc = function(value)
                sv.settings.diseaseOverlayMaxOpacity = value
                if RN.Overlay and RN.Overlay.RefreshAll then
                    RN.Overlay.RefreshAll(sv)
                end
            end,
            default = 1.0,
        },
        { type = "header", name = "Difficulty presets" },
        {
            type = "description",
            text = "One click sets the drain speeds, meal cap, fullness rules, meal-quality strength and rest recovery times together. You can still fine-tune every value afterwards.",
        },
        PresetButton("Easy",   "Slower drain, 8 meals held, quality matters more, 30-second sitting recovery, instant sleep restore."),
        PresetButton("Normal", "The default balance: drain 1.25x, 5 meals held, fullness at 70%."),
        PresetButton("Hard",   "Fast drain (1.75x, 2x in combat/swimming), only 3 meals held, fullness at 60%, 2-minute sitting recovery, sleep restores gradually over 90 seconds."),
        { type = "header", name = "Needs — decay & restoration" },
        {
            type = "checkbox",
            name = "Accelerate decay with temperature (Frostfall/LibZoneTemp)",
            tooltip = "Hunger, thirst, and fatigue always decay at their natural baseline rate (set below). When enabled, hot/cold environments accelerate that decay further. Disabling this never speeds decay up — it only removes the temperature-based acceleration.",
            getFunc = function() return sv.settings.coupleToFrostfall end,
            setFunc = function(value) sv.settings.coupleToFrostfall = value end,
            default = true,
        },
        {
            type = "slider", name = "Minutes for hunger to empty (natural rate)", min = 5, max = 300, step = 5,
            tooltip = "How many real minutes it takes hunger to drain from 100 to 0 at the natural baseline rate (before any temperature acceleration). Lower = hungrier faster. 5 = fastest possible (5 min full-to-empty); 300 = slowest (5 hours).",
            getFunc = function() return sv.settings.decayMinutes.hunger end,
            setFunc = function(value) sv.settings.decayMinutes.hunger = value end,
            default = 60,
        },
        {
            type = "slider", name = "Minutes for thirst to empty (natural rate)", min = 5, max = 300, step = 5,
            tooltip = "How many real minutes it takes thirst to drain from 100 to 0 at the natural baseline rate (before any temperature acceleration). Lower = thirstier faster. 5 = fastest possible (5 min full-to-empty); 300 = slowest (5 hours).",
            getFunc = function() return sv.settings.decayMinutes.thirst end,
            setFunc = function(value) sv.settings.decayMinutes.thirst = value end,
            default = 45,
        },
        {
            type = "slider", name = "Minutes for fatigue to empty (natural rate)", min = 5, max = 300, step = 5,
            tooltip = "How many real minutes it takes fatigue to drain from 100 to 0 at the natural baseline rate (before temperature or stamina-exertion acceleration). Lower = more tired faster. 5 = fastest possible (5 min full-to-empty); 300 = slowest (5 hours).",
            getFunc = function() return sv.settings.decayMinutes.fatigue end,
            setFunc = function(value) sv.settings.decayMinutes.fatigue = value end,
            default = 90,
        },
        {
            type = "slider", name = "Hunger restored per food eaten", min = 5, max = 100, step = 5,
            getFunc = function() return sv.settings.restoreAmounts.food end,
            setFunc = function(value) sv.settings.restoreAmounts.food = value end,
            default = 30,
        },
        {
            type = "slider", name = "Thirst restored per drink consumed", min = 5, max = 100, step = 5,
            getFunc = function() return sv.settings.restoreAmounts.drink end,
            setFunc = function(value) sv.settings.restoreAmounts.drink = value end,
            default = 30,
        },
        {
            type = "checkbox", name = "Only own-crafted or NPC-bought food/drink restores hunger & thirst",
            tooltip = "When on, only food and drink you cooked yourself at a provisioning station, or bought from an NPC merchant, restores hunger/thirst. Food from other players (trade, mail, guild stores) or from loot does nothing for those needs. Tracked per character from the moment this version is installed - food already in your bags won't count.",
            getFunc = function() return sv.settings.craftedOnlyEnabled end,
            setFunc = function(value) sv.settings.craftedOnlyEnabled = value end,
            default = true,
        },
        {
            type = "checkbox", name = "...also allow food/drink bought from NPC merchants",
            tooltip = "On: meals bought from pubs and vendors restore hunger/thirst as well as your own cooking. Off: only food and drink you cooked yourself counts. Only has an effect while the crafted-only option above is on. Purchases made while this was off are never credited afterwards.",
            getFunc = function() return sv.settings.allowNpcPurchasedFood ~= false end,
            setFunc = function(value) sv.settings.allowNpcPurchasedFood = value end,
            default = true,
        },
        {
            type = "checkbox", name = "...also let found/stolen food and potions count",
            tooltip = "On: food, drink and potions you pick up in the world (baskets, cupboards, meals you can take from tables, loot, stolen or pickpocketed items) count. Found food is a small meal: it joins your held meals but restores only the percentage below. Found potions join your held potions and cure a sickness only some of the time (chance below). Off: found food restores nothing, as before. Only has an effect while the crafted-only option above is on.",
            getFunc = function() return sv.settings.allowFoundFood ~= false end,
            setFunc = function(value) sv.settings.allowFoundFood = value end,
            default = true,
        },
        {
            type = "checkbox", name = "Highlight only as many items as held meals cover",
            tooltip = "Off (default): every food/drink that would restore something if you ate it now is pink, even if you own more than your held meals can cover (e.g. 4 drinks at held 3/3: all 4 are pink, but only 3 will restore). On: only as many stacks are pink as your held meals can cover, biggest stacks first (4 drinks at 3/3: the stack of 3 is pink, the single one is not). Also affects the usable-food-first sorting.",
            getFunc = function() return sv.settings.highlightLimitToHeld == true end,
            setFunc = function(value) sv.settings.highlightLimitToHeld = value end,
            default = false,
        },
        {
            type = "slider", name = "Found potion cure chance (%)", min = 5, max = 100, step = 5,
            tooltip = "Chance that a found or stolen potion cures your sickness when you drink it (default 40%). A brewed potion always cures. The potion is used up either way.",
            getFunc = function() return sv.settings.foundPotionCureChancePercent or 40 end,
            setFunc = function(value) sv.settings.foundPotionCureChancePercent = value end,
            disabled = function() return sv.settings.allowFoundFood == false end,
            default = 40,
        },
        {
            type = "checkbox", name = "Usable food first in the gamepad inventory",
            tooltip = "On: food and drink that can restore hunger/thirst right now (it has a valid meal credit and you still have held meals left) is listed at the top of the gamepad inventory. Everything else keeps the normal order. Takes effect the next time the inventory list refreshes. Gamepad interface only; the keyboard inventory is unchanged.",
            getFunc = function() return sv.settings.sortViableFoodFirst ~= false end,
            setFunc = function(value) sv.settings.sortViableFoodFirst = value end,
            default = true,
        },
        {
            type = "slider", name = "Found food strength (% of a normal meal)", min = 5, max = 100, step = 5,
            tooltip = "How much a found meal restores compared with a cooked or bought one. Default 35%. Quality and level scaling still apply on top.",
            getFunc = function() return sv.settings.foundFoodStrengthPercent or 35 end,
            setFunc = function(value) sv.settings.foundFoodStrengthPercent = value end,
            disabled = function() return sv.settings.allowFoundFood == false end,
            default = 35,
        },
        {
            type = "editbox", name = "Apply to character (empty = all)",
            tooltip = "The crafted-only rule applies only to the character with this exact name (case-insensitive). Leave empty to apply it to every character.",
            getFunc = function() return sv.settings.craftedOnlyCharacter or "" end,
            setFunc = function(value) sv.settings.craftedOnlyCharacter = value or "" end,
            isMultiline = false,
            default = "",
        },
        {
            type = "checkbox", name = "Unequip weapons when hunger or thirst is critically low",
            tooltip = "When hunger OR thirst falls below the threshold below, all your weapons (both bars) are unequipped once. Waits until you're out of combat and have free bag space. You can re-equip them; it only triggers again after the need has recovered to the threshold and dropped below it again.",
            getFunc = function() return sv.settings.penaltyUnequipWeapons end,
            setFunc = function(value) sv.settings.penaltyUnequipWeapons = value end,
            default = false,
        },
        {
            type = "checkbox", name = "...and keep unequipping them every 5 seconds",
            tooltip = "On (default): while hunger or thirst stays below the threshold, any weapon you put back on is taken off again on the next 5-second tick, starting right away (also right after login). Not during combat - equipment can't be changed then; it resumes after the fight. Off: weapons come off once per dip, as before.",
            getFunc = function() return sv.settings.penaltyKeepUnequipping ~= false end,
            setFunc = function(value) sv.settings.penaltyKeepUnequipping = value end,
            default = true,
        },
        {
            type = "checkbox", name = "Take off armor when fatigue is critically low",
            tooltip = "When fatigue falls below the threshold below, your armor pieces (head, shoulders, chest, hands, waist, legs, feet) are taken off once. Jewelry and costumes are left alone. Waits until you're out of combat and have free bag space.",
            getFunc = function() return sv.settings.penaltyShedArmor end,
            setFunc = function(value) sv.settings.penaltyShedArmor = value end,
            default = false,
        },
        {
            type = "slider", name = "Gear penalty threshold (%)", min = 5, max = 50, step = 5,
            tooltip = "The need percentage below which the gear penalties above trigger (default 10).",
            getFunc = function() return sv.settings.penaltyThresholdPercent or 10 end,
            setFunc = function(value) sv.settings.penaltyThresholdPercent = value end,
            default = 10,
        },
        { type = "header", name = "Food & drink economy" },
        {
            type = "slider", name = "Held items cap (food, drink and potions each)", min = 0, max = 100, step = 1,
            tooltip = "How many meals, drinks and potions can be 'held' at once - the number shown on the items-held bar. Extra items beyond the cap don't count, so stockpiling doesn't help. 0 = unlimited (default 5).",
            getFunc = function() local v = sv.settings.foodCreditCap; if v == nil then v = 5 end; return v end,
            setFunc = function(value) sv.settings.foodCreditCap = value end,
            default = 5,
        },
        {
            type = "slider", name = "Fullness starts at (% hunger/thirst)", min = 50, max = 100, step = 5,
            tooltip = "Once hunger or thirst (counting food still being digested) is at or above this, you are full (default 70).",
            getFunc = function() return sv.settings.fullnessThresholdPercent or 70 end,
            setFunc = function(value) sv.settings.fullnessThresholdPercent = value end,
            default = 70,
        },
        {
            type = "slider", name = "Restore when full (% of normal)", min = 0, max = 100, step = 5,
            tooltip = "How much of a meal's restore you get while full. The meal is still used up. 0 = nothing (default 25).",
            getFunc = function() local v = sv.settings.fullnessEfficiencyPercent; if v == nil then v = 25 end; return v end,
            setFunc = function(value) sv.settings.fullnessEfficiencyPercent = value end,
            default = 25,
        },
        {
            type = "slider", name = "Digestion time (minutes)", min = 0, max = 30, step = 1,
            tooltip = "Meals are absorbed gradually over about this long, so eating several in a row doesn't refill the bar at once. 0 = instant (default 3).",
            getFunc = function() local v = sv.settings.digestionMinutes; if v == nil then v = 3 end; return v end,
            setFunc = function(value) sv.settings.digestionMinutes = value end,
            default = 3,
        },
        {
            type = "checkbox", name = "Show the items-held bar",
            tooltip = "A separate bar showing how many food, drink and potion items you can still use (for example 2/5 each). Hover it for details: how many are cooked, brewed, bought or found. Food and drink only appear while the crafted-or-NPC-food rule applies to your character.",
            getFunc = function() return sv.settings.showCreditIndicator ~= false end,
            setFunc = function(value)
                sv.settings.showCreditIndicator = value
                if RN.StatusBars and RN.StatusBars.Refresh then RN.StatusBars.Refresh(sv) end
            end,
            default = true,
        },
        {
            type = "checkbox", name = "Mark usable items in item tooltips",
            tooltip = "Adds a line with an icon to the tooltip of food, drink and potions you can actually use right now: 'Restores hunger', 'Restores thirst' or 'Cures sickness'. Items that are valid but have no held meals/potions left get a grey note. Items that don't count get no marker. Works in the gamepad and keyboard UI.",
            getFunc = function() return sv.settings.showTooltipMarkers ~= false end,
            setFunc = function(value) sv.settings.showTooltipMarkers = value end,
            default = true,
        },
        {
            type = "colorpicker", name = "Highlight color (item names & tooltip line)",
            tooltip = "Color used for the names of usable food, drink and potions in gamepad item lists, and for the 'Restores hunger' / 'Restores thirst' / 'Cures sickness' tooltip line. Default is pink.",
            getFunc = function()
                local c = sv.settings.tooltipMarkerColor or { r = 1.0, g = 0.41, b = 0.71 }
                return c.r, c.g, c.b, 1
            end,
            setFunc = function(r, g, b) sv.settings.tooltipMarkerColor = { r = r, g = g, b = b } end,
            default = { r = 1.0, g = 0.41, b = 0.71 },
        },
        {
            type = "checkbox", name = "Color the names of usable food, drink and potions",
            tooltip = "In gamepad item lists (inventory etc.), draw the name of food, drink and potions that count right now in the highlight color instead of their quality color. Takes effect when the list is next refreshed.",
            getFunc = function() return sv.settings.colorItemNames ~= false end,
            setFunc = function(value) sv.settings.colorItemNames = value end,
            default = true,
        },
        {
            type = "checkbox", name = "Show fatigue restoring indicator on the bar",
            tooltip = "While you are resting (standing still, seated or sleeping) the fatigue bar shows a lighter, softly pulsing segment: where it will be in a minute when seated or resting, or the full bar while sleeping. The bar tooltip says how long a sleep still takes.",
            getFunc = function() return sv.settings.showRestIndicator ~= false end,
            setFunc = function(value) sv.settings.showRestIndicator = value end,
            default = true,
        },
        {
            type = "dropdown", name = "Show digestion preview on the bars",
            tooltip = "Shows a lighter, softly pulsing segment on the hunger and thirst bars marking how far the bar will fill once the food you just ate is fully digested. 'While the food is digesting': visible the whole time and shrinking as the bar fills. 'A few seconds after eating': shown briefly, then hidden. Only on the bar display.",
            choices = { PREVIEW_MODE_LABELS.always, PREVIEW_MODE_LABELS.few, PREVIEW_MODE_LABELS.off },
            getFunc = function() return PREVIEW_MODE_LABELS[sv.settings.digestionPreviewMode or "always"] end,
            setFunc = function(label) sv.settings.digestionPreviewMode = PREVIEW_LABEL_TO_MODE[label] or "always" end,
            default = PREVIEW_MODE_LABELS.always,
        },
        {
            type = "slider", name = "Preview duration (seconds)", min = 3, max = 30, step = 1,
            tooltip = "How long the preview stays visible after eating in 'A few seconds after eating' mode (default 10).",
            getFunc = function() return sv.settings.digestionPreviewSeconds or 10 end,
            setFunc = function(value) sv.settings.digestionPreviewSeconds = value end,
            default = 10,
        },
        {
            type = "checkbox", name = "Scale restore by meal quality and level",
            tooltip = "On: better quality meals restore more (set the per-quality multipliers below), and low-level food restores less and less for a high-level character, down to the minimum below. Off: every meal restores the flat amount. The hunger/thirst amounts above are what a blue (Superior) item gives.",
            getFunc = function() return sv.settings.foodScalingEnabled ~= false end,
            setFunc = function(value) sv.settings.foodScalingEnabled = value end,
            default = true,
        },
        {
            type = "slider", name = "Minimum food effectiveness (%)", min = 5, max = 100, step = 5,
            tooltip = "Floor for the level scaling: even very low-level food restores at least this share of the normal amount (default 25).",
            getFunc = function() return sv.settings.foodMinEffectivenessPercent or 25 end,
            setFunc = function(value) sv.settings.foodMinEffectivenessPercent = value end,
            default = 25,
        },
        {
            type = "slider", name = "White food/drink multiplier (%)", min = 25, max = 300, step = 5,
            tooltip = "How much a white quality meal or drink restores compared with a blue (Superior) one at 100%. Only used while 'Scale restore by meal quality and level' is on.",
            getFunc = function() local m = sv.settings.foodQualityMultipliers; return math.floor(((m and m.white) or 0.6) * 100 + 0.5) end,
            setFunc = function(value)
                sv.settings.foodQualityMultipliers = sv.settings.foodQualityMultipliers or {}
                sv.settings.foodQualityMultipliers.white = value / 100
            end,
            disabled = function() return sv.settings.foodScalingEnabled == false end,
            default = 60,
        },
        {
            type = "slider", name = "Green food/drink multiplier (%)", min = 25, max = 300, step = 5,
            tooltip = "How much a green quality meal or drink restores compared with a blue (Superior) one at 100%. Only used while 'Scale restore by meal quality and level' is on.",
            getFunc = function() local m = sv.settings.foodQualityMultipliers; return math.floor(((m and m.green) or 0.8) * 100 + 0.5) end,
            setFunc = function(value)
                sv.settings.foodQualityMultipliers = sv.settings.foodQualityMultipliers or {}
                sv.settings.foodQualityMultipliers.green = value / 100
            end,
            disabled = function() return sv.settings.foodScalingEnabled == false end,
            default = 80,
        },
        {
            type = "slider", name = "Blue food/drink multiplier (%)", min = 25, max = 300, step = 5,
            tooltip = "How much a blue quality meal or drink restores compared with a blue (Superior) one at 100%. Only used while 'Scale restore by meal quality and level' is on.",
            getFunc = function() local m = sv.settings.foodQualityMultipliers; return math.floor(((m and m.blue) or 1.0) * 100 + 0.5) end,
            setFunc = function(value)
                sv.settings.foodQualityMultipliers = sv.settings.foodQualityMultipliers or {}
                sv.settings.foodQualityMultipliers.blue = value / 100
            end,
            disabled = function() return sv.settings.foodScalingEnabled == false end,
            default = 100,
        },
        {
            type = "slider", name = "Purple food/drink multiplier (%)", min = 25, max = 300, step = 5,
            tooltip = "How much a purple quality meal or drink restores compared with a blue (Superior) one at 100%. Only used while 'Scale restore by meal quality and level' is on.",
            getFunc = function() local m = sv.settings.foodQualityMultipliers; return math.floor(((m and m.purple) or 1.15) * 100 + 0.5) end,
            setFunc = function(value)
                sv.settings.foodQualityMultipliers = sv.settings.foodQualityMultipliers or {}
                sv.settings.foodQualityMultipliers.purple = value / 100
            end,
            disabled = function() return sv.settings.foodScalingEnabled == false end,
            default = 115,
        },
        {
            type = "slider", name = "Gold food/drink multiplier (%)", min = 25, max = 300, step = 5,
            tooltip = "How much a gold quality meal or drink restores compared with a blue (Superior) one at 100%. Only used while 'Scale restore by meal quality and level' is on.",
            getFunc = function() local m = sv.settings.foodQualityMultipliers; return math.floor(((m and m.gold) or 1.25) * 100 + 0.5) end,
            setFunc = function(value)
                sv.settings.foodQualityMultipliers = sv.settings.foodQualityMultipliers or {}
                sv.settings.foodQualityMultipliers.gold = value / 100
            end,
            disabled = function() return sv.settings.foodScalingEnabled == false end,
            default = 125,
        },
        { type = "header", name = "Drain speed: activity, zones, difficulty" },
        {
            type = "slider", name = "Overall drain multiplier", min = 0.25, max = 5, step = 0.25,
            tooltip = "Difficulty knob for all three needs: 1 = normal, 2 = twice as fast, 0.5 = half as fast. The decay-time sliders above can only slow things down; this can speed them up (default 1.25).",
            getFunc = function() return sv.settings.drainMultiplier or 1.25 end,
            setFunc = function(value) sv.settings.drainMultiplier = value end,
            default = 1.25,
        },
        {
            type = "slider", name = "Drain multiplier in combat", min = 0.5, max = 4, step = 0.25,
            tooltip = "Needs drain this many times faster while you are in combat (default 1.5).",
            getFunc = function() return sv.settings.combatDrainMultiplier or 1.5 end,
            setFunc = function(value) sv.settings.combatDrainMultiplier = value end,
            default = 1.5,
        },
        {
            type = "slider", name = "Drain multiplier while swimming", min = 0.5, max = 4, step = 0.25,
            tooltip = "Needs drain this many times faster while swimming (default 1.5).",
            getFunc = function() return sv.settings.swimmingDrainMultiplier or 1.5 end,
            setFunc = function(value) sv.settings.swimmingDrainMultiplier = value end,
            default = 1.5,
        },
        {
            type = "slider", name = "Drain multiplier while resting", min = 0.1, max = 1, step = 0.1,
            tooltip = "Needs drain at this fraction of normal speed while seated or asleep (default 0.5).",
            getFunc = function() return sv.settings.restingDrainMultiplier or 0.5 end,
            setFunc = function(value) sv.settings.restingDrainMultiplier = value end,
            default = 0.5,
        },
        {
            type = "slider", name = "Hot zones: thirst drain multiplier", min = 1, max = 4, step = 0.25,
            tooltip = "Thirst drains this many times faster in the hot zones listed below. Only used when neither Frostfall nor LibZoneTemp provides a real temperature (default 1.5).",
            getFunc = function() return sv.settings.hotZoneThirstMultiplier or 1.5 end,
            setFunc = function(value) sv.settings.hotZoneThirstMultiplier = value end,
            default = 1.5,
        },
        {
            type = "slider", name = "Cold zones: hunger drain multiplier", min = 1, max = 4, step = 0.25,
            tooltip = "Hunger drains this many times faster in the cold zones listed below. Only used when neither Frostfall nor LibZoneTemp provides a real temperature (default 1.5).",
            getFunc = function() return sv.settings.coldZoneHungerMultiplier or 1.5 end,
            setFunc = function(value) sv.settings.coldZoneHungerMultiplier = value end,
            default = 1.5,
        },
        {
            type = "editbox", name = "Hot zone ids",
            tooltip = "Comma-separated zone ids (sub-zones count via their parent). Type /survival zone in the game to see the ids of where you are. Default: Alik'r Desert, Northern Elsweyr, Southern Elsweyr.",
            getFunc = function() return sv.settings.hotZoneIds or "104,1086,1133" end,
            setFunc = function(value) sv.settings.hotZoneIds = value or "" end,
            isMultiline = false,
            default = "104,1086,1133",
        },
        {
            type = "editbox", name = "Cold zone ids",
            tooltip = "Comma-separated zone ids. Type /survival zone in the game to see the ids of where you are. Default: Eastmarch, The Rift, Western Skyrim, The Reach.",
            getFunc = function() return sv.settings.coldZoneIds or "101,103,1160,1207" end,
            setFunc = function(value) sv.settings.coldZoneIds = value or "" end,
            isMultiline = false,
            default = "101,103,1160,1207",
        },
        {
            type = "slider", name = "Thirst restored per wild water node harvested", min = 0, max = 100, step = 5,
            tooltip = "Set to 0 to disable this entirely — no thirst restore and no chat message when harvesting a water node.",
            getFunc = function() return sv.settings.restoreAmounts.harvest end,
            setFunc = function(value) sv.settings.restoreAmounts.harvest = value end,
            default = 15,
        },
        {
            type = "description",
            text = "Hunger/thirst/fatigue status messages and notifications are driven by 4 fixed bands dividing the 0-100 range equally (no longer adjustable thresholds) — see the README for the exact band breakpoints and messages.",
        },
        {
            type = "checkbox",
            name = "Show needs status window",
            getFunc = function() return sv.settings.showStatusBar end,
            setFunc = function(value)
                sv.settings.showStatusBar = value
                if RN.StatusBar and RN.StatusBar.SetShown then
                    RN.StatusBar.SetShown(value)
                end
            end,
            default = true,
        },
        {
            type = "checkbox",
            name = "Show native top-screen notifications",
            tooltip = "The top-right toast (the same system used for screenshot/achievement/loot notifications) for important events like disease contraction/cure and low-need warnings. The exact native call used here is best-effort and unverified against a live client. This is independent of the chat-message toggle below.",
            getFunc = function() return sv.settings.showNativeNotifications end,
            setFunc = function(value) sv.settings.showNativeNotifications = value end,
            default = true,
        },
        {
            type = "checkbox",
            name = "Also log notifications to chat",
            tooltip = "Off by default. When enabled, every notification (disease contraction/cure, band-transition warnings, etc.) is also printed to chat in addition to the top-screen popup above, giving you a scrollback log of everything that happened. Doesn't affect /survival debug output, which always prints to chat regardless of this setting.",
            getFunc = function() return sv.settings.showChatMessages end,
            setFunc = function(value) sv.settings.showChatMessages = value end,
            default = false,
        },
        {
            type = "checkbox",
            name = "Show chat-only messages",
            tooltip = "On by default. These messages only ever appear in chat (no popup): the 'you didn't prepare that yourself' note, and the gear-penalty messages. Turn this off to silence them completely. Doesn't affect /survival debug output.",
            getFunc = function() return sv.settings.showChatOnlyMessages ~= false end,
            setFunc = function(value) sv.settings.showChatOnlyMessages = value end,
            default = true,
        },
        {
            type = "button",
            name = "Reset status window position",
            tooltip = "The status window is drag-movable in-game. If it gets lost off-screen, use this to bring it back to the default top-left position.",
            func = function()
                sv.settings.statusBarPosition = { x = 16, y = 100 }
                CHAT_SYSTEM:AddMessage("|c88CCFF[Survival Mode]|r Status window position reset. Reload UI to see the change take effect.")
            end,
        },
        {
            type = "button",
            name = "Reset icon status window position",
            tooltip = "The icon-based status window is drag-movable in-game separately from the text window. If it gets lost off-screen, use this to bring it back to its default position.",
            func = function()
                sv.settings.statusIconsTransparencyPosition = { x = 16, y = 340 }
                CHAT_SYSTEM:AddMessage("|c88CCFF[Survival Mode]|r Icon status window position reset. Reload UI to see the change take effect.")
            end,
        },
        { type = "header", name = "Disease contraction chances" },
        {
            type = "checkbox",
            name = "Enable the disease system",
            tooltip = "Independent of \"Enable needs tracking\" above and the master switch further up — turning this off doesn't touch hunger/thirst/fatigue in any way. When OFF (and \"Enable the addon\" stays on): no new disease can be contracted (neither from sustained cold/heat exposure nor from combat damage), and no disease already active can worsen in severity or self-cure on its own — it just sits frozen at its current severity. Curing a disease you already have with an ingredient still works exactly the same either way — this only stops new contraction and progression, not treatment. Any disease overlay tints on screen clear immediately while this is off, and reappear at their correct severity the moment you turn it back on.",
            getFunc = function() return sv.settings.diseaseSystemEnabled end,
            setFunc = function(value)
                sv.settings.diseaseSystemEnabled = value
                if value then
                    if RN.Overlay and RN.Overlay.RefreshAll then
                        RN.Overlay.RefreshAll(sv)
                    end
                else
                    if RN.Overlay and RN.Overlay.ClearDisease then
                        for diseaseId in pairs(RN.Diseases) do
                            RN.Overlay.ClearDisease(diseaseId)
                        end
                    end
                end
            end,
            default = true,
        },
        {
            type = "description",
            text = "Frostbite and Heatstroke first become possible once their temperature trigger has held continuously for 5 minutes — after that, they keep re-rolling every 60 seconds for as long as the exposure continues, until contracted or until you leave the trigger range. Mage's Bane, Fighter's Bane, and Thief's Bane are each rolled per qualifying hit of real typed damage taken (magic/fire/cold/shock; physical; and poison/disease respectively) — keep these very low, since combat damage can land far more often than the 60-second re-roll interval.",
        },
    }

    -- Combat-damage diseases keep a much tighter chance/step range than
    -- the exposure-based ones (frostbite/heatstroke), since a hit can land
    -- far more often than the 60-second re-roll interval fires.
    local LOW_CHANCE_DISEASES = { mageBane = true, fightersBane = true, thiefsBane = true }

    for _, entry in ipairs(ROLLABLE_DISEASES) do
        local isLowChance = LOW_CHANCE_DISEASES[entry.id]
        table.insert(optionsTable, {
            type = "slider",
            name = entry.label .. " chance (%)",
            min = 0,
            max = isLowChance and 10 or 50,
            step = isLowChance and 0.5 or 1,
            getFunc = function() return (sv.settings.diseaseChances[entry.id] or 0) * 100 end,
            setFunc = function(value) sv.settings.diseaseChances[entry.id] = value / 100 end,
            default = isLowChance and 1 or 10,
        })
    end

    -- ─────────────────────────────────────────────────────────────────────────
    -- Healer's Guide — a lore-friendly, read-only reference panel. Built
    -- dynamically from RN.Diseases/RN.DISEASE_ORDER rather than hardcoded
    -- text, so it can never drift out of sync with the actual cure data —
    -- if an ingredient or trait changes in Data.lua, this updates itself
    -- automatically next time the panel opens.
    --
    -- UNVERIFIED AGAINST LAM SOURCE: type = "submenu" with a nested
    -- `controls` array is the commonly-documented way to group a block of
    -- LAM controls behind a single collapsible/expandable entry, but this
    -- project doesn't have LibAddonMenu-2.0's own source to confirm the
    -- exact field name against this specific LAM version. If it doesn't
    -- render as expected, the likely fix is unwrapping `healersGuideControls`
    -- and inserting each entry directly into optionsTable instead (flat,
    -- always-visible, no collapsible submenu) — worth a quick visual check.
    -- ─────────────────────────────────────────────────────────────────────────
    local healersGuideControls = {
        {
            type = "description",
            text = "Every sickness yields to a single remedy: a potion you brewed yourself at an alchemy station. Which potion makes no difference - but it must be your own work. Potions bought, looted or gifted do nothing for an illness. One crafted potion cures every sickness you currently have. Herbs and reagents eaten plain no longer cure anything.",
        },
        {
            type = "description",
            text = "Potions are tracked per character from the moment you brew them, so any potions already in your bags when you installed this version won't count - brew a fresh batch.",
        },
    }

    for _, diseaseId in ipairs(RN.DISEASE_ORDER) do
        local def = RN.Diseases[diseaseId]
        if def then
            table.insert(healersGuideControls, { type = "header", name = def.name })
            table.insert(healersGuideControls, { type = "description", text = def.flavorNote or "" })
        end
    end

    -- ── Status bars (0.34.0) ────────────────────────────────────────────────
    -- Hunger, thirst, fatigue and the items-held bar are
    -- independent windows: each can be dragged and resized on its own (drag
    -- the window / its edge in-game, or use the sliders here). Inserted right
    -- before the "Needs" section so it sits near the top of the menu.
    do
        local function RefreshBars()
            if RN.StatusBars and RN.StatusBars.ApplyDisplaySettings then RN.StatusBars.ApplyDisplaySettings(sv) end
        end
        local barControls = {
            { type = "header", name = "Status bars" },
            {
                type = "checkbox", name = "Show the bars",
                tooltip = "Hunger, thirst and fatigue bars and the items-held bar. Every one is its own window: drag it to move it, drag its edge to resize it.",
                getFunc = function() return sv.settings.statusBarsEnabled end,
                setFunc = function(value)
                    sv.settings.statusBarsEnabled = value
                    if RN.StatusBars and RN.StatusBars.SetShown then
                        RN.StatusBars.SetShown(value and sv.settings.masterEnabled ~= false)
                    end
                end,
                default = true,
            },
            {
                type = "checkbox", name = "Lock bars (no moving or resizing)",
                tooltip = "Freezes every bar where it is. Turn it off to drag a bar to a new place or resize it by its edge.",
                getFunc = function() return sv.settings.barsLocked == true end,
                setFunc = function(value) sv.settings.barsLocked = value; RefreshBars() end,
                default = false,
            },
            {
                type = "checkbox", name = "Show icons on the bars",
                tooltip = "Off: the hunger/thirst/fatigue bars show no icons, and the items-held bar's numbers read F / D / P instead of icons. (Not used by the items-held bar's icon view below.)",
                getFunc = function() return sv.settings.barsShowIcons ~= false end,
                setFunc = function(value) sv.settings.barsShowIcons = value; RefreshBars() end,
                default = true,
            },
            {
                type = "checkbox", name = "Hide all bars in combat",
                tooltip = "Hides the hunger, thirst, fatigue and items-held bars while you are in combat and shows them again when combat ends.",
                getFunc = function() return sv.settings.barsHideInCombat == true end,
                setFunc = function(value)
                    sv.settings.barsHideInCombat = value
                    if RN.StatusBars and RN.StatusBars.Refresh then RN.StatusBars.Refresh(sv) end
                end,
                default = false,
            },
            {
                type = "checkbox", name = "Items-held bar: show icons instead of numbers",
                tooltip = "Instead of 2/5, the items-held bar shows real icons: one per slot of your held limit, full for each item you hold and greyed out for the free slots (for example 2 full + 3 greyed food icons). Needs a held-items cap of 10 or less; with a higher cap the numbers are shown instead. The bar's height sets the icon size.",
                getFunc = function() return sv.settings.heldBarIcons == true end,
                setFunc = function(value) sv.settings.heldBarIcons = value; RefreshBars() end,
                default = false,
            },
            {
                type = "slider", name = "Bar opacity", min = 0.2, max = 1.0, step = 0.05, decimals = 2,
                tooltip = "Transparency of all the bars together. 1.0 = fully opaque.",
                getFunc = function() return sv.settings.statusBarsOpacity end,
                setFunc = function(value) sv.settings.statusBarsOpacity = value; RefreshBars() end,
                default = 1.0,
            },
        }
        local SIZED = {
            { key = "hunger",  label = "Hunger bar" },
            { key = "thirst",  label = "Thirst bar" },
            { key = "fatigue", label = "Fatigue bar" },
            { key = "held",    label = "Items-held bar" },
        }
        for _, e in ipairs(SIZED) do
            local d = RN.StatusBars.DEFAULT_LAYOUT[e.key]
            table.insert(barControls, {
                type = "slider", name = e.label .. " width", min = 40, max = 600, step = 5,
                tooltip = "Width in pixels. You can also resize the bar by dragging its edge in-game (unlock the bars first).",
                getFunc = function() return RN.StatusBars.GetLayout(sv, e.key).w end,
                setFunc = function(value) RN.StatusBars.GetLayout(sv, e.key).w = value; RN.StatusBars.ApplyLayout(sv) end,
                default = d.w,
            })
            table.insert(barControls, {
                type = "slider", name = e.label .. " " .. (e.heightLabel or "height"), min = 10, max = 80, step = 1,
                tooltip = "Height in pixels (the icon is as big as this). You can also resize the bar by dragging its edge in-game (unlock the bars first).",
                getFunc = function() return RN.StatusBars.GetLayout(sv, e.key).h end,
                setFunc = function(value) RN.StatusBars.GetLayout(sv, e.key).h = value; RN.StatusBars.ApplyLayout(sv) end,
                default = d.h,
            })
        end
        for _, need in ipairs({ "hunger", "thirst", "fatigue" }) do
            local defaults = { hunger = { r = 0.66, g = 0.36, b = 0.26 }, thirst = { r = 0.33, g = 0.52, b = 0.64 }, fatigue = { r = 0.55, g = 0.62, b = 0.40 } }
            table.insert(barControls, {
                type = "colorpicker", name = need:sub(1, 1):upper() .. need:sub(2) .. " bar color",
                getFunc = function()
                    local c = sv.settings.statusBarColors[need]
                    return c.r, c.g, c.b, 1
                end,
                setFunc = function(r, g, b)
                    sv.settings.statusBarColors[need] = { r = r, g = g, b = b }
                    if RN.StatusBars and RN.StatusBars.Refresh then RN.StatusBars.Refresh(sv) end
                end,
                default = defaults[need],
            })
        end
        table.insert(barControls, {
            type = "button", name = "Reset bar positions and sizes",
            tooltip = "Puts every bar back to its default place and size - handy if one ended up off-screen.",
            func = function()
                RN.StatusBars.ResetLayout(sv)
                if Settings.panelControl and CALLBACK_MANAGER then
                    pcall(function() CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", Settings.panelControl) end)
                end
            end,
        })
        local at
        for i, c in ipairs(optionsTable) do
            if c.type == "header" and c.name == "Needs — decay & restoration" then at = i; break end
        end
        for offset, c in ipairs(barControls) do
            table.insert(optionsTable, (at or (#optionsTable + 1)) + offset - 1, c)
        end
    end

    table.insert(optionsTable, { type = "header", name = "Healer's Guide" })
    table.insert(optionsTable, {
        type = "submenu",
        name = "Open the Healer's Guide",
        controls = healersGuideControls,
    })

    table.insert(optionsTable, { type = "header", name = "Fatigue emotes" })
    table.insert(optionsTable, {
        type = "checkbox",
        name = "Play fatigue emotes",
        tooltip = "Plays a yawn emote now and then while fatigue is at about 20% or lower, and an out-of-breath emote once when fatigue reaches 10%. These are the only emotes the addon plays. Never while in combat, mounted, in a menu, sitting or sleeping.",
        getFunc = function() return sv.settings.enableEmotes end,
        setFunc = function(value) sv.settings.enableEmotes = value end,
        default = true,
    })

    table.insert(optionsTable, { type = "header", name = "Fatigue recovery" })
    table.insert(optionsTable, {
        type = "description",
        text = "Three ways to recover fatigue: standing still out of combat for a while, sitting for a shorter while, or sleeping/meditating (a /sleep, /sleep2, /faint, /pray, or /kneelpray pose) for a full restore. All three require not moving and being out of combat.",
    })
    table.insert(optionsTable, {
        type = "slider", name = "Minutes standing still before passive regen begins", min = 1, max = 10, step = 1,
        getFunc = function() return sv.settings.restStationaryThresholdSeconds / 60 end,
        setFunc = function(value) sv.settings.restStationaryThresholdSeconds = value * 60 end,
        default = 3,
    })
    table.insert(optionsTable, {
        type = "slider", name = "Seconds seated before regen begins", min = 10, max = 180, step = 10,
        getFunc = function() return sv.settings.restSeatedThresholdSeconds end,
        setFunc = function(value) sv.settings.restSeatedThresholdSeconds = value end,
        default = 60,
    })
    table.insert(optionsTable, {
        type = "slider", name = "Seconds sleeping/meditating before recovery starts", min = 10, max = 180, step = 10,
        tooltip = "How long you must hold a /sleep, /faint, /pray (etc.) pose or lie in a bed before fatigue starts recovering.",
        getFunc = function() return sv.settings.restSleepThresholdSeconds end,
        setFunc = function(value) sv.settings.restSleepThresholdSeconds = value end,
        default = 60,
    })
    table.insert(optionsTable, {
        type = "slider", name = "Sleeping/meditating: seconds for a full recovery (0 = instant)", min = 0, max = 120, step = 5,
        tooltip = "Speed of fatigue recovery while sleeping or meditating (/sleep, /sleep2, /faint, /pray, /kneelpray, or a bed). 0 = the original behaviour: fatigue jumps to 100% once the delay above has passed. Any other value = gradual: fatigue climbs from 0% to 100% over that many seconds (you wake when full, or when you move). Never more than 2 minutes.",
        getFunc = function() return sv.settings.restSleepSeconds or 0 end,
        setFunc = function(value) sv.settings.restSleepSeconds = value end,
        default = 0,
    })
    table.insert(optionsTable, {
        type = "slider", name = "Sitting with /sit emotes: seconds for a full recovery", min = 10, max = 120, step = 5,
        tooltip = "Speed of fatigue recovery while seated via a /sit-family emote (/sit, /sit2 ... /sitchair). Fatigue climbs from 0% to 100% over this many seconds once the seated delay above has passed. Lower = faster. Never more than 2 minutes.",
        getFunc = function() return sv.settings.restSeatedEmoteSeconds or 60 end,
        setFunc = function(value) sv.settings.restSeatedEmoteSeconds = value end,
        default = 60,
    })
    table.insert(optionsTable, {
        type = "slider", name = "Sitting in a chair in the world: seconds for a full recovery", min = 10, max = 120, step = 5,
        tooltip = "Speed of fatigue recovery while sitting on a real in-world chair, bench, stool etc. (using the interact key). Fatigue climbs from 0% to 100% over this many seconds once the seated delay above has passed. Lower = faster. Never more than 2 minutes.",
        getFunc = function() return sv.settings.restSeatedWorldSeconds or 60 end,
        setFunc = function(value) sv.settings.restSeatedWorldSeconds = value end,
        default = 60,
    })

    table.insert(optionsTable, { type = "header", name = "Testing" })
    table.insert(optionsTable, {
        type = "button",
        name = "Set hunger, thirst and fatigue to 10%",
        tooltip = "For testing: instantly drops hunger, thirst and fatigue to 10% so you can try out food/drink restore amounts, quality scaling and fatigue recovery speeds. Works on demand, as many times as you like.",
        func = function()
            sv.needs.hunger  = 10
            sv.needs.thirst  = 10
            sv.needs.fatigue = 10
            if sv.digestion then sv.digestion.hunger = 0; sv.digestion.thirst = 0 end  -- clear food still being digested
            if RN.Feedback and RN.Feedback.CheckBandTransition then
                RN.Feedback.CheckBandTransition(sv, "hunger",  sv.needs.hunger)
                RN.Feedback.CheckBandTransition(sv, "thirst",  sv.needs.thirst)
                RN.Feedback.CheckBandTransition(sv, "fatigue", sv.needs.fatigue)
            end
            if RN.StatusBar and RN.StatusBar.Refresh then RN.StatusBar.Refresh(sv) end
            if RN.StatusBars and RN.StatusBars.Refresh then RN.StatusBars.Refresh(sv) end
            if RN.StatusRings and RN.StatusRings.Refresh then RN.StatusRings.Refresh(sv) end
            if RN.StatusIconsTransparency and RN.StatusIconsTransparency.Refresh then RN.StatusIconsTransparency.Refresh(sv) end
            CHAT_SYSTEM:AddMessage("|c88CCFF[Survival Mode]|r Hunger, thirst and fatigue set to 10% for testing.")
        end,
    })

    table.insert(optionsTable, { type = "header", name = "Debugging" })
    table.insert(optionsTable, {
        type = "description",
        text = "Debug and testing tools are available via the /survival debug command. Type /survival debug in chat for usage.",
    })

    -- Compact layout (0.32.1): fold each section into its own collapsible
    -- submenu so the panel opens as a short list of headings instead of one
    -- very long scroll. The title/enable toggle, presets, Healer's Guide,
    -- Testing and Debugging stay on the top level; a section that already
    -- contains a submenu is left flat so submenus never nest.
    local function GroupIntoSubmenus(options)
        local STAY_OPEN = {
            ["Survival Mode"] = true, ["Difficulty presets"] = true,
            ["Healer's Guide"] = true, ["Testing"] = true, ["Debugging"] = true,
        }
        local out, group, groupName = {}, nil, nil
        local function flush()
            if not group then return end
            local hasSubmenu = false
            for _, c in ipairs(group) do if c.type == "submenu" then hasSubmenu = true end end
            if hasSubmenu or #group == 0 then
                out[#out + 1] = { type = "header", name = groupName }
                for _, c in ipairs(group) do out[#out + 1] = c end
            else
                out[#out + 1] = { type = "submenu", name = groupName, controls = group }
            end
            group = nil
        end
        for _, c in ipairs(options) do
            if c.type == "header" then
                flush()
                if STAY_OPEN[c.name] then
                    out[#out + 1] = c
                else
                    groupName, group = c.name, {}
                end
            elseif group then
                group[#group + 1] = c
            else
                out[#out + 1] = c
            end
        end
        flush()
        return out
    end

    LAM:RegisterOptionControls(Settings.panelId, GroupIntoSubmenus(optionsTable))
end
