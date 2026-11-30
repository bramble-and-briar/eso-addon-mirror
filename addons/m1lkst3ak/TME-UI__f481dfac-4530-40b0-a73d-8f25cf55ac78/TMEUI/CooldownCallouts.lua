-- Curated PvP cooldown callouts. Read-only; uses native sound and optional ESO narration.
local N=TMEUI
local A={seen={},last=-100,targetKey=nil,active={}}
N.cooldownCallouts=A
local function safe(fn,...) if type(fn)=='function' then local ok,v=pcall(fn,...);if ok then return v end end end
local function now() return safe(GetFrameTimeSeconds) or 0 end
local function clean(v) return tostring(v or ''):gsub('|c%x%x%x%x%x%x',''):gsub('|r',''):gsub('%^%a+',''):gsub('^%s+',''):gsub('%s+$',''):lower() end
local list={}
local function add(category,spoken,names)
 for name in names:gmatch('[^|]+') do list[clean(name)]={category=category,spoken=spoken,key=spoken} end
end
add('burst','Dawnbreaker','Dawnbreaker|Dawnbreaker of Smiting|Flawless Dawnbreaker')
add('burst','Leap','Dragon Leap|Take Flight|Ferocious Leap')
add('burst','Meteor','Meteor|Ice Comet|Shooting Star')
add('burst','Colossus','Frozen Colossus|Glacial Colossus|Pestilent Colossus')
add('burst','Soul Tether','Soul Tether|Soul Shred')
add('burst','Incapacitating Strike','Incapacitating Strike|Death Stroke|Soul Harvest')
add('burst','Crescent Sweep','Radial Sweep|Crescent Sweep|Empowering Sweep')
add('burst','Overload','Overload|Power Overload|Energy Overload')
add('burst','Eye of the Storm','Elemental Storm|Eye of the Storm|Elemental Rage')
add('burst','Onslaught','Berserker Strike|Onslaught|Berserker Rage')
add('burst','Ballista','Rapid Fire|Ballista|Toxic Barrage')
add('burst','Lacerate','Lacerate|Rend|Thrive in Chaos')
add('burst','Fatecarver','Fatecarver|Exhausting Fatecarver|Pragmatic Fatecarver')
add('burst','Unblinking Eye','The Unblinking Eye|The Languid Eye|The Tide Kings Gaze|The Tide King\'s Gaze')
add('burst','Shalks','Scorch|Deep Fissure|Subterranean Assault')
add('defense','Corrosive Armor','Corrosive Armor|Magma Armor|Magma Shell')
add('defense','Barrier','Barrier|Reviving Barrier|Replenishing Barrier')
add('defense','Undo','Undo|Precognition|Temporal Guard')
add('defense','Spell Wall','Shield Wall|Spell Wall|Shield Discipline')
add('defense','Gibbering Shield','Gibbering Shield|Gibbering Shelter|Sanctum of the Abyssal Sea')
add('defense','Permafrost','Sleet Storm|Permafrost|Northern Storm')
add('defense','Healing ultimate','Rite of Passage|Remembrance|Practiced Incantation|Secluded Grove|Enchanted Forest|Healing Thicket|Panacea|Life Giver|Light\'s Champion')
add('control','Negate','Negate Magic|Absorption Field|Suppression Field')
add('control','Time Stop','Time Stop|Borrowed Time|Time Freeze')
add('control','Petrify','Petrify|Fossilize|Shattering Rocks')
add('control','Rune Prison','Rune Prison|Rune Cage|Defensive Rune')
add('control','Fear','Aspect of Terror|Mass Hysteria|Manifestation of Terror')
add('control','Fear','Turn Evil')
-- v1.0.13: additional PvP burst setups, defensive windows and control.
add('burst','Dragonknight Standard','Dragonknight Standard|Standard of Might|Shifting Standard')
add('burst','Nova','Nova|Solar Disturbance|Solar Prison')
add('burst','Storm Atronach','Summon Storm Atronach|Greater Storm Atronach|Summon Charged Atronach|Charged Atronach')
add('burst','Soul Assault','Soul Strike|Soul Assault|Shatter Soul')
add('burst','War Horn','War Horn|Aggressive Horn')
add('burst','Detonation','Magicka Detonation|Proximity Detonation|Inevitable Detonation')
add('burst','Curse','Daedric Curse|Haunting Curse|Daedric Prey')
add('burst','Backlash','Backlash|Power of the Light|Purifying Light')
add('burst','Spectral Bow','Assassin\'s Will|Assassin\'s Scourge|Spectral Bow')
add('burst','Blastbones','Blastbones|Stalking Blastbones|Blighted Blastbones')
add('burst','Crystal Fragments','Crystal Fragments')
add('burst','Molten Whip','Molten Whip')
add('burst','Radiant Destruction','Radiant Destruction|Radiant Oppression|Radiant Glory')
add('burst','Mage\'s Fury','Mages\' Fury|Mage\'s Fury|Mage\'s Wrath|Endless Fury')
add('burst','Flail','Abyssal Impact|Cephaliarch\'s Flail|Tentacular Dread')
add('burst','Snipe','Snipe|Focused Aim|Lethal Arrow')
add('defense','Bone Goliath','Bone Goliath Transformation|Pummeling Goliath|Ravenous Goliath')
add('defense','Vampire Scion','Blood Scion|Swarming Scion|Perfect Scion')
add('defense','Consuming Darkness','Consuming Darkness|Bolstering Darkness|Veil of Blades')
add('defense','Reanimate','Reanimate|Renewing Animation|Animate Blastbones')
add('defense','Glyphic','Vitalizing Glyphic|Glyphic of the Tides|Resonating Glyphic')
add('defense','Sturdy Horn','Sturdy Horn')
add('defense','Living Dark','Living Dark')
add('defense','Crystallized Shield','Crystallized Shield|Shimmering Shield|Crystallized Slab')
add('defense','Immovable','Unstoppable|Immovable|Unstoppable Brute')
add('defense','Shadow Cloak','Shadow Cloak|Shadowy Disguise')
add('defense','Mist Form','Mist Form|Elusive Mist|Blood Mist')
add('defense','Race Against Time','Race Against Time')
add('control','Streak','Streak')
add('control','Javelin','Piercing Javelin|Aurora Javelin|Binding Javelin')
add('control','Arctic Blast','Arctic Blast')
add('control','Mesmerize','Mesmerize|Hypnosis|Stupefy')
add('control','Eldritch Horror','Rune of Eldritch Horror|Rune of Uncanny Adoration|Rune of the Colorless Pool')
add('control','Bone Totem','Bone Totem|Agony Totem|Remote Totem')
add('control','Grave Grasp','Grave Grasp|Ghostly Embrace|Empowering Grasp')
add('control','Frozen Gate','Frozen Gate|Frozen Device|Frozen Retreat')
add('control','Eclipse','Eclipse|Unstable Core|Total Dark')
add('control','Shield Charge','Shield Charge|Shielded Assault|Invasion')
add('control','Destructive Clench','Destructive Clench|Flame Clench|Frost Clench|Shock Clench')
add('control','Dark Talons','Dark Talons|Burning Talons|Choking Talons')
local sounds={burst={'DUEL_BOUNDARY_WARNING','COUNTDOWN_WARNING','GENERAL_ALERT_ERROR'},defense={'ABILITY_READY','NEW_NOTIFICATION'},control={'GENERAL_ALERT_ERROR','COUNTDOWN_WARNING'}}
local function match(name,id)
 local a=list[clean(name)]
 if not a and type(id)=='number' and id>0 then a=list[clean(safe(GetAbilityName,id))] end
 return a
