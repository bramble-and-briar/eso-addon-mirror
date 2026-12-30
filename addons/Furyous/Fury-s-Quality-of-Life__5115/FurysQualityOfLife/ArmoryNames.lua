-- Armory style: a name for an armory build from its role, classes and sets. See Armory.lua.

local QOL = FurysQualityOfLife
local I = QOL.armoryInner
local Store, Times = I.Store, I.Times

-- Name suggestions for the armory build dialog, made from what the build holds: role, classes and main
-- gear sets by their nicknames, cut to the game's name limit.
local ROLE_WORD = { [LFG_ROLE_TANK] = "Tank", [LFG_ROLE_HEAL] = "Heal", [LFG_ROLE_DPS] = "DPS" }
local CLASS_SHORT = { [1] = "DK", [2] = "Sorc", [3] = "NB", [4] = "Den", [5] = "Necro", [6] = "Plar", [117] = "Arc" }
-- common nicknames by English set name (lower case, without "Perfected"); others use the fallback
local SET_NICK = {
    ["yolnahkriin"] = "Yol", ["claw of yolnahkriin"] = "Yol", ["pearlescent ward"] = "Pearl", ["lucent echoes"] = "Lucent",
    ["pillager's profit"] = "Pillager", ["powerful assault"] = "PA", ["spell power cure"] = "SPC", ["saxhleel champion"] = "Sax",
    ["roaring opportunist"] = "RO", ["pearls of ehlnofey"] = "Pearls", ["turning tide"] = "Tide", ["ozezan the inferno"] = "Oze",
    ["kjalnar's nightmare"] = "Kjal", ["nazaray"] = "Naz", ["encratis's behemoth"] = "Encratis", ["symphony of blades"] = "Symph",
    ["crimson oath's rive"] = "Crimson", ["drake's rush"] = "Drake", ["torug's pact"] = "Torug", ["ebon armory"] = "Ebon",
    ["fortified brass"] = "Brass", ["lord warden"] = "LW", ["tremorscale"] = "Tremor", ["stonekeeper"] = "SK",
    ["jorvuld's guidance"] = "Jorv", ["master architect"] = "MA", ["war machine"] = "WM", ["elemental catalyst"] = "Catalyst",
    ["zen's redress"] = "Zen", ["roar of alkosh"] = "Alkosh", ["way of martial knowledge"] = "MK", ["sunderflame"] = "Sunder",
    ["crushing wall"] = "Wall", ["pillar of nirn"] = "Pillar", ["arms of relequen"] = "Rele", ["kinras's wrath"] = "Kinras",
    ["ansuul's torment"] = "Ansuul", ["tzogvin's warband"] = "Tzog", ["coral riptide"] = "Coral", ["deadly strike"] = "Deadly",
    ["slimecraw"] = "Slime", ["velothi ur-mage's amulet"] = "Velothi", ["oakensoul ring"] = "Oak", ["order's wrath"] = "Order",
    ["bahsei's mania"] = "Bahsei", ["mother's sorrow"] = "MS", ["siroria's boon"] = "Siro", ["whorl of the depths"] = "Whorl",
    ["aegis caller"] = "Aegis", ["archdruid devyric"] = "Devyric", ["bog raider"] = "Bog", ["nunatak"] = "Nuna",
    ["spaulder of ruin"] = "Spaulder", ["harpooner's wading kilt"] = "Kilt", ["maligalig's maelstrom"] = "Mali",
    ["tarnished nightmare"] = "Tarnished", ["hrothgar's chill"] = "Hroth", ["baron thirsk"] = "Thirsk", ["mora scribe's thesis"] = "Thesis",
    ["crest of cyrodiil"] = "Crest", ["thunderous volley"] = "Volley", ["hexos' ward"] = "Hexos", ["mechanical acuity"] = "Acuity",
    ["sul-xan's torment"] = "Sul-Xan", ["perfect arms of relequen"] = "Rele", ["the morag tong"] = "Morag", ["vicious death"] = "Vicious",
    ["leviathan"] = "Levi", ["medusa"] = "Medusa", ["false god's devotion"] = "FGD", ["alessian order"] = "Alessian",
    ["hollowfang thirst"] = "Hollow", ["grand rejuvenation"] = "Rejuv", ["worm's raiment"] = "Worm", ["vestment of olorime"] = "Olorime",
    ["olorime"] = "Olorime", ["sentinel of rkugamz"] = "Rkug", ["troll king"] = "Troll", ["bloodspawn"] = "Bloodspawn",
    ["engine guardian"] = "Engine", ["earthgore"] = "Earthgore", ["the troll king"] = "Troll", ["spectre's eye"] = "Spectre",
}
local SMALL_WORDS = { ["of"] = true, ["the"] = true, ["a"] = true, ["an"] = true, ["and"] = true, ["to"] = true }
local GEAR_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}

