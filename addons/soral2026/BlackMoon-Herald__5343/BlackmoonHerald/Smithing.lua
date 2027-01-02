-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- The four stations for metal, cloth and leather, wood, and jewelry: making, refining, improving,
-- taking apart and research. Whatever uses up a thing for good wants a second click, and locked
-- things and those of the armory never appear.
local HUD = BlackmoonHerald
local Craft = HUD.Craft
local CHAMPION = 1000 -- added to a level that counts champion points
local TRAITLESS = ITEM_TRAIT_TYPE_NONE or 0

local function TraitName(kind) return kind == TRAITLESS and "No trait" or Craft.Clean(GetString("SI_ITEMTRAITTYPE", kind)) end
local function Step(value) return value >= CHAMPION and Craft.Level(0, value - CHAMPION) or Craft.Level(value) end

local function Smithing(key, title, craft, bonus, about, makes)
    local choices, kinds = {}, {}
    for i, make in ipairs(makes) do choices[i], kinds[i] = make[1], make[2] end
    local REFINE, IMPROVE, APART, RESEARCH, FURNITURE = #makes + 1, #makes + 2, #makes + 3, #makes + 4, #makes + 5
    for _, name in ipairs({ "Refine", "Improve", "Deconstruct", "Research", "Furnishings" }) do choices[#choices + 1] = name end

    local S = { key = key, scene = "smithing", name = zo_strlower(title), title = title, craft = craft, about = about, taken = "",
        hint = "Click a row to see what it takes.", manyHint = "Tick what may go. Plain ones are of low quality, in no set and teach you nothing.", choices = choices, game = {} }
    Craft.Station(S)
    local state = S.state
    state.trait, state.styles, state.group = TRAITLESS, {}, {}
    local styled = not DoesSmithingTypeIgnoreStyleItems(craft)
    local patterns, levels, byLevel, wanted, studied = {}, {}, {}, {}, {}

    function S.Taken() return false end -- the other addons only stand beside these stations
    function S.Game() return SMITHING end
    function S.Keys() return SMITHING.keybindStripDescriptor end
    function S.GoTo(what) if what then ZO_MenuBar_SelectDescriptor(SMITHING.modeBar, what) end end
    function S.LeaveRecipes() if SMITHING.mode == SMITHING_MODE_RECIPES then ZO_MenuBar_SelectDescriptor(SMITHING.modeBar, SMITHING_MODE_CREATION) end end
    local function Rank() return GetNonCombatBonus(bonus) end
    local function Making(choice) return kinds[choice] ~= nil end

    -- Sets: a station of its own set, or the great station that knows many
    local function Great() return GetNumConsolidatedSmithingSets() > 0 end

    -- Every piece of one choice, with its materials by the level they give.
    local function ReadPatterns(choice)
        patterns, levels, byLevel = {}, {}, {}
        local sets, plain = {}, {}
        for i = 1, GetNumSmithingPatterns() do
            local name, base, icon, materials, needs, knows, filter = GetSmithingPatternInfo(i)
            if kinds[choice](filter, i) then
                local p = { index = i, name = Craft.Clean(base and base ~= "" and base or name), icon = icon, needs = needs, knows = knows, at = {} }
                local first = {}
                for m = 1, materials do
                    local stuff, _, stack, _, _, _, _, _, instance, rank, level, champion = GetSmithingPatternMaterialItemInfo(i, m)
                    first[instance] = first[instance] or m -- the game counts one material, however much of it is used
                    local value = champion and CHAMPION + level or level
                    if not p.at[value] or stack < p.at[value].stack then p.at[value] = { material = first[instance], instance = instance, stack = stack, rank = rank, name = Craft.Clean(stuff) } end
                    if not byLevel[value] then
                        byLevel[value] = { key = value, value = value, rank = rank, stack = stack, name = Step(value), about = Craft.Clean(stuff), have = GetCurrentSmithingMaterialItemCount(i, first[instance]) }
                        levels[#levels + 1] = byLevel[value]
                    end
                end
                table.insert(needs > 0 and sets or plain, p)
            end
        end
        table.sort(levels, function(a, b) return a.value < b.value end)
        S.sets = #sets > 0
        patterns = S.sets and (Great() or state.plain ~= true) and sets or plain
        if state.trait ~= TRAITLESS then -- weapons and armor have different traits
            for i = 1, GetNumSmithingTraitItems() do
                if GetSmithingTraitItemInfo(i) == state.trait and patterns[1] and not IsSmithingTraitItemValidForPattern(patterns[1].index, i) then state.trait = TRAITLESS end
            end
        end
        -- The highest one that fits the character, the skill and the bag.
        if not state.level or not byLevel[state.level] then
            local own = GetUnitEffectiveChampionPoints("player")
            own = own > 0 and CHAMPION + own or GetUnitLevel("player")
            state.level = levels[1] and levels[1].value
            for _, l in ipairs(levels) do if l.value <= own and l.rank <= Rank() and l.have >= l.stack then state.level = l.value end end
        end
    end

    local function KnownFor(style)
        for _, p in ipairs(patterns) do if IsSmithingStyleKnown(style, p.index) then return true end end
        return false
    end
    -- The chosen style, else the known one with the most stones.
    local function Style()
        if not styled then return 1 end
        if state.style then return state.style end
        local best, most
        for style = 1, 9 do
            if KnownFor(style) then
                local count = GetCurrentSmithingStyleItemCount(style)
                if not most or count > most then best, most = style, count end
            end
        end
        return best or 1
    end
    local function TraitIndex(kind)
        for i = 1, GetNumSmithingTraitItems() do
            local trait, stone = GetSmithingTraitItemInfo(i)
            if trait == kind then return i, stone end
        end
    end

    local function LevelOption()
        return { name = "Level and material",
            text = function() return state.level and Step(state.level) .. ", " .. byLevel[state.level].about or "none" end,
            values = function()
                for _, l in ipairs(levels) do
                    l.grey = l.rank > Rank() or l.have < 1
                    l.right, l.below = l.have .. " in stock", l.rank > Rank() and "Needs rank " .. l.rank .. " of the material skill" or ""
                end
                return levels
            end,
            get = function() return state.level end, set = function(value) state.level = value end }
    end
    local function StyleOption()
        return { name = "Style",
            text = function() local style = Style() return Craft.Clean(GetItemStyleName(style)) .. ", " .. GetCurrentSmithingStyleItemCount(style) end,
            values = function()
                local list, universal = {}, GetUniversalStyleId()
                for i = 1, GetNumValidItemStyles() do
                    local style = GetValidItemStyleId(i)
                    if style > 0 and style ~= universal and KnownFor(style) then
                        local link, count = GetItemStyleMaterialLink(style, LINK_STYLE_DEFAULT), GetCurrentSmithingStyleItemCount(style)
                        list[#list + 1] = { key = style, value = style, name = Craft.Clean(GetItemStyleName(style)), about = Craft.Clean(GetItemLinkName(link)), link = link, right = count .. " in stock", grey = count < 1, count2 = count }
                    end
                end
                table.sort(list, function(a, b)
                    if a.grey ~= b.grey then return b.grey end
                    return a.name < b.name
                end)
                return list
            end,
            get = Style, set = function(value) state.style = value end }
    end
    local function TraitOption()
        return { name = "Trait",
            text = function() return TraitName(state.trait) end,
            values = function()
                local list = { { key = 0, value = TRAITLESS, name = "No trait" } }
                for i = 1, GetNumSmithingTraitItems() do
                    local kind, stone, icon = GetSmithingTraitItemInfo(i)
                    if kind and kind ~= TRAITLESS and patterns[1] and IsSmithingTraitItemValidForPattern(patterns[1].index, i) then
                        local known, count = 0, GetCurrentSmithingTraitItemCount(i)
                        for _, p in ipairs(patterns) do if IsSmithingTraitKnownForPattern(p.index, kind) then known = known + 1 end end
                        local link = GetSmithingTraitItemLink(i, LINK_STYLE_DEFAULT)
                        local _, does = GetItemLinkTraitInfo(link)
                        list[#list + 1] = { key = kind, value = kind, name = TraitName(kind), icon = icon, link = link, about = does and does ~= "" and Craft.Plain(does) or Craft.Clean(stone),
                            right = count .. " " .. Craft.Clean(stone), below = string.format("researched for %d of %d", known, #patterns), grey = known == 0 or count < 1 }
                    end
                end
                return list
            end,
            get = function() return state.trait end, set = function(value) state.trait = value end }
    end
    local function SetOption()
        return { name = "Set",
            text = function()
                if Great() then
                    local id = GetActiveConsolidatedSmithingItemSetId()
                    return id and id ~= 0 and Craft.Clean(GetItemSetName(id)) or "No set"
                end
                return state.plain and "No set" or state.setName or "The set of this station"
            end,
            values = function()
                if not Great() then return { { key = 1, value = false, name = state.setName or "The set of this station" }, { key = 2, value = true, name = "No set" } } end
                local list = {}
                for i = 1, GetNumConsolidatedSmithingSets() do
                    if IsConsolidatedSmithingSetIndexUnlocked(i) then
                        local id = GetConsolidatedSmithingItemSetIdByIndex(i)
                        list[#list + 1] = { key = i, value = i, id = id, name = Craft.Clean(GetItemSetName(id)) }
                    end
                end
                table.sort(list, function(a, b) return a.name < b.name end)
                table.insert(list, 1, { key = 0, value = 0, id = 0, name = "No set" })
                return list
            end,
            get = function()
                if not Great() then return state.plain == true end
                local id = GetActiveConsolidatedSmithingItemSetId() or 0
                for i = 1, GetNumConsolidatedSmithingSets() do if id ~= 0 and GetConsolidatedSmithingItemSetIdByIndex(i) == id then return i end end
                return 0
            end,
            set = function(value)
                if Great() then SetActiveConsolidatedSmithingSetByIndex(value ~= 0 and value or nil) else state.plain = value end
                if Making(S.window.chosen) then ReadPatterns(S.window.chosen) end
            end }
    end

    -- Weapons or armor, light or medium: the same two kinds that this station makes. Jewelry has one.
    local function GroupOfLine(i)
        if craft == CRAFTING_TYPE_CLOTHIER then return i > GetNumSmithingResearchLines(craft) / 2 and 2 or 1 end -- first all light pieces, then the medium ones
        return GetItemTraitTypeCategory((GetSmithingResearchLineTraitInfo(craft, i, 1))) == ITEM_TRAIT_TYPE_CATEGORY_ARMOR and 2 or 1
    end
    local function GroupOfItem(bag, slot)
        if craft == CRAFTING_TYPE_CLOTHIER then return GetItemArmorType(bag, slot) == ARMORTYPE_MEDIUM and 2 or 1 end
        local weapon = GetItemWeaponType(bag, slot)
        return (weapon == WEAPONTYPE_NONE or weapon == WEAPONTYPE_SHIELD) and 2 or 1
    end
    local function GroupOption(choice)
        return { name = "Kind",
            text = function() return state.group[choice] and makes[state.group[choice]][1] or "All kinds" end,
            values = function()
                local list = { { key = 0, name = "All kinds" } }
                for i, make in ipairs(makes) do list[i + 1] = { key = i, value = i, name = make[1] } end
                if choice == RESEARCH then
                    for i = 1, GetNumSmithingResearchLines(craft) do
                        local count, v = select(3, GetSmithingResearchLineInfo(craft, i)), list[GroupOfLine(i) + 1]
                        v.all, v.known = (v.all or 0) + count, v.known or 0
                        for t = 1, count do if select(3, GetSmithingResearchLineTraitInfo(craft, i, t)) then v.known = v.known + 1 end end
                        v.right = string.format("%d of %d known", v.known, v.all)
                    end
                end
                return list
            end,
            get = function() return state.group[choice] end,
            set = function(value)
                state.group[choice] = value
                if choice == RESEARCH then state.line = nil end
            end }
    end

    function S.Options(choice)
        if #makes > 1 and (choice == IMPROVE or choice == APART) then return { GroupOption(choice) } end
        if choice == RESEARCH then
            local options = { { name = "Piece", text = function() return state.line or "Every piece" end,
                values = function()
                    local list = { { key = 0, name = "Every piece" } }
                    for i = 1, GetNumSmithingResearchLines(craft) do
                        local name, icon, count = GetSmithingResearchLineInfo(craft, i)
                        local known = 0
                        for t = 1, count do if select(3, GetSmithingResearchLineTraitInfo(craft, i, t)) then known = known + 1 end end
                        if not state.group[RESEARCH] or GroupOfLine(i) == state.group[RESEARCH] then
                            list[#list + 1] = { key = i, value = Craft.Clean(name), name = Craft.Clean(name), icon = icon, right = string.format("%d of %d known", known, count), grey = known == count }
                        end
                    end
                    return list
                end,
                get = function() return state.line end, set = function(value) state.line = value end } }
            if #makes > 1 then table.insert(options, 1, GroupOption(choice)) end
            return options
        end
        if not Making(choice) then return {} end
        local options = { LevelOption() }
        if styled then options[2] = StyleOption() end
        options[#options + 1] = TraitOption()
        if S.sets or Great() then options[#options + 1] = SetOption() end
        return options
    end

    -- Research: every trait of every piece that is not known, with the cheapest thing that teaches it
    local function CanTeach()
        local things = {}
        Craft.EachItem(Craft.BAGS, function(bag, slot)
            if GetItemTraitInformation(bag, slot) == ITEM_TRAIT_INFORMATION_CAN_BE_RESEARCHED and not IsItemInArmory(bag, slot) then
                local link = GetItemLink(bag, slot)
                local set = GetItemLinkSetInfo(link)
                things[#things + 1] = { bag = bag, slot = slot, link = link, trait = GetItemTrait(bag, slot), name = Craft.Clean(GetItemName(bag, slot)), quality = GetItemDisplayQuality(bag, slot), set = set,
                    worth = (set and 100 or 0) + GetItemDisplayQuality(bag, slot) * 10 + (bag == BAG_BACKPACK and 0 or 1) }
            end
        end)
        return things
    end

    local function ReadResearch()
        studied = { running = 0, most = GetMaxSimultaneousSmithingResearch(craft) }
        local things = CanTeach()
        for i = 1, GetNumSmithingResearchLines(craft) do
            local line, icon, count, seconds = GetSmithingResearchLineInfo(craft, i)
            line = Craft.Clean(line)
            local busy = false
            for t = 1, count do
                local trait, about, known = GetSmithingResearchLineTraitInfo(craft, i, t)
                if not known then
                    local duration, left = GetSmithingResearchLineTraitTimes(craft, i, t)
                    local r = { key = i .. " " .. t, line = line, group = GroupOfLine(i), icon = icon, name = line .. ": " .. TraitName(trait), does = Craft.Plain(about), seconds = seconds }
                    if duration and left then
                        r.left, busy = left, true
                        studied.running = studied.running + 1
                    else
                        for _, thing in ipairs(things) do
                            if thing.trait == trait and CanItemBeSmithingTraitResearched(thing.bag, thing.slot, craft, i, t) and (not r.thing or thing.worth < r.thing.worth) then r.thing = thing end
                        end
                    end
                    studied[#studied + 1] = r
                end
            end
            for _, r in ipairs(studied) do if r.line == line then r.busy = busy end end
        end
    end

    function S.Read(choice)
        wanted = {}
        for _, n in ipairs(HUD.WritNeeds()) do
            if n.craft == craft and not n.bring and not n.master then
                local pattern, material = GetSmithingPatternInfoForItemId(n.id, n.material, craft)
                if pattern and material then
                    local _, _, stack, _, _, _, _, _, instance = GetSmithingPatternMaterialItemInfo(pattern, material)
                    wanted[#wanted + 1] = { pattern = pattern, instance = instance, stack = stack, count = n.count }
                end
            end
        end
        if Making(choice) then ReadPatterns(choice) elseif choice == RESEARCH then ReadResearch() end
    end

    -- Rows -------------------------------------------------------------------------------------
    local function Pieces(items)
        local style, trait = Style(), TraitIndex(state.trait) or 1
        for _, p in ipairs(patterns) do
            local at = p.at[state.level]
            if at and S.Matches(p.name) then
                local traitKnown = state.trait == TRAITLESS or IsSmithingTraitKnownForPattern(p.index, state.trait)
                local styleKnown = not styled or IsSmithingStyleKnown(style, p.index)
                p.key, p.style, p.traitIndex, p.stuff = p.index, style, trait, at
                p.most, p.why = 0, nil
                if p.needs > p.knows then p.why = string.format("Needs %d researched traits, you have %d", p.needs, p.knows)
                elseif at.rank > Rank() then p.why = "Needs rank " .. at.rank .. " of the material skill"
                elseif not styleKnown then p.why = "Style not learned for this piece"
                elseif not traitKnown then p.why = "Trait not researched for this piece"
                else
                    local why
                    p.most, why = GetMaxIterationsPossibleForSmithingItem(p.index, at.material, at.stack, style, trait, false)
                    if p.most < 1 then p.why = Craft.Reason(why) end
                end
                local _, _, icon = GetSmithingPatternInfo(p.index, at.material, at.stack, style, state.trait)
                p.icon = icon and icon ~= "" and icon or p.icon
                p.grey = p.most < 1
                p.right = p.most > 0 and p.most .. " possible" or "Not possible"
                p.about = at.stack .. " " .. at.name
                p.fav = "smith:" .. key .. ":" .. p.name
                p.Link = function() return GetSmithingPatternResultLink(p.index, at.material, at.stack, style, trait, LINK_STYLE_DEFAULT) end
                p.writ = nil
                for _, w in ipairs(wanted) do if w.pattern == p.index and w.instance == at.instance then p.writ = w.count end end
                p.below = p.writ and "Your writ wants " .. p.writ or p.why or p.needs > 0 and string.format("%d of %d traits for the set", p.knows, p.needs) or ""
                p.belowColour = p.writ and Craft.GOLD or nil
                if p.needs > 0 and not Great() then
                    local has, name = GetItemLinkSetInfo(p.Link())
                    if has then state.setName = Craft.Clean(name) end
                end
                items[#items + 1] = p
            end
        end
        table.sort(items, function(a, b)
            local first, second = HUD.sv.craftFavourites[a.fav] and 0 or 1, HUD.sv.craftFavourites[b.fav] and 0 or 1
            if first ~= second then return first < second end
            return a.index < b.index
        end)
    end

    local function Thing(bag, slot)
        local link = GetItemLink(bag, slot)
        local trait = GetItemTrait(bag, slot)
        local set, setName = GetItemLinkSetInfo(link)
        local quality = GetItemDisplayQuality(bag, slot)
        return { key = bag .. " " .. slot .. " " .. GetItemId(bag, slot), bag = bag, slot = slot, group = GroupOfItem(bag, slot), link = link, name = Craft.Clean(GetItemName(bag, slot)), colour = Craft.Quality(quality), quality = quality,
            trait = trait, set = set, about = (set and Craft.Clean(setName) .. ", " or "") .. Craft.Level(GetItemRequiredLevel(bag, slot), GetItemRequiredChampionPoints(bag, slot)) .. (trait ~= TRAITLESS and ", " .. TraitName(trait) or ""),
            icon = (GetItemInfo(bag, slot)) }
    end

    local function RawGoods(items)
        local size = GetRequiredSmithingRefinementStackSize()
        Craft.EachItem({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }, function(bag, slot)
            if CanItemBeRefined(bag, slot, craft) then
                local count = GetSlotStackSize(bag, slot)
                local item = { key = bag .. " " .. slot .. " " .. GetItemId(bag, slot), bag = bag, slot = slot, link = GetItemLink(bag, slot), icon = (GetItemInfo(bag, slot)), name = Craft.Clean(GetItemName(bag, slot)),
                    most = zo_min(zo_floor(count / size), MAX_ITERATIONS_PER_DECONSTRUCTION or 100), have = count, size = size, about = Craft.Where(bag), right = count .. " in stock" }
                item.grey = item.most < 1
                item.below = item.most < 1 and "at least " .. size .. " needed" or ""
                if S.Matches(item.name) then items[#items + 1] = item end
            end
        end)
        table.sort(items, function(a, b)
            if a.grey ~= b.grey then return b.grey end
            return a.name < b.name
        end)
    end

    local function Better(items)
        local bags = { BAG_WORN, BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
        Craft.EachItem(bags, function(bag, slot)
            if CanItemBeSmithingImproved(bag, slot, craft) then
                local item = Thing(bag, slot)
                item.booster = GetItemFunctionalQuality(bag, slot) - ITEM_FUNCTIONAL_QUALITY_NORMAL + 1
                local name, _, have = GetSmithingImprovementItemInfo(craft, item.booster)
                item.stone, item.have, item.each = Craft.Clean(name), have, GetSmithingGuaranteedImprovementItemAmount(craft, item.booster)
                item.grey = false
                item.right = string.format("%d %s", item.each, item.stone)
                item.rightColour = have >= item.each and Craft.GOOD or Craft.NOTE
                item.below = string.format("%s, you have %d", zo_strlower(Craft.Where(bag)), have)
                item.sort = bag == BAG_WORN and 0 or 1
                if S.Matches(item.name, item.about) then items[#items + 1] = item end
            end
        end)
        table.sort(items, function(a, b)
            if a.sort ~= b.sort then return a.sort < b.sort end
            if a.quality ~= b.quality then return a.quality > b.quality end
            return a.name < b.name
        end)
    end

    local function Scrap(items)
        Craft.EachItem(Craft.BAGS, function(bag, slot)
            if CanItemBeDeconstructed(bag, slot, craft) and not IsItemInArmory(bag, slot) then
                local item = Thing(bag, slot)
                local kind = GetItemTraitInformation(bag, slot)
                item.teaches = kind == ITEM_TRAIT_INFORMATION_CAN_BE_RESEARCHED
                item.writ = HUD.WritKeeps(bag, slot)
                item.right = item.writ and "Your writ wants it" or item.teaches and "Teaches you a trait" or kind == ITEM_TRAIT_INFORMATION_INTRICATE and "Much experience" or kind == ITEM_TRAIT_INFORMATION_ORNATE and "Sells for more" or ""
                item.rightColour = (item.writ or item.teaches) and Craft.GOLD or nil
                item.below = Craft.Where(bag)
                item.plain = not item.writ and not item.teaches and not item.set and kind ~= ITEM_TRAIT_INFORMATION_ORNATE and item.quality <= (ITEM_DISPLAY_QUALITY_MAGIC or 2)
                if S.Matches(item.name, item.about) then items[#items + 1] = item end
            end
        end)
        table.sort(items, function(a, b)
            if a.quality ~= b.quality then return a.quality < b.quality end
            return a.name < b.name
        end)
    end

    local function Studies(items)
        local free = studied.most - studied.running
        for _, r in ipairs(studied) do
            if (not state.line or r.line == state.line) and S.Matches(r.name, r.does) then
                r.grey = not r.left and (not r.thing or r.busy or free < 1)
                r.about = r.does
                r.right = r.left and "Ready in " .. Craft.Time(r.left) or not r.thing and "Nothing to learn it from" or r.busy and "Piece is in study" or free < 1 and "All places taken" or "Takes " .. Craft.Time(r.seconds)
                r.rightColour = r.left and Craft.GOLD or nil
                r.below = r.thing and not r.left and "from " .. r.thing.name or ""
                r.link = nil
                r.Link = function() return r.thing and r.thing.link end
                r.sort = r.left and 0 or not r.grey and 1 or r.thing and 2 or 3
                items[#items + 1] = r
            end
        end
        for i, r in ipairs(items) do r.order = i end
        table.sort(items, function(a, b)
            if a.sort ~= b.sort then return a.sort < b.sort end
            if a.sort == 0 then return a.left < b.left end
            if a.sort == 1 and a.seconds ~= b.seconds then return a.seconds < b.seconds end
            return a.order < b.order
        end)
    end

    function S.List(choice)
        local items = {}
        if Making(choice) then Pieces(items) elseif choice == REFINE then RawGoods(items) elseif choice == IMPROVE then Better(items) elseif choice == APART then Scrap(items) elseif choice == RESEARCH then Studies(items) end
        local group = state.group[choice]
        for i = #items, 1, -1 do if group and items[i].group ~= group then table.remove(items, i) end end
        return items
    end

    -- What of worth is ticked, in words, or nil.
    local function Caution(items)
        local epic, sets, teach, writs, list = 0, 0, 0, 0, {}
        for _, item in ipairs(items) do
            if item.chosen then
                if item.quality >= (ITEM_DISPLAY_QUALITY_ARTIFACT or 4) then epic = epic + 1 end
                if item.set then sets = sets + 1 end
                if item.teaches then teach = teach + 1 end
                if item.writ then writs = writs + 1 end
            end
        end
        if epic > 0 then list[#list + 1] = epic .. " purple or gold" end
        if sets > 0 then list[#list + 1] = sets .. (sets == 1 and " set piece" or " set pieces") end
        if teach > 0 then list[#list + 1] = teach .. " to research" end
        if writs > 0 then list[#list + 1] = writs .. " for your writ" end
        return #list > 0 and "Ticked too: " .. table.concat(list, ", ") .. "." or nil
    end

    function S.Many(choice)
        return choice == APART and { run = true, all = "Tick all plain ones", every = "Tick everything", take = "Deconstruct %d", ask = "Really deconstruct %d?", caution = Caution } or nil
    end

    function S.Empty(choice)
        if state.group[choice] then return "Nothing here for " .. zo_strlower(makes[state.group[choice]][1]) .. "." end
        return Making(choice) and "Nothing of this kind can be made here." or choice == REFINE and "No raw goods for this craft." or choice == IMPROVE and "Nothing here can be improved." or choice == APART and "Nothing to deconstruct. Locked things never appear here." or "You have researched every trait."
    end

    -- What a click on the button does -----------------------------------------------------------------
    local function PlanPiece(p)
        local at = p.stuff
        local uses = { { at.name, at.stack, GetCurrentSmithingMaterialItemCount(p.index, at.material) } }
        if styled then uses[#uses + 1] = { Craft.Clean(GetItemLinkName(GetItemStyleMaterialLink(p.style, LINK_STYLE_DEFAULT))), 1, GetCurrentSmithingStyleItemCount(p.style) } end
        if state.trait ~= TRAITLESS then
            local index, stone = TraitIndex(state.trait)
            uses[#uses + 1] = { Craft.Clean(stone), 1, GetCurrentSmithingTraitItemCount(index) }
        end
        local why, colour = p.why, nil
        if not why and S.sets and p.needs == 0 and not Great() then why, colour = "This one will not belong to the set of this station.", Craft.GOLD end
        local link = p.Link()
        local name = link and link ~= "" and Craft.Clean(GetItemLinkName(link)) or p.name
        return { name = name, title = name .. ", " .. zo_strlower(Step(state.level)), uses = uses, most = p.most, why = why, whyColour = colour,
            cost = function(n) return GetCostToCraftSmithingItem(p.index, at.material, at.stack, p.style, p.traitIndex, false, n) end,
            run = function(n) CraftSmithingItem(p.index, at.material, at.stack, p.style, p.traitIndex, false, n) end }
    end

    function S.Plan(item, amount)
        local choice = S.window.chosen
        if Making(choice) then return PlanPiece(item) end
        if choice == REFINE then
            return { title = item.name, uses = { { item.name, item.size, item.have } }, most = item.most, why = item.most < 1 and "You need at least " .. item.size .. " in one place." or nil,
                verb = "Refine " .. amount * item.size, ask = "Really refine " .. amount * item.size .. "?", done = "Refined: " .. amount * item.size .. " " .. item.name,
                run = function(n)
                    PrepareDeconstructMessage()
                    if AddItemToDeconstructMessage(item.bag, item.slot, n * item.size) then SendDeconstructMessage() end
                end }
        end
        if choice == IMPROVE then
            local binds = IsItemBoPAndTradeable(item.bag, item.slot)
            return { title = item.name, colour = item.colour, uses = { { item.stone, item.each, item.have } }, single = true, most = item.have >= item.each and 1 or 0,
                why = item.have < item.each and "Not enough for a sure success. Refining raw goods gives more." or binds and "After this it can no longer be traded with your group." or "Sure to work with this many.", whyColour = item.have >= item.each and binds and Craft.GOLD or nil,
                keeps = true, verb = "Improve", ask = "Really improve it?", done = "Improved: " .. item.name,
                run = function()
                    local chance = GetSmithingImprovementChance(item.bag, item.slot, item.each, craft)
                    if chance >= 100 then ImproveSmithingItem(item.bag, item.slot, item.each) else S.Failed() end
                end }
        end
        if choice == RESEARCH then
            if item.left or item.grey then return { title = item.name, uses = {}, most = 0, why = item.right, whyColour = item.left and Craft.GOLD or Craft.NOTE } end
            local thing = item.thing
            return { title = item.name, uses = {}, single = true, most = 1, why = string.format("Uses up: %s, %s.%s", thing.name, zo_strlower(Craft.Where(thing.bag)), thing.set and " It belongs to a set!" or ""), whyColour = Craft.GOLD,
                keeps = true, verb = "Research", ask = "Really use it up?", done = "Research started: " .. item.name,
                run = function() ResearchSmithingTrait(thing.bag, thing.slot) end }
        end
    end

    -- The writ of the day: its piece, in its material, without a trait.
    function S.Start()
        state.level, state.plain = nil, nil
        S.Read()
        for choice = 1, #makes do
            ReadPatterns(choice)
            for _, w in ipairs(wanted) do
                for _, p in ipairs(patterns) do
                    if p.index == w.pattern then
                        local off = math.huge
                        for value, at in pairs(p.at) do
                            local far = math.abs(at.stack - w.stack)
                            if at.instance == w.instance and far < off then state.level, off = value, far end
                        end
                        state.trait, state.style = TRAITLESS, nil
                        return choice, true
                    end
                end
            end
            state.level = nil
        end
    end
    Craft.Furnish(S, FURNITURE, SMITHING_MODE_RECIPES)
end

local function Weapon(filter) return filter == ITEMFILTERTYPE_WEAPONS end
local function Armor(filter) return filter == ITEMFILTERTYPE_ARMOR end
Smithing("blacksmithing", "Blacksmithing", CRAFTING_TYPE_BLACKSMITHING, NON_COMBAT_BONUS_BLACKSMITHING_LEVEL, "Metal weapons and heavy armor: making, refining, improving, deconstructing, research.", { { "Weapons", Weapon }, { "Heavy armor", Armor } })
Smithing("clothing", "Clothing", CRAFTING_TYPE_CLOTHIER, NON_COMBAT_BONUS_CLOTHIER_LEVEL, "Light and medium armor: making, refining, improving, deconstructing, research.", {
    { "Light armor", function(filter, pattern) return Armor(filter) and GetSmithingPatternArmorType(pattern) ~= ARMORTYPE_MEDIUM end },
    { "Medium armor", function(filter, pattern) return Armor(filter) and GetSmithingPatternArmorType(pattern) == ARMORTYPE_MEDIUM end } })
Smithing("woodworking", "Woodworking", CRAFTING_TYPE_WOODWORKING, NON_COMBAT_BONUS_WOODWORKING_LEVEL, "Bows, staves and shields: making, refining, improving, deconstructing, research.", { { "Bows and staves", Weapon }, { "Shields", Armor } })
Smithing("jewelry", "Jewelry", CRAFTING_TYPE_JEWELRYCRAFTING, NON_COMBAT_BONUS_JEWELRYCRAFTING_LEVEL, "Rings and necklaces: making, refining, improving, deconstructing, research.", { { "Rings and necklaces", function(filter) return filter == ITEMFILTERTYPE_JEWELRY end } })
