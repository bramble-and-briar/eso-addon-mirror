-- shared
-- What a character has learned: provisioning recipes, furnishing plans, motif styles, and scribing
-- (grimoires and scripts). Each is a count out of a total the game reports.
local CT = FurysCharacterTracker
local U = CT.Util

local function Known(what, value, total)
    return total and string.format(GetString(SI_FURYSCHARACTERTRACKER_KNOWN_VALUE_OF_TOTAL), what, U.Comma(value), U.Comma(total))
        or string.format("%s: %s", what, U.Comma(value))
end

-- Game only

-- Provisioning recipes and furnishing plans live in the same recipe lists;
-- the crafting station each one needs tells them apart.
local function ReadRecipes(c)
    local recipes, recipesTotal, plans, plansTotal = 0, 0, 0, 0
    for listIndex = 1, GetNumRecipeLists() do
        local _, numRecipes = GetRecipeListInfo(listIndex)
        for recipeIndex = 1, numRecipes do
            local known, _, _, _, _, _, station = GetRecipeInfo(listIndex, recipeIndex)
            local food = station == CRAFTING_TYPE_PROVISIONING
            if food then recipesTotal = recipesTotal + 1 else plansTotal = plansTotal + 1 end
            if food and known then recipes = recipes + 1 end
            if not food and known then plans = plans + 1 end
        end
    end
    c.recipes, c.recipesTotal, c.furnishings, c.furnishingsTotal = recipes, recipesTotal, plans, plansTotal
end

-- Motif styles known in full. The game's own count: it is known to get one or two styles wrong
-- (Mercenary, for one), so it can differ slightly from crafting addons that track chapters by hand.
local function ReadMotifs(c)
    local known, total = 0, 0
    for index = 1, GetNumValidItemStyles() do
        local styleId = GetValidItemStyleId(index)
        if styleId and styleId > 0 then
            total = total + 1
            if IsSmithingStyleKnown(styleId) then known = known + 1 end
        end
    end
    c.motifs, c.motifsTotal = known, total
end

-- The scripts in one slot of a grimoire that were not counted yet: how many, and how many are unlocked.
local function NewScripts(craftedAbilityId, slot, seen)
    local total, unlocked = 0, 0
    for scriptIndex = 1, GetNumScriptsInSlotForCraftedAbility(craftedAbilityId, slot) do
        local scriptId = GetScriptIdAtSlotIndexForCraftedAbility(craftedAbilityId, slot, scriptIndex)
        local new = scriptId and scriptId ~= 0 and not seen[scriptId]
        if new then
            seen[scriptId] = true
            total = total + 1
        end
        if new and IsCraftedAbilityScriptUnlocked(scriptId) then unlocked = unlocked + 1 end
    end
    return total, unlocked
end

-- Scribing is learned like recipes: a set number of grimoires and scripts per character.
-- Counted the way Character Knowledge counts it (79 when everything is known): grimoires
-- plus scripts. Many scripts fit several grimoires, so each script is counted once.
local function ReadScribing(c)
    local seen = {}
    local grimoires, grimoiresTotal, scripts, scriptsTotal = 0, 0, 0, 0
    for index = 1, GetNumCraftedAbilities() do
        local craftedAbilityId = GetCraftedAbilityIdAtIndex(index)
        grimoiresTotal = grimoiresTotal + 1
        if IsCraftedAbilityUnlocked(craftedAbilityId) then grimoires = grimoires + 1 end
        for slot = SCRIBING_SLOT_ITERATION_BEGIN,
                SCRIBING_SLOT_ITERATION_END do   -- primary (focus), secondary (signature), tertiary (affix)
            local total, unlocked = NewScripts(craftedAbilityId, slot, seen)
            scriptsTotal, scripts = scriptsTotal + total, scripts + unlocked
        end
    end
    c.grimoires, c.grimoiresTotal, c.scriptsOnly, c.scriptsOnlyTotal = grimoires, grimoiresTotal, scripts, scriptsTotal
    c.scripts, c.scriptsTotal = grimoires + scripts, grimoiresTotal + scriptsTotal
end

