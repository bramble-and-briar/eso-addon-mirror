-- Ref: docs/adr/0008-codec-compacto-rpq3-lzss-base85.md
-- Ref: docs/adr/0018-ejes-de-victoria-modo-freeform-y-objetivos-requeridos.md
-- Ref: docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
-- Ref: docs/adr/0024-pergaminos-desbloqueables-en-puntos-de-descubrimiento.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.ShareCodecExtensions = {}
local Extensions = Addon.ShareCodecExtensions
local BinaryCodec = Addon.BinaryCodec

local FLOW_KIND_CODE = {
    discovery = 0,
    dialogue = 1,
    target = 2,
}
local FLOW_CODE_KIND = {
    [0] = "discovery",
    [1] = "dialogue",
    [2] = "target",
}

function Extensions.SerializeFlowToken(flow)
    local parts = {}
    for _, step in ipairs(flow) do
        table.insert(parts, step.kind .. ":" .. tostring(step.index))
    end
    return table.concat(parts, ",")
end

function Extensions.ResolveTargetMapFields(target, rootMapId, rootMapZoneId, rootMapName)
    local mapId = math.floor(tonumber(target.mapId) or 0)
    if mapId > 0 and mapId ~= rootMapId then
        return mapId, math.floor(tonumber(target.mapZoneId) or 0), type(target.mapName) == "string" and target.mapName or ""
    end
    if mapId <= 0 then
        mapId = rootMapId
    end
    local mapZoneId = math.floor(tonumber(target.mapZoneId) or 0)
    if mapZoneId <= 0 then
        mapZoneId = rootMapZoneId
    end
    local mapName = type(target.mapName) == "string" and target.mapName or ""
    if mapName == "" then
        mapName = rootMapName
    end
    return mapId, mapZoneId, mapName
end

function Extensions.HasTargetMapOverride(target, rootMapId, rootMapZoneId, rootMapName)
    local mapId, mapZoneId, mapName = Extensions.ResolveTargetMapFields(target, rootMapId, rootMapZoneId, rootMapName)
    return mapId ~= rootMapId or mapZoneId ~= rootMapZoneId or mapName ~= rootMapName
end

local function HasDialogueMapCoords(dialogues)
    for _, dlg in ipairs(dialogues) do
        if math.floor(tonumber(dlg.mapId) or 0) > 0 or tonumber(dlg.x) ~= nil or tonumber(dlg.y) ~= nil then
            return true
        end
    end
    return false
end

local function HasAnyFlagTrue(items, field)
    if type(items) ~= "table" then return false end
    for i = 1, #items do
        if type(items[i]) == "table" and items[i][field] == true then
            return true
        end
    end
    return false
end

local function HasAnyStringField(items, field)
    if type(items) ~= "table" then return false end
    for i = 1, #items do
        if type(items[i]) == "table" and type(items[i][field]) == "string" then
            return true
        end
    end
    return false
end

local function HasAnyPoiFingerprint(items)
    if type(items) ~= "table" then return false end
    for i = 1, #items do
        local pIdx = type(items[i]) == "table" and tonumber(items[i].poiIndex) or nil
        if pIdx and pIdx > 0 then
            return true
        end
    end
    return false
end

