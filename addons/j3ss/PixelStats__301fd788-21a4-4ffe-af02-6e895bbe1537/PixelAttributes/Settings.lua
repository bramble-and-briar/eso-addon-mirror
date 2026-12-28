local PA = PixelAttributes

function PA.CreateSettings()
    local L = LibHarvensAddonSettings
    if not L then return end
    local panel = L:AddAddon("Pixel Attributes", {
        allowDefaults = true,
        allowRefresh = true,
        defaultsFunction = PA.ResetSettings,
    })
    if not panel then return end

    local function Changed()
        PA.Layout()
        PA.Peek()
    end
    -- Moving only needs a new position, not a full redraw, so the slider stays smooth.
    local function Moved()
        PA.Place()
        PA.Peek()
    end
    local function Section(label)
        panel:AddSetting({ type = L.ST_SECTION, label = label })
    end
    local function StatToggle(row)
        panel:AddSetting({
            type = L.ST_CHECKBOX, label = row.name, default = PA.defaults.show[row.key],
            getFunction = function() return PA.sv.show[row.key] end,
            setFunction = function(v) PA.sv.show[row.key] = v Changed() end,
        })
    end
    local function Toggle(label, tooltip, key)
        panel:AddSetting({
            type = L.ST_CHECKBOX, label = label, tooltip = tooltip, default = PA.defaults[key],
            getFunction = function() return PA.sv[key] end,
            setFunction = function(v) PA.sv[key] = v Changed() end,
        })
    end
    local function Slider(label, tooltip, key, min, max, step, factor, unit, onChange)
        panel:AddSetting({
            type = L.ST_SLIDER, label = label, tooltip = tooltip,
            min = min, max = max, step = step, format = step < 1 and "%.1f" or "%d", unit = unit,
            default = PA.defaults[key] * factor,
            getFunction = function() return math.floor(PA.sv[key] * factor * 10 + 0.5) / 10 end,
            setFunction = function(v)
                PA.sv[key] = v / factor
                local update = onChange or Changed
                update()
            end,
        })
    end
    local function Color(label, key)
        panel:AddSetting({
            type = L.ST_COLOR, label = label, default = PA.defaults.colors[key],
            getFunction = function() local c = PA.sv.colors[key] return c[1], c[2], c[3], 1 end,
            setFunction = function(r, g, b) PA.sv.colors[key] = { r, g, b, 1 } Changed() end,
        })
    end

    Section("Position and size")
    Slider("Left / right", "The panel shows for a few seconds while you change settings.", "x", 0, 100, 0.5, 100, "%", Moved)
    Slider("Up / down", "The panel shows for a few seconds while you change settings.", "y", 0, 100, 0.5, 100, "%", Moved)
    Slider("Size", "100% is the standard size. Goes up or down 5% at a time.", "size", 50, 300, 5, 50, "%")
    Slider("Columns", "1 is a tall list. Go up to 8 for a wide strip.", "columns", 1, 8, 1, 1)
    if not IsConsoleUI() then
        Toggle("Unlock to drag with mouse", nil, "unlocked")
    end

    Section("When to show")
    Toggle("Show in PvE", nil, "pve")
    Toggle("Show in PvP", "Cyrodiil, Imperial City and battlegrounds.", "pvp")
    Toggle("Only in combat", nil, "combatOnly")

    Section("Stats to show")
    for _, row in ipairs(PA.rows) do StatToggle(row) end

    Section("Look")
    Toggle("Show title", nil, "showTitle")
    Toggle("Show stat names", "Turn off for a small panel with icons and numbers only.", "showLabels")
    Toggle("Show border", nil, "showFrame")
    Slider("Background", "0 is fully see-through.", "background", 0, 100, 5, 100, "%")
    Toggle("Flash when a stat changes", "Numbers go green when a stat rises and red when it drops.", "flash")
    Toggle("Resistances as %", "Estimate for level 50, CP160 or higher. Spell and physical stop at the 50% cap.", "resistPercent")

    Section("Colours")
    for _, row in ipairs(PA.rows) do Color(row.name, row.key) end
    Color("Numbers", "text")
    Color("Title", "title")
    Color("Border", "border")
    Color("Background", "back")
    Color("Stat went up", "up")
    Color("Stat went down", "down")
end
