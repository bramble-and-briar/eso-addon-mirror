-- Fury's Quality of Life - Crafting order (2026.12.22.04, Albert's ask)
-- Reads the one-line order code that the Fury's Crafting Discord bot posts and puts each piece in
-- Dolgubon's Lazy Set Crafter's queue. Paste the Discord message into the box, press Add.
--
-- The code: LSC1;@name;CP160;quality;style;tip|piece|piece...
--   w1-w3 = slot,weapon,set,trait,enchant[,quality,style]   weapon 1 axe ... 7 dagger, 8 bow,
--           9 inferno, 10 ice, 11 lightning, 12 resto, 13 shield
--   a0-a6 = slot,weight,set,trait,enchant[,quality,style]   head, shoulders, chest, hands, waist,
--           legs, feet; weight 1 light, 2 medium, 3 heavy
--   j0-j2 = slot,set,trait,enchant[,quality]                necklace, ring, ring
-- set = game set id (= LibLazyCrafting set index), trait = ITEM_TRAIT_TYPE, enchant = the enchant
-- id of LibLazyCrafting's glyph list, quality 1-5, style = game style id (0 = crafter's choice).
-- A piece's own quality/style win over the header's. Level "CP160" or a plain level ("50").
--
-- How: LibLazyCrafting makes the item link of each piece (getItemLinkFromParticulars), and Lazy
-- Set Crafter's own addByItemLinkToQueue reads it, as its mail import does. Neither addon is
-- required: without them the window says what is missing. Nothing is built or registered until
-- the window opens (only the slash command and the key exist before).

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "CraftOrder"
local SCENE = "FurysQualityOfLifeCraftOrder"
local W, H = 760, 700

local win
local pieces = {}     -- read from the box: { text, link, problem }
local who, orderName = "", ""

-- Weapon numbers of the code -> station and LibLazyCrafting pattern.
local WEAPONS = {
    [1] = { CRAFTING_TYPE_BLACKSMITHING, 1 }, [2] = { CRAFTING_TYPE_BLACKSMITHING, 2 },
    [3] = { CRAFTING_TYPE_BLACKSMITHING, 3 }, [4] = { CRAFTING_TYPE_BLACKSMITHING, 4 },
    [5] = { CRAFTING_TYPE_BLACKSMITHING, 5 }, [6] = { CRAFTING_TYPE_BLACKSMITHING, 6 },
    [7] = { CRAFTING_TYPE_BLACKSMITHING, 7 }, [8] = { CRAFTING_TYPE_WOODWORKING, 1 },
    [9] = { CRAFTING_TYPE_WOODWORKING, 3 },   [10] = { CRAFTING_TYPE_WOODWORKING, 4 },
    [11] = { CRAFTING_TYPE_WOODWORKING, 5 },  [12] = { CRAFTING_TYPE_WOODWORKING, 6 },
    [13] = { CRAFTING_TYPE_WOODWORKING, 2 },
}
-- Armor slots a0-a6 (head, shoulders, chest, hands, waist, legs, feet) -> LibLazyCrafting's armor
-- order (chest 1, feet 2, hands 3, head 4, legs 5, shoulders 6, waist 7).
local ARMOR_ORDER = { [0] = 4, [1] = 6, [2] = 1, [3] = 3, [4] = 7, [5] = 5, [6] = 2 }
local EQUIP = { [0] = EQUIP_TYPE_NECK, [1] = EQUIP_TYPE_RING, [2] = EQUIP_TYPE_RING }

local function Ready()
    return LibLazyCrafting ~= nil and LibLazyCrafting.getItemLinkFromParticulars ~= nil
        and DolgubonSetCrafter ~= nil and DolgubonSetCrafter.addByItemLinkToQueue ~= nil
end

