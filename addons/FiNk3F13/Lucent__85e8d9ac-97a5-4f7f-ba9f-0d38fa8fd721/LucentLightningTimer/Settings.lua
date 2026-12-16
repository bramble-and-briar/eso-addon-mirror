-- Standard addon settings through LibHarvensAddonSettings / console LibVotans.
LucentLightningTimerSettings = {}
local S = LucentLightningTimerSettings
S.__index = S
local NAME = "LucentLightningTimer"

function S.NormalizeSize(value)
    value = tonumber(value)
    if not value or value ~= value then return 100 end
    return math.max(50, math.min(250, math.floor(value / 10 + 0.5) * 10))
end

function S.New(callbacks)
    local self = setmetatable({callbacks = callbacks}, S)
    self.data = ZO_SavedVars:NewAccountWide(NAME .. "SavedVariables", 1, nil,
        {enabled = true, size = 100, luster = true})
    self.data.enabled = self.data.enabled ~= false
    self.data.size = S.NormalizeSize(self.data.size)
    self.data.luster = self.data.luster ~= false
    callbacks.size(self.data.size)
    local lib = LibHarvensAddonSettings
    self.panel = lib:AddAddon("Lucent Lightning Timer", {allowDefaults = true, allowRefresh = true})
    if not self.panel then
        d("Lucent Lightning Timer: Einstellungsmenü konnte nicht registriert werden.")
        return self
    end
    self.panel:AddSettings({
        {
            type = lib.ST_LABEL,
            label = "FiNk3--F13-- | Xoryn: Blitz-Restzeit. Zwillingsbosse: Lusterbeam-Restzeit.",
        },
        {
            type = lib.ST_CHECKBOX,
            label = "Anzeige aktivieren",
            tooltip = "Alle Kopf-Anzeigen dieses Add-ons ein- oder ausschalten.",
            default = true,
            getFunction = function() return self.data.enabled end,
            setFunction = function(value) self:SetEnabled(value) end,
        },
        {
            type = lib.ST_SLIDER,
            label = "Größe von Kreis und Zahl",
            tooltip = "Beide werden gemeinsam skaliert. Änderungen gelten sofort und bleiben gespeichert.",
            min = 50, max = 250, step = 10, unit = "%", format = "%d",
            default = 100,
            getFunction = function() return self.data.size end,
            setFunction = function(value) self:SetSize(value) end,
        },
        {
            type = lib.ST_BUTTON,
            label = "Vorschau starten",
            buttonText = "Starten",
            tooltip = "15 Sekunden Vorschau über dem eigenen Kopf. Nur in der Leuchtenden Zitadelle bei aktiver Anzeige und ohne laufende Mechanik.",
            disable = function() return not self.data.enabled end,
            clickHandler = function()
                if self.callbacks.preview() then SCENE_MANAGER:ShowBaseScene() end
            end,
        },
        {
            type = lib.ST_BUTTON,
            label = "Standardwerte wiederherstellen",
            buttonText = "Zurücksetzen",
            tooltip = "Anzeige einschalten und Größe auf 100 Prozent setzen.",
            clickHandler = function() self:Reset() end,
        },
        {
            type = lib.ST_CHECKBOX,
            label = "Zwillingsbosse: Lusterbeam anzeigen",
            tooltip = "Gelber/roter Ring mit verbleibender Wirkungszeit über den Spielern, deren Fläche den Schutz der Adds entfernen kann.",
            default = true,
            getFunction = function() return self.data.luster end,
            setFunction = function(value) self:SetLuster(value) end,
        },
        {
            type = lib.ST_BUTTON,
            label = "Lusterbeam-Vorschau starten",
            buttonText = "Starten",
            tooltip = "15 Sekunden Vorschau der Restzeit-Anzeige in der Zitadelle, ohne laufende Mechanik.",
            disable = function() return not self.data.enabled or not self.data.luster end,
            clickHandler = function()
                if self.callbacks.lusterPreview() then SCENE_MANAGER:ShowBaseScene() end
            end,
        },
    })
    return self
end

function S:Refresh()
    if self.panel and self.panel.selected then self.panel:UpdateControls() end
end

function S:SetEnabled(value)
    self.data.enabled = value == true
    self.callbacks.enabled(self.data.enabled)
    self:Refresh()
end

function S:SetSize(value)
    self.data.size = S.NormalizeSize(value)
    self.callbacks.size(self.data.size)
    self:Refresh()
end

function S:Reset()
    self:SetSize(100)
    self:SetEnabled(true)
    self:SetLuster(true)
end

function S:SetLuster(value)
    self.data.luster = value == true
    if self.callbacks.luster then self.callbacks.luster(self.data.luster) end
    self:Refresh()
end

function S:Open()
    d("Lucent Lightning Timer: Einstellungen > Erweiterungen > Lucent Lightning Timer")
end