end
local function enabled()
 local c=N.saved
 return c and c.enabled and c.calloutsEnabled and N.gameplay() and safe(IsUnitDead,'player')~=true and (not c.calloutsCombatOnly or safe(IsUnitInCombat,'player')==true)
end
local function categoryEnabled(c,k) return (k=='burst' and c.calloutsBurst) or (k=='defense' and c.calloutsDefense) or (k=='control' and c.calloutsControl) end
local function target()
 if safe(DoesUnitExist,'reticleover')~=true or safe(IsUnitPlayer,'reticleover')~=true or safe(IsUnitDead,'reticleover')==true then return end
 local reaction=safe(GetUnitReaction,'reticleover')
 if not ((UNIT_REACTION_HOSTILE~=nil and reaction==UNIT_REACTION_HOSTILE) or (safe(IsUnitAttackable,'reticleover')==true and not (UNIT_REACTION_FRIENDLY~=nil and reaction==UNIT_REACTION_FRIENDLY))) then return end
 local n,d=clean(safe(GetUnitName,'reticleover')),clean(safe(GetUnitDisplayName,'reticleover'))
 if n=='' and d=='' then return end
 return n,d
end
local function audio(rule,c)
 if c.calloutsTones and type(SOUNDS)=='table' and type(PlaySound)=='function' then
  for _,k in ipairs(sounds[rule.category]) do if SOUNDS[k] then local ok=pcall(PlaySound,SOUNDS[k]);if ok then break end end end
 end
 if c.calloutsVoice and N.speakCombatCallout then N.speakCombatCallout(rule.spoken) end
