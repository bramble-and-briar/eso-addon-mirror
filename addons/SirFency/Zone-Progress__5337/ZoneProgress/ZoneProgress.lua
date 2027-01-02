ZoneProgress = {}
local ZP = ZoneProgress
local ADDON_NAME = "ZoneProgress"

ZP.showZeroPercent = true
ZP.gridSize = 120
ZP.dirty = true

local function Hex(hex, alpha)
    local r = tonumber(hex:sub(1, 2), 16) / 255
    local g = tonumber(hex:sub(3, 4), 16) / 255
    local b = tonumber(hex:sub(5, 6), 16) / 255
    return { r, g, b, alpha or 0.45 }
end

ZP.colors = {
    complete = Hex("00ff00"),
    high     = Hex("7eff00"),
    medium   = Hex("ffff00"),
    low      = Hex("ff7e00"),
    veryLow  = Hex("ff0000"),
    best     = Hex("3399ff"),
}

local function NormalizeName(name)
    return zo_strformat("<<1>>", name or ""):lower()
end

---------------------------------------------------------------
-- Completion data
---------------------------------------------------------------
local completionTypes

local function GetCompletionTypes()
    if completionTypes then return completionTypes end
    completionTypes = {}
    local first = _G["ZONE_COMPLETION_TYPE_ITERATION_BEGIN"]
    local last  = _G["ZONE_COMPLETION_TYPE_ITERATION_END"]
    if first and last then
        for ctype = first, last do
            completionTypes[#completionTypes + 1] = ctype
        end
    else
        local candidates = {
            "ZONE_COMPLETION_TYPE_PRIORITY_QUESTS", "ZONE_COMPLETION_TYPE_WAYSHRINES",
            "ZONE_COMPLETION_TYPE_SKYSHARDS", "ZONE_COMPLETION_TYPE_DELVES",
            "ZONE_COMPLETION_TYPE_GROUP_DELVES", "ZONE_COMPLETION_TYPE_WORLD_EVENTS",
            "ZONE_COMPLETION_TYPE_GROUP_BOSSES", "ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS",
            "ZONE_COMPLETION_TYPE_FEATURED_ACHIEVEMENTS", "ZONE_COMPLETION_TYPE_COLLECTIBLES",
            "ZONE_COMPLETION_TYPE_FISHING",
        }
        for _, name in ipairs(candidates) do
            local value = _G[name]
            if value then completionTypes[#completionTypes + 1] = value end
        end
    end
    return completionTypes
end

local warned
local function WarnOnce()
    if warned then return end
    warned = true
    d("Zone Progress: the game's zone completion API has changed. The addon is paused until it is updated.")
end

function ZP.GetZoneCounts(zoneId)
    local done, total = 0, 0
    for _, ctype in ipairs(GetCompletionTypes()) do
        local okT, t = pcall(GetNumZoneActivitiesForZoneCompletionType, zoneId, ctype)
        if not okT then WarnOnce() return 0, 0 end
        t = t or 0
        if t > 0 then
            local okD, c = pcall(GetNumCompletedZoneActivitiesForZoneCompletionType, zoneId, ctype)
            if not okD then WarnOnce() return 0, 0 end
            total = total + t
            done = done + (c or 0)
        end
    end
    return done, total
end

function ZP.GetColorKey(done, total)
    if done >= total then return "complete" end
    local pct = math.floor(done / total * 100)
    if pct > 75 then return "high" end
    if pct > 50 then return "medium" end
    if pct > 25 then return "low" end
    if pct == 0 and not ZP.showZeroPercent then return nil end
    return "veryLow"
end

local childrenCache
local function GetChildren()
    if childrenCache then return childrenCache end
    childrenCache = {}
    for id = 1, 3000 do
        local name = GetZoneNameById(id)
        if name and name ~= "" then
            local parentId = GetParentZoneId(id)
            if parentId and parentId ~= id then
                childrenCache[parentId] = childrenCache[parentId] or {}
                table.insert(childrenCache[parentId], id)
            end
        end
    end
    return childrenCache
end

function ZP.Scan()
    local results, bestId, bestPct, bestRemaining = {}, nil, -1, math.huge
    local children = GetChildren()
    for zoneIndex = 1, GetNumZones() do
        local zoneId = GetZoneId(zoneIndex)
        if zoneId and zoneId == GetParentZoneId(zoneId) and not results[zoneId] then
            local done, total = ZP.GetZoneCounts(zoneId)
            if total == 0 and children[zoneId] then
                for _, childId in ipairs(children[zoneId]) do
                    local d2, t2 = ZP.GetZoneCounts(childId)
                    done, total = done + d2, total + t2
                end
            end
            if total > 0 then
                local pct = done / total * 100
                results[zoneId] = {
                    done = done, total = total, percent = pct,
                    key = ZP.GetColorKey(done, total),
                    name = NormalizeName(GetZoneNameById(zoneId)),
                }
                local remaining = total - done
                if done < total and (pct > bestPct or (pct == bestPct and remaining < bestRemaining)) then
                    bestId, bestPct, bestRemaining = zoneId, pct, remaining
                end
            end
        end
    end
	    -- child zones with their own Zone Guide data (e.g. Apocrypha)
    local nameTaken = {}
    for _, r in pairs(results) do nameTaken[r.name] = true end
    for _, list in pairs(children) do
        for _, childId in ipairs(list) do
            if not results[childId] then
                local done, total = ZP.GetZoneCounts(childId)
                local cname = NormalizeName(GetZoneNameById(childId))
                if total > 0 and not nameTaken[cname] then
                    nameTaken[cname] = true
                    results[childId] = {
                        done = done, total = total, percent = done / total * 100,
                        key = ZP.GetColorKey(done, total), name = cname,
                    }
                end
            end
        end
    end
    if bestId then results[bestId].key = "best"; results[bestId].isBest = true end
    ZP.results = results
    return results
end

function ZP.GetColor(zoneId)
    local r = ZP.results and ZP.results[zoneId]
    return r and r.key and ZP.colors[r.key] or nil
end

---------------------------------------------------------------
-- Finding zone shapes on the current map
---------------------------------------------------------------
function ZP.ScanMapShapes()
    local found, n, grid = {}, ZP.gridSize, {}
    for iy = 1, n do
        grid[iy] = {}
        for ix = 1, n do
            local name, texture, w, h, x, y = GetMapMouseoverInfo((ix - 0.5) / n, (iy - 0.5) / n)
            if name and name ~= "" and texture and texture ~= "" then
                local key = NormalizeName(name)
                grid[iy][ix] = key
                if not found[key] then
                    found[key] = { rawName = name, texture = texture, w = w, h = h, x = x, y = y, cells = {} }
                end
                local c = found[key].cells
                c[#c + 1] = { ix, iy }
            end
        end
    end

    for key, s in pairs(found) do
        local sx, sy = 0, 0
        for _, c in ipairs(s.cells) do sx = sx + c[1]; sy = sy + c[2] end
        local mx, my = sx / #s.cells, sy / #s.cells

        for _, c in ipairs(s.cells) do
            local score = 5
            for r = 1, 5 do
                local hit = false
                for dy = -r, r do
                    for dx = -r, r do
                        if math.max(math.abs(dx), math.abs(dy)) == r then
                            local row = grid[c[2] + dy]
                            if not row or row[c[1] + dx] ~= key then hit = true; break end
                        end
                    end
                    if hit then break end
                end
                if hit then score = r - 1; break end
            end
            c[3] = score
            c[4] = (c[1] - mx) ^ 2 + (c[2] - my) ^ 2
        end

        table.sort(s.cells, function(a, b)
            if a[3] ~= b[3] then return a[3] > b[3] end
            return a[4] < b[4]
        end)

        local top = s.cells[1][3]
        s.tiny = top < 2
        s.cands = {}
        local picked = {}
        for _, c in ipairs(s.cells) do
            if #picked >= 8 then break end
            if c[3] >= top - 2 then
                local ok = true
                for _, p in ipairs(picked) do
                    if (p[1] - c[1]) ^ 2 + (p[2] - c[2]) ^ 2 < 6 then ok = false; break end
                end
                if ok then
                    picked[#picked + 1] = c
                    s.cands[#s.cands + 1] = { (c[1] - 0.5) / n, (c[2] - 0.5) / n }
                end
            end
        end
        s.cells = nil
    end
    return found
end

---------------------------------------------------------------
-- Overlay drawing
---------------------------------------------------------------
local overlay
local pieces, backs, labels = {}, {}, {}
local shapes = {}

ZP.tintAlpha = 0.35
ZP.labelFont = "$(BOLD_FONT)|18|soft-shadow-thick"

ZP.aliases = {
    ["galen and y'ffelon"] = "galen",
    ["high isle and amenos"] = "high isle",
    ["fargrave"] = "the deadlands",
    ["artaeum"] = "summerset",
    ["blackreach: greymoor caverns"] = "western skyrim",
    ["blackreach: arkthzand cavern"] = "the reach",
}

function ZP.GetMapKey()
    if GetCurrentMapId then return "v3_" .. tostring(GetCurrentMapId()) end
    return "v3_" .. GetMapName()
end

function ZP.GetShapes()
    local key = ZP.GetMapKey()
    local cache = ZP.sv.shapes
    if not cache[key] then cache[key] = ZP.ScanMapShapes() end
    return cache[key]
end

ZP.defaultPos = {
    ["ak:the reach"]                  = {0.7625, 0.1958},
    ["alik'r desert"]                 = {0.1757, 0.4166},
    ["ap:telvanni peninsula"]         = {0.8042, 0.2042},
	["apocrypha"]                     = {0.3042, 0.2125},
	["tp:apocrypha"]                  = {0.7292, 0.8042},
    ["artaeum"]                       = {0.6875, 0.2042},
    ["auridon"]                       = {0.2003, 0.6384},
    ["bal foyen"]                     = {0.8138, 0.4339},
    ["bangkorai"]                     = {0.2939, 0.3482},
    ["betnikh"]                       = {0.0823, 0.4657},
    ["blackreach: arkthzand cavern"]  = {0.8208, 0.3625},
    ["blackreach: greymoor caverns"]  = {0.7125, 0.1958},
    ["blackwood"]                     = {0.6456, 0.6762},
    ["bleakrock isle"]                = {0.6725, 0.2631},
    ["clockwork city"]                = {0.3625, 0.8292},
    ["coldharbour"]                   = {0.1625, 0.3458},
    ["craglorn"]                      = {0.3771, 0.3782},
    ["cyrodiil"]                      = {0.5542, 0.4792},
    ["deshaan"]                       = {0.7320, 0.5090},
    ["eastmarch"]                     = {0.6046, 0.2876},
	["fargrave"]                      = {0.7208, 0.8042},
	["dl:fargrave"]                   = {0.1958, 0.1542},
    ["galen and y'ffelon"]            = {0.0586, 0.5522},
    ["glenumbra"]                     = {0.0898, 0.3415},
    ["gm:western skyrim"]             = {0.8375, 0.1375},
    ["gold coast"]                    = {0.3546, 0.5748},
    ["grahtwood"]                     = {0.4198, 0.6974},
    ["greenshade"]                    = {0.3214, 0.7009},
    ["hew's bane"]                    = {0.2363, 0.5360},
    ["high isle and amenos"]          = {0.0698, 0.6273},
    ["khenarthi's roost"]             = {0.5038, 0.8287},
    ["malabal tor"]                   = {0.3828, 0.6447},
    ["murkmire"]                      = {0.7375, 0.7625},
    ["northern elsweyr"]              = {0.5250, 0.6203},
    ["reaper's march"]                = {0.4612, 0.5765},
    ["rivenspire"]                    = {0.1442, 0.2476},
    ["shadowfen"]                     = {0.7473, 0.5980},
    ["solstice"]                      = {0.6805, 0.9493},
    ["southern elsweyr"]              = {0.5329, 0.7718},
    ["stonefalls"]                    = {0.6949, 0.4520},
    ["stormhaven"]                    = {0.1908, 0.3270},
    ["stros m'kai"]                   = {0.1595, 0.5709},
    ["summerset"]                     = {0.1270, 0.7544},
    ["telvanni peninsula"]            = {0.8740, 0.4299},
	["the deadlands"]                 = {0.8375, 0.6542},
	["fg:the deadlands"]              = {0.2458, 0.2208},
    ["the reach"]                     = {0.3749, 0.2912},
    ["the rift"]                      = {0.6075, 0.3736},
	["vvardenfell"]                   = {0.7792, 0.3125},
    ["west weald"]                    = {0.4240, 0.4904},
    ["western skyrim"]                = {0.3854, 0.2283},
    ["wrothgar"]                      = {0.2574, 0.2674},
}

function ZP.Layout()
    if not overlay then return end
    ZP.sv.pos = ZP.sv.pos or {}
    local cw, ch = ZO_WorldMapContainer:GetDimensions()
    for i, s in ipairs(shapes) do
        local px, py, pw, ph = s.x * cw, s.y * ch, s.w * cw, s.h * ch
        pieces[i]:ClearAnchors()
        pieces[i]:SetAnchor(TOPLEFT, ZO_WorldMapContainer, TOPLEFT, px, py)
        pieces[i]:SetDimensions(pw, ph)

        local lx, ly
        local saved = ZP.sv.pos[s.posKey] or ZP.defaultPos[s.posKey]
        if saved then
            lx, ly = saved[1] * cw, saved[2] * ch
        elseif s.tiny or not s.cands or not s.cands[1] then
            lx, ly = px + pw / 2, py + ph + 14
        else
            lx, ly = s.cands[1][1] * cw, s.cands[1][2] * ch
        end

        labels[i]:ClearAnchors()
        labels[i]:SetAnchor(CENTER, ZO_WorldMapContainer, TOPLEFT, lx, ly)
    end
	
end

local lastW, lastH
local function EnsureOverlay()
    if overlay then return overlay end
    overlay = WINDOW_MANAGER:CreateControl("ZoneProgressOverlay", ZO_WorldMapContainer, CT_CONTROL)
    overlay:SetAnchorFill(ZO_WorldMapContainer)
    overlay:SetMouseEnabled(false)
    overlay:SetDrawLayer(DL_CONTROLS)
    overlay:SetHandler("OnUpdate", function()
if ZP.dragKey then
    local nx, ny = NormalizeMousePositionToControl(ZO_WorldMapContainer)
    if nx and ny then
        ZP.sv.pos = ZP.sv.pos or {}
        ZP.sv.pos[ZP.dragKey] = { math.max(0, math.min(1, nx)), math.max(0, math.min(1, ny)) }
        ZP.Layout()
    end
    return
end
        local w, h = ZO_WorldMapContainer:GetDimensions()
        if w ~= lastW or h ~= lastH then
            lastW, lastH = w, h
            ZP.Layout()
        end
    end)
    return overlay
end

local function EnsurePiece(i, parent)
    if pieces[i] then return end
    pieces[i] = WINDOW_MANAGER:CreateControl("ZoneProgressShape" .. i, parent, CT_TEXTURE)

    labels[i] = WINDOW_MANAGER:CreateControl("ZoneProgressLabel" .. i, parent, CT_LABEL)
    labels[i]:SetFont(ZP.labelFont)
    labels[i]:SetDrawLayer(DL_OVERLAY)
    labels[i]:SetDrawLevel(2)
    labels[i]:SetHandler("OnMouseDown", function(ctrl, button)
        if ZP.editMode and button == MOUSE_BUTTON_INDEX_LEFT then ZP.dragKey = ctrl.zpKey end
    end)
    labels[i]:SetHandler("OnMouseUp", function() ZP.dragKey = nil end)

    backs[i] = WINDOW_MANAGER:CreateControl("ZoneProgressBack" .. i, parent, CT_TEXTURE)
    backs[i]:SetColor(0, 0, 0, 0.65)
    backs[i]:SetDrawLayer(DL_OVERLAY)
    backs[i]:SetDrawLevel(1)
    backs[i]:SetAnchor(TOPLEFT, labels[i], TOPLEFT, -5, -2)
    backs[i]:SetAnchor(BOTTOMRIGHT, labels[i], BOTTOMRIGHT, 5, 2)
end

ZP.editMode = false

local keyFrame
local keySwatches = {}
local keyEntries = {
    { "veryLow",  "0-25%" },
    { "low",      "26-50%" },
    { "medium",   "51-75%" },
    { "high",     "76-99%" },
    { "complete", "100%" },
    { "best",     "Next best" },
}

local function BuildKey()
    if keyFrame then return end
    local anchorTo = _G["ZO_WorldMapScroll"] or ZO_WorldMap
    local step = 98

    keyFrame = WINDOW_MANAGER:CreateControl("ZoneProgressKey", ZO_WorldMap, CT_CONTROL)
    keyFrame:SetDimensions(#keyEntries * step + 10, 28)
    keyFrame:SetAnchor(BOTTOM, anchorTo, BOTTOM, 0, -8)
    keyFrame:SetMouseEnabled(false)
    keyFrame:SetDrawLayer(DL_OVERLAY)
    keyFrame:SetDrawLevel(10)

    local bg = WINDOW_MANAGER:CreateControl("ZoneProgressKeyBG", keyFrame, CT_TEXTURE)
    bg:SetAnchorFill(keyFrame)
    bg:SetColor(0, 0, 0, 0.7)
    bg:SetDrawLayer(DL_OVERLAY)
    bg:SetDrawLevel(10)

    for i, e in ipairs(keyEntries) do
        local sw = WINDOW_MANAGER:CreateControl("ZoneProgressKeySwatch" .. i, keyFrame, CT_TEXTURE)
        sw:SetDimensions(14, 14)
        sw:SetAnchor(LEFT, keyFrame, LEFT, 8 + (i - 1) * step, 0)
        sw:SetDrawLayer(DL_OVERLAY)
        sw:SetDrawLevel(11)
        keySwatches[e[1]] = sw

        local lb = WINDOW_MANAGER:CreateControl("ZoneProgressKeyLabel" .. i, keyFrame, CT_LABEL)
        lb:SetFont("$(BOLD_FONT)|15|soft-shadow-thin")
        lb:SetText(e[2])
        lb:SetAnchor(LEFT, sw, RIGHT, 6, 0)
        lb:SetDrawLayer(DL_OVERLAY)
        lb:SetDrawLevel(11)
    end
end

function ZP.UpdateKey(visible)
    BuildKey()
    for key, sw in pairs(keySwatches) do
        local c = ZP.colors[key]
        sw:SetColor(c[1], c[2], c[3], 1)
    end
    keyFrame:SetHidden(not (visible and not ZP.sv.hideKey))
end

ZP.mapRules = {
    { match = "greymoor",   only = { ["western skyrim"] = true }, hideKey = true, posPrefix = "gm:" },
    { match = "arkthzand",  only = { ["the reach"] = true },      hideKey = true, posPrefix = "ak:" },
    { match = "blackreach", only = {},                            hideKey = true, posPrefix = "br:" },
    { match = "apocrypha",  only = { ["telvanni peninsula"] = true }, hideKey = true, posPrefix = "ap:" },
    { match = "telvanni peninsula", exact = true, only = { ["apocrypha"] = true },    hideKey = true, posPrefix = "tp:" },
    { match = "fargrave",           exact = true, only = { ["the deadlands"] = true }, hideKey = true, posPrefix = "fg:" },
    { match = "the deadlands",      exact = true, only = { ["fargrave"] = true },      hideKey = true, posPrefix = "dl:" },
}

function ZP.GetMapRule()
    local name = NormalizeName(GetMapName())
    for _, rule in ipairs(ZP.mapRules) do
        if rule.exact then
            if name == rule.match then return rule end
        elseif name:find(rule.match, 1, true) then
            return rule
        end
    end
    return nil
end

function ZP.RefreshOverlay()
    local parent = EnsureOverlay()
    local found = ZP.GetShapes()
    local rule = ZP.GetMapRule()
    shapes = {}

    if next(found) ~= nil then
        if ZP.dirty or not ZP.results then
            ZP.Scan()
            ZP.dirty = false
        end
        local byName = {}
        for zoneId, r in pairs(ZP.results) do byName[r.name] = zoneId end
        for alias, target in pairs(ZP.aliases) do
            byName[NormalizeName(alias)] = byName[NormalizeName(target)]
        end

        for key, s in pairs(found) do
            local zoneId = byName[key]
            local r = zoneId and ZP.results[zoneId]
            local color = zoneId and ZP.GetColor(zoneId)
            if r and color and (not rule or rule.only[key]) then
                shapes[#shapes + 1] = {
                    key = key,
                    texture = s.texture, x = s.x, y = s.y, w = s.w, h = s.h,
                    cands = s.cands, tiny = s.tiny,
                    color = color, isBest = r.isBest,
                    percent = (r.done >= r.total) and 100 or math.floor(r.done / r.total * 100),
                    posKey = ((rule and rule.posPrefix) or "") .. key,
                }
            end
        end
    end

    for i, s in ipairs(shapes) do
        EnsurePiece(i, parent)
        local r, g, b = unpack(s.color)
        local complete = s.percent >= 100

        pieces[i]:SetTexture(s.texture)
        pieces[i]:SetColor(r, g, b, ZP.tintAlpha)
        pieces[i]:SetHidden(ZP.tintAlpha <= 0 or (complete and ZP.sv.hideCompleteTint == true))

        labels[i].zpKey = s.posKey
        labels[i]:SetFont(ZP.labelFont)
        labels[i]:SetDimensions(1000, 60)
        labels[i]:SetText(s.isBest and string.format("[%d%%]", s.percent) or string.format("%d%%", s.percent))
        labels[i]:SetColor(r, g, b, 1)
        local tw, th = labels[i]:GetTextDimensions()
        labels[i]:SetDimensions(tw + 2, th)
        labels[i]:SetMouseEnabled(ZP.editMode)

        local showLabel = (ZP.showLabels and not (complete and ZP.sv.hideCompleteLabels == true)) or ZP.editMode
        labels[i]:SetHidden(not showLabel)
        backs[i]:SetHidden(not showLabel)
    end
    for i = #shapes + 1, #pieces do
        pieces[i]:SetHidden(true)
        labels[i]:SetHidden(true)
        backs[i]:SetHidden(true)
    end

    parent:SetHidden(#shapes == 0)
    ZP.UpdateKey(#shapes > 0 and not (rule and rule.hideKey))
    ZP.Layout()
end

---------------------------------------------------------------
-- Events and commands
---------------------------------------------------------------
function ZP.RegisterCommands()
    SLASH_COMMANDS["/zpmap"] = function()
        d("Map name: " .. tostring(GetMapName()))
        local rule = ZP.GetMapRule()
        d("Rule matched: " .. (rule and rule.match or "none"))
        for key in pairs(ZP.GetShapes()) do d("  shape: " .. key) end
    end

    SLASH_COMMANDS["/zprescan"] = function()
        ZP.sv.shapes = {}
        d("Shape cache cleared. Reopen the map.")
    end

    SLASH_COMMANDS["/zpedit"] = function()
        ZP.editMode = not ZP.editMode
        ZP.RefreshOverlay()
        d(ZP.editMode and "Edit mode ON: drag labels, then /zpedit to finish." or "Edit mode OFF.")
    end

    SLASH_COMMANDS["/zpdump"] = function()
        local names = {}
        for k in pairs(ZP.sv.pos or {}) do names[#names + 1] = k end
        table.sort(names)
        for _, k in ipairs(names) do
            local p = ZP.sv.pos[k]
            d(string.format('["%s"] = {%.4f, %.4f},', k, p[1], p[2]))
        end
        d(#names .. " saved positions")
    end

    SLASH_COMMANDS["/zpresetpos"] = function()
        ZP.sv.pos = {}
        ZP.RefreshOverlay()
        d("All label positions cleared.")
    end
end

local function OnAddOnLoaded(_, name)
    if name ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
	ZP.sv = ZO_SavedVars:NewAccountWide("ZoneProgress_SV", 1, nil, { shapes = {}, pos = {} })
	local stamp = tostring(GetAPIVersion()) .. "|" .. tostring(GetCVar("language.2"))
		if ZP.sv.cacheStamp ~= stamp then
		ZP.sv.shapes = {}
		ZP.sv.cacheStamp = stamp
	end
	ZP.InitSettings()
    ZP.RegisterCommands()
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function()
        ZP.RefreshOverlay()
    end)
end
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