-- a set's nickname: from the table, else its first real word ("Spattering ..." -> "Spat")
-- The first letters of a text: a letter like é or ш is more than one byte.
local function FirstLetters(text, count)
    local letters = {}
    for letter in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
        if #letters == count then break end
        letters[#letters + 1] = letter
    end
    return table.concat(letters)
end

local function SetNick(name)
    name = zo_strformat("<<1>>", name or "")
    local key = zo_strlower(name)
    if string.sub(key, 1, 10) == "perfected " then
        key = string.sub(key, 11)
        name = string.sub(name, 11)
    end
    if SET_NICK[key] then return SET_NICK[key] end
    for found in string.gmatch(name, "[^%s]+") do
        if not SMALL_WORDS[zo_strlower(found)] then
            local word = string.gsub(found, "'s$", "")
            word = string.gsub(word, "'$", "")
            if ZoUTF8StringLength(word) > 6 then word = FirstLetters(word, 4) end
            return word
        end
    end
    return ""
end

local function ClassShort(classId)
    if CLASS_SHORT[classId] then return CLASS_SHORT[classId] end
    -- a class added after this was written: the first letters of its name
    local name = zo_strformat("<<1>>", GetClassName(GENDER_MALE, classId))
    if name == "" then return nil end
    return FirstLetters(name, 4)
end

local function BuildRole(buildIndex)
    local role = Times(buildIndex).role
    local look = Store()[buildIndex]
    if not role and look then role = look.role end
    if role and ROLE_WORD[role] then return ROLE_WORD[role] end
    -- nothing saved: most points in health reads as a tank
    local health = GetArmoryBuildAttributeSpentPoints(buildIndex, ATTRIBUTE_HEALTH)
    local magicka = GetArmoryBuildAttributeSpentPoints(buildIndex, ATTRIBUTE_MAGICKA)
    local stamina = GetArmoryBuildAttributeSpentPoints(buildIndex, ATTRIBUTE_STAMINA)
    if health > 0 and health >= magicka and health >= stamina then return "Tank" end
    if magicka + stamina > 0 then return "DPS" end
    return nil
end

-- the classes of the build's slotted class skills, most used first
-- The short class name behind a class skill, or nil for an empty slot or any other skill.
local function ClassOfSkill(abilityId)
    if not abilityId or abilityId == 0 then return nil end
    local skillType, lineIndex = GetSpecificSkillAbilityKeysByAbilityId(abilityId)
    if skillType ~= SKILL_TYPE_CLASS or not lineIndex then return nil end
    return ClassShort(GetSkillLineClassId(skillType, lineIndex))
end

local function BuildClasses(buildIndex)
    local counts, order = {}, {}
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 do
            local short = ClassOfSkill(GetArmoryBuildSlotBoundId(buildIndex, slot, bar))
            if short and not counts[short] then order[#order + 1] = short end
            if short then counts[short] = (counts[short] or 0) + 1 end
        end
    end
    table.sort(order, function(a, b) return counts[a] > counts[b] end)
    return order
end

-- the build's gear sets, most pieces first (two pieces or more, or a mythic)
local function BuildSets(buildIndex)
    local counts, order, mythic = {}, {}, {}
    for _, slot in ipairs(GEAR_SLOTS) do
        local state, bagId, slotIndex = GetArmoryBuildEquipSlotInfo(buildIndex, slot)
        local link = state == ARMORY_BUILD_EQUIP_SLOT_STATE_VALID and GetItemLink(bagId, slotIndex)
        local hasSet, setName
        if link then hasSet, setName = GetItemLinkSetInfo(link) end
        local inSet = hasSet and setName and setName ~= ""
        if inSet and not counts[setName] then order[#order + 1] = setName end
        if inSet then counts[setName] = (counts[setName] or 0) + 1 end
        if inSet and GetItemLinkDisplayQuality(link) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE then
            mythic[setName] = true
        end
    end
    local sets = {}
    for _, name in ipairs(order) do
        if counts[name] >= 2 or mythic[name] then sets[#sets + 1] = name end
    end
    table.sort(sets, function(a, b) return counts[a] > counts[b] end)
    return sets
end

local function Join(role, classes, sets)
    local parts = {}
    if role then parts[#parts + 1] = role end
    if #classes > 0 then parts[#parts + 1] = table.concat(classes, "/") end
    if #sets > 0 then parts[#parts + 1] = table.concat(sets, "/") end
    return table.concat(parts, " ")
end

function QOL.SuggestBuildName(buildIndex)
    local limit = MAX_ARMORY_BUILD_NAME_LENGTH or 20
    local role = BuildRole(buildIndex)
    local classes, sets = {}, {}
    for i, short in ipairs(BuildClasses(buildIndex)) do
        if i <= 3 then classes[#classes + 1] = short end
    end
    for _, name in ipairs(BuildSets(buildIndex)) do
        local nick = SetNick(name)
        if nick ~= "" and #sets < 3 then sets[#sets + 1] = nick end
    end
    -- drop the least important parts until it fits: last set first, then the last class
    local text = Join(role, classes, sets)
    while ZoUTF8StringLength(text) > limit and #sets > 0 do
        table.remove(sets)
        text = Join(role, classes, sets)
    end
    while ZoUTF8StringLength(text) > limit and #classes > 1 do
        table.remove(classes)
        text = Join(role, classes, sets)
    end
    if ZoUTF8StringLength(text) > limit then text = FirstLetters(text, limit) end
    return text
end

local function MakeNameLink()
    local dialog = ZO_ArmoryBuildSettingsDialog
    if I.nameLink or not dialog then return end
    local edit = dialog:GetNamedChild("ContentContainerEdit")
    local box = dialog:GetNamedChild("ContentContainerEditBox")
    if not edit or not box then return end
    I.nameLink = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_ArmoryNameSuggest", dialog, CT_LABEL)
    I.nameLink:SetFont(QOL.Theme.Font(LibFury.FONT_16))
    I.nameLink:SetColor(QOL.Theme.GOOD:UnpackRGBA())
    I.nameLink:SetText(GetString(SI_LIBFURY_W_SUGGEST_A_NAME))
    I.nameLink:SetAnchor(BOTTOMRIGHT, edit, TOPRIGHT, 0, -3)
    I.nameLink:SetMouseEnabled(true)
    I.nameLink:SetHandler("OnMouseUp", function(_, _, upInside)
        if not upInside then return end
        local buildData = dialog.object and dialog.object.selectedBuildData
        if not buildData then return end
        -- With Fury's Armory Toolset on, armory slots hold bases, so it names them
        local fa = FurysArmory
        local text
        if fa ~= nil and fa.SuggestBuildName ~= nil and fa.SV() ~= nil and fa.IsOn() then
            text = fa.SuggestBuildName(buildData:GetBuildIndex())
        else
            text = QOL.SuggestBuildName(buildData:GetBuildIndex())
        end
        if text == "" then
            PlaySound(SOUNDS.NEGATIVE_CLICK); QOL.Theme.Note(GetString(SI_FURYSQUALITYOFLIFE_NOTHING_TO_NAME_THIS_BUILD_BY), "bad")
            return
        end
        PlaySound(SOUNDS.DEFAULT_CLICK)
        box:SetText(text)
        box:TakeFocus()
    end)
    QOL.Theme.Tip(I.nameLink, GetString(SI_FURYSQUALITYOFLIFE_FURYS_QUALITY_OF_LIFE_FILLS_IN_A))
end

I.MakeNameLink = MakeNameLink
