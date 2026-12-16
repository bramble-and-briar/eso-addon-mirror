-- Attribute magnitudes from the current native consumable description only.
-- No item-name inference, duration totals or adding unlike attributes together.
local A=ALTHarvestItems
local rankable={health=true,magicka=true,stamina=true,healthRegen=true,magickaRegen=true,staminaRegen=true}
local resources={de={health='leben',magicka='magicka',stamina='ausdauer'},en={health='health',magicka='magicka',stamina='stamina'}}
local function integer(text)
    text=text:gsub('[%s%.,]+$','')
    if text:match('^%d+$') then return tonumber(text) end
    -- Only unambiguous groups of three; decimal numbers are not silently multiplied.
    local first,rest=text:match('^(%d+)([%,%.%s].+)$')
    if not first or #first>3 then return end
    local digits=first
    while #rest>0 do
        local group,tail=rest:match('^[%,%.%s](%d%d%d)(.*)$')
        if not group then return end
        digits=digits..group;rest=tail
    end
    local value=tonumber(digits)
    if value and value<math.huge then return value end
end
function A:RecipeFoodValues(text,language)
    local values,found,ambiguous={},{},{}
    local words=resources[language];if not words then return values,found end
    local cursor,start,lastKind=1,1,nil
    -- ESO/Havok does not support Lua frontier patterns (%f). Check the left
    -- word boundary explicitly so e.g. "maximum 200" cannot match "um 200".
    local pattern=language=='de' and 'um%s+(%d[%d%.,%s]*)' or 'by%s+(%d[%d%.,%s]*)'
    while true do
        local from,to,amount=text:find(pattern,cursor);if not from then break end
        if from>1 and text:sub(from-1,from-1):match('%a') then
            cursor=from+1
        else
        local clause=text:sub(start,from-1)
        local recovery=clause:find('regeneration',1,true) or clause:find('recovery',1,true)
        local maximum=clause:find('maximal',1,true) or clause:find('max ',1,true) or clause:find('maximum ',1,true)
        local kind=recovery and 'regen' or maximum and 'max' or lastKind
        local negative=clause:find('reduzier',1,true) or clause:find('reduces',1,true) or clause:find('decreases',1,true)
        local value=integer(amount)
        if kind and not negative then
            for key,word in pairs(words) do if clause:find(word,1,true) then
                local effect=kind=='regen' and key..'Regen' or key;found[effect]=true
                if value then
                    if values[effect] and values[effect]~=value then ambiguous[effect]=true end
                    if not ambiguous[effect] then values[effect]=value else values[effect]=nil end
                end
            end end
        end
        if kind then lastKind=kind end
        cursor=to+1;start=cursor
        end
    end
    return values,found
end
function A:RecipeCanRankEffect()
    return self:RecipeFoodRankEffect()~=nil
end
function A:RecipeFoodRankEffect()
    local selected=self:RecipeSelectedEffects();local chosen=self:RecipeCatalogOptions().rankEffect
    if rankable[chosen] and selected[chosen] then return chosen end
    for _,key in ipairs({'health','magicka','stamina','healthRegen','magickaRegen','staminaRegen'}) do if selected[key] then return key end end
end
function A:RecipeFoodSortMode()
    local o=self:RecipeCatalogOptions();local mode=o.effectOrder or (o.effectSort and 'effect' or 'name')
    if mode=='strength' and self:RecipeCanRankEffect() then return mode end
    return mode=='effect' and mode or 'name'
end
function A:CycleRecipeFoodSort()
    local mode=self:RecipeFoodSortMode()
    self:RecipeCatalogOptions().effectOrder=mode=='name' and 'effect' or mode=='effect' and self:RecipeCanRankEffect() and 'strength' or 'name'
    self.recipeOffset=0;self:RefreshRecipeCatalog()
end
function A:RecipeEffectMagnitude(row,key)
    if not rankable[key] then return end
    self:RecipeEffects(row)
    return row.foodMagnitudes and row.foodMagnitudes[key]
end
function A:RecipeFoodLevelText(row)
    local cp=GetItemLinkRequiredChampionPoints(row.link)
    if cp and cp>0 then return string.format(self:T('RF_LEVEL_CP'),cp) end
    local level=GetItemLinkRequiredLevel(row.link)
    return level and level>0 and string.format(self:T('RF_LEVEL'),level) or ''
end

-- Lexicographic comparison: selected maximum attributes, then recovery.
-- Different attributes are never added together; unknown values sort last.
function A:RecipeMaximumEffectKeys()
    local selected=self:RecipeSelectedEffects();local keys={}
    for _,key in ipairs({'health','magicka','stamina','healthRegen','magickaRegen','staminaRegen'}) do
        if selected[key] then keys[#keys+1]=key end
    end
    return keys
end
function A:ToggleRecipeMaximumSort()
    local o=self:RecipeCatalogOptions();o.foodSort=o.foodSort=='maximum' and 'name' or 'maximum'
    self.recipeOffset=0;self:RefreshRecipeCatalog()
end
