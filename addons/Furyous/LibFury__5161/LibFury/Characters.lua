-- Characters: "All characters" or "This character only" for an addon's settings, one piece for every
-- addon that offers the choice.

local L = LibFury

local CHAR_SKIP = { charSettings = true, version = true, dataVersion = true, moving = true }

local function CharCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, inner in pairs(value) do copy[key] = CharCopy(inner) end
    return copy
end

function L.Characters(T, shared, opts)
    opts = opts or {}
    -- The saved-settings object is a doorway to the real table: pairs() over it finds nothing.
    local meta = getmetatable(shared)
    local raw = meta and type(meta.__index) == "table" and meta.__index or shared
    local skip = {}
    for key in pairs(CHAR_SKIP) do skip[key] = true end
    local keep = opts.keep or {}
    for _, key in ipairs(keep) do skip[key] = true end
    local id = GetCurrentCharacterId()
    local own = shared.charSettings and shared.charSettings[id]
    if own then
        for _, key in ipairs(keep) do
            if raw[key] == nil then shared[key] = {} end
            own[key] = raw[key]
        end
    end
    local title = opts.title or ""

    local function Refresh()
        local panel = opts.panel and opts.panel()
        if panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
    end
    local function Copy(source)
        local copy = {}
        for key, value in pairs(source) do
            if not skip[key] then copy[key] = CharCopy(value) end
        end
        return copy
    end

    local chars = {}
    function chars.IsOwn() return own ~= nil end

    function chars.Set(perChar)
        if perChar == nil or perChar == (own ~= nil) then
            Refresh()
            return
        end
        if perChar then
            T.Confirm(GetString(SI_LIBFURY_CHAR_THIS), string.format(GetString(SI_LIBFURY_CHAR_OWN_TEXT), title),
                GetString(SI_LIBFURY_CHAR_SWITCH),
                function()
                    shared.charSettings = shared.charSettings or {}
                    shared.charSettings[id] = Copy(raw)
                    ReloadUI("ingame")
                end, Refresh)
        else
            T.Confirm(GetString(SI_LIBFURY_CHAR_ALL), GetString(SI_LIBFURY_CHAR_BACK_TEXT), GetString(SI_LIBFURY_CHAR_SWITCH),
                function()
                    if shared.charSettings then
                        shared.charSettings[id] = nil
                        if next(shared.charSettings) == nil then shared.charSettings = nil end
                    end
                    ReloadUI("ingame")
                end, Refresh)
        end
    end

    function chars.CopyToAll()
        if not own then return end
        T.Confirm(GetString(SI_LIBFURY_CHAR_COPY), GetString(SI_LIBFURY_CHAR_COPY_TEXT), GetString(SI_UI_ERROR_COPY),
            function()
                local gone = {}
                for key in pairs(raw) do
                    if not skip[key] and own[key] == nil then gone[#gone + 1] = key end
                end
                for _, key in ipairs(gone) do shared[key] = nil end
                for key, value in pairs(Copy(own)) do shared[key] = value end
                T.Chat(GetString(SI_LIBFURY_CHAR_COPIED))
            end)
    end

    function chars.Controls()
        return {
            { type = "dropdown", name = GetString(SI_LIBFURY_CHAR_FOR), tooltip = GetString(SI_LIBFURY_CHAR_FOR_TIP),
              choices = { GetString(SI_LIBFURY_CHAR_ALL), GetString(SI_LIBFURY_CHAR_THIS) }, choicesValues = { "all", "char" },
              getFunc = function() return own and "char" or "all" end,
              setFunc = function(value)
                  if value == "char" then chars.Set(true)
                  elseif value == "all" then chars.Set(false)
                  else chars.Set(nil) end
              end },
            { type = "button", name = GetString(SI_LIBFURY_CHAR_COPY), tooltip = GetString(SI_LIBFURY_CHAR_COPY_TIP),
              func = chars.CopyToAll, disabled = function() return own == nil end },
        }
    end

    return own or shared, chars
end
