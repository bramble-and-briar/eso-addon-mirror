-- Armory style: the list on the armory screen: the look's icons, the lock, and sorting. See Armory.lua.

local QOL = FurysQualityOfLife
local I = QOL.armoryInner
local S, KINDS, Store = I.S, I.KINDS, I.Store

-- On the armory screen (keyboard): what each build saved, and a lock Idea from Armory Style Manager
-- (icons for the saved look, lock against overwriting).
local ICON_SIZE = 30
local ICON_MIN = 22
local ICON_GAP = 4
local LOCK_SIZE = 28
local LOCK_ON = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_locked32.dds"
local LOCK_OFF = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_unlocked32.dds"
local RANDOM_MOUNT_ICONS = {
    [RANDOM_MOUNT_TYPE_FAVORITE] = "EsoUI/Art/Collections/Random_FavoriteMount.dds",
    [RANDOM_MOUNT_TYPE_ANY] = "EsoUI/Art/Collections/Random_AnyMount.dds",
}

local parts = {}       -- expanded build entry control -> our controls on it
local partCount = 0

local function Locks()
    local sv = S()
    local char = GetCurrentCharacterId()
    sv.armoryLocks = sv.armoryLocks or {}
    sv.armoryLocks[char] = sv.armoryLocks[char] or {}
    return sv.armoryLocks[char]
end

local function IsLocked(buildIndex)
    if not S().armoryLock or buildIndex == nil then return false end
    return Locks()[buildIndex] == true
end

-- What one build keeps, as { icon, tip } in the order of KINDS, plus the title text.
local SKILL_STYLES_ICON = "EsoUI/Art/MainMenu/menuBar_skills_up.dds"