local function PackPoiFingerprintBlock(buf, items)
    if type(items) ~= "table" or #items == 0 then return end
    local hasBits = {}
    local compBits = {}
    for i = 1, #items do
        local item = items[i]
        local pIdx = type(item) == "table" and math.floor(tonumber(item.poiIndex) or 0) or 0
        hasBits[i] = (pIdx > 0)
        compBits[i] = (pIdx > 0 and item.masterPoiCompleted == true)
    end
    BinaryCodec:WriteBitset(buf, hasBits, #items)
    BinaryCodec:WriteBitset(buf, compBits, #items)
    for i = 1, #items do
        if hasBits[i] then
            BinaryCodec:WriteUVarint(buf, math.floor(tonumber(items[i].poiIndex)))
        end
    end
end

local function UnpackPoiFingerprintBlock(data, pos, len, items)
    if type(items) ~= "table" or #items == 0 then
        return true, pos
    end
    local hasBits, nextPos = BinaryCodec:ReadBitset(data, pos, len, #items)
    if not hasBits then return nil, nextPos end
    local compBits
    compBits, nextPos = BinaryCodec:ReadBitset(data, nextPos, len, #items)
    if not compBits then return nil, nextPos end
    for i = 1, #items do
        if hasBits[i] then
            local poiIdx
            poiIdx, nextPos = BinaryCodec:ReadUVarint(data, nextPos, len)
            if not poiIdx then return nil, "ERR_IMPORT_INCOMPLETE_DATA" end
            items[i].poiIndex = math.floor(poiIdx)
            items[i].masterPoiCompleted = (compBits[i] == true)
        end
    end
    return true, nextPos
end

local function PackTargetMapOverrideBits(targets, rootMapId, rootMapZoneId, rootMapName)
    local bits = {}
    local any = false
    for i = 1, #targets do
        local target = targets[i]
        local isOverride = type(target) == "table"
            and Extensions.HasTargetMapOverride(target, rootMapId, rootMapZoneId, rootMapName)
        bits[i] = isOverride
        if isOverride then
            any = true
        end
    end
    return bits, any
end

function Extensions.ComputePackState(ctx)
    local quest = ctx.quest
    local targets = ctx.targets
    local discoveries = ctx.discoveries
    local dialogues = ctx.dialogues
    local modes = Addon.Constants.STEALTH_MODE
    local senderChar = (type(quest.senderCharacterName) == "string") and quest.senderCharacterName or ""
    local recipientChar = (type(quest.recipientCharacterName) == "string") and quest.recipientCharacterName or ""
    local hasCharNames = (senderChar ~= "" or recipientChar ~= "")
    local isStealthRequired = (ctx.stealthMode == modes.REQUIRED)
    local questIcon = Addon.QuestDraftStore and Addon.QuestDraftStore:NormalizeQuestIcon(quest.icon) or nil
    local hasIcon = (questIcon ~= nil)
    local seqDisc = (quest.sequentialDiscoveries == true)
    local hasDiscReq = HasAnyFlagTrue(discoveries, "required")
    local hasDlgReq = HasAnyFlagTrue(dialogues, "required")
    local hasDlgAnnouncements = HasAnyStringField(dialogues, "announcementMessage")
    local hasPoiFingerprints = HasAnyPoiFingerprint(targets)
        or HasAnyPoiFingerprint(discoveries)
        or HasAnyPoiFingerprint(dialogues)
    local allowCoop = (quest.allowCoop == true)
    local parchmentEnabled = (quest.parchmentEnabled == true)
    local hasDlgParchments = HasAnyFlagTrue(dialogues, "parchmentEnabled")
    local hasDlgVampireAlts = HasAnyFlagTrue(dialogues, "vampireAltEnabled")
    local hasDiscParchments = HasAnyFlagTrue(discoveries, "parchmentEnabled")
    local hasDlgCoords = HasDialogueMapCoords(dialogues)
    local targetMapOverrideBits, hasTargetMapOverrides = PackTargetMapOverrideBits(
        targets, ctx.rootMapId, ctx.rootMapZoneId, ctx.rootMapName
    )
    local extFlags2 = (allowCoop and 1 or 0)
        + (parchmentEnabled and 2 or 0)
        + (hasDlgParchments and 4 or 0)
        + (hasDlgVampireAlts and 8 or 0)
        + (hasDiscParchments and 16 or 0)
        + (hasDlgCoords and 32 or 0)
        + (ctx.hasFlow and 64 or 0)
        + (hasTargetMapOverrides and 128 or 0)
    local hasExtFlags2 = (extFlags2 > 0)
    local hasExtFlags = isStealthRequired or hasIcon or seqDisc or hasDiscReq or hasDlgReq
        or hasPoiFingerprints or hasDlgAnnouncements or hasExtFlags2
    local extFlags = (isStealthRequired and 1 or 0)
        + (hasIcon and 2 or 0)
        + (seqDisc and 4 or 0)
        + (hasDiscReq and 8 or 0)
        + (hasDlgReq and 16 or 0)
        + (hasPoiFingerprints and 32 or 0)
        + (hasDlgAnnouncements and 64 or 0)
        + (hasExtFlags2 and 128 or 0)
    return {
        senderChar = senderChar,
        recipientChar = recipientChar,
        hasCharNames = hasCharNames,
        hasTrailing = hasCharNames or hasExtFlags,
        hasExtFlags = hasExtFlags,
        hasExtFlags2 = hasExtFlags2,
        extFlags = extFlags,
        extFlags2 = extFlags2,
        isStealthRequired = isStealthRequired,
        icon = questIcon,
        hasIcon = hasIcon,
        seqDisc = seqDisc,
        hasDiscReq = hasDiscReq,
        hasDlgReq = hasDlgReq,
        hasPoiFingerprints = hasPoiFingerprints,
        hasDlgAnnouncements = hasDlgAnnouncements,
        allowCoop = allowCoop,
        parchmentEnabled = parchmentEnabled,
        hasDlgParchments = hasDlgParchments,
        hasDlgVampireAlts = hasDlgVampireAlts,
        hasDiscParchments = hasDiscParchments,
        hasDlgCoords = hasDlgCoords,
        hasFlow = ctx.hasFlow,
        hasTargetMapOverrides = hasTargetMapOverrides,
        targetMapOverrideBits = targetMapOverrideBits,
    }
end

local function GetParchmentWireId(medium)
    return Addon.QuestDraftStore and Addon.QuestDraftStore:GetParchmentMediumWireId(medium) or 1
end

local function PackAnnouncementsBlock(buf, dialogues)
    local msgBits = {}
    for i = 1, #dialogues do
        msgBits[i] = (type(dialogues[i].announcementMessage) == "string")
    end
    BinaryCodec:WriteBitset(buf, msgBits, #dialogues)
    for i = 1, #dialogues do
        if msgBits[i] then
            BinaryCodec:WriteStr(buf, dialogues[i].announcementMessage)
        end
    end
end

local function PackParchmentItems(buf, items)
    BinaryCodec:WriteBitset(buf, items, #items, "parchmentEnabled")
    for i = 1, #items do
        local item = items[i]
        if item.parchmentEnabled == true then
            BinaryCodec:WriteByte(buf, GetParchmentWireId(item.parchmentMedium))
            BinaryCodec:WriteStr(buf, item.parchmentTitle or "")
            BinaryCodec:WriteStr(buf, item.parchmentBody or "")
        end
    end
end

local function PackDialogueVampireAltBlock(buf, dialogues)
    BinaryCodec:WriteBitset(buf, dialogues, #dialogues, "vampireAltEnabled")
    for i = 1, #dialogues do
        local dlg = dialogues[i]
        if dlg.vampireAltEnabled == true then
            BinaryCodec:WriteStr(buf, dlg.vampireAltText or "")
        end
    end
end

local function PackDialogueCoordsBlock(buf, dialogues)
    local mapBits = {}
    local xyBits = {}
    for i = 1, #dialogues do
        local dlg = dialogues[i]
        mapBits[i] = math.floor(tonumber(dlg.mapId) or 0) > 0
        xyBits[i] = (tonumber(dlg.x) ~= nil or tonumber(dlg.y) ~= nil)
    end
    BinaryCodec:WriteBitset(buf, mapBits, #dialogues)
    BinaryCodec:WriteBitset(buf, xyBits, #dialogues)
    for i = 1, #dialogues do
        if mapBits[i] then
            BinaryCodec:WriteUVarint(buf, math.floor(tonumber(dialogues[i].mapId)))
        end
    end
    for i = 1, #dialogues do
        if xyBits[i] then
            BinaryCodec:WriteUInt16(buf, dialogues[i].x or 0)
            BinaryCodec:WriteUInt16(buf, dialogues[i].y or 0)
        end
    end
end

local function PackFlowBlock(buf, flow)
    BinaryCodec:WriteUVarint(buf, #flow)
    for _, step in ipairs(flow) do
        local kindCode = FLOW_KIND_CODE[step.kind]
        BinaryCodec:WriteUVarint(buf, (step.index * 4) + kindCode)
    end
end

local function PackTargetMapOverridesBlock(buf, targets, overrideBits)
    BinaryCodec:WriteByte(buf, 1)
    BinaryCodec:WriteBitset(buf, overrideBits, #targets)
    for i = 1, #targets do
        if overrideBits[i] then
            local target = targets[i]
            BinaryCodec:WriteUVarint(buf, math.floor(tonumber(target.mapId) or 0))
            BinaryCodec:WriteUVarint(buf, math.floor(tonumber(target.mapZoneId) or 0))
            BinaryCodec:WriteStr(buf, type(target.mapName) == "string" and target.mapName or "")
        end
    end
end

local function WriteExtFlags2Block(buf, ctx, state)
    BinaryCodec:WriteByte(buf, state.extFlags2)
    local quest = ctx.quest
    if state.parchmentEnabled then
        BinaryCodec:WriteByte(buf, GetParchmentWireId(quest.parchmentMedium))
    end
    if state.hasDlgParchments and #ctx.dialogues > 0 then
        PackParchmentItems(buf, ctx.dialogues)
    end
    if state.hasDlgVampireAlts and #ctx.dialogues > 0 then
        PackDialogueVampireAltBlock(buf, ctx.dialogues)
    end
    if state.hasDiscParchments and #ctx.discoveries > 0 then
        PackParchmentItems(buf, ctx.discoveries)
    end
    if state.hasDlgCoords and #ctx.dialogues > 0 then
        PackDialogueCoordsBlock(buf, ctx.dialogues)
    end
    if state.hasFlow then
        PackFlowBlock(buf, ctx.normalizedFlow)
    end
    if state.hasTargetMapOverrides then
        PackTargetMapOverridesBlock(buf, ctx.targets, state.targetMapOverrideBits)
    end
end

function Extensions.WriteExtensionBlocks(buf, ctx, state)
    if not state.hasExtFlags then return end
    BinaryCodec:WriteByte(buf, state.extFlags)
    if state.hasIcon then
        BinaryCodec:WriteStr(buf, state.icon)
    end
    if state.hasDiscReq then
        BinaryCodec:WriteBitset(buf, ctx.discoveries, #ctx.discoveries, "required")
    end
    if state.hasDlgReq then
        BinaryCodec:WriteBitset(buf, ctx.dialogues, #ctx.dialogues, "required")
    end
    if state.hasPoiFingerprints then
        PackPoiFingerprintBlock(buf, ctx.targets)
        PackPoiFingerprintBlock(buf, ctx.discoveries)
        PackPoiFingerprintBlock(buf, ctx.dialogues)
    end
    if state.hasDlgAnnouncements then
        PackAnnouncementsBlock(buf, ctx.dialogues)
    end
    if state.hasExtFlags2 then
        WriteExtFlags2Block(buf, ctx, state)
    end
end

local function UnpackRequiredBitsBlock(data, pos, len, items)
    local bits
    bits, pos = BinaryCodec:ReadBitset(data, pos, len, #items)
    if not bits then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    for i = 1, #items do
        items[i].required = (bits[i] == true)
    end
    return true, pos
end

local function UnpackIcon(data, pos, len, state)
    local rawIcon
    rawIcon, pos = BinaryCodec:ReadStr(data, pos, len)
    if not rawIcon then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    state.icon = Addon.QuestDraftStore and Addon.QuestDraftStore:NormalizeQuestIcon(rawIcon) or (rawIcon ~= "" and rawIcon or nil)
    return true, pos
end

local function UnpackPoiBlocks(data, pos, len, ctx)
    local okPoi
    okPoi, pos = UnpackPoiFingerprintBlock(data, pos, len, ctx.decodedTargets)
    if not okPoi then return nil, pos end
    okPoi, pos = UnpackPoiFingerprintBlock(data, pos, len, ctx.decodedDiscoveries)
    if not okPoi then return nil, pos end
    okPoi, pos = UnpackPoiFingerprintBlock(data, pos, len, ctx.decodedDialogues)
    if not okPoi then return nil, pos end
    return true, pos
end

local function UnpackAnnouncementsBlock(data, pos, len, dialogues)
    local msgBits
    msgBits, pos = BinaryCodec:ReadBitset(data, pos, len, #dialogues)
    if not msgBits then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    for i = 1, #dialogues do
        if msgBits[i] then
            local msg
            msg, pos = BinaryCodec:ReadStr(data, pos, len)
            if not msg then
                return nil, "ERR_IMPORT_INCOMPLETE_DATA"
            end
            dialogues[i].announcementMessage = msg
        end
    end
    return true, pos
end

local function UnpackItemParchmentsBlock(data, pos, len, items)
    local parchBits
    parchBits, pos = BinaryCodec:ReadBitset(data, pos, len, #items)
    if not parchBits then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    for i = 1, #items do
        if parchBits[i] then
            local wireId, pTitle, pBody
            wireId, pos = BinaryCodec:ReadByte(data, pos, len)
            pTitle, pos = BinaryCodec:ReadStr(data, pos, len)
            pBody, pos = BinaryCodec:ReadStr(data, pos, len)
            if not wireId or not pTitle or not pBody then
                return nil, "ERR_IMPORT_INCOMPLETE_DATA"
            end
            local item = items[i]
            item.parchmentEnabled = true
            item.parchmentMedium = (Addon.QuestDraftStore and Addon.QuestDraftStore.ResolveParchmentMediumByWireId)
                and Addon.QuestDraftStore:ResolveParchmentMediumByWireId(wireId)
                or "scroll"
            item.parchmentTitle = pTitle
            item.parchmentBody = pBody
        end
    end
    return true, pos
end

local function UnpackVampireAltsBlock(data, pos, len, dialogues)
    local vampBits
    vampBits, pos = BinaryCodec:ReadBitset(data, pos, len, #dialogues)
    if not vampBits then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    for i = 1, #dialogues do
        if vampBits[i] then
            local vText
            vText, pos = BinaryCodec:ReadStr(data, pos, len)
            if not vText then
                return nil, "ERR_IMPORT_INCOMPLETE_DATA"
            end
            dialogues[i].vampireAltEnabled = true
            dialogues[i].vampireAltText = vText
        end
    end
    return true, pos
end

local function UnpackDialogueCoordsBlock(data, pos, len, dialogues)
    local mapBits, xyBits
    mapBits, pos = BinaryCodec:ReadBitset(data, pos, len, #dialogues)
    if not mapBits then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    xyBits, pos = BinaryCodec:ReadBitset(data, pos, len, #dialogues)
    if not xyBits then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    for i = 1, #dialogues do
        if mapBits[i] then
            local dMapId
            dMapId, pos = BinaryCodec:ReadUVarint(data, pos, len)
            if not dMapId then
                return nil, "ERR_IMPORT_INCOMPLETE_DATA"
            end
            local mapped = math.floor(dMapId)
            dialogues[i].mapId = (mapped > 0) and mapped or nil
        end
    end
    for i = 1, #dialogues do
        if xyBits[i] then
            local dX, dY
            dX, pos = BinaryCodec:ReadUInt16(data, pos, len)
            dY, pos = BinaryCodec:ReadUInt16(data, pos, len)
            if not dX or not dY then
                return nil, "ERR_IMPORT_INCOMPLETE_DATA"
            end
            dialogues[i].x = dX
            dialogues[i].y = dY
        end
    end
    return true, pos
end

local function UnpackFlowBlock(data, pos, len, decodedFlow)
    local stepCount
    stepCount, pos = BinaryCodec:ReadUVarint(data, pos, len)
    if not stepCount then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    local floor = math.floor
    for _ = 1, stepCount do
        local packedStep
        packedStep, pos = BinaryCodec:ReadUVarint(data, pos, len)
        if not packedStep then
            return nil, "ERR_IMPORT_INCOMPLETE_DATA"
        end
        local kind = FLOW_CODE_KIND[packedStep % 4]
        local idx = floor(packedStep / 4)
        if not kind or idx < 1 then
            return nil, "ERR_IMPORT_INCOMPLETE_DATA"
        end
        table.insert(decodedFlow, { kind = kind, index = idx })
    end
    return true, pos
end

local function UnpackTargetMapOverridesBlock(data, pos, len, targets)
    local targetMapBits
    targetMapBits, pos = BinaryCodec:ReadBitset(data, pos, len, #targets)
    if not targetMapBits then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    local floor = math.floor
    for i = 1, #targets do
        if targetMapBits[i] then
            local oMapId, oMapZoneId, oMapName
            oMapId, pos = BinaryCodec:ReadUVarint(data, pos, len)
            oMapZoneId, pos = BinaryCodec:ReadUVarint(data, pos, len)
            oMapName, pos = BinaryCodec:ReadStr(data, pos, len)
            if not oMapId or not oMapZoneId or not oMapName then
                return nil, "ERR_IMPORT_INCOMPLETE_DATA"
            end
            local mappedId = floor(oMapId)
            local mappedZone = floor(oMapZoneId)
            targets[i].mapId = (mappedId > 0) and mappedId or nil
            targets[i].mapZoneId = (mappedZone > 0) and mappedZone or nil
            targets[i].mapName = (oMapName ~= "") and oMapName or nil
        end
    end
    return true, pos
end

local function UnpackExtFlags3Block(data, pos, len, ctx)
    local extFlags3
    extFlags3, pos = BinaryCodec:ReadByte(data, pos, len)
    if not extFlags3 then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    if (extFlags3 % 2) == 1 and #ctx.decodedTargets > 0 then
        return UnpackTargetMapOverridesBlock(data, pos, len, ctx.decodedTargets)
    end
    return true, pos
end

local function UnpackExtFlags2Block(data, pos, len, ctx, state)
    local extFlags2
    extFlags2, pos = BinaryCodec:ReadByte(data, pos, len)
    if not extFlags2 then
        return nil, "ERR_IMPORT_INCOMPLETE_DATA"
    end
    local floor = math.floor
    if (extFlags2 % 2) == 1 then
        state.allowCoop = true
    end
    if floor(extFlags2 / 2) % 2 == 1 then
        state.parchmentEnabled = true
        local wireId
        wireId, pos = BinaryCodec:ReadByte(data, pos, len)
        if not wireId then
            return nil, "ERR_IMPORT_INCOMPLETE_DATA"
        end
        if Addon.QuestDraftStore and Addon.QuestDraftStore.ResolveParchmentMediumByWireId then
            state.parchmentMedium = Addon.QuestDraftStore:ResolveParchmentMediumByWireId(wireId)
        end
    end
    if floor(extFlags2 / 4) % 2 == 1 and #ctx.decodedDialogues > 0 then
        local ok
        ok, pos = UnpackItemParchmentsBlock(data, pos, len, ctx.decodedDialogues)
        if not ok then return nil, pos end
    end
    if floor(extFlags2 / 8) % 2 == 1 and #ctx.decodedDialogues > 0 then
        local ok
        ok, pos = UnpackVampireAltsBlock(data, pos, len, ctx.decodedDialogues)
        if not ok then return nil, pos end
    end
    if floor(extFlags2 / 16) % 2 == 1 and #ctx.decodedDiscoveries > 0 then
        local ok
        ok, pos = UnpackItemParchmentsBlock(data, pos, len, ctx.decodedDiscoveries)
        if not ok then return nil, pos end
    end
    if floor(extFlags2 / 32) % 2 == 1 and #ctx.decodedDialogues > 0 then
        local ok
        ok, pos = UnpackDialogueCoordsBlock(data, pos, len, ctx.decodedDialogues)
        if not ok then return nil, pos end
    end
    if floor(extFlags2 / 64) % 2 == 1 then
        local ok
        ok, pos = UnpackFlowBlock(data, pos, len, state.decodedFlow)
        if not ok then return nil, pos end
    end
    if floor(extFlags2 / 128) % 2 == 1 then
        local ok
        ok, pos = UnpackExtFlags3Block(data, pos, len, ctx)
        if not ok then return nil, pos end
    end
    return true, pos
end

function Extensions.UnpackExtensionBlocks(data, pos, len, ctx, state)
    local floor = math.floor
    local modes = Addon.Constants.STEALTH_MODE
    if pos <= len then
        local extFlags, nextPos = BinaryCodec:ReadByte(data, pos, len)
        pos = nextPos or (pos + 1)
        if extFlags then
            if (extFlags % 2) == 1 then
                state.stealthMode = modes.REQUIRED
            end
            if floor(extFlags / 2) % 2 == 1 then
                local ok
                ok, pos = UnpackIcon(data, pos, len, state)
                if not ok then return nil, pos end
            end
            if floor(extFlags / 4) % 2 == 1 then
                state.sequentialDiscoveries = true
            end
            if floor(extFlags / 8) % 2 == 1 and #ctx.decodedDiscoveries > 0 then
                local ok
                ok, pos = UnpackRequiredBitsBlock(data, pos, len, ctx.decodedDiscoveries)
                if not ok then return nil, pos end
            end
            if floor(extFlags / 16) % 2 == 1 and #ctx.decodedDialogues > 0 then
                local ok
                ok, pos = UnpackRequiredBitsBlock(data, pos, len, ctx.decodedDialogues)
                if not ok then return nil, pos end
            end
            if floor(extFlags / 32) % 2 == 1 then
                local ok
                ok, pos = UnpackPoiBlocks(data, pos, len, ctx)
                if not ok then return nil, pos end
            end
            if floor(extFlags / 64) % 2 == 1 and #ctx.decodedDialogues > 0 then
                local ok
                ok, pos = UnpackAnnouncementsBlock(data, pos, len, ctx.decodedDialogues)
                if not ok then return nil, pos end
            end
            if floor(extFlags / 128) % 2 == 1 then
                local ok
                ok, pos = UnpackExtFlags2Block(data, pos, len, ctx, state)
                if not ok then return nil, pos end
            end
        end
    end
    return true, pos
end
