BSCASynergy = BSCASynergy or {}
local BSCAS = BSCASynergy

-------------------------------------------------------------------------------
-- Optional LibGroupBroadcast preset sharing
--
-- Protocol IDs in LibGroupBroadcast are global. ID 260 is reserved for
-- BSCs-AdvancedSynergy / BSCASPresetShare in the LibGroupBroadcast ID registry.
-------------------------------------------------------------------------------
local LGB_PROTOCOL_ID = 260
local LGB_PROTOCOL_NAME = "BSCASPresetShare"
local LGB_HANDLER_NAME = "BSCs-AdvancedSynergy"
local LGB_HANDLER_SHORT_NAME = "BSCAS"
local LGB_PAYLOAD_VERSION = 1
local LGB_MAX_PRESET_NAME_BYTES = 80
local LGB_MAX_PAYLOAD_BYTES = 12000
local LGB_PENDING_TIMEOUT_MS = 10 * 60 * 1000
local LGB_LINK_TYPE = "BSCASPRESET"
local LGB_CONFIRM_DIALOG = "BSCAS_LGB_SHARED_PRESET_CONFIRM"
local SHARE_KIND_PRIORITY = "priority"
local SHARE_KIND_BLOCKING = "blocking"
local SHARE_KINDS = { SHARE_KIND_PRIORITY, SHARE_KIND_BLOCKING }

local function _copy(value)
    if ZO_DeepTableCopy then
        return ZO_DeepTableCopy(value)
    end
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = _copy(v) end
    return out
end

local function _clean_name(value, maxBytes)
    value = tostring(value or "")
    value = value:gsub("[%c]", " "):gsub("|", "")
    value = zo_strtrim(value)
    if value == "" then value = "Shared" end
    return string.sub(value, 1, maxBytes or LGB_MAX_PRESET_NAME_BYTES)
end

local function _sorted_keys_by_type(tbl, wantedType)
    local keys = {}
    for key, value in pairs(tbl or {}) do
        if type(key) == "string" and type(value) == wantedType then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    return keys
end

local function _schema_hash(boolKeys, numberKeys)
    local hash = 0
    local pos = 0
    local function add(text, typeMarker)
        local value = typeMarker .. ":" .. text .. ";"
        for i = 1, #value do
            pos = pos + 1
            hash = (hash + (string.byte(value, i) or 0) * pos) % 4294967296
        end
    end
    for _, key in ipairs(boolKeys) do add(key, "b") end
    for _, key in ipairs(numberKeys) do add(key, "n") end
    return hash
end

local function _u16(value)
    value = math.max(0, math.min(65535, math.floor(tonumber(value) or 0)))
    return string.char(math.floor(value / 256) % 256, value % 256)
end

local function _u32(value)
    value = math.floor(tonumber(value) or 0) % 4294967296
    return string.char(
        math.floor(value / 16777216) % 256,
        math.floor(value / 65536) % 256,
        math.floor(value / 256) % 256,
        value % 256
    )
end

local function _read_u16(data, pos)
    if pos + 1 > #data then return nil, pos end
    local a, b = string.byte(data, pos, pos + 1)
    return a * 256 + b, pos + 2
end

local function _read_u32(data, pos)
    if pos + 3 > #data then return nil, pos end
    local a, b, c, d = string.byte(data, pos, pos + 3)
    return a * 16777216 + b * 65536 + c * 256 + d, pos + 4
end

local function _read_bytes(data, pos, length)
    length = tonumber(length) or 0
    if length < 0 or pos + length - 1 > #data then return nil, pos end
    local out = string.sub(data, pos, pos + length - 1)
    return out, pos + length
end

