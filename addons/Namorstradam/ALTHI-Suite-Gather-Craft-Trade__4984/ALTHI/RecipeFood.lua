-- Read-only food effects and native current-character output quantities.
local A=ALTHarvestItems
-- Finished drinks, not recipe IDs or the Aetheric Cipher (115028).
-- Item identities cross-checked against the published provisioning catalogue.
local experienceDrinks={[64221]=true,[115027]=true,[120076]=true}
local effects={'health','magicka','stamina','healthRegen','magickaRegen','staminaRegen','fishing','experience','alliance','vampire','werewolf'}
local keys={health='RF_HEALTH',magicka='RF_MAGICKA',stamina='RF_STAMINA',healthRegen='RF_HEALTH_REGEN',
    magickaRegen='RF_MAGICKA_REGEN',staminaRegen='RF_STAMINA_REGEN',fishing='RF_FISHING',experience='RF_EXPERIENCE',
    alliance='RF_ALLIANCE',vampire='RF_VAMPIRE',werewolf='RF_WEREWOLF',all='RC_ALL',unknown='RF_UNKNOWN'}
local patterns={
 health={'maximales leben','max health','maximum health'},magicka={'maximale magicka','max magicka','maximum magicka'},
 stamina={'maximale ausdauer','max stamina','maximum stamina'},
 healthRegen={'lebensregeneration','health recovery'},magickaRegen={'magickaregeneration','magicka recovery'},
 staminaRegen={'ausdauerregeneration','stamina recovery'},
 fishing={'chance, höherwertige fische','chance of catching higher quality fish','fish bite','fische anbeißen'},
 experience={'mehr erfahrung','erfahrungsbonus','erfahrungspunkte','more experience','experience gain','experience point bonus','experience bonus'},alliance={'allianzkrieg','alliance war'},
 vampire={'vampir','vampire'},werewolf={'werwolf','werewolf'}}
local function clean(text)
    return zo_strlower((text or ''):gsub('|c%x%x%x%x%x%x',''):gsub('|r',''):gsub('|t.-|t',' '):gsub('%s+',' '))
