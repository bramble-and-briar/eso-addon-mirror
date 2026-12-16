-- SurvivalMode_Feedback.lua
-- Notifications and the two status emotes.
--   - Band-transition alerts via ZO_Alert, firing only when crossing a
--     threshold (not every tick).
--   - Exactly two emotes are ever played by the addon, both for fatigue:
--     a yawn while fatigue is at about 20% or lower (repeating), and an
--     out-of-breath emote once when fatigue reaches 10%. Emotes are resolved
--     through PLAYER_EMOTE_MANAGER and played with GetEmoteIndex ->
--     PlayEmoteByIndex.

SurvivalMode = SurvivalMode or {}
local RN = SurvivalMode

local Feedback = {}
RN.Feedback = Feedback

local PREFIX = "|c88CCFF[Survival Mode]|r "

-- ─────────────────────────────────────────────────────────────────────────────
-- Chat + ZO_Alert notification (replaces CENTER_SCREEN_ANNOUNCE entirely)
-- ZO_Alert(category, soundId, text) is the same mechanism Frostfall uses for
-- its hot/cold threshold messages — a real, confirmed, working call in this
-- project's own code, not a best-effort guess.
--
-- The chat line is now OPT-IN via sv.settings.showChatMessages (default
-- false) — most feedback is meant to be the top-right popup; chat logging
-- of every notification is an extra the person turns on deliberately.
-- ─────────────────────────────────────────────────────────────────────────────
function Feedback.Notify(text, opts)
    opts = opts or {}
    local sv = RN.SavedVars
    -- opts.chatOnly calls have no popup fallback by design, so they always
    -- print regardless of showChatMessages — otherwise they'd produce
    -- literally no feedback at all when the chat toggle is off, which isn't
    -- what either setting is meant to control.
    -- chatOnly messages can be silenced with sv.settings.showChatOnlyMessages
    -- (default true) — otherwise the person has no way to mute them.
    local chatOnlyAllowed = not (sv and sv.settings.showChatOnlyMessages == false)
    if (opts.chatOnly and chatOnlyAllowed) or (not opts.chatOnly and sv and sv.settings.showChatMessages) then
        CHAT_SYSTEM:AddMessage(PREFIX .. text)
    end
    if not opts.chatOnly and sv and sv.settings.showNativeNotifications then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Same top-right ZO_Alert popup as Notify() above, but with NO chat line at
-- all — for /checkneeds, which is meant to be a quiet glance, not a chat
-- log entry. Still respects showNativeNotifications: if that's off, this
-- produces no feedback whatsoever (by design — that setting is the
-- person's own choice to mute native popups, and there's no chat fallback
-- here to fall back to).
-- ─────────────────────────────────────────────────────────────────────────────
function Feedback.NotifyAlertOnly(text)
    local sv = RN.SavedVars
    if sv and sv.settings.showNativeNotifications then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Band-transition tracking — fires Notify() only when a category crosses
-- INTO or OUT OF its "bad" band, not on every tick at that level. Mirrors
-- Frostfall's CheckBandTransition/lastTempBand pattern — extended here to a
-- full 4-band system (closer to Frostfall's actual 8-band design than the
-- earlier binary normal/critical version of this file was).
-- ─────────────────────────────────────────────────────────────────────────────

-- 4 bands, divided equally across the 0-100 range (value/25). Band 1 = best,
-- Band 4 = worst; a low value is the worst for all three needs.
local BAND_MESSAGES = {
    hunger = {
        [1] = "I'm stuffed!",
        [2] = "I could use a snack.",
        [3] = "I'm hungry.",
        [4] = "I'm starving!",
    },
    thirst = {
        [1] = "My thirst is quenched!",
        [2] = "I'm a bit thirsty.",
        [3] = "I need a drink.",
        [4] = "I'm dehydrated!",
    },
    fatigue = {
        [1] = "I'm well rested!",
        [2] = "I could use a break.",
        [3] = "I'm tired, I should find a place to sleep.",
        [4] = "I'm exhausted! I might pass out soon!",
    },
}

