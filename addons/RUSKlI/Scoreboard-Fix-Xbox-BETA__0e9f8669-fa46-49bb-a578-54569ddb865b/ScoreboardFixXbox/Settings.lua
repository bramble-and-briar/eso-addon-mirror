local A = ScoreboardFixXbox
-- Keep the saved size in legacy units so existing users retain their physical size.
local sizeBaseline = 130
local sizeMin, sizeMax = 50, 150
local defaults = {
    sort = 'Native order', placement = 'Do not display', ranks = 'Both',
    corner = 'Bottom-right', confirm = true,
    counterX = -1, counterY = -1, counterSize = sizeBaseline, boostSound = false,
}
local sortFields = {Kills='kills', Deaths='deaths', Assists='assists', Medals='medals',
    ['K/D']='kd', Damage='damage', Healing='healing', Objective='objective'}

function A:SortTeam(players)
    local key = sortFields[self.settings.sort]
    if not key then return end
    local function value(p)
        if key == 'kd' then return ScoreboardFixXboxCore.Ratio(p.kills, p.deaths) end
        return p[key] or 0
    end
    table.sort(players, function(a, b)
        local av, bv = value(a), value(b)
        if av == bv then return ScoreboardFixXboxCore.Key(a) < ScoreboardFixXboxCore.Key(b) end
        if key == 'deaths' then return av < bv end
        return av > bv
    end)
end

local known = {}
local function Remember(tag)
    if not tag or not DoesUnitExist(tag) or not IsUnitPlayer(tag) then return end
    local p = {displayName=GetUnitDisplayName(tag), characterName=zo_strformat(SI_UNIT_NAME, GetUnitName(tag))}
    if p.displayName == '' or p.characterName == '' then return end
    local key = ScoreboardFixXboxCore.Key(p)
    known[key] = { GetUnitAvARank(tag), GetUnitVeterancyRank(tag) }
end

function A:ReadTeamRanks()
    if not self:ShowPlayerRanks() then return end
    Remember('player')
    for i = 1, GetGroupSize() do Remember(GetGroupUnitTagByIndex(i)) end
    Remember('reticleover')
end

function A:RankText(p)
    local ranks = known[ScoreboardFixXboxCore.Key(p)] or {}
    local ar, vet = 'AR '..(ranks[1] or '—'), 'Vet '..(ranks[2] or '—')
    if self.settings.ranks == 'Alliance only' then return ar end
    if self.settings.ranks == 'Veterancy only' then return vet end
    return ar..'    '..vet
end

function A:ShowPlayerRanks()
    local placement = self.settings.placement
    return placement == 'Scoreboard' or placement == 'Side panel'
end

function A:CounterPercent(axis)
    local saved = self.settings[axis]
    if type(saved) == 'number' and saved >= 0 then return math.min(100, saved) end
    local corner = self.settings.corner
    if axis == 'counterX' then
        return (corner == 'Top-left' or corner == 'Bottom-left') and 0 or 100
    end
    return (corner == 'Bottom-left' or corner == 'Bottom-right') and 100 or 0
end

function A:CounterFrameScale()
    local saved = tonumber(self.settings.counterSize) or sizeBaseline
    return math.max(sizeBaseline * sizeMin / 100, math.min(sizeBaseline * sizeMax / 100, saved)) / 100
end