end
function A:RecipeEffectKey(key) return keys[key] and key or 'all' end
function A:RecipeEffects(row)
    if row.mode~='cooking' then return {},{} end
    local lang=GetCVar('language.2')
    local has,_,description=GetItemLinkOnUseAbilityInfo(row.link)
    local text=has and clean(description) or ''
    if row.foodEffects and row.foodLanguage==lang and row.foodDescription==text then return row.foodEffects,row.foodEffectList end
    local set,list={},{}
    -- Stable result-item identity, independently checked against the public item data:
    -- Artaeum Pickled Fish Bowl. Never infer fishing from a recipe's name or flavour text.
    if row.id==139016 then set.health=true;set.magicka=true;set.fishing=true end
    local stats={health=STAT_HEALTH_MAX,magicka=STAT_MAGICKA_MAX,stamina=STAT_STAMINA_MAX,
        healthRegen=STAT_HEALTH_REGEN_COMBAT,magickaRegen=STAT_MAGICKA_REGEN_COMBAT,staminaRegen=STAT_STAMINA_REGEN_COMBAT}
    for _,key in ipairs(effects) do
        local stat=stats[key];local name=stat and clean(GetString('SI_DERIVEDSTATS',stat)) or ''
        if #name>3 and text:find(name,1,true) then set[key]=true end
        if lang=='de' or lang=='en' then
            for _,phrase in ipairs(patterns[key]) do if text:find(phrase,1,true) then set[key]=true;break end end
        end
    end
    local magnitudes,parsed=self:RecipeFoodValues(text,lang)
    for key in pairs(parsed) do set[key]=true end
    -- Tooltips can share the trailing word, e.g. "Magicka- und Ausdauerregeneration".
    if lang=='de' then
        if text:find('magicka-',1,true) and text:find('regeneration',1,true) then set.magickaRegen=true end
        if text:find('lebens-',1,true) and text:find('regeneration',1,true) then set.healthRegen=true end
    elseif lang=='en' then
        if text:find('magicka and stamina recovery',1,true) then set.magickaRegen=true;set.staminaRegen=true end
        if text:find('health, magicka, and stamina recovery',1,true) or text:find('health, magicka and stamina recovery',1,true) then
            set.healthRegen=true;set.magickaRegen=true;set.staminaRegen=true
        end
        if text:find('max health, magicka and stamina',1,true) or text:find('max health, magicka, and stamina',1,true) then
            set.health=true;set.magicka=true;set.stamina=true
        end
        if set.health or set.magicka or set.stamina then
            if text:find('magicka by',1,true) then set.magicka=true end
            if text:find('stamina by',1,true) then set.stamina=true end
        end
    end
    -- Alliance-skill experience is distinct from general XP.
    if experienceDrinks[row.id] then set.experience=true;set.alliance=nil
    elseif set.alliance then set.experience=nil end
    for _,key in ipairs(effects) do if set[key] then list[#list+1]=key end end
    row.foodEffects,row.foodEffectList,row.foodLanguage,row.foodDescription,row.foodMagnitudes=set,list,lang,text,magnitudes
    return set,list
end
function A:RecipeEffectText(row,withoutValues)
    local set,list=self:RecipeEffects(row);local names={}
    local function amount(key,text)
        local value
        if not withoutValues then value=row.foodMagnitudes and row.foodMagnitudes[key] end
        if value~=nil then text=text..' +'..self.Integer(value)
        elseif not withoutValues and (key=='health' or key=='magicka' or key=='stamina' or key:find('Regen',1,true)) then
            text=text..' ('..self:T('RF_VALUE_UNKNOWN')..')'
        end
        return text
    end
    for _,key in ipairs({'health','magicka','stamina'}) do if set[key] then names[#names+1]=amount(key,self:T(keys[key])) end end
    local recovery={}
    local function regen(key)
        local resource=key:gsub('Regen$','')
        recovery[#recovery+1]=amount(key,self:T('RF_RESOURCE_'..resource:upper()))
    end
    for _,key in ipairs({'healthRegen','magickaRegen','staminaRegen'}) do if set[key] then regen(key) end end
    if #recovery>0 then names[#names+1]=self:T('RF_RECOVERY_GROUP')..': '..table.concat(recovery,' · ') end
    for _,key in ipairs(list) do
        if key~='health' and key~='magicka' and key~='stamina' and not key:find('Regen',1,true) then names[#names+1]=self:T(keys[key]) end
    end
    return #names>0 and table.concat(names,' · ') or self:T('RF_UNKNOWN')
end
function A:RecipeMatchesEffect(row)
    if row.mode~='cooking' then return true end
    local selected=self:RecipeSelectedEffects()
    if not next(selected) then return true end
    local set,list=self:RecipeEffects(row)
    for key in pairs(selected) do if key=='unknown' then if #list~=0 then return false end
        elseif not set[key] then return false end end
    return true
end
function A:ShowRecipeEffectMenu(control)
    if self.recipeEffectPanelOpen then self:CloseRecipeEffectPanel();return end
    self.recipeEffectPanelOpen=true
    self:RefreshRecipeCatalog()
end
function A:RecipeEffectTitle()
    local selected=self:RecipeSelectedEffects();local names={}
    for _,key in ipairs(effects) do if selected[key] then names[#names+1]=self:T(keys[key]) end end
    if selected.unknown then names[#names+1]=self:T('RF_UNKNOWN') end
    local combined=table.concat(names,' + ')
    local text=#names==0 and self:T('RC_ALL') or #names<=2 and #combined<=46 and combined or string.format(self:T('RF_SELECTED_COUNT'),#names)
    return self:T('RF_EFFECT')..': '..text
end
function A:RecipeSelectedEffects()
    local o=self:RecipeCatalogOptions();local legacy=self:RecipeEffectKey(o.effect)
    if type(o.effectChecks)~='table' or self.recipeEffectLegacy~=nil and self.recipeEffectLegacy~=legacy then
        o.effectChecks={};if legacy~='all' then o.effectChecks[legacy]=true end
    end
    self.recipeEffectLegacy=legacy
    for key,value in pairs(o.effectChecks) do if not keys[key] or key=='all' or value~=true then o.effectChecks[key]=nil end end
    return o.effectChecks
end
function A:RecipeEffectChoiceLabel(key) return self:T(keys[key] or 'RC_ALL') end
function A:ToggleRecipeEffect(key)
    if not keys[key] or key=='all' then return end
    local selected=self:RecipeSelectedEffects();local enabled=not selected[key]
    if key=='unknown' and enabled then for k in pairs(selected) do selected[k]=nil end
    elseif key~='unknown' then selected.unknown=nil end
    selected[key]=enabled and true or nil
    self:RecipeCatalogOptions().effect='all';self.recipeEffectLegacy='all'
    self.recipeOffset=0;self:RefreshRecipeCatalog()
end
function A:ResetRecipeEffects(resetSort)
    local o=self:RecipeCatalogOptions();o.effect='all';o.effectChecks={};self.recipeEffectLegacy='all'
    if resetSort then o.foodSort='name';o.effectOrder='name';o.effectSort=false;o.rankEffect=nil end
    self.recipeOffset=0;self:RefreshRecipeCatalog()
end
function A:RecipeFoodRankTitle()
    local key=self:RecipeFoodRankEffect()
    return self:T('RF_RANK_BY')..': '..(key and self:T(keys[key]) or '—')
end
function A:ShowRecipeRankMenu(control)
    self:CloseRecipeEffectPanel()
    ClearMenu();local selected=self:RecipeSelectedEffects()
    for i=1,6 do local key=effects[i];if selected[key] then
        AddCustomMenuItem(self:T(keys[key]),function() self:RecipeCatalogOptions().rankEffect=key;self.recipeOffset=0;self:RefreshRecipeCatalog() end)
    end end
    ShowMenu(control)
end
function A:RecipeOutputQuantity(row,plan)
    if row.craftRecipe then
        local q=GetRecipeResultQuantity(row.craftRecipe.list,row.craftRecipe.index,1)
        if type(q)=='number' and q>0 and q<math.huge and q==math.floor(q) then return q end
        return nil -- invalid native output is unknown, never invent a batch size
    end
    -- Prefer ESO's own batch calculation; it already includes current passives.
    local _,list,index=GetRecipeInfoFromItemId(row.id)
    if not list or list<=0 or not index or index<=0 then
        _,list,index=GetRecipeInfoFromItemId(GetItemLinkItemId(plan))
    end
    if list and list>0 and index and index>0 then
        local quantity=GetRecipeResultQuantity(list,index,1)
        if type(quantity)=='number' and quantity==math.floor(quantity) and quantity>0 and quantity<math.huge then return quantity end
    end
    if row.mode=='housing' then return 1 end
    local kind=GetItemLinkItemType(row.link)
    local bonus=kind==ITEMTYPE_FOOD and NON_COMBAT_BONUS_PROVISIONING_CREATE_EXTRA_FOOD
        or kind==ITEMTYPE_DRINK and NON_COMBAT_BONUS_PROVISIONING_CREATE_EXTRA_DRINK
    if bonus then
        local extra=GetNonCombatBonus(bonus)
        if type(extra)=='number' and extra>=0 and extra==math.floor(extra) and extra<math.huge then return 1+extra end
    end
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self)
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsRecipeYield',EVENT_NON_COMBAT_BONUS_CHANGED,function(_,bonus)
        if bonus==NON_COMBAT_BONUS_PROVISIONING_CREATE_EXTRA_FOOD or bonus==NON_COMBAT_BONUS_PROVISIONING_CREATE_EXTRA_DRINK then self:InvalidateRecipeCatalog() end
    end)
end
