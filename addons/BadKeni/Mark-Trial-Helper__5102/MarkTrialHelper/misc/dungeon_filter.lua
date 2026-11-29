local AH = _G.MarkTrialHelper
local IS_RU = (GetCVar("language.2") == "ru")

local searchBackdrop
local searchBox
local clearBtn
local filterText = ""
local hookedTree = nil

-- исходные якоря контролов и отметка, что мы их меняли
local anchorCache = setmetatable({}, { __mode = "k" })
local modified = setmetatable({}, { __mode = "k" })

local function LowerRu(s)
    s = string.lower(s)
    s = s:gsub("\208([\144-\159])", function(c) return "\208" .. string.char(string.byte(c) + 32) end)
    s = s:gsub("\208([\160-\175])", function(c) return "\209" .. string.char(string.byte(c) - 32) end)
    s = s:gsub("\208\129", "\209\145")
    return s
end

local function IsFilterEnabled()
    if AH.Vars and AH.Vars.DungeonSearchFilter == false then
        return false
    end
    return true
end

local function UpdateSearchVisibility()
    if not searchBackdrop then return end
    searchBackdrop:SetHidden(not IsFilterEnabled())
end

-- Название подземелья в нижнем регистре (с поддержкой кириллицы) или ""
local function GetEntryName(data)
    if type(data) ~= "table" then return "" end

    local raw = nil
    if type(data.rawName) == "string" and data.rawName ~= "" then
        raw = data.rawName
    elseif type(data.GetNameKeyboard) == "function" then
        raw = data:GetNameKeyboard()
    elseif type(data.GetRawName) == "function" then
        raw = data:GetRawName()
    elseif type(data.GetName) == "function" then
        raw = data:GetName()
    end

    if type(raw) ~= "string" or raw == "" then return "" end
    return LowerRu(zo_strformat("<<1>>", raw))
end

local function EntryMatches(entry)
    local name = GetEntryName(entry.data)
    if name == "" then return true end
    return zo_strfind(name, filterText, 1, true) ~= nil
end

