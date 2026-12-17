local HBG = HuntsmanBashGuard

local function Checkbox(key, name, tooltip, onChange)
    return {
        type = "checkbox",
        name = name,
        tooltip = tooltip,
        default = HBG.defaults[key],
        getFunc = function() return HBG.sv[key] end,
        setFunc = function(value)
            HBG.sv[key] = value
            if onChange then onChange() end
        end,
    }
end

-- LibAddonMenu is optional; without it the addon runs on its defaults and /bashguard.
function HBG.CreateSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end

    LAM:RegisterAddonPanel("HuntsmanBashGuardPanel", {
        type = "panel",
        name = "Huntsman Bash Guard",
        version = HBG.version,
        slashCommand = "/bashguardsettings",
        registerForDefaults = true,
        registerForRefresh = true,
    })

    LAM:RegisterOptionControls("HuntsmanBashGuardPanel", {
        {
            type = "description",
            text = "Only active while Huntsman's Warmask is worn. You can bash freely during the mark cooldown. The guard resumes half a second early to allow for lag. "
                .. "Blocked bashes cannot interrupt either, so bind "
                .. "\"Hold: allow any bash\" under Controls > Keybindings, or aim at an enemy you need to "
                .. "interrupt and type /bashguard allow.",
        },
        Checkbox("enabled", "Enabled",
            "Bind Toggle Huntsman Bash Guard under Controls > Keybindings > Huntsman Bash Guard to switch the guard on or off during a fight.",
            HBG.Refresh),
        Checkbox("onlyInstances", "Only in trials, dungeons and arenas",
            "On: bash works normally everywhere else, such as overland, delves and houses (including target dummies). Infinite Archive counts as an instance.",
            HBG.Refresh),

        { type = "header", name = "What to block" },
        Checkbox("bossBarOnly", "Boss fights: boss bar enemies only",
            "While a boss bar is on screen, the health slider is ignored and only enemies with a boss bar can be bashed. Works on every difficulty. Turn off to use the slider in boss fights too."),
        {
            type = "slider",
            name = "Enemy health (millions)",
            tooltip = "Enemies with at least this much max health can be bashed even without a boss bar. 0 = only enemies with a boss bar.",
            min = 0,
            max = 50,
            step = 1,
            default = HBG.defaults.bossHealthM,
            getFunc = function() return HBG.sv.bossHealthM end,
            setFunc = function(value) HBG.sv.bossHealthM = value end,
        },
        {
            type = "description",
            text = "It is recommended to look up the exact health of adds on a per fight and difficulty basis, to understand "
                .. "what you will and won't be able to bash.",
        },
        Checkbox("blockLowHealth", "Avoid low-health marks (minis)",
            "When the mark is ready, block bashes below the cutoff, including on allowed enemies. Turning this on also enables Exempt largest boss. You can switch that exemption off separately. Hold the bypass key for an urgent interrupt.",
            function()
                if HBG.sv.blockLowHealth then HBG.sv.spareLargestBoss = true end
            end),
        {
            type = "slider",
            name = "Remaining health cutoff (%)",
            tooltip = "At 10%, a target with exactly 10% health still qualifies. Below 10%, save the next mark for another target.",
            min = 1, max = 100, step = 1,
            default = HBG.defaults.healthCutoff,
            disabled = function() return not HBG.sv.blockLowHealth end,
            getFunc = function() return HBG.sv.healthCutoff end,
            setFunc = function(value) HBG.sv.healthCutoff = value end,
        },
        {
            type = "checkbox",
            name = "Exempt largest boss",
            tooltip = "Ignore the cutoff for living bosses with the highest maximum health among active boss bars. Ties qualify. A lone mini with a boss bar also qualifies.",
            default = HBG.defaults.spareLargestBoss,
            disabled = function() return not HBG.sv.blockLowHealth end,
            getFunc = function() return HBG.sv.spareLargestBoss end,
            setFunc = function(value) HBG.sv.spareLargestBoss = value end,
        },
        Checkbox("onlyBossFights", "Only guard during boss fights",
            "On: bash works normally on trash while no boss is present."),
        Checkbox("mainBossOnly", "Only allow the biggest boss",
            "With several bosses up, only the one with the most health can be bashed. Bosses with about the same health all count."),
        Checkbox("blockNoTarget", "Block when no enemy is targeted",
            "Block untargeted bashes in combat. At 100 Goliath sensitivity this also applies before combat."),
        Checkbox("guardGoliath", "Extra care in Goliath form",
            "Use recent targets and Goliath hits to estimate whether an add might get the mark. No prior attack or Stampede is required.",
            HBG.ResetGoliath),
        {
            type = "slider",
            name = "Goliath bash sensitivity",
            tooltip = "Lower values let more bashes through but risk marking an add. 0 disables extra checks. 50 matches version 1.3. At 90 and above, recent mixed direct hits help guard the opener. At 100 even a brief glimpse of an add triggers the full sidestep or turn check.",
            min = 0, max = 100, step = 5,
            default = HBG.defaults.goliathSensitivity,
            disabled = function() return not HBG.sv.guardGoliath end,
            getFunc = function() return HBG.sv.goliathSensitivity end,
            setFunc = HBG.SetSensitivity,
        },
        { type = "description", text = HBG.SensitivityText },
        Checkbox("guardAttackKey", "Also guard attack while blocking",
            "Pressing attack while holding block is a bash too. Normal light and heavy attacks are never touched."),

        { type = "header", name = "Warning" },
        Checkbox("showWarning", "Show on-screen warning"),
        Checkbox("playSound", "Play sound"),
        Checkbox("chatLog", "Also write blocked bashes to chat"),
        Checkbox("reportMarks", "Report marks on the wrong enemy",
            "Writes to chat when the mark lands on something that is not the boss. A fully-charged heavy attack also places the mark, and that cannot be blocked."),
        {
            type = "checkbox",
            name = "Unlock warning position",
            getFunc = HBG.IsUnlocked,
            setFunc = HBG.SetUnlocked,
            default = false,
        },
    })
end
