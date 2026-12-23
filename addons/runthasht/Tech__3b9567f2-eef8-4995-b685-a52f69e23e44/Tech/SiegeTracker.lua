--[[
    Tech - SiegeTracker.lua
    ------------------------------------------------------------------
    Siege icons: while enemy siege hits you, its icon shows with a
    countdown over it (IconTile.lua), one icon per siege type in
    Data.SIEGE_ORDER: fire (Fire Ballista + Firepot Trebuchet), cold-fire
    (blue icon), oil and meatbag. No bars.

    Source
      * No listeners of its own. The danger alert listeners in Core.lua
        already receive every siege hit on you (per-ID, engine filtered)
        and call Siege.OnHit. Core keeps those listeners on while this
        tracker is enabled, even with danger alerts switched off.
      * Countdown: the exact end time of the burn / snare effect when the
        hit is an effect on you, otherwise the siege type's default
        length (AbilityData tile.duration). Each new hit can only extend
        the countdown, never shorten it.
      * The border fades green -> orange -> red over the countdown (like
        the set and debuff icons) and turns green again when a new hit
        extends it. Settings: "Siege border shows time left".
      * The icon is the game's own siege icon (tile.iconId through
        GetAbilityIcon, tile.icon as fallback), so it is the same in every
        game language.
]]

local Tech = Tech
Tech.Siege = Tech.Siege or {}
local Siege = Tech.Siege

local Tile = Tech.IconTile

local state = {}           -- [dangerKey] = { endAt, startAt }
local iconCache = {}       -- [dangerKey] = icon path
local win = { tiles = {} }
local maxTiles = 0

local function Now()
    return GetFrameTimeSeconds()
end

local function IsTypeEnabled(key)
    local items = Tech.sv.siege.items
    local cfg = items and items[key]
    return cfg == nil or cfg.enabled ~= false
end

function Siege.IsEnabled()
    local sv = Tech.sv
    return sv ~= nil and sv.enabled and sv.siege.enabled
end

-- Called by Core for every siege hit on you. endTime: the effect's end
-- (frame time seconds) or nil for a plain hit.
function Siege.OnHit(key, endTime)
    if not Siege.IsEnabled() or not IsTypeEnabled(key) then
        return
    end
    local entry = Tech.Data.DANGER[key]
    if not entry or not entry.tile then
        return
    end
    local now = Now()
    local endAt
    if endTime and endTime > now then
        endAt = endTime
    else
        endAt = now + entry.tile.duration
    end
    local st = state[key]
    if not st then
        st = { endAt = 0, startAt = now }
        state[key] = st
    end
    if endAt > st.endAt then
        -- Extended: the fade starts again from green.
        st.endAt = endAt
        st.startAt = now
    end
    Tech.UI.RequestUpdate()
end

function Siege.Reset()
    ZO_ClearTable(state)
    Tech.UI.RequestUpdate()
end

local function GetIcon(key, tileData)
    local icon = iconCache[key]
    if not icon then
        local path = tileData.iconId and GetAbilityIcon(tileData.iconId)
        icon = Tile.IsRealIcon(path) and path or tileData.icon or Tile.FALLBACK_ICON
        iconCache[key] = icon
    end
    return icon
end

----------------------------------------------------------------------
-- Window
----------------------------------------------------------------------
local function CreateWindow()
    local frame = Tech.UI.CreateFrame("siege", "Siege", "TechSiegeWindow")
    win.frame = frame
    win.tlw = frame.tlw
    maxTiles = #Tech.Data.SIEGE_ORDER
    for i = 1, maxTiles do
        win.tiles[i] = Tile.Create(win.tlw, "$(parent)Tile" .. i)
    end
end

function Siege.ApplyLayout()
    if not win.tlw then
        return
    end
    local cfg = Tech.sv.siege
    local s = cfg.scale or 1
    local size = math.max(16, zo_round(cfg.iconSize * s))
    local spacing = zo_round(cfg.spacing * s)
    local fontSize = math.max(8, zo_round(cfg.fontSize * s))
    win.tlw:SetDimensions(maxTiles * size + (maxTiles - 1) * spacing, size)
    win.tlw:ClearAnchors()
    win.tlw:SetAnchor(CENTER, GuiRoot, CENTER, cfg.offsetX, cfg.offsetY)
    for i = 1, maxTiles do
        local tile = win.tiles[i]
        Tile.Layout(tile, size, fontSize)
        Tile.Place(tile, win.tlw, i, size, spacing, false)
    end
end

-- total: the countdown's full length (for the border fade).
local function DrawTile(tile, key, left, total)
    local entry = Tech.Data.DANGER[key]
    local tileData = entry.tile
    if tileData.tint then
        Tile.SetIcon(tile, GetIcon(key, tileData), entry.r, entry.g, entry.b)
    else
        Tile.SetIcon(tile, GetIcon(key, tileData))
    end
    Tile.SetDimmed(tile, false)
    local c = Tech.sv.siege.timeColors and Tile.TimeLeftColor(left, total)
    if c then
        Tile.SetBorderColor(tile, c[1], c[2], c[3])
    else
        Tile.SetBorderColor(tile, entry.r, entry.g, entry.b)
    end
    Tile.SetTime(tile, Tile.FormatTime(left), entry.r, entry.g, entry.b)
    Tile.Show(tile)
end

local SAMPLES = {
    SIEGE_FIRE_BALLISTA = 3.2,
    SIEGE_COLD_FIRE     = 5.1,
    SIEGE_OIL           = 2.4,
    SIEGE_MEATBAG       = 4.6,
}

-- Called by the UI update loop. Returns true while a countdown runs.
function Siege.Update(now)
    if not win.tlw then
        return false
    end
    local cfg = Tech.sv.siege
    local order = Tech.Data.SIEGE_ORDER
    local shown = 0
    local busy = false

    if Siege.IsEnabled() then
        for i = 1, #order do
            local key = order[i]
            local st = state[key]
            if st then
                local left = st.endAt - now
                if left > 0 and IsTypeEnabled(key) then
                    busy = true
                    shown = shown + 1
                    DrawTile(win.tiles[shown], key, left, st.endAt - st.startAt)
                else
                    state[key] = nil
                end
            end
        end
    end

    if shown == 0 and (Tech.IsLayoutMode() or Tech.state.preview) and cfg.enabled then
        for i = 1, #order do
            local key = order[i]
            if SAMPLES[key] and IsTypeEnabled(key) then
                shown = shown + 1
                DrawTile(win.tiles[shown], key, SAMPLES[key], Tech.Data.DANGER[key].tile.duration)
            end
        end
    end

    for i = shown + 1, maxTiles do
        Tile.Hide(win.tiles[i])
    end
    return busy
end

function Siege.Initialize()
    CreateWindow()
end