-- Отфильтрованная копия корня и набор нужных узлов. Исходное дерево не меняется.
local function BuildFilter(root)
    local cats = {}
    local keep = {}
    local kept, total = 0, 0

    for _, cat in ipairs(root.children) do
        local entries = {}
        for _, e in ipairs(cat.children or {}) do
            total = total + 1
            if EntryMatches(e) then
                entries[#entries + 1] = e
                keep[e] = true
                kept = kept + 1
            end
        end
        if #entries > 0 then
            keep[cat] = true
            cats[#cats + 1] = setmetatable({ children = entries, open = true }, { __index = cat })
        end
    end

    return setmetatable({ children = cats }, { __index = root }), keep, kept, total
end

local function ContainsNode(root, node)
    if not node then return false end
    for _, cat in ipairs(root.children) do
        for _, e in ipairs(cat.children or {}) do
            if e == node then return true end
        end
    end
    return false
end

local function SetNodeHidden(node, hidden)
    local c = node and node.control
    if c and c.SetHidden then
        pcall(c.SetHidden, c, hidden)
    end
end

local function SnapshotAnchors(c)
    if not c or anchorCache[c] then return end
    local ok, valid, point, relTo, relPoint, offX, offY = pcall(c.GetAnchor, c, 0)
    if ok and valid then
        anchorCache[c] = { point, relTo, relPoint, offX, offY }
    end
end

local function RestoreAnchors(c)
    local a = anchorCache[c]
    if not a then return end
    pcall(function()
        c:ClearAnchors()
        c:SetAnchor(a[1], a[2], a[3], a[4], a[5])
    end)
    modified[c] = nil
end

-- Показывает все строки; строки внутри свёрнутой категории остаются скрытыми
local function ShowAll(root)
    for _, cat in ipairs(root.children) do
        SetNodeHidden(cat, false)
        local catOpen = cat.open ~= false
        for _, e in ipairs(cat.children or {}) do
            SetNodeHidden(e, not catOpen)
        end
    end
end

-- Скрывает строки, которых нет в результатах поиска
local function HideNonMatching(root, keep)
    for _, cat in ipairs(root.children) do
        local catKept = keep[cat] == true
        SetNodeHidden(cat, not catKept)
        for _, e in ipairs(cat.children or {}) do
            SetNodeHidden(e, not (catKept and keep[e] == true))
        end
    end
end

-- Перепривязывает видимые строки друг к другу сверху вниз
local function Relayout(nodes, parent)
    local prevCtl = nil
    for _, node in ipairs(nodes) do
        local c = node.control
        if c then
            SnapshotAnchors(c)
            local a = anchorCache[c]
            local offX = a and a[4] or 0
            local gap = (prevCtl and a and a[5]) or 0
            pcall(function()
                c:ClearAnchors()
                if prevCtl then
                    c:SetAnchor(TOPLEFT, prevCtl, BOTTOMLEFT, offX, gap)
                else
                    c:SetAnchor(TOPLEFT, parent, TOPLEFT, offX, 0)
                end
            end)
            modified[c] = true
            prevCtl = c
        end
    end
end

local function WrapTree(tree)
    if hookedTree == tree then return end
    hookedTree = tree

    local origCommit = tree.Commit
    tree.Commit = function(treeSelf, nodeToSelect, ...)
        local realRoot = treeSelf.rootNode
        if type(realRoot) ~= "table" or type(realRoot.children) ~= "table" then
            return origCommit(treeSelf, nodeToSelect, ...)
        end

        -- запоминаем исходные якоря до любых изменений
        for _, cat in ipairs(realRoot.children) do
            SnapshotAnchors(cat.control)
            for _, e in ipairs(cat.children or {}) do
                SnapshotAnchors(e.control)
            end
        end

        local filtering = IsFilterEnabled() and filterText ~= ""
        local filteredRoot, keep, kept, total

        if filtering then
            filteredRoot, keep, kept, total = BuildFilter(realRoot)
            if not ContainsNode(filteredRoot, nodeToSelect) then
                nodeToSelect = nil
            end
            treeSelf.rootNode = filteredRoot
        end

        ShowAll(realRoot)

        local ok, a, b = pcall(origCommit, treeSelf, nodeToSelect, ...)
        treeSelf.rootNode = realRoot
        if not ok then error(a, 0) end

        if filtering then
            HideNonMatching(realRoot, keep)

            local visibleNodes = {}
            for _, cat in ipairs(realRoot.children) do
                if keep[cat] then
                    visibleNodes[#visibleNodes + 1] = cat
                    for _, e in ipairs(cat.children or {}) do
                        if keep[e] then
                            visibleNodes[#visibleNodes + 1] = e
                        end
                    end
                end
            end

            local parent = nil
            for _, node in ipairs(visibleNodes) do
                if node.control then
                    parent = node.control:GetParent()
                    break
                end
            end
            if parent then
                Relayout(visibleNodes, parent)
            end
        else
            for _, cat in ipairs(realRoot.children) do
                if cat.control and modified[cat.control] then RestoreAnchors(cat.control) end
                for _, e in ipairs(cat.children or {}) do
                    if e.control and modified[e.control] then RestoreAnchors(e.control) end
                end
            end
        end

        return a, b
    end
end

local function TriggerTreeRefresh()
    local K = DUNGEON_FINDER_KEYBOARD
    if not K then return end
    if K.RefreshFilters then
        K:RefreshFilters()
    elseif K.RefreshView then
        K:RefreshView()
    elseif K.navigationTree then
        K.navigationTree:Commit()
    end
end

local function CreateSearchControl()
    if searchBackdrop or not DUNGEON_FINDER_KEYBOARD then return end

    local parent = DUNGEON_FINDER_KEYBOARD.control
    if not parent then return end

    searchBackdrop = CreateControlFromVirtual("MarkTrialHelper_DungeonSearchBackdrop", parent, "ZO_SingleLineEditBackdrop_Keyboard")
    searchBackdrop:SetDimensions(230, 28)

    local filterControl = DUNGEON_FINDER_KEYBOARD.filterControl or parent:GetNamedChild("Filter")
    if filterControl then
        searchBackdrop:SetAnchor(RIGHT, filterControl, LEFT, -12, 0)
    else
        searchBackdrop:SetAnchor(TOPRIGHT, parent, TOPRIGHT, -310, 45)
    end

    searchBox = CreateControlFromVirtual("MarkTrialHelper_DungeonSearchBox", searchBackdrop, "ZO_DefaultEditForBackdrop")
    searchBox:SetDefaultText(IS_RU and "Поиск подземелья..." or "Search dungeon...")
    searchBox:SetMaxInputChars(50)

    clearBtn = CreateControl("MarkTrialHelper_DungeonSearchClear", searchBackdrop, CT_BUTTON)
    clearBtn:SetDimensions(16, 16)
    clearBtn:SetAnchor(RIGHT, searchBackdrop, RIGHT, -6, 0)
    clearBtn:SetNormalTexture("EsoUI/Art/Buttons/decline_up.dds")
    clearBtn:SetMouseOverTexture("EsoUI/Art/Buttons/decline_over.dds")
    clearBtn:SetPressedTexture("EsoUI/Art/Buttons/decline_down.dds")
    clearBtn:SetHidden(true)

    clearBtn:SetHandler("OnClicked", function()
        searchBox:SetText("")
        searchBox:LoseFocus()
    end)

    searchBox:SetHandler("OnTextChanged", function(self)
        local raw = self:GetText() or ""
        filterText = LowerRu(zo_strtrim(raw))
        clearBtn:SetHidden(raw == "")
        TriggerTreeRefresh()
    end)

    searchBox:SetHandler("OnEscape", function(self)
        self:SetText("")
        self:LoseFocus()
    end)
end

local function HookDungeonFinder()
    if not DUNGEON_FINDER_KEYBOARD then return end
    CreateSearchControl()

    local tree = DUNGEON_FINDER_KEYBOARD.navigationTree
    if tree then
        WrapTree(tree)
    end

    UpdateSearchVisibility()
end

function AH.RefreshDungeonFilterUI()
    UpdateSearchVisibility()
    TriggerTreeRefresh()
end

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DungeonFilterInit", EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(AH.Name .. "_DungeonFilterInit", EVENT_PLAYER_ACTIVATED)
    if DUNGEON_FINDER_KEYBOARD and DUNGEON_FINDER_KEYBOARD.control then
        ZO_PreHookHandler(DUNGEON_FINDER_KEYBOARD.control, "OnEffectivelyShown", HookDungeonFinder)
    end
end)
