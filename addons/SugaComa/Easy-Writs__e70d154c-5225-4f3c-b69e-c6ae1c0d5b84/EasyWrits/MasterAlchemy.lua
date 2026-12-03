function EasyWritsAlchemyPlan(link, tick, required)
    local fields = { ZO_LinkHandler_ParseLink(link) }
    local tier, a, b, c = tonumber(fields[10]), tonumber(fields[11]), tonumber(fields[12]), tonumber(fields[13])
    if (tier ~= 199 and tier ~= 239) or not a or not b or not c
        or a < 1 or a > 63 or b < 1 or b > 63 or c < 1 or c > 63 then
        return nil, "This alchemy writ's solvent or effects could not be verified."
    end
    local solventId = tier == 199 and 64501 or 75365
    local reagents, seen = {}, {}
    local solvent
    local function Inspect(bag, slot)
        local id = GetItemId(bag, slot)
        if id == solventId and not solvent then solvent = { bag, slot, id } end
        if id and id > 0 and not seen[id] and GetItemType(bag, slot) == ITEMTYPE_REAGENT then
            seen[id] = true
            reagents[#reagents + 1] = { bag, slot, id }
        end
        tick()
    end
    local slot = GetNextVirtualBagSlotId(nil)
    while slot do
        Inspect(BAG_VIRTUAL, slot)
        slot = GetNextVirtualBagSlotId(slot)
    end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if not IsItemPlayerLocked(BAG_BACKPACK, slot) then Inspect(BAG_BACKPACK, slot) end
    end
    if not solvent then return nil, "Missing the required alchemy solvent." end

    -- Try all permutations because the game encodes the three effects in result order.
    local encodings = { a*65536+b*256+c, a*65536+c*256+b, b*65536+a*256+c,
        b*65536+c*256+a, c*65536+a*256+b, c*65536+b*256+a }
    for first = 1, #reagents - 2 do
        local r = reagents[first]
        for second = first + 1, #reagents - 1 do
            local s = reagents[second]
            for third = second + 1, #reagents do
                local t = reagents[third]
                local args = { solvent[1], solvent[2], r[1], r[2], s[1], s[2], t[1], t[2] }
                local function MatchingId()
                    for _, encoded in ipairs(encodings) do
                        local id = GetAlchemyResultingItemIdIfKnown(args[1], args[2], args[3], args[4],
                            args[5], args[6], args[7], args[8], encoded)
                        if id and id > 0 then return id end
                    end
                end
                local id = MatchingId()
                if id then
                    local result = GetAlchemyResultingItemLink(args[1], args[2], args[3], args[4],
                        args[5], args[6], args[7], args[8], LINK_STYLE_DEFAULT)
                    local _, _, yield = GetAlchemyResultingItemInfo(unpack(args))
                    if yield and yield > 0 and result and result ~= "" and GetItemLinkItemId(result) == id then
                        local times = math.ceil(required / yield)
                        local plan = { id = id, result = result, yield = yield * times, known = true, materials = {} }
                        for index, ingredient in ipairs({ solvent, r, s, t }) do
                            local bag, slot, id = unpack(ingredient)
                            local ingredientLink = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
                            local backpack, _, craftBag = GetItemLinkStacks(ingredientLink)
                            plan.materials[index] = { id = id, name = GetItemLinkName(ingredientLink),
                                need = times, have = backpack + craftBag }
                        end
                        plan.canCraft = function()
                            if GetItemId(solvent[1], solvent[2]) ~= solvent[3]
                                or GetItemId(r[1], r[2]) ~= r[3] or GetItemId(s[1], s[2]) ~= s[3]
                                or GetItemId(t[1], t[2]) ~= t[3] then return false end
                            return MatchingId() == id and GetMaxIterationsPossibleForAlchemyItem(unpack(args)) >= times
                        end
                        plan.craft = function()
                            CraftAlchemyItem(args[1], args[2], args[3], args[4], args[5], args[6], args[7], args[8], times)
                        end
                        return plan
                    end
                end
                tick()
            end
        end
    end
    return nil, "No matching combination of available, known reagents was found."
end