local function Split(text, sep)
    local out = {}
    for part in string.gmatch(text .. sep, "(.-)" .. sep) do out[#out + 1] = part end
    return out
end

-- The three glyph runes for an enchant id at this level and quality (nil when there is none).
local function Runes(enchantId, isCP, level, quality)
    if not enchantId or enchantId == 0 then return nil end
    local essences, potencies, aspects = LibLazyCrafting.getGlyphInfo()
    local parity, essence
    for _, row in ipairs(essences) do
        if row[1] == enchantId then parity, essence = -1, row[9] end
        if row[2] == enchantId then parity, essence = 1, row[9] end
    end
    if not essence then return nil end
    local glyphLevel = LibLazyCrafting.closestGlyphLevel(isCP, level)
    local potency
    for _, row in ipairs(potencies) do
        if row[1] == parity and ((isCP and row.cp == glyphLevel) or (not isCP and row.lvl == glyphLevel)) then
            potency = row[2]
        end
    end
    if not potency then return nil end
    return potency, essence, aspects[quality]
end

local function MakeLink(station, pattern, isCP, level, style, trait, set, quality, enchant)
    local potency, essence, aspect = Runes(enchant, isCP, level, quality)
    return LibLazyCrafting.getItemLinkFromParticulars(pattern, isCP, level, style, trait + 1,
        station, set, quality, potency, essence, aspect)
end

-- One piece of the code -> { link } or { problem }.
local function ReadPiece(token, order)
    local f = Split(string.gsub(token, "%s", ""), ",")
    local kind, slot = string.match(f[1] or "", "^(%a)(%d)$")
    slot = tonumber(slot)
    local n = {}
    for i = 2, #f do n[i] = tonumber(f[i]) end
    local station, pattern, set, trait, enchant, quality, style, equip
    if kind == "w" and n[2] and WEAPONS[n[2]] then
        station, pattern = WEAPONS[n[2]][1], WEAPONS[n[2]][2]
        set, trait, enchant, quality, style = n[3], n[4], n[5], n[6], n[7]
        -- Nirnhoned has an armor and a weapon number; a shield uses the armor one
        if n[2] == 13 then
            if trait == ITEM_TRAIT_TYPE_WEAPON_NIRNHONED then trait = ITEM_TRAIT_TYPE_ARMOR_NIRNHONED end
        elseif trait == ITEM_TRAIT_TYPE_ARMOR_NIRNHONED then
            trait = ITEM_TRAIT_TYPE_WEAPON_NIRNHONED
        end
    elseif kind == "a" and ARMOR_ORDER[slot] and n[2] then
        local index = ARMOR_ORDER[slot]
        if n[2] == 1 then
            station, pattern = CRAFTING_TYPE_CLOTHIER, index == 1 and 1 or index + 1   -- chest = robe
        elseif n[2] == 2 then
            station, pattern = CRAFTING_TYPE_CLOTHIER, index + 8
        elseif n[2] == 3 then
            station, pattern = CRAFTING_TYPE_BLACKSMITHING, index + 7
        end
        set, trait, enchant, quality, style = n[3], n[4], n[5], n[6], n[7]
        if trait == ITEM_TRAIT_TYPE_WEAPON_NIRNHONED then trait = ITEM_TRAIT_TYPE_ARMOR_NIRNHONED end
    elseif kind == "j" and EQUIP[slot] then
        station, equip = CRAFTING_TYPE_JEWELRYCRAFTING, EQUIP[slot]
        set, trait, enchant, quality = n[2], n[3], n[4], n[5]
    end
    if not station or not set or not trait then
        return { problem = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_BAD_PIECE), text = token }
    end
    quality = (quality and quality >= 1 and quality <= 5) and quality or order.quality
    if style == nil then style = order.style end
    if station == CRAFTING_TYPE_JEWELRYCRAFTING then style = 0 end
    if set ~= 0 and not LibLazyCrafting.GetSetIndexes()[set] then
        return { problem = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NOT_CRAFTABLE), text = token }
    end
    local link
    if equip then
        -- ring and necklace patterns are swapped for some sets: take the one that makes the right piece
        for try = 1, 2 do
            local made = MakeLink(station, try, order.isCP, order.level, style, trait, set, quality, enchant)
            if made and GetItemLinkEquipType(made) == equip then link = made end
        end
    else
        link = MakeLink(station, pattern, order.isCP, order.level, style, trait, set, quality, enchant)
    end
    if not link then
        return { problem = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_BAD_PIECE), text = token }
    end
    return { link = link }
end

-- Reads the whole box. The code may sit anywhere in the pasted Discord message.
local function Read(text)
    pieces, who, orderName = {}, "", ""
    text = string.gsub(text or "", "||", "|")   -- a game text box may double each pipe
    -- the whole line: an @name may hold a space (2026.12.22.05, Albert's "@TESTING ONLY" test)
    local code = string.match(text, "LSC1;[^\r\n]+")
    if not code then return nil end
    code = zo_strtrim(code)
    local parts = Split(code, "|")
    local head = Split(parts[1], ";")
    local levelText = head[3] or ""
    local cp = tonumber(string.match(zo_strlower(levelText), "^cp%s*(%d+)$"))
    local order = {
        isCP = cp ~= nil,
        level = cp or tonumber(levelText) or 160,
        quality = tonumber(head[4]) or 1,
        style = tonumber(head[5]) or 0,
    }
    if not cp and not tonumber(levelText) then order.isCP = true end
    orderName = zo_strtrim(head[2] or "?")
    who = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_FOR), orderName,
        order.isCP and ("CP" .. order.level) or order.level,
        ZO_CommaDelimitNumber(tonumber(head[6]) or 0))
    if not Ready() then return true end
    for i = 2, #parts do
        if parts[i] ~= "" then pieces[#pieces + 1] = ReadPiece(parts[i], order) end
    end
    return true
end

-- One list line: the item link (in its quality's color), trait, enchant and style.
local function Line(piece)
    if piece.problem then
        return QOL.Theme.BAD:Colorize(piece.problem .. ": " .. piece.text)
    end
    local link = piece.link
    local bits = { link }
    local trait = GetItemLinkTraitInfo(link)
    if trait ~= ITEM_TRAIT_TYPE_NONE then bits[#bits + 1] = GetString("SI_ITEMTRAITTYPE", trait) end
    local _, enchantHeader = GetItemLinkEnchantInfo(link)
    if enchantHeader and enchantHeader ~= "" then bits[#bits + 1] = enchantHeader end
    if GetItemLinkFilterTypeInfo(link) ~= ITEMFILTERTYPE_JEWELRY then
        local style = GetItemLinkItemStyle(link)
        bits[#bits + 1] = style == 0 and GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ANY_STYLE) or GetItemStyleName(style)
    end
    return table.concat(bits, "  ·  ")
end

local function Count()
    local n = 0
    for _, piece in ipairs(pieces) do if piece.link then n = n + 1 end end
    return n
end

local function Refresh()
    local T = QOL.Theme
    local found = Read(win.box:GetText())
    local lines = {}
    if not Ready() then
        lines[1] = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEED_LSC))
    elseif found == nil and win.box:GetText() ~= "" then
        lines[1] = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NO_CODE))
    end
    for _, piece in ipairs(pieces) do lines[#lines + 1] = Line(piece) end
    win.who:SetText(found and who or "")
    win.list:SetText(table.concat(lines, "\n"))
    local n = Count()
    win.add:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADD), n))
    T.FitButton(win.add)
    win.add:SetEnabled(n > 0)
