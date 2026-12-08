-- BSD Zero Clause License
--
-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local ENABLE_CAPTURE = false
local NAME = "LFRuneCrafterCatalogueCapture"
local SCHEMA_VERSION = 1
local catalogue = LFRuneCrafterCatalogue

local function ReadGlyphLink(link)
    local level, championPoints = GetItemLinkGlyphMinLevels(link)
    local _, _, effect = GetItemLinkEnchantInfo(link)
    return {
        link = link,
        itemId = GetItemLinkItemId(link),
        name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link)),
        itemType = GetItemLinkItemType(link),
        quality = GetItemLinkDisplayQuality(link),
        minLevel = level,
        minChampionPoints = championPoints,
        effect = effect,
    }
end

local function ReadRuneResult(probe, runes)
    local p, e, a = runes[probe.potency], runes[probe.essence], runes[probe.aspect]
    if not (p and e and a) then
        return nil, "Missing runes"
    end
    if not AreAllEnchantingRunesKnown(p.bag, p.slot, e.bag, e.slot, a.bag, a.slot) then
        return nil, "Undiscovered runes"
    end
    local link = GetEnchantingResultingItemLink(p.bag, p.slot, e.bag, e.slot, a.bag, a.slot, LINK_STYLE_DEFAULT)
    if not link or link == "" then
        return nil, "No ESO preview available"
    end
    return ReadGlyphLink(link), "Captured"
end

local function Capture(announce)
    local apiVersion, language = GetAPIVersion(), GetCVar("language.2")
    local saved = LFRuneCrafterCatalogueCapture
    local previous = {}
    if saved and saved.schemaVersion == SCHEMA_VERSION and saved.apiVersion == apiVersion and saved.language == language then
        previous = saved.samples or {}
    end

    local runes = catalogue.ScanRunes(nil, true)
    local probes, samples = catalogue.CaptureProbes(), {}
    local nativeCount = 0
    for _, probe in ipairs(probes) do
        local key = string.format("%d:%d:%d", probe.potency, probe.essence, probe.aspect)
        local native, status = ReadRuneResult(probe, runes)
        if not native and previous[key] and previous[key].native then
            native, status = previous[key].native, "Captured"
        end
        if native then
            nativeCount = nativeCount + 1
        end
        samples[key] = {
            potency = probe.potency, essence = probe.essence, aspect = probe.aspect,
            tier = probe.tier, requestedQuality = probe.quality, status = status,
            native = native, fallback = ReadGlyphLink(probe.fallbackLink),
        }
    end

    LFRuneCrafterCatalogueCapture = {
        schemaVersion = SCHEMA_VERSION,
        apiVersion = apiVersion,
        language = language,
        capturedAt = GetTimeStamp(),
        sampleCount = #probes,
        nativeCount = nativeCount,
        samples = samples,
    }
    if announce or not saved or nativeCount > (saved.nativeCount or 0) then
        d(string.format("LFRuneCrafter catalogue: %d/%d ESO previews captured. Saved on UI reload or logout.",
            nativeCount, #probes))
    end
end

local function EnableCapture()
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        zo_callLater(function() Capture(true) end, 0)
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFTING_STATION_INTERACT, function(_, skill)
        if skill == CRAFTING_TYPE_ENCHANTING then
            -- Retry in case ESO needs an active station for previews.
            zo_callLater(Capture, 0)
        end
    end)
end

if ENABLE_CAPTURE then
    EnableCapture()
end

return EnableCapture