end
local function emit(rule,actor,force)
 local c=N.saved;if not c or (not force and (not enabled() or not categoryEnabled(c,rule.category))) then return false end
 local t=now();local key=rule.key..':'..actor
 if not force then
  if A.seen[key] and t-A.seen[key]<7 then return false end
  if t-A.last<math.max(1.5,(tonumber(c.calloutsGap) or 2)) then return false end
 end
 A.seen[key]=t;A.last=t
 audio(rule,c)
 if c.calloutsText and N.showCooldownCallout then N.showCooldownCallout(rule.category,rule.spoken) end
 return true
end
local function resultIs(r,name) return _G[name]~=nil and r==_G[name] end
local function combat(_,r,err,ability,graphic,action,source,st,dest,tt,amount,pt,dt,log,sid,tid,id)
 if err or not enabled() or COMBAT_UNIT_TYPE_OTHER==nil or st~=COMBAT_UNIT_TYPE_OTHER then return end
 local rule=match(ability,id);if not rule then return end
 local sourceName=clean(source);if sourceName=='' then return end
 local n,d=target();local targeted=n and (sourceName==n or (d~='' and sourceName==d))
 local incoming=COMBAT_UNIT_TYPE_PLAYER~=nil and tt==COMBAT_UNIT_TYPE_PLAYER
 -- OTHER includes NPCs. Only accept verified hostile player target, or incoming curated attacks in a PvP context.
 local pvp=safe(IsInAvAZone)==true or safe(IsActiveWorldBattleground)==true
 if not targeted and not (incoming and pvp and N.saved.calloutsIncoming and rule.category~='defense') then return end
 local accepted=resultIs(r,'ACTION_RESULT_BEGIN') or resultIs(r,'ACTION_RESULT_BEGIN_CHANNEL') or resultIs(r,'ACTION_RESULT_EFFECT_GAINED') or resultIs(r,'ACTION_RESULT_EFFECT_GAINED_DURATION')
 if rule.category~='defense' then
  accepted=accepted or resultIs(r,'ACTION_RESULT_DAMAGE') or resultIs(r,'ACTION_RESULT_CRITICAL_DAMAGE') or resultIs(r,'ACTION_RESULT_BLOCKED_DAMAGE') or resultIs(r,'ACTION_RESULT_DAMAGE_SHIELDED') or resultIs(r,'ACTION_RESULT_DODGED') or resultIs(r,'ACTION_RESULT_IMMUNE') or resultIs(r,'ACTION_RESULT_STUNNED') or resultIs(r,'ACTION_RESULT_KNOCKBACK')
 end
 if accepted then emit(rule,targeted and n or sourceName) end
end
local function resetTarget() A.targetKey=nil;A.active={} end
local function tick()
 local t=now();for k,v in pairs(A.seen) do if t-v>20 then A.seen[k]=nil end end
 if not enabled() then resetTarget();return end
 local n,d=target();if not n then resetTarget();return end
 local key=n..':'..d;local changed=A.targetKey~=key;A.targetKey=key
 local nextActive={};local effects=N.combatEffects and N.combatEffects.collect
 if type(effects)=='function' then
  for _,e in ipairs(effects('reticleover',true,false,t,false)) do
   local rule=match(e.name,e.id)
   if rule and rule.category=='defense' then
    local k=rule.key..':'..tostring(e.slot);nextActive[k]=e.beg
    if (changed or A.active[k]~=e.beg) and t-e.beg>=-.15 and t-e.beg<=1.5 then emit(rule,n) end
   end
  end
 end
 A.active=nextActive
end
function N.previewCallout() emit(list['dawnbreaker'],'preview',true) end
function N.initCallouts()
 if A.initialized then return end;A.initialized=true
 if EVENT_COMBAT_EVENT then EVENT_MANAGER:RegisterForEvent('TMEUICooldownCombat',EVENT_COMBAT_EVENT,function(...) pcall(combat,...) end) end
 EVENT_MANAGER:RegisterForUpdate('TMEUICooldownTick',250,function() pcall(tick) end)
 if EVENT_PLAYER_DEACTIVATED then EVENT_MANAGER:RegisterForEvent('TMEUICooldownReset',EVENT_PLAYER_DEACTIVATED,function() A.seen={};A.last=-100;resetTarget() end) end
end
