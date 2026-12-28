-- Settings menu (works with a controller). Changing anything shows a 10 second preview.
local CW = CombatWatch

function CW.CreateSettings()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return end
    local panel = LHAS:AddAddon("Combat Watch " .. CW.version, { allowDefaults = true, allowRefresh = true })
    if not panel then return end

    local function set(key)
        return function(value)
            CW.sv[key] = value
            CW.ApplyLayout()
            CW.Preview()
        end
    end
    local function get(key) return function() return CW.sv[key] end end

    local function section(label) panel:AddSetting({ type = LHAS.ST_SECTION, label = label }) end

    local function checkbox(key, label, tooltip)
        panel:AddSetting({ type = LHAS.ST_CHECKBOX, label = label, tooltip = tooltip,
            default = CW.defaults[key], getFunction = get(key), setFunction = set(key) })
    end

    local function slider(key, label, tooltip, min, max, step, unit)
        panel:AddSetting({ type = LHAS.ST_SLIDER, label = label, tooltip = tooltip,
            min = min, max = max, step = step, format = "%d", unit = unit,
            default = CW.defaults[key], getFunction = get(key), setFunction = set(key) })
    end

    panel:AddSetting({ type = LHAS.ST_BUTTON, label = "Show preview", buttonText = "Preview",
        tooltip = "Shows everything for 10 seconds.", clickHandler = CW.Preview })

    section("Timers on the enemy")
    checkbox("stun", "Stunned", "Red frame. Includes fear, knockback and charm.")
    checkbox("snare", "Snared", "Blue frame.")
    checkbox("immune", "CC immune", "Gold frame. Gets an X when the immunity ends.")
    checkbox("playersOnly", "Players only", "Ignores monsters.")

    section("Enemy name")
    checkbox("showName", "Show name", "Shows the enemy's name above the timers.")
    checkbox("useUsername", "Use @username", "On: the player's @username. Off: their character name.")

    section("Enemy sets")
    checkbox("showSets", "Show sets seen", "Lists sets that enemy players have used on you. No sound. A ? means it is a guess from a buff on them.")

    local halfW, halfH = math.floor(GuiRoot:GetWidth() / 2), math.floor(GuiRoot:GetHeight() / 2)
    section("Move the timers")
    slider("timerX", "Timers: left / right", "0 is the middle of the screen.", -halfW, halfW, 10, "")
    slider("timerY", "Timers: up / down", "0 is the middle. Negative numbers go up.", -halfH, halfH, 10, "")
    section("Move the X icons")
    slider("dropX", "X icons: left / right", "0 is the middle of the screen.", -halfW, halfW, 10, "")
    slider("dropY", "X icons: up / down", "0 is the middle. Negative numbers go up.", -halfH, halfH, 10, "")

    section("Size and sound")
    slider("size", "Icon size", "36 is normal.", 24, 72, 2, "")
    slider("showFor", "Keep the X for", "How long a dropped icon stays.", 1, 6, 1, "s")
    checkbox("sound", "Sound cue", "One short tick when something gets an X.")

    local function effect(key, label)
        panel:AddSetting({ type = LHAS.ST_CHECKBOX, label = label or key,
            tooltip = "Show an X when this drops off the enemy. Covers Major and Minor.",
            default = CW.defaults.show[key],
            getFunction = function() return CW.sv.show[key] end,
            setFunction = function(value) CW.sv.show[key] = value end })
    end
    section("Enemy buffs that drop")
    checkbox("dropBuffs", "Show enemy buffs", "Turns this whole list on or off.")
    for _, key in ipairs(CW.BUFFS) do effect(key) end
    section("Enemy debuffs that drop")
    checkbox("dropDebuffs", "Show enemy debuffs", "Turns this whole list on or off.")
    for _, key in ipairs(CW.DEBUFFS) do effect(key) end
    effect("Other", "Any other Major / Minor")
end