local function _get_blocking_schema()
    -- Always use the current addon's canonical defaults. SavedVariables may
    -- contain legacy/removed keys from older versions and must not influence
    -- the wire schema or its hash.
    if type(BSCAS.GetBlockingShareSchemaTemplate) ~= "function" then return nil end
    local template = BSCAS:GetBlockingShareSchemaTemplate()
    if type(template) ~= "table" then return nil end

    local boolKeys = _sorted_keys_by_type(template, "boolean")
    local numberKeys = _sorted_keys_by_type(template, "number")
    return boolKeys, numberKeys, _schema_hash(boolKeys, numberKeys)
end

-- Compact blocking payload:
-- version(1), schemaHash(4), boolCount(2), numberCount(2), packed bools,
-- then each number as len(1) + ASCII representation. Key names are omitted and
-- reconstructed from the deterministic local schema to keep bandwidth low.
local function _encode_blocking_preset(preset)
    if type(preset) ~= "table" then return nil, "invalid_preset" end
    local boolKeys, numberKeys, schemaHash = _get_blocking_schema()
    if not boolKeys then return nil, "missing_schema" end
    if #boolKeys > 65535 or #numberKeys > 65535 then return nil, "schema_too_large" end

    local out = {
        string.char(LGB_PAYLOAD_VERSION),
        _u32(schemaHash),
        _u16(#boolKeys),
        _u16(#numberKeys),
    }

    local byteValue, bitIndex = 0, 0
    for _, key in ipairs(boolKeys) do
        if preset[key] == true then
            byteValue = byteValue + 2 ^ bitIndex
        end
        bitIndex = bitIndex + 1
        if bitIndex == 8 then
            out[#out + 1] = string.char(byteValue)
            byteValue, bitIndex = 0, 0
        end
    end
    if bitIndex > 0 then out[#out + 1] = string.char(byteValue) end

    for _, key in ipairs(numberKeys) do
        local value = preset[key]
        if type(value) ~= "number" then return nil, "invalid_number" end
        local text = tostring(value)
        if #text > 255 then return nil, "number_too_long" end
        out[#out + 1] = string.char(#text)
        out[#out + 1] = text
    end

    local payload = table.concat(out)
    if #payload > LGB_MAX_PAYLOAD_BYTES then return nil, "payload_too_large" end
    return payload
end

local function _decode_blocking_preset(payload)
    if type(payload) ~= "string" or #payload < 9 or #payload > LGB_MAX_PAYLOAD_BYTES then
        return nil, "invalid_payload"
    end

    local pos = 1
    local version = string.byte(payload, pos)
    pos = pos + 1
    if version ~= LGB_PAYLOAD_VERSION then return nil, "version" end

    local schemaHash
    schemaHash, pos = _read_u32(payload, pos)
    local boolCount
    boolCount, pos = _read_u16(payload, pos)
    local numberCount
    numberCount, pos = _read_u16(payload, pos)
    if not schemaHash or not boolCount or not numberCount then return nil, "truncated" end

    local boolKeys, numberKeys, localHash = _get_blocking_schema()
    if not boolKeys then return nil, "missing_schema" end
    if schemaHash ~= localHash or boolCount ~= #boolKeys or numberCount ~= #numberKeys then
        return nil, "schema_mismatch"
    end

    local result = {}
    local boolBytes = math.ceil(boolCount / 8)
    local packed
    packed, pos = _read_bytes(payload, pos, boolBytes)
    if not packed then return nil, "truncated_bools" end

    for i, key in ipairs(boolKeys) do
        local byteIndex = math.floor((i - 1) / 8) + 1
        local bitIndex = (i - 1) % 8
        local byteValue = string.byte(packed, byteIndex) or 0
        result[key] = (math.floor(byteValue / (2 ^ bitIndex)) % 2) == 1
    end

    for _, key in ipairs(numberKeys) do
        if pos > #payload then return nil, "truncated_numbers" end
        local length = string.byte(payload, pos)
        pos = pos + 1
        local text
        text, pos = _read_bytes(payload, pos, length)
        if not text then return nil, "truncated_number" end
        local value = tonumber(text)
        if value == nil then return nil, "invalid_number" end
        result[key] = value
    end

    if pos ~= #payload + 1 then return nil, "trailing_data" end
    return result
end

-- Compact priority payload:
-- version(1), groupCount(1), then per group:
-- nameLength(1), name, synergyCount(2), abilityId(4) * count.
local function _encode_priority_preset(preset)
    if type(preset) ~= "table" then return nil, "invalid_preset" end
    local groups = preset.groups or {}
    if #groups > 25 then return nil, "too_many_groups" end

    local out = { string.char(LGB_PAYLOAD_VERSION), string.char(#groups) }
    for groupIndex, group in ipairs(groups) do
        local groupName = _clean_name(group.name or ("Group " .. groupIndex), 80)
        if #groupName > 255 then groupName = string.sub(groupName, 1, 255) end
        out[#out + 1] = string.char(#groupName)
        out[#out + 1] = groupName

        local synergies = group.synergies or {}
        if #synergies > 65535 then return nil, "too_many_synergies" end
        out[#out + 1] = _u16(#synergies)
        for _, abilityId in ipairs(synergies) do
            abilityId = tonumber(abilityId)
            if not abilityId or abilityId < 0 or abilityId > 4294967295 then
                return nil, "invalid_synergy"
            end
            out[#out + 1] = _u32(abilityId)
        end
    end

    local payload = table.concat(out)
    if #payload > LGB_MAX_PAYLOAD_BYTES then return nil, "payload_too_large" end
    return payload
end

local function _decode_priority_preset(payload)
    if type(payload) ~= "string" or #payload < 2 or #payload > LGB_MAX_PAYLOAD_BYTES then
        return nil, "invalid_payload"
    end

    local pos = 1
    local version = string.byte(payload, pos)
    pos = pos + 1
    if version ~= LGB_PAYLOAD_VERSION then return nil, "version" end

    local groupCount = string.byte(payload, pos)
    pos = pos + 1
    if not groupCount or groupCount > 25 then return nil, "groups" end

    local preset = { groups = {} }
    for groupIndex = 1, groupCount do
        if pos > #payload then return nil, "truncated_group" end
        local nameLength = string.byte(payload, pos)
        pos = pos + 1
        local groupName
        groupName, pos = _read_bytes(payload, pos, nameLength)
        if not groupName then return nil, "truncated_name" end
        groupName = _clean_name(groupName, 80)

        local synergyCount
        synergyCount, pos = _read_u16(payload, pos)
        if not synergyCount then return nil, "truncated_count" end

        local group = { name = groupName, synergies = {} }
        for i = 1, synergyCount do
            local abilityId
            abilityId, pos = _read_u32(payload, pos)
            if not abilityId then return nil, "truncated_synergy" end
            group.synergies[i] = abilityId
        end
        preset.groups[groupIndex] = group
    end

    if pos ~= #payload + 1 then return nil, "trailing_data" end
    return preset
end

local function _make_unique_name(collection, baseName)
    baseName = _clean_name(baseName, 50)
    if not collection[baseName] then return baseName end

    local candidate = baseName .. " (Shared)"
    if not collection[candidate] then return candidate end

    for i = 2, 99 do
        candidate = string.format("%s (Shared %d)", baseName, i)
        if not collection[candidate] then return candidate end
    end
    return string.format("%s (%d)", baseName, GetTimeStamp() % 1000000)
end

local function _sender_name(unitTag)
    local displayName = GetUnitDisplayName and GetUnitDisplayName(unitTag)
    if displayName and displayName ~= "" then return displayName end
    local unitName = GetUnitName and GetUnitName(unitTag)
    if unitName and unitName ~= "" then return unitName end
    return "group"
end

local function _make_token()
    local stamp = GetTimeStamp and GetTimeStamp() or 0
    return tostring(stamp % 1000000) .. tostring(math.random(100000, 999999))
end

local function _chat_message(text)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
        CHAT_ROUTER:AddSystemMessage(text)
    elseif d then
        d(text)
    end
end

local function _received_error(kind, sender, reason)
    local label = kind == SHARE_KIND_BLOCKING and "Blocking" or "Priority"
    if reason == "schema_mismatch" then
        _chat_message(string.format(
            "|cFF6666[BSCs-AS]|r %s preset from %s uses a different Blocking schema/addon version and cannot be imported.",
            label, sender
        ))
    else
        _chat_message(string.format(
            "|cFF6666[BSCs-AS]|r Received invalid %s preset data from %s (%s).",
            label, sender, tostring(reason or "unknown")
        ))
    end
end

local function _register_shared_preset_dialog()
    if BSCAS._lgbShareDialogRegistered then return end
    BSCAS._lgbShareDialogRegistered = true

    ZO_Dialogs_RegisterCustomDialog(LGB_CONFIRM_DIALOG, {
        canQueue = false,
        title = {
            text = SI_SYNERGY_SHARE_DIALOG_TITLE,
        },
        mainText = {
            text = SI_SYNERGY_SHARE_DIALOG_TEXT,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function(dialog)
                    local data = dialog and dialog.data
                    if data and data.token then
                        BSCAS:AcceptSharedPreset(data.token)
                    end
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })
end

local function _show_shared_preset_dialog(token, pending)
    if IsUnitInCombat and IsUnitInCombat("player") then return end
    if not ZO_Dialogs_ShowPlatformDialog then return end

    _register_shared_preset_dialog()
    local label = pending.kind == SHARE_KIND_BLOCKING and "Blocking" or "Priority"
    ZO_Dialogs_ShowPlatformDialog(LGB_CONFIRM_DIALOG, {
        token = token,
        kind = pending.kind,
        name = pending.name,
        sender = pending.sender,
    }, {
        mainTextParams = { label, pending.name, pending.sender },
    })
end

local function _on_received_preset(unitTag, data)
    if AreUnitsEqual and AreUnitsEqual("player", unitTag) then return end
    if type(data) ~= "table" then return end

    local kind = data.kind
    local presetName = _clean_name(data.name, LGB_MAX_PRESET_NAME_BYTES)
    local payload = data.payload
    local decoded, err

    if kind == SHARE_KIND_PRIORITY then
        decoded, err = _decode_priority_preset(payload)
    elseif kind == SHARE_KIND_BLOCKING then
        decoded, err = _decode_blocking_preset(payload)
    else
        return
    end

    local sender = _sender_name(unitTag)
    if not decoded then
        _received_error(kind, sender, err)
        return
    end

    local token = _make_token()
    BSCAS._lgbPendingPresets = BSCAS._lgbPendingPresets or {}
    BSCAS._lgbPendingPresets[token] = {
        kind = kind,
        name = presetName,
        data = decoded,
        sender = sender,
        receivedAt = GetGameTimeMilliseconds(),
    }

    local linkText = GetString(SI_SYNERGY_SHARE_CLICK_ADD)
    local link = ZO_LinkHandler_CreateLink(linkText, nil, LGB_LINK_TYPE, token)
    local label = kind == SHARE_KIND_BLOCKING and "Blocking" or "Priority"
    _chat_message(string.format(
        "|c00FF00[BSCs-AS]|r %s preset '%s' from %s - %s",
        label, presetName, sender, link
    ))

    -- Outside combat, also offer an immediate confirmation dialog. In combat
    -- we intentionally keep only the chat link so no popup interrupts play.
    _show_shared_preset_dialog(token, BSCAS._lgbPendingPresets[token])
end

function BSCAS:CanSharePresetsViaLGB()
    local protocol = self._lgbPresetProtocol
    if not protocol then return false end
    if not IsUnitGrouped("player") then return false end
    if protocol.IsEnabled and not protocol:IsEnabled() then return false end
    return true
end

function BSCAS:GetPresetShareTooltip()
    local base = GetString(SI_SYNERGY_NAME_PRE_SHARE_TIP)
    if not LibGroupBroadcast then
        return base .. "\n\n|cFF6666" .. GetString(SI_SYNERGY_SHARE_LGB_MISSING) .. "|r"
    end
    if not self._lgbPresetProtocol then
        return base .. "\n\n|cFF6666" .. GetString(SI_SYNERGY_SHARE_LGB_INIT_FAILED) .. "|r"
    end
    if not IsUnitGrouped("player") then
        return base .. "\n\n|cFFCC66" .. GetString(SI_SYNERGY_SHARE_NOT_GROUPED) .. "|r"
    end
    if self._lgbPresetProtocol.IsEnabled and not self._lgbPresetProtocol:IsEnabled() then
        return base .. "\n\n|cFFCC66" .. GetString(SI_SYNERGY_SHARE_LGB_DISABLED) .. "|r"
    end
    return base
end

local function _send_preset(kind, presetName, preset)
    local protocol = BSCAS._lgbPresetProtocol
    if not protocol then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, GetString(SI_SYNERGY_SHARE_LGB_MISSING))
        return false
    end
    if not IsUnitGrouped("player") then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, GetString(SI_SYNERGY_SHARE_NOT_GROUPED))
        return false
    end
    if protocol.IsEnabled and not protocol:IsEnabled() then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, GetString(SI_SYNERGY_SHARE_LGB_DISABLED))
        return false
    end

    local payload, err
    if kind == SHARE_KIND_PRIORITY then
        payload, err = _encode_priority_preset(preset)
    else
        payload, err = _encode_blocking_preset(preset)
    end
    if not payload then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK,
            "BSCs-AS: Could not serialize preset (" .. tostring(err) .. ").")
        return false
    end

    local cleanName = _clean_name(presetName, LGB_MAX_PRESET_NAME_BYTES)
    local ok = protocol:Send({
        kind = kind,
        name = cleanName,
        payload = payload,
    }, {
        isRelevantInCombat = false,
        replaceQueuedMessages = false,
    })

    if not ok then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "BSCs-AS: LibGroupBroadcast could not queue the preset.")
        return false
    end

    local label = kind == SHARE_KIND_BLOCKING and "Blocking" or "Priority"
    _chat_message(string.format(
        "|c00FF00[BSCs-AS]|r %s preset '%s' queued for group sharing via LibGroupBroadcast.",
        label, cleanName
    ))
    return true
end

function BSCAS:SharePrioPreset(presetName)
    local presets = self.SV_acc and self.SV_acc.PRIO_PRESETS
    local preset = presets and presets[presetName]
    if not preset then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "BSCs-AS: Priority preset not found.")
        return false
    end
    return _send_preset(SHARE_KIND_PRIORITY, presetName, preset)
end

function BSCAS:ShareBlockingPreset(presetName)
    local presets = self.SV_acc and self.SV_acc.SETTING
    local preset = presets and presets[presetName]
    if not preset then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "BSCs-AS: Blocking preset not found.")
        return false
    end
    return _send_preset(SHARE_KIND_BLOCKING, presetName, preset)
end

function BSCAS:AcceptSharedPreset(token)
    token = tostring(token or "")
    local pending = self._lgbPendingPresets and self._lgbPendingPresets[token]
    if not pending then
        _chat_message("|cFFAA00[BSCs-AS]|r This shared preset is no longer available.")
        return false
    end
    self._lgbPendingPresets[token] = nil

    if pending.kind == SHARE_KIND_PRIORITY then
        self.SV_acc.PRIO_PRESETS = self.SV_acc.PRIO_PRESETS or {}
        local targetName = _make_unique_name(self.SV_acc.PRIO_PRESETS, pending.name)
        self.SV_acc.PRIO_PRESETS[targetName] = _copy(pending.data)
        self:PrioUpdateCombobox()
        self:ApplyPrioPreset(targetName)
        _chat_message(string.format(
            "|c00FF00[BSCs-AS]|r Added and applied Priority preset '%s' from %s.",
            targetName, pending.sender
        ))
        return true
    end

    if pending.kind == SHARE_KIND_BLOCKING then
        self.SV_acc.SETTING = self.SV_acc.SETTING or {}
        local targetName = _make_unique_name(self.SV_acc.SETTING, pending.name)
        self.SV_acc.SETTING[targetName] = _copy(pending.data)
        self.SV.SELECTED_PRESET = targetName
        if self.BlockUpdateCombobox then self:BlockUpdateCombobox() end
        self.LoadSetting(targetName)
        _chat_message(string.format(
            "|c00FF00[BSCs-AS]|r Added and applied Blocking preset '%s' from %s.",
            targetName, pending.sender
        ))
        return true
    end

    return false
end

local function _on_shared_preset_link(link, button, text, color, linkType, token)
    if linkType ~= LGB_LINK_TYPE then return end
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return true end
    BSCAS:AcceptSharedPreset(token)
    return true
end

function BSCAS:InitGroupBroadcastSharing()
    self._lgbPendingPresets = self._lgbPendingPresets or {}
    _register_shared_preset_dialog()

    if LINK_HANDLER and not self._lgbShareLinkRegistered then
        self._lgbShareLinkRegistered = true
        LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_CLICKED_EVENT, _on_shared_preset_link)
        LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, _on_shared_preset_link)
    end

    EVENT_MANAGER:RegisterForEvent("BSCAS_LGBPresetDialogCombat", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if inCombat and ZO_Dialogs_IsShowing and ZO_Dialogs_IsShowing(LGB_CONFIRM_DIALOG) then
            ZO_Dialogs_ReleaseDialog(LGB_CONFIRM_DIALOG)
        end
    end)

    EVENT_MANAGER:RegisterForUpdate("BSCAS_LGBPresetCleanup", 30000, function()
        local now = GetGameTimeMilliseconds()
        for token, pending in pairs(BSCAS._lgbPendingPresets or {}) do
            if now - (pending.receivedAt or now) > LGB_PENDING_TIMEOUT_MS then
                BSCAS._lgbPendingPresets[token] = nil
            end
        end
    end)

    local LGB = LibGroupBroadcast
	if not LGB
		or type(LGB.RegisterHandler) ~= "function"
		or type(LGB.CreateEnumField) ~= "function"
		or type(LGB.CreateStringField) ~= "function"
	then
		return false
	end

	local handler = LGB:RegisterHandler( LGB_HANDLER_NAME, LGB_HANDLER_SHORT_NAME)

	if not handler then return false end

	handler:SetDisplayName("BSC's Advanced Synergy")
	handler:SetDescription("Shares Advanced Synergy Priority and Blocking presets with group members.")

	local protocol = handler:DeclareProtocol(LGB_PROTOCOL_ID, LGB_PROTOCOL_NAME)

	if not protocol then return false end

	protocol:SetDisplayName("Advanced Synergy Preset Sharing")
	protocol:SetDescription("Shares Priority and Blocking presets on explicit user request.")

	protocol:AddField(
		LGB.CreateEnumField("kind", SHARE_KINDS)
	)

	protocol:AddField(LGB.CreateStringField("name", {
		minLength = 1,
		maxLength = LGB_MAX_PRESET_NAME_BYTES,
	}))

	protocol:AddField(LGB.CreateStringField("payload", {
		minLength = 1,
		maxLength = LGB_MAX_PAYLOAD_BYTES,
	}))

	protocol:OnData(_on_received_preset)

	if not protocol:Finalize({
		isRelevantInCombat = false,
		replaceQueuedMessages = false,
	}) then
		self:PrintDebug("LibGroupBroadcast protocol finalization failed.")
		return false
	end

	self._lgbPresetProtocol = protocol
	return true
end