local _lastBand = { hunger = 1, thirst = 1, fatigue = 1 }

-- Returns 1 (best) through 4 (worst) for the given category/value.
function Feedback.GetBand(category, value)
    value = math.max(0, math.min(100, value))
    -- high value = best = band 1; low value = worst = band 4
    if value >= 75 then return 1
    elseif value >= 50 then return 2
    elseif value >= 25 then return 3
    else return 4 end
end

-- Returns the status message text for the given category at its CURRENT
-- value — used by both notifications and the status window display.
function Feedback.GetBandMessage(category, value)
    local band = Feedback.GetBand(category, value)
    return BAND_MESSAGES[category][band]
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Returns a short, lore-friendly cure hint for a disease at a given
-- severity — e.g. "A dose of Mudcrab Chitin would ease this." or, when
-- multiple ingredients work at that tier, "...Vile Coagulant or Powdered
-- Mother of Pearl..." Used by both the contraction/worsening notifications
-- and /checkneeds's disease lines. Returns nil if the disease/tier has no
-- ingredients on file (shouldn't currently happen — all 7 diseases have at
-- least a tier-1 entry — but kept defensive in case that changes).
-- ─────────────────────────────────────────────────────────────────────────────
function Feedback.GetCureHintText(diseaseId, severity)
    if not RN.Diseases[diseaseId] then return nil end
    return "A potion you brewed yourself would cure this."
end

-- Called once per main 5s tick per need (from SurvivalMode.lua).
-- Notifies on EVERY band transition (worsening or improving).
function Feedback.CheckBandTransition(sv, category, value)
    local newBand = Feedback.GetBand(category, value)
    local oldBand = _lastBand[category]
    if newBand ~= oldBand then
        Feedback.Notify(BAND_MESSAGES[category][newBand])
        _lastBand[category] = newBand
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- EMOTES — only two, both fatigue:
--   * Yawn, while fatigue is between 10% and 20% (about 20% and below), at an
--     interval that shortens as fatigue drops.
--   * Out of breath ("Breathless"), played ONCE when fatigue reaches 10%;
--     re-armed when fatigue recovers above 10%.
-- ─────────────────────────────────────────────────────────────────────────────
local YAWN_START_PERCENT      = 20
local BREATHLESS_PERCENT      = 10
local MAX_EMOTE_INTERVAL_SECONDS = 25  -- yawn interval at 20%
local MIN_EMOTE_INTERVAL_SECONDS = 8   -- yawn interval just above 10%

local EMOTE_SEARCH_CATEGORIES = {
    EMOTE_CATEGORY_PHYSICAL,
    EMOTE_CATEGORY_EMOTION,
    EMOTE_CATEGORY_SOCIAL,
    EMOTE_CATEGORY_CHEERS_AND_JEERS,
    EMOTE_CATEGORY_ENTERTAINMENT,
    EMOTE_CATEGORY_CEREMONIAL,
    EMOTE_CATEGORY_FOOD_AND_DRINK,
    EMOTE_CATEGORY_GIVE_DIRECTIONS,
    EMOTE_CATEGORY_POSES_AND_FIDGETS,
    EMOTE_CATEGORY_PROP,
}
local EMOTE_DISPLAY = { yawn = "Yawn", breathless = "Breathless" }
local EMOTE_SLASH   = { yawn = "yawn", breathless = "breathless" }

-- Resolved emoteIds, filled by ResolveEmoteDefaults() at load time.
Feedback.EmoteIds = { yawn = 0, breathless = 0 }