end

local function Add()
    if not Ready() then return end
    local n = 0
    for _, piece in ipairs(pieces) do
        if piece.link then
            DolgubonSetCrafter.addByItemLinkToQueue(piece.link)
            n = n + 1
        end
    end
    if n == 0 then return end
    QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADDED), n, orderName))
    -- empty the box so the same order can't go in twice by a second click
    win.box:SetText("")   -- OnTextChanged refreshes the list
end

local function Label(name, parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    return label
end

local function Make()
    if win then return end
    local T = QOL.Theme
    win = {}
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win.top = top
    top:SetDimensions(W, H)
    top:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    top:SetMouseEnabled(true)
    top:SetMovable(true)
    top:SetClampedToScreen(true)
    top:SetHidden(true)
    WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP):SetAnchorFill(top)
    local title = Label(NAME .. "Title", top, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 12)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Close", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:Hide(SCENE) end)
    T.CloseTip(close)
    T.Window(top)
    T.SetTitle(top, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER), QOL.version)
    if T.NotMain then T.NotMain(top) end
    T.TitleIcons(top, close)

    local hint = Label(NAME .. "Hint", top, T.FONT_SMALL, T.MUTED)
    hint:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 60)
    hint:SetAnchor(TOPRIGHT, top, TOPRIGHT, -20, 60)
    hint:SetText(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_HINT))

    local boxBg = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "BoxBg", top, "ZO_MultiLineEditBackdrop_Keyboard")
    boxBg:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 88)
    boxBg:SetAnchor(TOPRIGHT, top, TOPRIGHT, -16, 88)
    boxBg:SetHeight(110)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Box", boxBg, "ZO_DefaultEditMultiLineForBackdrop")
    box:SetFont(T.Font(T.FONT_SMALL))
    box:SetMultiLine(true)
    box:SetNewLineEnabled(true)
    box:SetMaxInputChars(5000)
    box:SetHandler("OnTextChanged", function() Refresh() end)
    T.SkinEdit(boxBg, box)
    win.box = box

    win.who = Label(NAME .. "Who", top, T.FONT_BODY, T.WARN)
    win.who:SetAnchor(TOPLEFT, boxBg, BOTTOMLEFT, 4, 12)
    win.who:SetAnchor(TOPRIGHT, boxBg, BOTTOMRIGHT, -4, 12)

    win.list = Label(NAME .. "List", top, T.FONT_BODY, T.TEXT)
    win.list:SetAnchor(TOPLEFT, win.who, BOTTOMLEFT, 0, 10)
    win.list:SetAnchor(TOPRIGHT, win.who, BOTTOMRIGHT, 0, 10)
    win.list:SetMouseEnabled(true)
    win.list:SetLinkEnabled(true)
    win.list:SetHandler("OnLinkMouseUp", function(_, _, link, button)
        ZO_LinkHandler_OnLinkMouseUp(link, button, win.list)
    end)

    win.add = T.Button(NAME .. "Add", top, zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADD), 0), Add,
        GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADD_TIP))
    win.add:SetAnchor(BOTTOMLEFT, top, BOTTOMLEFT, 20, -16)
    local clear = T.Button(NAME .. "Clear", top, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CLEAR), function()
        win.box:SetText("")
    end, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CLEAR_TIP))
    clear:SetAnchor(LEFT, win.add, RIGHT, 10, 0)

    local fragment = ZO_SimpleSceneFragment:New(top)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            Refresh()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            win.box:LoseFocus()
            T.HideTip()
        end
    end)
    local scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end

function QOL.ToggleCraftOrder()
    Make()
    if SCENE_MANAGER:IsShowing(SCENE) then
        SCENE_MANAGER:Hide(SCENE)
    else
        SCENE_MANAGER:Show(SCENE)
        win.box:TakeFocus()
    end
end

function QOL.InitCraftOrder()
    QOL.Theme.Slash(function() QOL.ToggleCraftOrder() end, "/fcraftorder")
end
