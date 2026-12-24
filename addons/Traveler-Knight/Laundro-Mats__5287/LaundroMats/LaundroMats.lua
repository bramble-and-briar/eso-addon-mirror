-- Laundro-Mats v0.1.2 (prototype)
-- Cooks the stolen provisioning ingredients in your backpack into food and
-- drink, then marks the results as junk so you can vendor them.
--
-- How it works:
--   * It looks at the recipes you know and the ingredients you hold, and the
--     planner (LaundroMatsPlanner.lua) picks what to cook: use up as many
--     stolen ingredients as possible, then get the most vendor value.
--   * The game uses stolen ingredients before clean ones when crafting, and
--     the food it makes isn't flagged as stolen, so nothing needs laundering.
--   * Non-stolen ingredients may be used to finish off stolen leftovers. Turn
--     that off with /laundromats clean off.
--   * Everything crafting can use is counted: backpack, bank and craft bag.
--   * It keeps a running total of the vendor value of everything it cooks.
--
-- Gamepad: while the cooking fire is open, a "Launder Stolen" prompt appears on the
-- button strip (right stick press by default; /laundromats gamepad to change).
--
-- Commands: /laundromats [plan|run|stop|clean|log|button|gamepad|stats]

LaundroMats = LaundroMats or {}
local LM = LaundroMats

LM.name = "LaundroMats"
LM.VERSION = "0.1.2"
LM.SV_NAME = "LaundroMats_SavedVars"
LM.SV_VERSION = 1

LM.defaults = {
    logLevel = "info",
    allowClean = true,    -- use non-stolen ingredients to finish stolen leftovers
    buttonX = -150,       -- "Launder Stolen" button offset from the bottom right
    buttonY = -325,       -- of the cooking fire window
    gamepadKeybind = "rightstick",   -- see LM.GAMEPAD_KEYBINDS
    stats = { runs = 0, crafts = 0, value = 0 },   -- lifetime totals; value = vendor gold
}

-- Gamepad buttons the prompt can use (pick one with /laundromats gamepad <name>).
LM.GAMEPAD_KEYBINDS = {
    rightstick = "UI_SHORTCUT_RIGHT_STICK",
    leftstick = "UI_SHORTCUT_LEFT_STICK",
    tertiary = "UI_SHORTCUT_TERTIARY",
    secondary = "UI_SHORTCUT_SECONDARY",
}

-------------------------------------------------------------------------------
-- Settings (edit these)
-------------------------------------------------------------------------------
-- A batch gets this long, plus a few seconds per craft in it, before we check on it.
LM.CRAFT_TIMEOUT_MS = 10000

-- Pause between one batch finishing and the next starting.
LM.CRAFT_GAP_MS = 300

-- Most crafts of one recipe to request in a single go. (The game's own limit
-- is 1000; smaller batches mean /laundromats stop reacts sooner.)
LM.MAX_ITERATIONS = 100

-- The planner stops restarting once it has used about this much time.
LM.PLAN_BUDGET_MS = 1500

-------------------------------------------------------------------------------
-- State
-------------------------------------------------------------------------------
LM.sv = nil
LM.logLevel = "info"
LM.atCookingFire = false
LM.run = nil              -- set while a cooking run is in progress
LM.keybindGroup = nil     -- gamepad keybind strip group, while shown
LM.startupErrors = {}

-------------------------------------------------------------------------------
-- Logging
--   error: something is broken
--   warn:  a craft or item was skipped or failed
--   info:  normal activity (progress, summaries)   <- default
--   debug: low-level detail
-- Change with /laundromats log <level>.
-------------------------------------------------------------------------------
local LEVELS = { error = 1, warn = 2, info = 3, debug = 4 }
local TAGS = { error = "ERROR: ", warn = "WARN: ", info = "", debug = "DEBUG: " }

local function Log(level, fmt, ...)
    if LEVELS[level] > (LEVELS[LM.logLevel] or LEVELS.info) then return end
    d(string.format("[Laundro-Mats] " .. TAGS[level] .. fmt, ...))
end

local function Error(fmt, ...) Log("error", fmt, ...) end
local function Warn(fmt, ...)  Log("warn", fmt, ...) end
local function Info(fmt, ...)  Log("info", fmt, ...) end
local function Debug(fmt, ...) Log("debug", fmt, ...) end