local function LookIcons(look)
    local icons = {}
    for _, kind in ipairs(KINDS) do
        local id = look.collectibles[kind.type]
        local random = kind.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT and look.randomMount and RANDOM_MOUNT_ICONS[look.randomMount]
        if id and id ~= 0 and not random then
            local name = ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
            icons[#icons + 1] = { icon = GetCollectibleIcon(id), tip = zo_strformat("<<C:1>>: <<2>>", kind.words, name) }
        elseif random then
            icons[#icons + 1] = { icon = RANDOM_MOUNT_ICONS[look.randomMount],
                tip = string.format(GetString(SI_FURYSQUALITYOFLIFE_MOUNT_RANDOM_TYPE), GetString("SI_RANDOMMOUNTTYPE", look.randomMount)) }
        end
    end
    if look.role and ZO_GetKeyboardRoleIcon(look.role) then
        icons[#icons + 1] = { icon = ZO_GetKeyboardRoleIcon(look.role),
            tip = string.format(GetString(SI_FURYSQUALITYOFLIFE_GROUP_FINDER_ROLE_NAME), GetString("SI_LFGROLE", look.role)) }
    end
    -- skill styles: one icon (the first style's own icon), its tip lists them all
    if look.styles then
        local names, icon = {}, nil
        local none = 0
        for _, id in pairs(look.styles) do
            if id ~= 0 then
                names[#names + 1] = ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
                icon = icon or GetCollectibleIcon(id)
            else
                none = none + 1
            end
        end
        table.sort(names)
        local tip
        if #names > 0 then
            tip = string.format(GetString(SI_FURYSQUALITYOFLIFE_SKILL_STYLES_LIST), table.concat(names, ", "))
            if none == 1 then
                tip = tip .. GetString(SI_FURYSQUALITYOFLIFE_OTHER_1_SKILL_WITHOUT_A_STYLE)
            elseif none > 1 then
                tip = tip .. string.format(GetString(SI_FURYSQUALITYOFLIFE_OTHER_N_SKILLS_WITHOUT_A_STYLE), none)
            end
        else
            tip = GetString(SI_FURYSQUALITYOFLIFE_SKILL_STYLES_SAVED_NONE_OF_THE)
        end
        icons[#icons + 1] = { icon = icon or SKILL_STYLES_ICON, tip = tip }
    end
    return icons
end

-- room kept free at the right of the header: the arrow, our lock, and Armory Style Manager's
-- lock and role buttons when that addon is on
local function RightReserve()
    local right = 10 + 16 + 12
    if S().armoryLock then right = right + LOCK_SIZE + 12 end
    if ArmoryStyleManager ~= nil then right = right + 100 end
    return right
end

local function MakeIcon(p)
    partCount = partCount + 1
    local icon = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_ArmoryIcon" .. partCount, p.header, CT_TEXTURE)
    icon:SetMouseEnabled(true)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetHandler("OnMouseEnter", function(self) QOL.Theme.ShowTip(self, self.fqolTip) end)
    icon:SetHandler("OnMouseExit", QOL.Theme.HideTip)
    p.icons[#p.icons + 1] = icon
    return icon
end

local RefreshEntry

local function MakeParts(control)
    local header = control:GetNamedChild("ContainerHeader")
    local name = header and header:GetNamedChild("Name")
    local collapse = header and header:GetNamedChild("Collapse")
    if not name or not collapse then return nil end
    partCount = partCount + 1
    local p = { header = header, name = name, icons = {} }

    p.lock = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_ArmoryLock" .. partCount, header, CT_BUTTON)
    p.lock:SetDimensions(LOCK_SIZE, LOCK_SIZE)
    p.lock:SetAnchor(RIGHT, collapse, LEFT, -12, 0)
    p.lock:SetDrawLayer(DL_OVERLAY)
    p.lock:SetHandler("OnClicked", function()
        local buildIndex = p.buildIndex
        if not buildIndex then return end
        local locks = Locks()
        if locks[buildIndex] then locks[buildIndex] = nil else locks[buildIndex] = true end
        PlaySound(SOUNDS.DEFAULT_CLICK)
        RefreshEntry(control)
        KEYBIND_STRIP:UpdateKeybindButtonGroup(ARMORY_KEYBOARD.keybindStripDescriptor)
        QOL.Theme.ShowTip(p.lock, p.lockTip())
    end)
    p.lockTip = function()
        if IsLocked(p.buildIndex) then
            return GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_THIS)
        end
        return GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_LOCK)
    end
    QOL.Theme.Tip(p.lock, p.lockTip)

    p.more = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_ArmoryMore" .. partCount, header, CT_LABEL)
    p.more:SetFont(QOL.Theme.Font(LibFury.FONT_18_THICK))
    p.more:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    p.more:SetMouseEnabled(true)
    p.more:SetHandler("OnMouseEnter", function(self) QOL.Theme.ShowTip(self, self.fqolTip) end)
    p.more:SetHandler("OnMouseExit", QOL.Theme.HideTip)

    p.none = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_ArmoryNone" .. partCount, header, CT_LABEL)
    p.none:SetFont(QOL.Theme.Font(LibFury.FONT_16))
    p.none:SetColor(ZO_DISABLED_TEXT:UnpackRGBA())
    p.none:SetMouseEnabled(true)
    p.none:SetText(GetString(SI_FURYSQUALITYOFLIFE_NO_LOOK_SAVED_YET))
    p.none:SetAnchor(RIGHT, header, RIGHT, -RightReserve(), 0)
    QOL.Theme.Tip(p.none, GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_THIS_2))

    parts[control] = p
    return p
end

local function PlaceIcons(p, head, list)
    -- Laid out from the right, ending left of the lock (or the arrow), so they never run into
    -- the build's name. Armory Style Manager centers the name and adds its own buttons on the
    -- right, so with it on, more room is kept free.
    local headerWidth = p.header:GetWidth()
    if headerWidth == 0 then headerWidth = 600 end
    local asm = ArmoryStyleManager ~= nil
    local textWidth = p.name:GetTextWidth()
    local nameRight
    if asm then nameRight = (headerWidth + textWidth) / 2 else nameRight = 10 + 48 + 15 + textWidth end
    local right = RightReserve()
    local room = headerWidth - nameRight - 20 - right
    local size = ICON_SIZE
    local fit = math.floor((room + ICON_GAP) / (size + ICON_GAP))
    if fit < #list then
        size = ICON_MIN
        fit = math.floor((room + ICON_GAP) / (size + ICON_GAP))
    end
    local shown = #list
    if fit < #list then shown = math.max(fit - 1, 0) end

    local nextTo   -- the control the next icon (going left) sits against
    if shown < #list then
        local rest = {}
        for k = shown + 1, #list do rest[#rest + 1] = list[k].tip end
        p.more:ClearAnchors()
        p.more:SetAnchor(RIGHT, p.header, RIGHT, -right, 0)
        p.more:SetText("+" .. (#list - shown))
        p.more.fqolTip = GetString(SI_FURYSQUALITYOFLIFE_ALSO_SAVED_WITH_THIS_BUILD) .. table.concat(rest, "\n")
        p.more:SetHidden(false)
        nextTo = p.more
    end
    -- make any icons still missing first, so icon k is always p.icons[k]
    while #p.icons < shown do MakeIcon(p) end
    for k = shown, 1, -1 do
        local icon = p.icons[k]
        if nextTo then
            icon:SetAnchor(RIGHT, nextTo, LEFT, -ICON_GAP, 0)
        else
            icon:SetAnchor(RIGHT, p.header, RIGHT, -right, 0)
        end
        icon:SetDimensions(size, size)
        icon:SetTexture(list[k].icon)
        icon.fqolTip = head .. "\n" .. list[k].tip
        icon:SetHidden(false)
        nextTo = icon
    end
end

RefreshEntry = function(control)
    local sv = S()
    local p = parts[control]
    if not p and (sv.armoryShowLook or sv.armoryLock) then p = MakeParts(control) end
    if not p then return end
    local data = control.dataEntry and control.dataEntry.data
    p.buildIndex = data and data:GetBuildIndex()

    -- the lock
    p.lock:SetHidden(not sv.armoryLock or p.buildIndex == nil)
    if sv.armoryLock then
        local locked = IsLocked(p.buildIndex)
        p.lock:SetNormalTexture(locked and LOCK_ON or LOCK_OFF)
        p.lock:SetAlpha(locked and 1 or 0.45)
    end

    -- the saved look
    -- every icon lets go of its old place first: they are laid out against each other, so
    -- an old anchor left in place would make a loop
    for _, icon in ipairs(p.icons) do
        icon:SetHidden(true)
        icon:ClearAnchors()
    end
    p.more:ClearAnchors()
    p.more:SetHidden(true)
    p.none:SetHidden(true)
    if not sv.armoryShowLook or QOL.ArmoryLooksElsewhere() or p.buildIndex == nil then return end
    local look = Store()[p.buildIndex]
    p.none:ClearAnchors()
    p.none:SetAnchor(RIGHT, p.header, RIGHT, -RightReserve(), 0)
    if not look then
        p.none:SetText(GetString(SI_FURYSQUALITYOFLIFE_NO_LOOK_SAVED_YET))
        p.none:SetHidden(false)
        return
    end
    -- the title isn't drawn (it would crowd the header); it is named in every icon's tip
    local head = GetString(SI_FURYSQUALITYOFLIFE_SAVED_WITH_THIS_BUILD)
    if look.title and look.title ~= "" then
        head = string.format(GetString(SI_FURYSQUALITYOFLIFE_SAVED_WITH_THIS_BUILD_TITLE_NAME), look.title)
    end
    local list = LookIcons(look)
    if #list == 0 then
        p.none:SetText(GetString(SI_FURYSQUALITYOFLIFE_LOOK_SAVED_NOTHING_OUT))
        p.none:SetHidden(false)
        return
    end

    PlaceIcons(p, head, list)
end

function I.RefreshEntries()
    for _, control in ipairs(ARMORY_KEYBOARD.list.activeControls or {}) do
        if control.championBar then RefreshEntry(control) end   -- only the open (expanded) build
    end
end

-- Sorting the build list (armory screen, keyboard)
-- Only the order the builds are listed in changes: build numbers, names and what each
-- build holds stay as the game has them.
local SORTS = {
    { key = "game",   words = GetString(SI_LIBFURY_W_GAME_ORDER),
        tip = GetString(SI_FURYSQUALITYOFLIFE_THE_GAME_S_OWN_ORDER_BUILD) },
    { key = "name",   words = GetString(SI_LIBFURY_W_NAME_A_TO_Z),         tip = GetString(SI_FURYSQUALITYOFLIFE_BY_THE_BUILD_S_NAME_A) },
    { key = "made",   words = GetString(SI_LIBFURY_W_FIRST_SAVED),
        tip = GetString(SI_FURYSQUALITYOFLIFE_OLDEST_FIRST_BY_THE_FIRST_TIME) },
    { key = "saved",  words = GetString(SI_LIBFURY_W_LAST_SAVED),
        tip = GetString(SI_FURYSQUALITYOFLIFE_NEWEST_FIRST_BY_THE_LAST_TIME) },
    { key = "loaded", words = GetString(SI_LIBFURY_W_LAST_LOADED),
        tip = GetString(SI_FURYSQUALITYOFLIFE_NEWEST_FIRST_BY_THE_LAST_TIME_2) },
    { key = "role",   words = GetString(SI_LIBFURY_W_GROUP_ROLE),
        tip = GetString(SI_FURYSQUALITYOFLIFE_TANK_THEN_HEALER_THEN_DAMAGE_THE) },
}
local ROLE_ORDER = { [LFG_ROLE_TANK] = 1, [LFG_ROLE_HEAL] = 2, [LFG_ROLE_DPS] = 3 }
local sortLabel

local function SortInfo()
    local key = S().armorySortBy or "game"
    for _, sort in ipairs(SORTS) do
        if sort.key == key then return sort end
    end
    return SORTS[1]
end

local function Times(buildIndex)
    local sv = S()
    local all = sv.armoryTimes and sv.armoryTimes[GetCurrentCharacterId()]
    return (all and all[buildIndex]) or {}
end

-- true when build a goes before build b
local function Before(key, a, b)
    local ia, ib = a:GetBuildIndex(), b:GetBuildIndex()
    if key == "name" or key == "role" then
        if key == "role" then
            local ra = ROLE_ORDER[Times(ia).role or 0] or 9
            local rb = ROLE_ORDER[Times(ib).role or 0] or 9
            if ra ~= rb then return ra < rb end
        end
        local na, nb = zo_strlower(a:GetName() or ""), zo_strlower(b:GetName() or "")
        if na ~= nb then return na < nb end
        return ia < ib
    end
    local field = key == "made" and "first" or key
    local ta, tb = Times(ia)[field], Times(ib)[field]
    if ta and tb and ta ~= tb then
        if key == "made" then return ta < tb end
        return ta > tb
    end
    if ta and not tb then return true end
    if tb and not ta then return false end
    return ia < ib
end

local function SortList(scrollToSelected)
    local sv = S()
    if not sv.armorySort then return end
    local key = SortInfo().key
    if key == "game" then return end
    local list = ARMORY_KEYBOARD.list
    local dataList = ZO_ScrollList_GetDataList(list)
    local builds, others = {}, {}
    for _, entry in ipairs(dataList) do
        local data = entry.data
        if data and data.GetBuildIndex then builds[#builds + 1] = entry else others[#others + 1] = entry end
    end
    table.sort(builds, function(x, y) return Before(key, x.data, y.data) end)
    ZO_ClearNumericallyIndexedTable(dataList)
    local selectedAt
    for _, entry in ipairs(builds) do
        dataList[#dataList + 1] = entry
        if entry.data:GetBuildIndex() == ARMORY_KEYBOARD.selectedBuildIndex then selectedAt = #dataList end
    end
    for _, entry in ipairs(others) do dataList[#dataList + 1] = entry end
    ZO_ScrollList_Commit(list)
    if scrollToSelected and selectedAt then
        ZO_ScrollList_ScrollDataToCenter(list, selectedAt, nil, true)
    end
end

local function RefreshSortLabel()
    if not sortLabel then return end
    sortLabel:SetHidden(not S().armorySort)
    sortLabel:SetText(string.format(GetString(SI_FURYSQUALITYOFLIFE_SORT_ORDER), SortInfo().words) .. "  "
        .. zo_iconFormat("EsoUI/Art/Buttons/scrollbox_downArrow_up.dds", 16, 16))
end

local function MakeSortLabel()
    local window = ZO_Armory_Keyboard_TopLevel
    if sortLabel or not window then return end
    local divider = window:GetNamedChild("Divider")
    sortLabel = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_ArmorySort", window, CT_LABEL)
    sortLabel:SetFont(QOL.Theme.Font(LibFury.FONT_18_THICK))
    sortLabel:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    if divider then
        sortLabel:SetAnchor(TOPRIGHT, divider, BOTTOMRIGHT, 0, 4)
    else
        sortLabel:SetAnchor(TOPRIGHT, window, TOPRIGHT, -40, 40)
    end
    sortLabel:SetMouseEnabled(true)
    sortLabel:SetHandler("OnMouseUp", function(self, button, upInside)
        if not upInside then return end
        QOL.Theme.HideTip()
        ClearMenu()
        for _, sort in ipairs(SORTS) do
            AddMenuItem(sort.words, function()
                S().armorySortBy = sort.key
                RefreshSortLabel()
                ARMORY_KEYBOARD:RefreshBuilds(true)
            end)
        end
        ShowMenu(self)
    end)
    QOL.Theme.Tip(sortLabel, function()
        return string.format(GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_CLICK_ORDER), SortInfo().words, SortInfo().tip)
    end)
end

I.IsLocked, I.Times, I.SortList, I.RefreshSortLabel, I.MakeSortLabel = IsLocked, Times, SortList, RefreshSortLabel, MakeSortLabel
