local SG = SkillGuard

function SG.CreateSettings()
    local L = LibHarvensAddonSettings
    local panel = L:AddAddon("SkillGuard", { allowRefresh = true })
    SG.panel = panel
    local bar = HOTBAR_CATEGORY_PRIMARY
    local position = 1
    local function RefreshPanel()
        -- Refresh after the current dropdown/slider callback has completed.
        zo_callLater(function() if panel.selected then panel:UpdateControls() end end, 0)
    end
    local function Selected()
        local slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + position
        return SG.AbilityAt(slot, bar), slot
    end
    local function SelectedName()
        local id = Selected()
        return id and zo_strformat("<<1>>", GetAbilityName(id)) or "Leerer Platz"
    end
    panel:AddSetting({ type = L.ST_LABEL,
        label = "Wähle unten deine Fähigkeiten aus. Nur ausgewählte Skills werden gesperrt, solange ihr Timer läuft. Standardmäßig ist nichts ausgewählt." })
    panel:AddSetting({ type = L.ST_CHECKBOX, label = "Schutz aktiv",
        getFunction = function() return SG.saved.enabled end,
        setFunction = function(value) SG.saved.enabled = value end })
    panel:AddSetting({ type = L.ST_CHECKBOX, label = "Schutz vorübergehend pausieren",
        getFunction = function() return SG.paused end,
        setFunction = function(value) SG.paused = value end })
    panel:AddSetting({ type = L.ST_CHECKBOX, label = "ESO-Fähigkeitstimer anzeigen",
        tooltip = "Für die Erkennung einschalten. Ohne Timer bleibt die Sperre aus.",
        getFunction = function() return GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_ACTION_BAR_TIMERS) end,
        setFunction = function(value) SetSetting(SETTING_TYPE_UI, UI_SETTING_SHOW_ACTION_BAR_TIMERS, tostring(value)) end })
    panel:AddSetting({ type = L.ST_SLIDER, label = "Freigabe vor Ablauf",
        tooltip = "0 ms: bis zum Timerende sperren. Höher: früheres Erneuern erlauben.",
        min = 0, max = 1500, step = 50, format = "%d", unit = " ms",
        getFunction = function() return SG.saved.releaseMs end,
        setFunction = function(value) SG.saved.releaseMs = value end })
    panel:AddSetting({ type = L.ST_SECTION, label = "Regel pro Fähigkeit" })
    local barItems = { { name = "Vordere Leiste", data = { value = HOTBAR_CATEGORY_PRIMARY } },
        { name = "Hintere Leiste", data = { value = HOTBAR_CATEGORY_BACKUP } } }
    panel:AddSetting({ type = L.ST_DROPDOWN, label = "Waffenleiste", items = barItems,
        getFunction = function() return bar == HOTBAR_CATEGORY_PRIMARY and barItems[1].name or barItems[2].name end,
        setFunction = function(_, _, item) bar = item.data.value; RefreshPanel() end })
    panel:AddSetting({ type = L.ST_SLIDER, label = "Skill-Platz", min = 1, max = 5, step = 1, format = "%d",
        getFunction = function() return position end,
        setFunction = function(value) position = value; RefreshPanel() end })
    panel:AddSetting({ type = L.ST_LABEL, label = SelectedName })
    panel:AddSetting({ type = L.ST_CHECKBOX, label = "Timer-Sperre für diese Fähigkeit",
        tooltip = "Nur diese ausgewählte Fähigkeit sperren, auf beiden Leisten. Überraschungsangriff besser ausgeschaltet lassen: Sein Off-Balance-Timer ist kein Grund, den Angriff zu sperren.",
        disable = function() return Selected() == nil end,
        getFunction = function() local id = Selected(); return id and SG.Rule(id) or false end,
        setFunction = function(value) local id = Selected(); SG.SetRule(id, "protect", value) end })
    panel:AddSetting({ type = L.ST_SLIDER, label = "Freigabe ab Stack-Zahl",
        tooltip = "0: keine Stack-Sperre; sichtbare Stacks bleiben frei. Ab 1: bei laufendem Effekt/Stacks unter der Schwelle sperren, ab der Schwelle freigeben. Nicht für Skills verwenden, die sich selbst aufladen (z.B. Venom Skull). Grim Focus ist auf 5 voreingestellt. Erfordert native Skillleisten-Stacks.",
        min = 0, max = 10, step = 1, format = "%d",
        disable = function() return Selected() == nil end,
        getFunction = function() local id = Selected(); if not id then return 0 end; local _, goal = SG.Rule(id); return goal end,
        setFunction = function(value) local id = Selected(); SG.SetRule(id, "stackGoal", value) end })
    panel:AddSetting({ type = L.ST_BUTTON, label = "Status dieser Fähigkeit anzeigen", buttonText = "Prüfen",
        clickHandler = function()
            local id, slot = Selected()
            if not id then SG.Notify("Leerer Platz"); return end
            local state = SG.State(slot, bar)
            local blocked, reason = SG.Decide(state)
            SG.Notify(string.format("%s: %s | %.2f s | Stacks %d/%d | %s", SelectedName(),
                blocked and "gesperrt" or "frei", state.remainingMs / 1000, state.stacks, state.stackGoal, reason))
        end })
    panel:AddSetting({ type = L.ST_BUTTON, label = "Regel dieser Fähigkeit zurücksetzen", buttonText = "Zurücksetzen",
        clickHandler = function() local id = Selected(); if id then SG.saved.rules[id] = nil; SG.RefreshRegistrations(); RefreshPanel() end end })
end