-- Direct replies to slash commands always print, whatever the log level.
local function Say(fmt, ...)
    d(string.format("[Laundro-Mats] " .. fmt, ...))
end

-------------------------------------------------------------------------------
-- Recipes
-------------------------------------------------------------------------------
-- Provisioning level and quality your character can craft at.
-- (Guarded because I couldn't confirm these constants; without them we skip
-- the check and the craft simply won't happen for recipes that are too high.)
local function Bonus(kind)
    if kind then return GetNonCombatBonus(kind) end
    return math.huge
end

-- Every food/drink recipe you know and can craft.
-- Returns recipes, linkById, ingredientIds
--   recipe = { listIndex, recipeIndex, resultLink, resultId, value, ingredients = { {id, qty}, ... } }
function LM.CollectRecipes()
    local provLevel = Bonus(NON_COMBAT_BONUS_PROVISIONING_LEVEL)
    local provQuality = Bonus(NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL)

    local recipes, linkById, ingredientIds = {}, {}, {}
    for listIndex = 1, GetNumRecipeLists() do
        local _, numRecipes = GetRecipeListInfo(listIndex)
        for recipeIndex = 1, numRecipes do
            local known, _, numIngredients, levelReq, qualityReq, specialType = GetRecipeInfo(listIndex, recipeIndex)
            local foodOrDrink = specialType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_SPICES
                or specialType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FLAVORING
            if known and foodOrDrink and levelReq <= provLevel and qualityReq <= provQuality then
                local resultLink = GetRecipeResultItemLink(listIndex, recipeIndex, LINK_STYLE_BRACKETS)
                local _, _, resultStack, resultPrice = GetRecipeResultItemInfo(listIndex, recipeIndex)

                -- Merge ingredient slots that use the same item.
                local ingredients, byId = {}, {}
                for i = 1, numIngredients do
                    local _, _, qty = GetRecipeIngredientItemInfo(listIndex, recipeIndex, i)
                    local link = GetRecipeIngredientItemLink(listIndex, recipeIndex, i, LINK_STYLE_BRACKETS)
                    local id = GetItemLinkItemId(link)
                    if byId[id] then
                        byId[id].qty = byId[id].qty + qty
                    else
                        byId[id] = { id = id, qty = qty }
                        ingredients[#ingredients + 1] = byId[id]
                        linkById[id] = link
                        ingredientIds[id] = true
                    end
                end

                recipes[#recipes + 1] = {
                    listIndex = listIndex,
                    recipeIndex = recipeIndex,
                    resultLink = resultLink,
                    resultId = GetItemLinkItemId(resultLink),
                    value = resultStack * resultPrice,
                    ingredients = ingredients,
                }
            end
        end
    end
    return recipes, linkById, ingredientIds
end

-------------------------------------------------------------------------------
-- Stock
-------------------------------------------------------------------------------
-- Ingredients are recognised by item type as well as by recipe, so ones that
-- none of your recipes use (which can only ever be leftovers) still get counted
-- and reported.
local INGREDIENT_TYPES = {
    [ITEMTYPE_INGREDIENT] = true,
    [ITEMTYPE_FLAVORING] = true,
    [ITEMTYPE_SPICE] = true,
}

-- Everything crafting can use: backpack, bank (including the ESO Plus bank) and
-- craft bag. Locked stacks are ignored.
-- Returns { [itemId] = { stolen, clean, link } }
function LM.ScanStock(ingredientIds)
    local stock = {}
    local function entry(id, link)
        local e = stock[id]
        if not e then
            e = { stolen = 0, clean = 0, link = link }
            stock[id] = e
        end
        return e
    end

    local function scanBag(bag)
        for slot = 0, GetBagSize(bag) - 1 do
            local _, stack = GetItemInfo(bag, slot)
            if stack and stack > 0 and not IsItemPlayerLocked(bag, slot) then
                local link = GetItemLink(bag, slot, LINK_STYLE_BRACKETS)
                local id = GetItemLinkItemId(link)
                if ingredientIds[id] or INGREDIENT_TYPES[GetItemType(bag, slot)] then
                    local e = entry(id, link)
                    if IsItemStolen(bag, slot) then
                        e.stolen = e.stolen + stack
                    else
                        e.clean = e.clean + stack
                    end
                end
            end
        end
    end

    scanBag(BAG_BACKPACK)
    scanBag(BAG_BANK)
    scanBag(BAG_SUBSCRIBER_BANK)

    -- Craft bag: the slot index is the item id, and nothing in it is stolen.
    local slotId = GetNextVirtualBagSlotId(nil)
    while slotId do
        local _, stack = GetItemInfo(BAG_VIRTUAL, slotId)
        if stack and stack > 0
            and (ingredientIds[slotId] or INGREDIENT_TYPES[GetItemType(BAG_VIRTUAL, slotId)]) then
            local e = entry(slotId, GetItemLink(BAG_VIRTUAL, slotId, LINK_STYLE_BRACKETS))
            e.clean = e.clean + stack
        end
        slotId = GetNextVirtualBagSlotId(slotId)
    end

    return stock
end

-------------------------------------------------------------------------------
-- Planning
-------------------------------------------------------------------------------
-- Returns a plan:
--   steps           array of { recipe, count }, best value first
--   summary         the planner's totals
--   stock           the stock it was planned from
--   leftoverStolen  { [itemId] = stolen units we expect to be left }
--   recipes         every recipe you could cook (for explaining leftovers)
--   linkById        item links for recipe ingredients
--   cleanAvailable  non-stolen ingredient units on hand
function LM.BuildPlan()
    local recipes, linkById, ingredientIds = LM.CollectRecipes()
    local stock = LM.ScanStock(ingredientIds)
    local allowClean = LM.sv.allowClean

    -- Only recipes we could cook at least once, and that use some stolen item.
    local candidates = {}
    for _, recipe in ipairs(recipes) do
        local usable, usesStolen = true, false
        for _, ing in ipairs(recipe.ingredients) do
            local s = stock[ing.id]
            local stolen = s and s.stolen or 0
            local clean = (allowClean and s) and s.clean or 0
            if stolen + clean < ing.qty then
                usable = false
                break
            end
            if stolen > 0 then usesStolen = true end
        end
        if usable and usesStolen then
            candidates[#candidates + 1] = recipe
        end
    end

    local counts, summary = LM.Planner.Plan(candidates, stock, {
        allowClean = allowClean,
        clock = GetGameTimeMilliseconds,
        budgetMs = LM.PLAN_BUDGET_MS,
    })

    local steps = {}
    for r, count in ipairs(counts) do
        if count > 0 then
            steps[#steps + 1] = { recipe = candidates[r], count = count }
        end
    end
    table.sort(steps, function(a, b)
        if a.recipe.value ~= b.recipe.value then return a.recipe.value > b.recipe.value end
        return a.recipe.resultId < b.recipe.resultId
    end)

    local leftoverStolen, cleanAvailable = {}, 0
    for id, s in pairs(stock) do
        cleanAvailable = cleanAvailable + s.clean
        local used = summary.used[id] or 0
        local left = s.stolen - math.min(used, s.stolen)
        if left > 0 then leftoverStolen[id] = left end
    end

    return {
        steps = steps,
        summary = summary,
        stock = stock,
        leftoverStolen = leftoverStolen,
        recipes = recipes,
        linkById = linkById,
        cleanAvailable = cleanAvailable,
    }
end

local function TotalStolen(stock)
    local total = 0
    for _, s in pairs(stock) do total = total + s.stolen end
    return total
end

local function IngredientsText(recipe, linkById)
    local parts = {}
    for _, ing in ipairs(recipe.ingredients) do
        parts[#parts + 1] = string.format("%dx %s", ing.qty, linkById[ing.id])
    end
    return table.concat(parts, ", ")
end

-- Why a stolen ingredient is left over: no recipe uses it, or what the closest
-- recipe is missing.
local function LeftoverReason(plan, id)
    local best
    for _, recipe in ipairs(plan.recipes) do
        local usesIt = false
        for _, ing in ipairs(recipe.ingredients) do
            if ing.id == id then usesIt = true end
        end
        if usesIt then
            local missing = {}
            for _, ing in ipairs(recipe.ingredients) do
                local s = plan.stock[ing.id]
                local have = s and (s.stolen + (LM.sv.allowClean and s.clean or 0)) or 0
                if have < ing.qty then missing[#missing + 1] = ing end
            end
            if not best or #missing < #best.missing then
                best = { recipe = recipe, missing = missing }
            end
        end
    end

    if not best then return "none of the recipes you know use it" end
    if #best.missing == 0 then return "the recipes that use it ran out of other ingredients" end

    local parts = {}
    for _, ing in ipairs(best.missing) do
        parts[#parts + 1] = string.format("%dx %s", ing.qty, plan.linkById[ing.id])
    end
    local text = string.format("%s needs %s", best.recipe.resultLink, table.concat(parts, ", "))
    if not LM.sv.allowClean then
        text = text .. "; /laundromats clean on lets non-stolen ingredients help"
    end
    return text
end

function LM.PrintPlan(plan)
    Say("Non-stolen ingredients may finish leftovers: %s (%d units on hand in backpack, bank and craft bag).",
        LM.sv.allowClean and "ON" or "off", plan.cleanAvailable)

    if #plan.steps == 0 then
        Say("Nothing to cook right now: none of your known recipes can use your stolen ingredients.")
    else
        for _, step in ipairs(plan.steps) do
            Say("%dx %s (%dg each): %s", step.count, step.recipe.resultLink, step.recipe.value,
                IngredientsText(step.recipe, plan.linkById))
        end
        local s = plan.summary
        Say("Total: %d crafts, about %dg at vendors. Stolen ingredients used: %d of %d. Non-stolen used: %d.",
            s.crafts, s.value, s.stolenConsumed, TotalStolen(plan.stock), s.cleanUsed)
    end

    for id, left in pairs(plan.leftoverStolen) do
        Say("Left over: %dx %s (%s)", left, plan.stock[id].link, LeftoverReason(plan, id))
    end
end

-------------------------------------------------------------------------------
-- Cooking run
-------------------------------------------------------------------------------
-- Messages the player needs to see: chat, plus an on-screen alert in gamepad
-- mode, where the chat window isn't shown.
local function Tell(fmt, ...)
    local text = string.format(fmt, ...)
    Say("%s", text)
    if IsInGamepadPreferredMode() then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NONE, "Laundro-Mats: " .. text)
    end
end

-- Marks every backpack stack of an item as junk.
local function MarkJunk(itemId)
    local marked = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local _, stack = GetItemInfo(BAG_BACKPACK, slot)
        if stack and stack > 0
            and GetItemLinkItemId(GetItemLink(BAG_BACKPACK, slot)) == itemId
            and not IsItemJunk(BAG_BACKPACK, slot) then
            SetItemIsJunk(BAG_BACKPACK, slot, true)
            marked = marked + 1
        end
    end
    return marked
end

-- Does the backpack hold any of this item that ISN'T already junk?
local function HasNonJunk(itemId)
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local _, stack = GetItemInfo(BAG_BACKPACK, slot)
        if stack and stack > 0
            and GetItemLinkItemId(GetItemLink(BAG_BACKPACK, slot)) == itemId
            and not IsItemJunk(BAG_BACKPACK, slot) then
            return true
        end
    end
    return false
end

local function FinishRun(reason)
    local run = LM.run
    if not run then return end
    LM.run = nil

    local text = string.format("%s Crafted %d of %d.", reason, run.crafted, run.total)
    if run.skipped > 0 then
        text = text .. string.format(" Skipped %d (not enough ingredients).", run.skipped)
    end
    Tell("%s", text)

    if run.crafted > 0 then
        local stats = LM.sv.stats
        stats.runs = stats.runs + 1
        Tell("This run: about %dg at vendors. Lifetime: about %dg from %d items over %d runs.",
            run.value, stats.value, stats.crafts, stats.runs)
    end

    -- Check the game really used stolen ingredients first: compare how much
    -- stolen is left against what the plan expected.
    if run.crafted == run.total then
        local _, _, ingredientIds = LM.CollectRecipes()
        local after = LM.ScanStock(ingredientIds)
        for id, s in pairs(run.plan.stock) do
            if s.stolen > 0 then
                local expected = run.plan.leftoverStolen[id] or 0
                local actual = after[id] and after[id].stolen or 0
                if actual > expected then
                    Warn("Expected %d stolen %s left but found %d. The game may not be using stolen ingredients first.",
                        expected, run.plan.stock[id].link, actual)
                end
            end
        end
    end
    for id, left in pairs(run.plan.leftoverStolen) do
        Info("Stolen left over: %dx %s", left, run.plan.stock[id].link)
    end
end

-- Stop the run and report why.
function LM.StopRun(reason)
    FinishRun(reason or "Stopped.")
end

local NextBatch   -- forward declaration

-- A batch (several crafts of one recipe, done in one go) has finished.
local function BatchDone(run, batch)
    if LM.run ~= run or run.waiting ~= batch then return end   -- already handled
    run.waiting = nil
    run.crafted = run.crafted + batch.iterations
    batch.step.remaining = batch.step.remaining - batch.iterations

    -- Keep count of what this is worth at vendors.
    local value = batch.iterations * batch.step.recipe.value
    run.value = run.value + value
    LM.sv.stats.crafts = LM.sv.stats.crafts + batch.iterations
    LM.sv.stats.value = LM.sv.stats.value + value
    Debug("batch done: %dx %s (%d/%d)", batch.iterations, batch.step.recipe.resultLink, run.crafted, run.total)

    if run.junkIds[batch.step.recipe.resultId] then
        MarkJunk(batch.step.recipe.resultId)
    end
    zo_callLater(NextBatch, LM.CRAFT_GAP_MS)
end

-- Wait for the game to finish its crafting animation, then carry on.
local function WaitUntilIdle(run, batch)
    if LM.run ~= run or run.waiting ~= batch then return end
    if IsPerformingCraftProcess() then
        zo_callLater(function() WaitUntilIdle(run, batch) end, 250)
    else
        BatchDone(run, batch)
    end
end

-- Backup in case the game never reports the batch as finished.
local function WatchBatch(run, batch, delayMs)
    zo_callLater(function()
        if LM.run ~= run or run.waiting ~= batch then return end
        if IsPerformingCraftProcess() then
            WatchBatch(run, batch, 5000)   -- still crafting, keep waiting
        else
            Warn("No completion event for %s; carrying on.", batch.step.recipe.resultLink)
            BatchDone(run, batch)
        end
    end, delayMs)
end

NextBatch = function()
    local run = LM.run
    if not run then return end
    if not LM.atCookingFire then
        FinishRun("You left the cooking fire.")
        return
    end

    local step = run.steps[run.stepIndex]
    if not step then
        FinishRun("Done.")
        return
    end
    if step.remaining <= 0 then
        run.stepIndex = run.stepIndex + 1
        return NextBatch()
    end

    -- Several crafts of the same recipe can be done in one go.
    local recipe = step.recipe
    local possible = GetMaxIterationsPossibleForRecipe(recipe.listIndex, recipe.recipeIndex)
    local iterations = math.min(step.remaining, possible, LM.MAX_ITERATIONS)
    if iterations < 1 then
        Warn("Can't cook any more %s (not enough ingredients).", recipe.resultLink)
        run.skipped = run.skipped + step.remaining
        step.remaining = 0
        return NextBatch()
    end

    local batch = { step = step, iterations = iterations }
    run.waiting = batch
    Debug("crafting %dx %s", iterations, recipe.resultLink)
    CraftProvisionerItem(recipe.listIndex, recipe.recipeIndex, iterations)
    WatchBatch(run, batch, LM.CRAFT_TIMEOUT_MS + iterations * 3000)
end

function LM.StartRun()
    if LM.run then
        Tell("Already cooking. Use /laundromats stop to stop.")
        return
    end
    if not LM.atCookingFire then
        Tell("Stand at a cooking fire first. Use /laundromats plan to preview from anywhere.")
        return
    end
    if GetNumBagFreeSlots(BAG_BACKPACK) < 1 then
        Tell("Your backpack is full: there's no room for the food.")
        return
    end

    local plan = LM.BuildPlan()
    if #plan.steps == 0 then
        Tell("Nothing to cook: none of your known recipes can use your stolen ingredients.")
        LM.PrintPlan(plan)
        return
    end

    local steps, total = {}, 0
    for _, planStep in ipairs(plan.steps) do
        steps[#steps + 1] = { recipe = planStep.recipe, remaining = planStep.count }
        total = total + planStep.count
    end

    -- Results get marked as junk, but junk is per stack: if you already hold some
    -- of that food and it isn't junk, we'd junk yours too, so leave those alone.
    local junkIds = {}
    for _, planStep in ipairs(plan.steps) do
        local id = planStep.recipe.resultId
        if junkIds[id] == nil then
            if HasNonJunk(id) then
                junkIds[id] = false
                Warn("You already hold non-junk %s, so new ones won't be marked as junk.", planStep.recipe.resultLink)
            else
                junkIds[id] = true
            end
        end
    end

    LM.run = {
        steps = steps, stepIndex = 1, total = total,
        crafted = 0, skipped = 0, value = 0, plan = plan, junkIds = junkIds,
    }
    NextBatch()
    Tell("Cooking %d item(s) from stolen ingredients...", total)
end

local function OnCraftCompleted()
    local run = LM.run
    if not run or not run.waiting then return end
    WaitUntilIdle(run, run.waiting)
end

local function OnCraftFailed()
    if LM.run and LM.run.waiting then
        FinishRun("The game reported the craft failed.")
    end
end

-------------------------------------------------------------------------------
-- Button on the cooking fire window
-------------------------------------------------------------------------------
local function ApplyButtonAnchor()
    local button = LM.button
    if not button then return end
    button:ClearAnchors()
    button:SetAnchor(BOTTOMRIGHT, ZO_ProvisionerTopLevel, BOTTOMRIGHT, LM.sv.buttonX, LM.sv.buttonY)
end

local function CreateButton()
    local parent = ZO_ProvisionerTopLevel
    if not parent then error("ZO_ProvisionerTopLevel not found") end
    local button = WINDOW_MANAGER:CreateControlFromVirtual("LaundroMatsButton", parent, "ZO_DefaultButton")
    button:SetDimensions(150, 28)
    button:SetText("Launder Stolen")
    button:SetHandler("OnClicked", function() LM.StartRun() end)
    LM.button = button
    ApplyButtonAnchor()
end

-------------------------------------------------------------------------------
-- Gamepad keybind
-- While the gamepad cooking fire screen is showing, add a "Launder Stolen"
-- prompt to the button strip. (No other gamepad UI.)
-------------------------------------------------------------------------------
local GAMEPAD_SCENE = "gamepad_provisioner_root"

local function RemoveGamepadKeybind()
    if LM.keybindGroup then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(LM.keybindGroup)
        LM.keybindGroup = nil
    end
end

local function AddGamepadKeybind()
    RemoveGamepadKeybind()
    LM.keybindGroup = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "Launder Stolen",
            keybind = LM.GAMEPAD_KEYBINDS[LM.sv.gamepadKeybind] or LM.GAMEPAD_KEYBINDS.rightstick,
            order = 2400,
            callback = function() LM.StartRun() end,
        },
    }
    KEYBIND_STRIP:AddKeybindButtonGroup(LM.keybindGroup)
end

local function OnSceneStateChanged(scene, ...)
    if scene:GetName() ~= GAMEPAD_SCENE then return end
    local newState = select(select("#", ...), ...)   -- the new state is the last argument
    if newState == SCENE_SHOWING then
        AddGamepadKeybind()
    elseif newState == SCENE_HIDDEN then
        RemoveGamepadKeybind()
    end
end

-------------------------------------------------------------------------------
-- Slash command
--   /laundromats                preview the plan (works anywhere)
--   /laundromats run            cook it (at a cooking fire)
--   /laundromats stop           stop a run in progress
--   /laundromats clean [on|off] let non-stolen ingredients finish stolen leftovers
--   /laundromats log [level]    show or set log level: error|warn|info|debug
--   /laundromats button x y     move the button on the cooking fire window
--   /laundromats gamepad [name] show or choose the gamepad button for the prompt
--   /laundromats stats [reset]  lifetime total of what you've cooked and its vendor value
-------------------------------------------------------------------------------
SLASH_COMMANDS["/laundromats"] = function(arg)
    local cmd, rest = string.match((arg or ""):lower(), "^(%S*)%s*(.-)$")
    if cmd == "" or cmd == "plan" then
        LM.PrintPlan(LM.BuildPlan())
    elseif cmd == "run" then
        LM.StartRun()
    elseif cmd == "stop" then
        if LM.run then LM.StopRun("Stopped.") else Say("Nothing is running.") end
    elseif cmd == "clean" then
        if rest == "on" then
            LM.sv.allowClean = true
        elseif rest == "off" then
            LM.sv.allowClean = false
        elseif rest ~= "" then
            Say("Usage: /laundromats clean [on|off]")
            return
        end
        Say("Using non-stolen ingredients to finish stolen leftovers: %s.",
            LM.sv.allowClean and "ON" or "off")
    elseif cmd == "log" then
        if LEVELS[rest] then
            LM.logLevel = rest
            LM.sv.logLevel = rest
            Say("Log level set to %s.", rest)
        else
            Say("Log level is %s. Usage: /laundromats log [error|warn|info|debug]", LM.logLevel)
        end
    elseif cmd == "button" then
        local x, y = string.match(rest, "^(-?%d+)%s+(-?%d+)$")
        if x then
            LM.sv.buttonX, LM.sv.buttonY = tonumber(x), tonumber(y)
            ApplyButtonAnchor()
            Say("Button moved to offset %d, %d from the cooking fire window's bottom right.", tonumber(x), tonumber(y))
        else
            Say("Usage: /laundromats button <x> <y> (now %d, %d)", LM.sv.buttonX, LM.sv.buttonY)
        end
    elseif cmd == "stats" then
        local stats = LM.sv.stats
        if rest == "reset" then
            stats.runs, stats.crafts, stats.value = 0, 0, 0
            Say("Lifetime totals reset.")
        else
            Say("Lifetime: %d items cooked over %d runs, worth about %dg at vendors. (/laundromats stats reset to clear)",
                stats.crafts, stats.runs, stats.value)
        end
    elseif cmd == "gamepad" then
        if LM.GAMEPAD_KEYBINDS[rest] then
            LM.sv.gamepadKeybind = rest
            if LM.keybindGroup then AddGamepadKeybind() end
            Say("Gamepad button set to %s.", rest)
        else
            local names = {}
            for name in pairs(LM.GAMEPAD_KEYBINDS) do names[#names + 1] = name end
            table.sort(names)
            Say("Gamepad button is %s. Usage: /laundromats gamepad [%s]", LM.sv.gamepadKeybind,
                table.concat(names, "|"))
        end
    else
        Say("Usage: /laundromats [plan|run|stop|clean|log|button|gamepad|stats]")
    end
end

-------------------------------------------------------------------------------
-- Init
-------------------------------------------------------------------------------
local function OnAddOnLoaded(_, addonName)
    if addonName ~= LM.name then return end
    EVENT_MANAGER:UnregisterForEvent(LM.name, EVENT_ADD_ON_LOADED)

    -- Account-wide (shared by all your characters), but kept separately per
    -- server, since the same @name can be a different person on NA and EU.
    LM.sv = ZO_SavedVars:NewAccountWide(LM.SV_NAME, LM.SV_VERSION, nil, LM.defaults, GetWorldName())
    LM.logLevel = LEVELS[LM.sv.logLevel] and LM.sv.logLevel or "info"

    -- 0.1.0 shipped with a different default button position; move anyone still on it.
    if LM.sv.buttonX == -20 and LM.sv.buttonY == -10 then
        LM.sv.buttonX, LM.sv.buttonY = LM.defaults.buttonX, LM.defaults.buttonY
    end

    -- pcall: a failing button shouldn't stop the rest of the addon from loading.
    local ok, err = pcall(CreateButton)
    if not ok then
        table.insert(LM.startupErrors, "cooking fire button failed: " .. tostring(err))
    end

    EVENT_MANAGER:RegisterForEvent(LM.name .. "_active", EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(LM.name .. "_active", EVENT_PLAYER_ACTIVATED)
        Info("v%s loaded; non-stolen ingredients may finish leftovers: %s", LM.VERSION,
            LM.sv.allowClean and "ON" or "off")
        for _, msg in ipairs(LM.startupErrors) do Error("%s", msg) end
    end)

    SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnSceneStateChanged)

    EVENT_MANAGER:RegisterForEvent(LM.name .. "_start", EVENT_CRAFTING_STATION_INTERACT,
        function(_, craftSkill)
            LM.atCookingFire = (craftSkill == CRAFTING_TYPE_PROVISIONING)
        end)
    EVENT_MANAGER:RegisterForEvent(LM.name .. "_end", EVENT_END_CRAFTING_STATION_INTERACT,
        function()
            LM.atCookingFire = false
            if LM.run then FinishRun("You left the cooking fire.") end
        end)
    EVENT_MANAGER:RegisterForEvent(LM.name .. "_done", EVENT_CRAFT_COMPLETED, OnCraftCompleted)
    EVENT_MANAGER:RegisterForEvent(LM.name .. "_failed", EVENT_CRAFT_FAILED, OnCraftFailed)
end

EVENT_MANAGER:RegisterForEvent(LM.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