function A:InitializeSettings()
    self.settings = ZO_SavedVars:NewAccountWide('ScoreboardFixXboxSaved', 1, nil, defaults)
    EVENT_MANAGER:RegisterForEvent(self.name..'Ranks', EVENT_PLAYER_DEACTIVATED, function() known = {} end)
    EVENT_MANAGER:RegisterForEvent(self.name..'Ranks', EVENT_RETICLE_TARGET_CHANGED, function()
        if self:ShowPlayerRanks() and IsActiveWorldBattleground() then Remember('reticleover') end
    end)
    local lib = LibHarvensAddonSettings
    local panel = lib:AddAddon('Scoreboard Fix Xbox', {allowDefaults=true, allowRefresh=true})
    local function changed()
        if self.RefreshHudSettings then self:RefreshHudSettings() end
        if self.visible then BATTLEGROUND_SCOREBOARD_FRAGMENT:UpdateAll() end
    end
    local function section(name)
        panel:AddSetting({type=lib.ST_SECTION, label=name})
    end
    local function choice(key, label, names)
        local items = {}
        for i, name in ipairs(names) do items[i] = {name=name, data=name} end
        panel:AddSetting({type=lib.ST_DROPDOWN, label=label, items=items, default=defaults[key],
            getFunction=function() return self.settings[key] end,
            setFunction=function(_, name)
                if self.settings[key] == name then return end
                self.settings[key] = name
                if key == 'corner' and name ~= 'Do not display' then
                    self.settings.counterX = -1
                    self.settings.counterY = -1
                end
                changed()
            end})
    end
    section('Scoreboard')
    choice('sort','Sort each team by',{'Native order','Kills','Deaths','Assists','Medals','K/D','Damage','Healing','Objective'})
    panel:AddSetting({type=lib.ST_CHECKBOX, label='Show player ranks in side panel', default=false,
        getFunction=function() return self:ShowPlayerRanks() end,
        setFunction=function(enabled)
            self.settings.placement = enabled and 'Side panel' or 'Do not display'
            changed()
        end})
    choice('ranks','Ranks to show',{'Alliance only','Veterancy only','Both'})
    section('K/D/A counter')
    choice('corner','Counter position',{'Do not display','Top-right','Bottom-right','Top-left','Bottom-left'})
    self.counterPreview = false
    panel:AddSetting({type=lib.ST_CHECKBOX, label='Preview tracker', default=false,
        getFunction=function() return self.counterPreview end,
        setFunction=function(enabled)
            self.counterPreview = enabled == true
            if self.RefreshHudSettings then self:RefreshHudSettings() end
        end})
    local function positionSlider(key, label)
        panel:AddSetting({type=lib.ST_SLIDER, label=label,
            min=0, max=100, step=1, format='%d', unit='%',
            default=100,
            getFunction=function() return self:CounterPercent(key) end,
            setFunction=function(value)
                local percent = tonumber(value)
                if not percent then return end
                self.settings[key] = math.max(0, math.min(100, math.floor(percent + 0.5)))
                if self.PositionCounter then self:PositionCounter() end
            end})
    end
    positionSlider('counterX', 'Horizontal position')
    positionSlider('counterY', 'Vertical position')
    panel:AddSetting({type=lib.ST_SLIDER, label='Tracker frame size',
        min=sizeMin, max=sizeMax, step=5, format='%d', unit='%', default=100,
        tooltip='Resize the tracker, KDA text and AP counter together. Number sizes never change with the score.',
        getFunction=function() return math.floor(self:CounterFrameScale() * 10000 / sizeBaseline + 0.5) end,
        setFunction=function(value)
            local percent = tonumber(value)
            if not percent then return end
            self.settings.counterSize = sizeBaseline * math.max(sizeMin, math.min(sizeMax, percent)) / 100
            if self.PositionCounter then self:PositionCounter() end
        end})
    section('Kill confirmation')
    panel:AddSetting({
        type=lib.ST_CHECKBOX, label='Boost lockpicking sound (experimental)', default=false,
        tooltip='Layer a second copy of the click. The result depends on the audio mixer.',
        getFunction=function() return self.settings.boostSound end,
        setFunction=function(enabled) self.settings.boostSound = enabled == true end,
    })
    panel:AddSetting({type=lib.ST_CHECKBOX, label='Flash and sound on killing blow', default=true,
        getFunction=function() return self.settings.confirm end,
        setFunction=function(value) self.settings.confirm=value; changed() end})
    panel:AddSetting({type=lib.ST_LABEL, label='Scoreboard Fix Xbox 0.4.27  ·  '..GetESOVersionString()..'  ·  API '..GetAPIVersion()})
end