-- Three parts, so learning a recipe does not count the motifs again.
CT.Track({
    id = "recipes",
    read = ReadRecipes,
    events = { EVENT_RECIPE_LEARNED, EVENT_MULTIPLE_RECIPES_LEARNED },
    columns = {
        { key = "recipes", title = GetString(SI_FURYSCHARACTERTRACKER_RECIPES), width = 84, max = function(e) return e.c.recipesTotal end,
          head = GetString(SI_FURYSCHARACTERTRACKER_RECIPES_PROVISIONING_RECIPES_FOOD_AND_DRINK),
          value = function(e) return e.c.recipes or 0 end,
          tip = function(e) return Known(GetString(SI_FURYSCHARACTERTRACKER_PROVISIONING_RECIPES_KNOWN), e.c.recipes or 0,
              e.c.recipesTotal) end },
        { key = "plans", title = GetString(SI_FURYSCHARACTERTRACKER_FURNISHING), width = 92,
            max = function(e) return e.c.furnishingsTotal end,
          head = GetString(SI_FURYSCHARACTERTRACKER_FURNISHING_FURNISHING_PLANS_THIS_CHARACTER_KNOWS),
          value = function(e) return e.c.furnishings or 0 end,
          tip = function(e) return Known(GetString(SI_FURYSCHARACTERTRACKER_FURNISHING_PLANS_KNOWN), e.c.furnishings or 0,
              e.c.furnishingsTotal) end },
    },
    summary = function(e)
        local P = CT.Trackers.Progress
        return { P(GetString(SI_FURYSCHARACTERTRACKER_RECIPES), e.c.recipes, e.c.recipesTotal),
            P(GetString(SI_FURYSCHARACTERTRACKER_FURNISHING_PLANS), e.c.furnishings, e.c.furnishingsTotal) }
    end,
    export = {
        { "Recipes", function(e) return e.c.recipes end }, { "Recipes total", function(e) return e.c.recipesTotal end },
        { "Furnishing plans", function(e) return e.c.furnishings end },
            { "Furnishing plans total", function(e) return e.c.furnishingsTotal end },
    },
})

CT.Track({
    id = "motifs",
    read = ReadMotifs,
    events = { EVENT_STYLE_LEARNED },
    columns = {
        { key = "motifs", title = GetString(SI_FURYSCHARACTERTRACKER_MOTIFS), width = 72, max = function(e) return e.c.motifsTotal end,
          head = GetString(SI_FURYSCHARACTERTRACKER_MOTIFS_CRAFTING_STYLES_THIS_CHARACTER_KNOWS),
          value = function(e) return e.c.motifs or 0 end,
          tip = function(e)
              return Known(GetString(SI_FURYSCHARACTERTRACKER_MOTIF_STYLES_KNOWN_IN_FULL), e.c.motifs or 0, e.c.motifsTotal) ..
                     GetString(SI_FURYSCHARACTERTRACKER_THE_GAME_S_OWN_COUNT_IT)
          end },
    },
    summary = function(e) return { CT.Trackers.Progress(GetString(SI_FURYSCHARACTERTRACKER_MOTIF_STYLES), e.c.motifs,
        e.c.motifsTotal) } end,
    export = { { "Motif styles", function(e) return e.c.motifs end }, { "Motif styles total", function(e) return e.c.motifsTotal end } },
})

CT.Track({
    id = "scribing",
    read = ReadScribing,
    events = { EVENT_CRAFTED_ABILITY_LOCK_STATE_CHANGED, EVENT_CRAFTED_ABILITY_SCRIPT_LOCK_STATE_CHANGED },
    columns = {
        { key = "scribing", title = GetString(SI_FURYSCHARACTERTRACKER_SCRIBING), width = 80,
            max = function(e) return e.c.scriptsTotal or CT.SCRIPTS_TOTAL end,
          head = GetString(SI_FURYSCHARACTERTRACKER_SCRIBING_GRIMOIRES_AND_SCRIPTS_THIS_CHARACTER),
          value = function(e) return e.c.scripts or 0 end,
          tip = function(e)
              local c = e.c
              local text = string.format(GetString(SI_FURYSCHARACTERTRACKER_SCRIBING_LEARNED_OF_GRIMOIRES_SCRIPTS), c.scripts or 0,
                  c.scriptsTotal or CT.SCRIPTS_TOTAL)
              if c.grimoires then
                  text = text
                      .. string.format(GetString(SI_FURYSCHARACTERTRACKER_GRIMOIRES_SCRIPTS), c.grimoires, c.grimoiresTotal, c.scriptsOnly,
                          c.scriptsOnlyTotal)
              end
              return text
          end },
    },
    summary = function(e)
        local P, c = CT.Trackers.Progress, e.c
        return { P(GetString(SI_FURYSCHARACTERTRACKER_SCRIBING), c.scripts, c.scriptsTotal or CT.SCRIPTS_TOTAL),
            P(GetString(SI_FURYSCHARACTERTRACKER_GRIMOIRES), c.grimoires, c.grimoiresTotal),
                 P(GetString(SI_FURYSCHARACTERTRACKER_SCRIPTS), c.scriptsOnly, c.scriptsOnlyTotal) }
    end,
    export = { { "Scribing (grimoires + scripts)", function(e) return e.c.scripts end } },
})
