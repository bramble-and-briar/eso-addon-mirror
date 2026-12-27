CombatCueOptions = {}

function CombatCueOptions.Init(saved, changed, getAbility)
    local lam = LibAddonMenu2
    if not lam then return end
    local slot = "1"
    local function weightSlider(name, key)
        return { type = "slider", name = name, min = 0, max = 300, step = 5,
            getFunc = function() return saved.customWeights[key] or CombatCueRules.customDefaults[key] end,
            setFunc = function(value) saved.customWeights[key] = value; changed() end }
    end
    local function id()
        return getAbility(tonumber(slot))
    end
    local function checkbox(name, key, tooltip)
        return { type = "checkbox", name = name, tooltip = tooltip,
            getFunc = function() return saved[key] end,
            setFunc = function(value) saved[key] = value; changed() end }
    end
    local function choice(name, choices, get, set, tooltip)
        return { type = "dropdown", name = name, choices = choices, tooltip = tooltip,
            getFunc = get, setFunc = function(value) set(value); changed() end }
    end
    local function slider(name, key, minimum, maximum, step, fallback, tooltip)
        return { type = "slider", name = name, min = minimum, max = maximum, step = step,
            tooltip = tooltip, getFunc = function()
                local abilityId = id()
                return abilityId and saved[key][abilityId] or fallback
            end,
            setFunc = function(value)
                local abilityId = id()
                if abilityId then saved[key][abilityId] = value; changed() end
            end,
            disabled = function() return not id() end }
    end
    local panel = {
        type = "panel", name = "Combat Cue", author = "Nergly", version = "3.1.0",
        registerForRefresh = true,
    }
    local controls = {
        { type = "description", text = "Combat Cue suggests abilities. Press the ability or weapon-swap key yourself." },
        checkbox("Enable advisor", "enabled"),
        choice("Combat profile", { "solo", "dps", "dungeon", "trial", "tank", "healer", "pvp", "custom" },
            function() return saved.profile end, function(value) saved.profile = value end),
        choice("Highlight style", { "gold", "pulse", "minimal", "arrow", "float" },
            function() return saved.style end, function(value) saved.style = value end,
            "Float uses the indicator without a bar outline."),
        choice("Highlight color", { "gold", "green", "cyan", "red" },
            function() return saved.color end, function(value) saved.color = value end),
        { type = "slider", name = "Opacity (%)", min = 20, max = 100, step = 5,
            getFunc = function() return saved.opacity end,
            setFunc = function(value) saved.opacity = value; changed() end },
        { type = "slider", name = "Indicator icon size", min = 24, max = 64, step = 1,
            getFunc = function() return saved.indicatorSize end,
            setFunc = function(value) saved.indicatorSize = value; changed() end },
        { type = "slider", name = "Incoming area damage share (%)", min = 0, max = 100, step = 5,
            tooltip = "Estimated area share for Major Evasion. Zero leaves area mitigation uncredited.",
            getFunc = function() return saved.areaDamagePercent or 0 end,
            setFunc = function(value) saved.areaDamagePercent = value; changed() end },
        { type = "slider", name = "Incoming projectile damage share (%)", min = 0, max = 100, step = 5,
            tooltip = "Estimated projectile share for wing mitigation. Zero leaves this benefit unscored.",
            getFunc = function() return saved.projectileDamagePercent or 0 end,
            setFunc = function(value) saved.projectileDamagePercent = value; changed() end },
        { type = "slider", name = "Planned Pummeling bashes per minute", min = 0, max = 60, step = 5,
            tooltip = "Estimate manual bashes during Pummeling Goliath. Zero leaves bash damage unscored.",
            getFunc = function() return saved.bashPerMinute or 0 end,
            setFunc = function(value) saved.bashPerMinute = value; changed() end },
        { type = "slider", name = "Stamina cost per planned bash", min = 0, max = 10000, step = 50,
            tooltip = "Enter your actual bash cost. Zero disables the bash estimate.",
            getFunc = function() return saved.bashCost or 0 end,
            setFunc = function(value) saved.bashCost = value; changed() end },
        checkbox("Assume Zaan stays within 8 meters", "zaanTether",
            "Credit Zaan's tether when you expect to remain within 8 meters. Distance and secondary targets are not reliably observable."),
        checkbox("Assume target is in Crescent Sweep's path", "sweepInPath",
            "Credit the frontal bonus to the selected target for the initial hit and subsequent ticks."),
        checkbox("Assume Soul Tether stays within 10 meters", "soulTether",
            "Credit the tether's recurring damage and healing while targets remain in range."),
        checkbox("Assume you stay inside Circle of Protection", "circleInside",
            "Forecast the rune's protection, stamina recovery and Ring of Preservation healing while you remain inside."),
        checkbox("Assume Werewolf Pounce is in melee range", "pounceMelee",
            "Use Carnage within 7 meters. When disabled, forecast the ranged Pounce hit."),
        checkbox("Assume target stays in Tangling Webs", "assumeWebsTarget",
            "Forecast the delayed explosion if the selected target remains in the webs. Ally synergies are unscored."),
        checkbox("Assume you and allies follow Energy Orb", "assumeHealingOrbPath",
            "Forecast healing while recipients remain near the moving orb. Ally synergy is unscored."),
        checkbox("Assume target remains in Blood Altar", "assumeBloodAltar",
            "Forecast Minor Lifesteal while the selected target stays inside the fountain. Ally synergies remain unscored."),
        checkbox("Assume you are flanking the target", "assumeFlanking",
            "Forecast Master Assassin's critical chance and Camouflaged Hunter's Minor Berserk. Facing is unverified."),
        checkbox("Assume weapon attacks hit in melee range", "assumeWeaponMelee",
            "Allow Noble Duelist's Silks to activate from weapon attacks. Target distance is unverified."),
        checkbox("Assume Focus arrows hit in melee range", "focusMelee",
            "Credit the conditional healing from Grim Focus and its morphs when the target is within melee range."),
        checkbox("Assume directional set procs connect", "directionalSets",
            "Credit one hit on the selected target from Velidreth or Defiler when facing it in range. Position and stun are unverified."),
        checkbox("Assume Warden guardian is summoned", "assumeGuardian",
            "Evaluate the guardian ultimate as a 75 Ultimate maul while the bear is alive. Disable when the bear is absent."),
        checkbox("Assume Twilight Tormentor is summoned", "assumeTormentor",
            "Evaluate the special's bonus on observed tormentor attacks against targets above half health. Disable when the pet is absent."),
        checkbox("Assume familiar stays near target", "assumeFamiliar",
            "Evaluate the familiar's special pulses when it is alive and near your target. Disable when it is absent or out of range."),
        checkbox("Assume healing pet is summoned", "assumePetHealing",
            "Allow healing special activations for a living Winged Twilight, Twilight Matriarch or Clannfear. Disable when the pet is absent."),
        checkbox("Assume Healing Thicket's full linger", "forestLinger",
            "Credit four additional seconds of healing after leaving the forest at the end of its duration."),
        checkbox("Assume target remains in Corrupting Pollen", "seedEnemyInside",
            "Credit the selected enemy's field debuffs while it remains inside the area."),
        checkbox("Assume you stand inside Rune Focus", "runeFocusInside",
            "Credit the additional healing from Rune Focus and its morphs while you remain inside the rune."),
        { type = "slider", name = "Assumed Aurora Javelin distance (m)", min = 0, max = 20, step = 1,
            tooltip = "The damage bonus increases with distance. Zero uses the unbonused hit.",
            getFunc = function() return saved.javelinDistance or 0 end,
            setFunc = function(value) saved.javelinDistance = value; changed() end },
        { type = "slider", name = "Blockable damage share (%)", min = 0, max = 100, step = 5,
            tooltip = "Estimated share of incoming damage you can block during a declared block plan.",
            getFunc = function() return saved.blockSharePercent or 0 end,
            setFunc = function(value) saved.blockSharePercent = value; changed() end },
        checkbox("Include modeled passive block bonuses", "includePassiveBlock",
            "Apply purchased class passive block bonuses to the declared base. Disable if your base already includes them."),
        { type = "slider", name = "Base block mitigation (%)", min = 0, max = 90, step = 5,
            tooltip = "Assumed mitigation before modeled passive and temporary block bonuses.",
            getFunc = function() return saved.blockBasePercent or 50 end,
            setFunc = function(value) saved.blockBasePercent = value; changed() end },
        { type = "editbox", name = "Assumed target resistance",
            tooltip = "Shared fallback before buffs and debuffs. Zero uses sensitivity scenarios for unknown armor.",
            getFunc = function() return tostring(saved.resistance or 0) end,
            setFunc = function(value)
                local amount = tonumber(value)
                if amount and amount >= 0 and amount <= 100000 and amount % 1 == 0 then
                    saved.resistance = amount; changed()
                end
            end },
        { type = "editbox", name = "Assumed target physical resistance",
            tooltip = "-1 uses the shared assumption. Zero explicitly assumes no physical resistance.",
            getFunc = function() return tostring(saved.targetPhysicalArmor or -1) end,
            setFunc = function(value)
                local amount = tonumber(value)
                if amount and amount >= -1 and amount <= 100000 and amount % 1 == 0 then
                    saved.targetPhysicalArmor = amount; changed()
                end
            end },
        { type = "editbox", name = "Assumed target spell resistance",
            tooltip = "-1 uses the shared assumption. Zero explicitly assumes no spell resistance.",
            getFunc = function() return tostring(saved.targetSpellArmor or -1) end,
            setFunc = function(value)
                local amount = tonumber(value)
                if amount and amount >= -1 and amount <= 100000 and amount % 1 == 0 then
                    saved.targetSpellArmor = amount; changed()
                end
            end },
        { type = "editbox", name = "Assumed target critical resistance",
            tooltip = "-1 uses 0 for NPCs and 1320 for players. Enter a known estimate to override.",
            getFunc = function() return tostring(saved.targetCritResistance or -1) end,
            setFunc = function(value)
                local amount = tonumber(value)
                if amount and amount >= -1 and amount <= 100000 and amount % 1 == 0 then
                    saved.targetCritResistance = amount; changed()
                end
            end },
        { type = "editbox", name = "Assumed enemy scaling power",
            tooltip = "Combined enemy damage scaling power for estimating Cowardice. Only damage attributed to the selected target is affected.",
            getFunc = function() return tostring(saved.enemyScalingPower or 10000) end,
            setFunc = function(value)
                local amount = tonumber(value)
                if amount and amount >= 1000 and amount <= 100000 and amount % 1 == 0 then
                    saved.enemyScalingPower = amount; changed()
                end
            end },
        checkbox("Show explanation", "text"),
        checkbox("Show forecast panel", "advanced", "Displays a read-only forecast during combat. Use /combatcue unlock to move it."),
        checkbox("Suggest weapon swaps", "swap"),
        checkbox("Recommend ultimates", "ultimate"),
        { type = "header", name = "Prediction" },
        checkbox("Use predictive advisor", "predictive", "Compare short sequences when enough abilities have models. Other cases use the existing rules."),
        { type = "slider", name = "Prediction horizon (seconds)", min = 3, max = 8, step = 1,
            getFunc = function() return saved.horizon end,
            setFunc = function(value) saved.horizon = value; changed() end },
        { type = "slider", name = "Resource reserve (%)", min = 0, max = 50, step = 5,
            getFunc = function() return saved.reserve end,
            setFunc = function(value) saved.reserve = value; changed() end },
        { type = "slider", name = "Estimated swap time (seconds)", min = 0.3, max = 2, step = 0.1,
            getFunc = function() return saved.swapTime end,
            setFunc = function(value) saved.swapTime = value; changed() end },
        { type = "slider", name = "Input delay per ability (seconds)", min = 0, max = 0.5, step = 0.05,
            getFunc = function() return saved.inputDelay end,
            setFunc = function(value) saved.inputDelay = value; saved.weaveProfile = "custom"; changed() end },
        checkbox("Assume fear trap triggers", "fearTrap",
            "Estimate Manifestation of Terror after its arm time when the target is expected to trigger it."),
        checkbox("Suggest observed heavy attacks", "heavyForecast",
            "Opt in to manual heavy cues after three matching hits. Resource returns are excluded."),
        { type = "slider", name = "Estimated heavy attack time (seconds)", min = 1, max = 3, step = 0.1,
            getFunc = function() return saved.heavySeconds or 1.8 end,
            setFunc = function(value) saved.heavySeconds = value; changed() end },
        checkbox("Estimate light-attack weaving", "weave",
            "Uses matching light-attack events after three samples for the current target and bar."),
        choice("Weaving profile", { "auto", "conservative", "standard", "advanced", "custom" },
            function() return saved.weaveProfile or "auto" end,
            function(value) saved.weaveProfile = value end,
            "Auto estimates execution from recent manual actions. Presets use fixed assumptions."),
        { type = "slider", name = "Successful weaves (%)", min = 0, max = 100, step = 5,
            getFunc = function() return saved.weavePercent end,
            setFunc = function(value) saved.weavePercent = value; saved.weaveProfile = "custom"; changed() end },
        { type = "slider", name = "Recommendation stability (%)", min = 0, max = 5, step = 0.5,
            getFunc = function() return saved.stabilityPercent end,
            setFunc = function(value) saved.stabilityPercent = value; changed() end },
        { type = "slider", name = "Proc confidence (%)", min = 50, max = 95, step = 5,
            getFunc = function() return (saved.procConfidence or 0.8) * 100 end,
            setFunc = function(value) saved.procConfidence = value / 100; changed() end },
        { type = "slider", name = "Ground and delayed-hit uptime (%)", min = 0, max = 100, step = 5,
            tooltip = "Assumed landing rate for recognized ground effects and delayed attacks. Set 100 for full uptime.",
            getFunc = function() return saved.landingPercent or 90 end,
            setFunc = function(value) saved.landingPercent = value; changed() end },
        { type = "slider", name = "Rallying Cry affected group members", min = 0, max = 11, step = 1,
            tooltip = "Other group members within 12 meters. Used to estimate your Rallying Cry bonus.",
            getFunc = function() return saved.rallyingMembers or 0 end,
            setFunc = function(value) saved.rallyingMembers = value; changed() end },
        { type = "slider", name = "Assumed Azureblight wearers", min = 1, max = 12, step = 1,
            tooltip = "Includes you. Other group members wearing Azureblight increase the required stacks.",
            getFunc = function() return saved.azureWearers or 1 end,
            setFunc = function(value) saved.azureWearers = value; changed() end },
        { type = "slider", name = "Assumed Azureblight monsters hit", min = 1, max = 5, step = 1,
            tooltip = "Includes the target. Estimates the explosion's extra monster damage.",
            getFunc = function() return saved.azureMonsters or 1 end,
            setFunc = function(value) saved.azureMonsters = value; changed() end },
        { type = "slider", name = "Critical Rush distance bonus (%)", min = 0, max = 100, step = 5,
            tooltip = "Assumed share of the maximum distance-based damage bonus.",
            getFunc = function() return saved.chargeDistance or 0 end,
            setFunc = function(value) saved.chargeDistance = value; changed() end },
        { type = "slider", name = "Assumed Grasp patch", min = 0, max = 3, step = 1,
            tooltip = "Select the frontal patch that hits the target. Zero disables this estimate.",
            getFunc = function() return saved.graspPatch or 0 end,
            setFunc = function(value) saved.graspPatch = value; changed() end },
        checkbox("Assume smart wards target you", "assumeWardSelf",
            "In a group, forecast Steadfast and Healing Ward on yourself when you expect to be the lowest-health target. Solo wards always target you."),
        checkbox("Assume Reverberating Bash stuns fully", "assumeReverberatingStun",
            "Forecast the second hit when the target remains stunned for the full duration."),
        checkbox("Assume Rune Cage stuns fully", "assumeRuneCageStun",
            "Forecast Rune Cage damage only when the selected target can remain stunned for the full three seconds."),
        checkbox("Assume Fire Rune triggers", "assumeFireRuneTrigger",
            "Forecast the selected target triggering the rune immediately after its two-second arming time."),
        checkbox("Assume Frozen Gate triggers", "assumeFrozenTrigger",
            "Forecast a selected target triggering the portal immediately after its 1.5-second arming time."),
        checkbox("Assume Encase hits the target", "assumeEncaseInFront",
            "Forecast Major Maim and Shattering Spines when the target is in the frontal area."),
        checkbox("Assume Daedric mines trigger", "assumeMineTriggers",
            "Forecast successive mine hits on the selected target after arming. Placement and target movement are assumed."),
        checkbox("Assume Daedric wards protect you", "assumeRefugeTriggers",
            "Forecast successive self shields after arming. Ally ward triggers are unscored."),
        checkbox("Assume chain target cannot be pulled", "assumeUnpullable",
            "Forecast the Magicka refund for Chains of Dominance when the target cannot be pulled."),
        checkbox("Assume you stand in Remote Totem", "totemSelfInside",
            "Credit Minor Protection while you remain inside the remotely placed totem."),
        checkbox("Assume target stays in the totem", "totemTargetInside",
            "Credit Major Cowardice while the selected target remains inside the totem."),
        checkbox("Assume Vibrant Shroud hits the target", "shroudInPath",
            "Include Major Maim when the target is in front of you and will be hit."),
        checkbox("Assume Streak crosses the target", "streakInPath",
            "Forecast Streak damage only when the target is in the path you intend to take."),
        checkbox("Assume Dive is beyond 7 meters", "assumeDiveRange",
            "Forecast Dive's Off Balance only when this manual range assumption is enabled."),
        checkbox("Calibrate from combat events", "calibrate",
            "Session-only estimates from matching target names and hit types. Use /combatcue explain to inspect predictions."),
        checkbox("Record validation hits", "validate",
            "Compare matched hits with raw model estimates. Use /combatcue validate report to view results."),
        { type = "header", name = "Custom profile weights" },
        weightSlider("Damage weight (%)", "damage"),
        weightSlider("Healing weight (%)", "healing"),
        weightSlider("Survival weight (%)", "survival"),
        weightSlider("Utility weight (%)", "utility"),
        weightSlider("Resource reserve penalty (%)", "resource"),
        weightSlider("Taunt coverage weight (%)", "taunt"),
        weightSlider("Model uncertainty penalty (%)", "risk"),
        { type = "button", name = "Unlock indicator", tooltip = "Close settings, then drag the indicator. Use /combatcue lock when finished.",
            func = function() saved.unlocked = true; changed(); d("Use /combatcue lock when finished moving the indicator.") end },
        { type = "header", name = "Current bar ability rules" },
        { type = "description", text = "Select a slot on your active bar. Swap bars in game to configure the other bar. Rules are saved by ability ID." },
        choice("Ability slot", { "1", "2", "3", "4", "5", "6" },
            function() return slot end, function(value) slot = value end),
        choice("Rule", { "auto", "spammable", "dot", "debuff", "execute", "heal", "groupheal",
            "shield", "buff", "offensive", "defensive", "taunt", "resource", "ultimate", "ignore" },
            function() local abilityId = id(); return abilityId and saved.overrides[abilityId] or "auto" end,
            function(value)
                local abilityId = id()
                if abilityId then saved.overrides[abilityId] = value ~= "auto" and value or nil end
            end, "Auto uses ability descriptions and role hints where available."),
        choice("Target mode", { "any", "single", "area" },
            function() local abilityId = id(); return abilityId and saved.targetModes[abilityId] or "any" end,
            function(value)
                local abilityId = id()
                if abilityId then saved.targetModes[abilityId] = value ~= "any" and value or nil end
            end, "Uses distinct enemies recently damaged by you. Area requires at least two."),
        choice("Combat window", { "any", "offbalance", "low", "either" },
            function() local abilityId = id(); return abilityId and saved.windows[abilityId] or "any" end,
            function(value)
                local abilityId = id()
                if abilityId then saved.windows[abilityId] = value ~= "any" and value or nil end
            end, "Restrict a skill to an observable off-balance target or a low-health target."),
        slider("Low target health window (%)", "windowThresholds", 1, 100, 1, 30,
            "Used when the combat window is low or either."),
        slider("Priority adjustment", "priorities", -50, 50, 1, 0, "Higher values make this ability more likely to be suggested."),
        slider("Health or resource threshold (%)", "thresholds", 1, 100, 1, 25,
            "Changing this overrides the profile threshold for this ability."),
        slider("Estimated duration (seconds)", "durations", 1, 60, 1, 10,
            "Used when the effect cannot be observed directly."),
        slider("Refresh window (seconds)", "refresh", 0, 10, 0.5, 1.2,
            "Suggest refreshing when the estimated or observed effect is within this window."),
        slider("Only below own health (%)", "healthGates", 0, 100, 1, 0,
            "Set to zero to remove the health restriction."),
        { type = "editbox", name = "Tracked effect ID", tooltip = "Enter a visible effect ID when it differs from the ability ID. Zero clears it.",
            getFunc = function()
                local abilityId = id()
                return tostring(abilityId and saved.effectIds[abilityId] or 0)
            end,
            setFunc = function(value)
                local abilityId, effectId = id(), tonumber(value)
                if abilityId and effectId and effectId >= 0 and effectId % 1 == 0 then
                    saved.effectIds[abilityId] = effectId > 0 and effectId or nil
                    changed()
                end
            end, disabled = function() return not id() end },
        { type = "button", name = "Clear selected ability settings", func = function()
            local abilityId, abilitySlot, category = id()
            if abilityId then
                for _, key in ipairs({ "overrides", "priorities", "durations", "refresh", "thresholds", "effectIds",
                    "healthGates", "targetModes", "windows", "windowThresholds" }) do
                    saved[key][abilityId] = nil
                end
                if saved.models then
                    saved.models[abilityId] = nil
                    local identity = CombatCueLive and CombatCueLive.Identity(abilitySlot, category, abilityId)
                    if identity then saved.models[identity] = nil end
                end
                changed()
            end
        end },
    }
    lam:RegisterAddonPanel("CombatCueOptionsPanel", panel)
    lam:RegisterOptionControls("CombatCueOptionsPanel", controls)
end
