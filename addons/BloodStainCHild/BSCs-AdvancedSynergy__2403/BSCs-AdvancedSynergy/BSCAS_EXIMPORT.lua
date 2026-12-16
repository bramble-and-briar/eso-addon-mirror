BSCASynergy = BSCASynergy or {}
local BSCAS = BSCASynergy

local function _escape_str(s)
    -- einfache Escapes für Lua-Stringliteral
    s = tostring(s or "")
    s = s:gsub("\\", "\\\\"):gsub("\"", "\\\"")
    return s
end

local function _val_lit(v)
  local t = type(v)
  if t == "boolean" or t == "number" then return tostring(v) end
  if t == "string" then return "\"" .. _escape_str(v) .. "\"" end
  return "nil"
end

local function _spairs(t)
  local keys = {}
  for k in pairs(t) do keys[#keys+1] = k end
  table.sort(keys)
  local i = 0
  return function()
    i = i + 1
    local k = keys[i]
    if k ~= nil then return k, t[k] end
  end
end


------------------------------------------------------------
-- Base64 (ESO-kompatibel, ohne Bitoperatoren)
------------------------------------------------------------
local function base64enc(data)
    local b = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
    local s = {}
    local len = #data
    local i = 1
    while i <= len do
        local a = string.byte(data, i) or 0
        local b1 = string.byte(data, i + 1) or 0
        local c = string.byte(data, i + 2) or 0
        local n = a * 65536 + b1 * 256 + c

        local n1 = math.floor(n / 262144) % 64 + 1
        local n2 = math.floor(n / 4096) % 64 + 1
        local n3 = math.floor(n / 64) % 64 + 1
        local n4 = (n % 64) + 1

        table.insert(s, b:sub(n1, n1) .. b:sub(n2, n2) .. b:sub(n3, n3) .. b:sub(n4, n4))
        i = i + 3
    end

    local r = len % 3
    if r == 1 then
        s[#s] = s[#s]:sub(1, 2) .. "=="
    elseif r == 2 then
        s[#s] = s[#s]:sub(1, 3) .. "="
    end
    return table.concat(s)
end

local function base64dec(data)
    local b = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
    if type(data) ~= "string" or #data > 360000 then return nil end
    local clean = data:gsub("%s", "")
    if #clean == 0 or #clean % 4 ~= 0 or not clean:match("^[A-Za-z0-9+/]*=?=?$") then
        return nil
    end
    local t = {}
    local i = 1

    while i <= #clean do
        local c1 = clean:sub(i, i)
        local c2 = clean:sub(i + 1, i + 1)
        local c3 = clean:sub(i + 2, i + 2)
        local c4 = clean:sub(i + 3, i + 3)

        local n1 = (b:find(c1, 1, true) or 1) - 1
        local n2 = (b:find(c2, 1, true) or 1) - 1
        local n3 = c3 == "=" and 0 or ((b:find(c3, 1, true) or 1) - 1)
        local n4 = c4 == "=" and 0 or ((b:find(c4, 1, true) or 1) - 1)

        local n = n1 * 262144 + n2 * 4096 + n3 * 64 + n4
        local a = math.floor(n / 65536)
        local b2 = math.floor((n % 65536) / 256)
        local c = n % 256

        table.insert(t, string.char(a))
        if c3 ~= "=" then table.insert(t, string.char(b2)) end
        if c4 ~= "=" then table.insert(t, string.char(c)) end

        i = i + 4
    end

    return table.concat(t)
end

-- Reads only the table literals produced by the preset exporters.
local function parsePresetLiteral(text)
    if type(text) ~= "string" or #text > 262144 then return nil end
    local pos, len, count = 1, #text, 0
    local function skip()
        local _, last = text:find("^%s*", pos)
        pos = last + 1
    end
    local function take(char)
        skip()
        if text:sub(pos, pos) ~= char then return false end
        pos = pos + 1
        return true
    end
    local function readString()
        if not take('"') then return nil end
        local parts = {}
        local start = pos
        while pos <= len do
            local c = text:sub(pos, pos)
            if c == '"' then
                parts[#parts + 1] = text:sub(start, pos - 1)
                pos = pos + 1
                return table.concat(parts)
            elseif c == "\\" then
                parts[#parts + 1] = text:sub(start, pos - 1)
                local esc = text:sub(pos + 1, pos + 1)
                if esc ~= '"' and esc ~= "\\" then return nil end
                parts[#parts + 1] = esc
                pos = pos + 2
                start = pos
            else
                pos = pos + 1
            end
        end
        return nil
    end
    local readValue
    local function readTable(depth)
        if depth > 8 or not take("{") then return nil, false end
        local result, seen, index = {}, {}, 1
        if take("}") then return result, true end
        while pos <= len do
            skip()
            local key, last = text:match("^([%a_][%w_]*)()", pos)
            if key then
                local saved = pos
                pos = last
                if not take("=") then key, pos = nil, saved end
            end
            if not key then key, index = index, index + 1 end
            if seen[key] then return nil, false end
            seen[key] = true
            local value, ok = readValue(depth + 1)
            if not ok then return nil, false end
            result[key] = value
            if take("}") then return result, true end
            if not take(",") then return nil, false end
            if take("}") then return result, true end
        end
        return nil, false
    end
    readValue = function(depth)
        count = count + 1
        if count > 32768 or depth > 8 then return nil, false end
        skip()
        local c = text:sub(pos, pos)
        if c == "{" then return readTable(depth) end
        if c == '"' then
            local value = readString()
            return value, value ~= nil
        end
        local word, last = text:match("^([%a_][%w_]*)()", pos)
        if word then
            pos = last
            if word == "true" then return true, true end
            if word == "false" then return false, true end
            if word == "nil" then return nil, true end
            return nil, false
        end
        local token, nextPos = text:match("^([%+%-%.%d][%d%.eE%+%-]*)()", pos)
        if not token then return nil, false end
        local number = tonumber(token)
        if not number or number ~= number or math.abs(number) == math.huge then
            return nil, false
        end
        pos = nextPos
        return number, true
    end
    local result, ok = readValue(1)
    skip()
    if not ok or type(result) ~= "table" or pos <= len then return nil end
    return result
end

local function isArray(value)
    if type(value) ~= "table" then return false end
    local count, maxIndex = 0, 0
    for k in pairs(value) do
        if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end
        count = count + 1
        if k > maxIndex then maxIndex = k end
    end
    return count == maxIndex
end

-- Blocking
local function _deserialize_settings_from_lua_table(luaText)
    local tbl = parsePresetLiteral(luaText)
    if not tbl or tbl.version ~= 2 or type(tbl.settings) ~= "table" then
        return nil, "bad_hdr"
    end
    for k, v in pairs(tbl.settings) do
        local kind = type(v)
        if type(k) ~= "string" or (kind ~= "boolean" and kind ~= "number" and kind ~= "string") then
            return nil, "bad_setting"
        end
    end
    return tbl
end

-- Baut eine "Whitelist + erwartete Typen" aus dem aktuellen Preset
local function _build_schema_from_dest(dest)
  local schema = {}
  for k, v in pairs(dest) do schema[k] = type(v) end
  return schema
end

-- Neuer Export -------------------------------------------------------
-- Neuer Export: sortiert, Base64 eines Lua-Tabellenliterals
function BSCAS:ExportBlocked()
  local presetName = self.SV.SELECTED_PRESET
  local dest = self.SV_acc and self.SV_acc.SETTING and self.SV_acc.SETTING[presetName]
  if not dest then
    CHAT_ROUTER:AddSystemMessage("|cFF0000[AdvancedSynergy]|r Preset not found.")
    return
  end

  local buf = {}
  buf[#buf+1] = "{version=2,preset=\"" .. _escape_str(presetName) .. "\",settings={"
  local first = true
  for k, v in _spairs(dest) do
    if not first then buf[#buf+1] = "," end
    first = false
    buf[#buf+1] = k .. "=" .. _val_lit(v)
  end
  buf[#buf+1] = "}}"

  return base64enc(table.concat(buf))
end

-- Neuer Import: v2 bevorzugt, altes /key=value/ als Fallback
function BSCAS:ImportBlocked(text)
  if type(text) ~= "string" or text == "" or #text > 360000 then
    CHAT_ROUTER:AddSystemMessage("|cFF0000[AdvancedSynergy]|r Empty import.")
    return false
  end

  local presetName = self.SV.SELECTED_PRESET
  local dest = self.SV_acc and self.SV_acc.SETTING and self.SV_acc.SETTING[presetName]
  if not dest then
    CHAT_ROUTER:AddSystemMessage("|cFF0000[AdvancedSynergy]|r Preset not found.")
    return false
  end
  local schema = _build_schema_from_dest(self:GetBlockingShareSchemaTemplate())

  -- 1) Neuer Container (Base64 + Lua-Table)
  do
    local decoded = base64dec(text or "")
    if decoded and decoded ~= "" then
      local data = _deserialize_settings_from_lua_table(decoded)
      if data and data.settings then
        for k, v in pairs(data.settings) do
          local expected = schema[k]
          if expected then
            local vt = type(v)
            if vt == expected then
              dest[k] = v
            elseif expected == "number" and (vt == "string" and tonumber(v)) then
              local n = tonumber(v)
              if n == n and math.abs(n) ~= math.huge then dest[k] = n end
            elseif expected == "boolean" then
              if vt == "string" then
                local s = v:lower()
                if s == "true" or s == "1" then dest[k] = true
                elseif s == "false" or s == "0" then dest[k] = false end
              elseif vt == "number" then
                dest[k] = (v ~= 0)
              end
            elseif expected == "string" then
              dest[k] = tostring(v)
            end
          end -- unbekannte Keys werden ignoriert
        end
        self.UpdateSetting()
        CHAT_ROUTER:AddSystemMessage("|c00FF00[AdvancedSynergy]|r Settings imported (v2).")
        return true
      end
    end
  end

  -- 2) Legacy-Format: /key=value/
  local matched = false
  for key, value in string.gmatch(text, "/(.-)=(.-)/") do
    local expected = schema[key]
    if expected then
      if expected == "boolean" then
        local s = tostring(value):lower()
        if s == "true" or s == "1" then dest[key], matched = true, true
        elseif s == "false" or s == "0" then dest[key], matched = false, true end
      elseif expected == "number" then
        local n = tonumber(value)
        if n and n == n and math.abs(n) ~= math.huge then dest[key], matched = n, true end
      else
        dest[key], matched = value, true
      end
    end
  end
  if matched then
    self.UpdateSetting()
    CHAT_ROUTER:AddSystemMessage("|c00FF00[AdvancedSynergy]|r Settings imported (legacy).")
    return true
  end

  CHAT_ROUTER:AddSystemMessage("|cFF0000[AdvancedSynergy]|r Invalid import string.")
  return false
end

-- Priority System
------------------------------------------------------------
-- Hilfsfunktionen: Escape & (De-)Serialisierung als Lua-Table
------------------------------------------------------------
-- Baut ein Lua-Tabellenliteral (als String) aus einem Preset
local function _serialize_preset_to_lua_table(presetName, preset)
    local out = {}
    table.insert(out, "{version=1,name=\"" .. _escape_str(presetName) .. "\",groups={")

    local groups = preset.groups or {}
    for gi, g in ipairs(groups) do
        local gname = g.name or ("Group " .. gi)
        local guid  = tonumber(g.uid or 0) or 0
        table.insert(out, "{uid=" .. tostring(guid) .. ",name=\"" .. _escape_str(gname) .. "\",synergies={")
        local syn = g.synergies or {}
        for si, id in ipairs(syn) do
            table.insert(out, tostring(tonumber(id) or 0))
            if si < #syn then table.insert(out, ",") end
        end
        table.insert(out, "}}")
        if gi < #groups then table.insert(out, ",") end
    end

    table.insert(out, "}}")
    return table.concat(out)
end

-- Priority
local function _deserialize_preset_from_lua_table(luaText)
    local tbl = parsePresetLiteral(luaText)
    if not tbl or tbl.version ~= 1 or type(tbl.name) ~= "string" or not isArray(tbl.groups) then
        return nil, "bad_header"
    end
    for i, g in ipairs(tbl.groups) do
        if type(g) ~= "table" or type(g.name) ~= "string" then return nil, "bad_group" end
        if g.uid ~= nil and (type(g.uid) ~= "number" or g.uid < 0 or g.uid % 1 ~= 0) then
            return nil, "bad_uid"
        end
        if g.synergies == nil then g.synergies = {} end
        if not isArray(g.synergies) then return nil, "bad_synergies" end
        for si, v in ipairs(g.synergies) do
            local n = tonumber(v)
            if not n or n < 1 or n > 4294967295 or n % 1 ~= 0 then return nil, "bad_synergy_id" end
            g.synergies[si] = n
        end
    end
    return tbl
end

------------------------------------------------------------
-- Export: nutzt _serialize_preset_to_lua_table + base64enc
------------------------------------------------------------
function BSCAS:ExportPrioPreset(presetName)
    local preset = self.SV_acc and self.SV_acc.PRIO_PRESETS and self.SV_acc.PRIO_PRESETS[presetName]
    if not preset then
        CHAT_ROUTER:AddSystemMessage("|cFF0000Preset not found.|r")
        return
    end
    local luaLiteral = _serialize_preset_to_lua_table(presetName, preset)
    local encoded = base64enc(luaLiteral)
    return encoded
end

------------------------------------------------------------
-- Import: base64dec + _deserialize_preset_from_lua_table
-- Überschreibt das aktuell gewählte PRIO-Preset
------------------------------------------------------------
function BSCAS:ImportPrioPreset(encodedText)
    if not encodedText or encodedText == "" then
        CHAT_ROUTER:AddSystemMessage("|cFF0000[AdvancedSynergy]|r Invalid data.")
        return false
    end

    local decoded = base64dec(encodedText)
    if not decoded or decoded == "" then
        CHAT_ROUTER:AddSystemMessage("|cFF0000[AdvancedSynergy]|r Decode error.")
        return false
    end

    local data, perr = _deserialize_preset_from_lua_table(decoded)
    if not data then
        CHAT_ROUTER:AddSystemMessage("|cFF0000[AdvancedSynergy]|r Invalid preset data.")
        if perr then d("|c999999Decode error: " .. tostring(perr)) end
        return false
    end

    -- Ziel: aktuell ausgewähltes Preset überschreiben
    self.SV_acc = self.SV_acc or {}
    self.SV_acc.PRIO_PRESETS = self.SV_acc.PRIO_PRESETS or {}

    local targetName = self.SV and self.SV.SELECTED_PRIO_PRESET
    if not targetName or targetName == "" then
        -- Fallback: Name aus Import oder generierter Name
        targetName = data.name or ("Imported_" .. tostring(GetTimeStamp() % 1000000))
    end

    -- Nur die erwartete Struktur übernehmen (vollständiges Überschreiben)
    local imported = { groups = {} }
    for i, g in ipairs(data.groups or {}) do
        imported.groups[i] = {
            name = g.name or ("Group " .. i),
            uid = tonumber(g.uid or 0) or 0,
            synergies = ZO_DeepTableCopy(g.synergies or {}),
        }
    end

    -- Überschreiben
    self.SV_acc.PRIO_PRESETS[targetName] = imported
    -- UI aktualisieren & angewählte Auswahl beibehalten
    self:PrioUpdateCombobox()
    self:ApplyPrioPreset(targetName)

    CHAT_ROUTER:AddSystemMessage(zo_strformat("|c00FF00[AdvancedSynergy]|r Preset '<<1>>' was overwritten by imported data.", targetName))
    return true
end