local function FindEmoteIdBySlash(slashName)
    for _, cat in ipairs(EMOTE_SEARCH_CATEGORIES) do
        local emoteIds = PLAYER_EMOTE_MANAGER:GetEmoteListForType(cat) or {}
        for _, emoteId in ipairs(emoteIds) do
            local info = PLAYER_EMOTE_MANAGER:GetEmoteItemInfo(emoteId)
            if info and info.slashName and info.slashName:lower() == slashName:lower() then
                return emoteId
            end
        end
    end
    return 0
end

local function FindEmoteIdByDisplayName(exactName, fallbackSlash)
    local needle = exactName:lower()
    for _, cat in ipairs(EMOTE_SEARCH_CATEGORIES) do
        local emoteIds = PLAYER_EMOTE_MANAGER:GetEmoteListForType(cat) or {}
        for _, emoteId in ipairs(emoteIds) do
            local info = PLAYER_EMOTE_MANAGER:GetEmoteItemInfo(emoteId)
            if info and info.displayName and info.displayName:lower() == needle then
                return emoteId
            end
        end
    end
    return fallbackSlash and FindEmoteIdBySlash(fallbackSlash) or 0
end

function Feedback.ResolveEmoteDefaults(sv)
    for key, displayName in pairs(EMOTE_DISPLAY) do
        Feedback.EmoteIds[key] = FindEmoteIdByDisplayName(displayName, EMOTE_SLASH[key])
    end
end

-- Plays emoteId via the confirmed two-step pattern.
local function PlayEmoteId(emoteId)
    if not emoteId or emoteId == 0 then return false end
    local emoteIndex = GetEmoteIndex(emoteId)
    if not emoteIndex then return false end
    -- Tell Rest.lua this is an addon-triggered status emote, not the player
    -- choosing to sit/sleep, so it isn't treated as a rest pose.
    if RN.Rest then RN.Rest.internalEmote = true end
    pcall(PlayEmoteByIndex, emoteIndex)
    if RN.Rest then RN.Rest.internalEmote = false end
    return true
end

local function IsAnyMajorUIOpen()
    return not SCENE_MANAGER:IsShowing("hud")
end

local function CanPlayEmotesNow(sv)
    if not sv.settings.enableEmotes then return false end
    if IsUnitInCombat("player") then return false end
    if IsMounted() then return false end
    if IsAnyMajorUIOpen() then return false end
    -- Never cancel a sit or sleep pose already in progress.
    if RN.Rest and RN.Rest.IsResting() then return false end
    return true
end
Feedback.CanPlayEmotesNow = CanPlayEmotesNow

local _lastYawnTime = 0
local _breathlessPlayed = false

-- Called once per main 5s tick (from SurvivalMode.lua's OnTick).
function Feedback.EmoteTick(sv)
    local fatigue = sv.needs.fatigue
    if fatigue > BREATHLESS_PERCENT then
        _breathlessPlayed = false   -- re-arm once fatigue has recovered
    end
    if fatigue > YAWN_START_PERCENT then return end
    if not CanPlayEmotesNow(sv) then return end

    if fatigue <= BREATHLESS_PERCENT then
        -- once, when fatigue reaches 10%
        if not _breathlessPlayed then
            if PlayEmoteId(Feedback.EmoteIds.breathless) then
                _breathlessPlayed = true
            end
        end
        return
    end

    -- 10% < fatigue <= 20%: yawn, more often the lower fatigue gets
    local fraction = (YAWN_START_PERCENT - fatigue) / (YAWN_START_PERCENT - BREATHLESS_PERCENT)
    fraction = math.max(0, math.min(1, fraction))
    local interval = MAX_EMOTE_INTERVAL_SECONDS - fraction * (MAX_EMOTE_INTERVAL_SECONDS - MIN_EMOTE_INTERVAL_SECONDS)
    local now = GetTimeStamp()
    if now - _lastYawnTime >= interval then
        if PlayEmoteId(Feedback.EmoteIds.yawn) then
            _lastYawnTime = now
        end
    end
end

-- Kept so the existing call site at addon load doesn't need to change.
function Feedback.Initialize()
end
