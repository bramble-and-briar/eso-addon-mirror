-- Presentation only: never changes persisted raw data or game items.
ESOCharacterAudit = ESOCharacterAudit or {}
local ECA = ESOCharacterAudit
ECA.Presentation={}
local P=ECA.Presentation
local bags={BAG_WORN='Equipped gear',BAG_BACKPACK='Backpack',BAG_BANK='Personal bank',BAG_SUBSCRIBER_BANK='ESO Plus bank',BAG_VIRTUAL='Craft bag',BAG_GUILDBANK='Guild bank',BAG_COMPANION_WORN='Companion equipment',BAG_FURNITURE_VAULT='Furniture vault',BAG_BUYBACK='Buyback',BAG_VENGEANCE='Vengeance inventory'}
local numbers={ONE=1,TWO=2,THREE=3,FOUR=4,FIVE=5,SIX=6,SEVEN=7,EIGHT=8,NINE=9,TEN=10}
function P.Bag(k)
 if type(k)~='string' then return 'Storage type unknown' end
 local chest=k:match('^BAG_HOUSE_BANK_(%a+)$'); if chest then return 'Housing storage '..tostring(numbers[chest] or '') end
 return bags[k] or (k:match('^BAG_') and 'Storage type unknown' or k)
end
-- Read named constants only, never enumerate globals. Unknown numeric bag IDs stay unknown.
local function bagId(id)
 local map={{BAG_WORN,'Equipped gear'},{BAG_BACKPACK,'Backpack'},{BAG_BANK,'Personal bank'},{BAG_SUBSCRIBER_BANK,'ESO Plus bank'},{BAG_VIRTUAL,'Craft bag'},{BAG_GUILDBANK,'Guild bank'},{BAG_COMPANION_WORN,'Companion equipment'},{BAG_FURNITURE_VAULT,'Furniture vault'},{BAG_HOUSE_BANK_ONE,'Housing storage 1'},{BAG_HOUSE_BANK_TWO,'Housing storage 2'},{BAG_HOUSE_BANK_THREE,'Housing storage 3'},{BAG_HOUSE_BANK_FOUR,'Housing storage 4'},{BAG_HOUSE_BANK_FIVE,'Housing storage 5'},{BAG_HOUSE_BANK_SIX,'Housing storage 6'},{BAG_HOUSE_BANK_SEVEN,'Housing storage 7'},{BAG_HOUSE_BANK_EIGHT,'Housing storage 8'},{BAG_HOUSE_BANK_NINE,'Housing storage 9'},{BAG_HOUSE_BANK_TEN,'Housing storage 10'}}
 for _,v in ipairs(map) do if type(v[1])=='number' and v[1]==id then return v[2] end end
end
function P.Cached(place,id)
 place=tostring(place or 'Unknown location'); local b=bagId(tonumber(id)); local named=not place:match('^%d+$') and place~='?'
 if b=='Equipped gear' then return named and ('Equipped on '..place..' (cached)') or 'Equipped on another character (cached)' end
 if b=='Backpack' then return named and (place.."'s backpack (cached)") or 'Character backpack (cached)' end
 if b=='Personal bank' or b=='ESO Plus bank' or b=='Craft bag' then return b..' (cached)' end
 if b=='Guild bank' then return named and ('Guild bank: '..place..' (cached)') or 'Guild bank (cached)' end
 if b then return b..(named and (' - '..place) or '')..' (cached)' end
 return named and (place..' (cached; storage type unknown)') or 'Unidentified storage (cached)'
end
function P.Text(v,character)
 local s=tostring(v or '')
 if P.IsEquipped(s) then s=s:gsub('Verify before binding','Equipped match: verify Sticker Book before acting') end
 s=s:gsub('Cache: ([^,|]-) %(bag ([%d?]+)%)',function(place,id) return P.Cached(place,id) end)
 s=s:gsub('BAG_[A-Z_]+',function(k) if k=='BAG_WORN' and character and character~='' then return 'Equipped on '..character end; return P.Bag(k) end)
 s=s:gsub('bag (%d+)',function(id) return bagId(tonumber(id)) or 'storage type unknown' end)
 return s
end
function P.IsEquipped(v) local s=tostring(v or ''):lower();return s:find('bag_worn',1,true)~=nil or s:find('equipped',1,true)~=nil or s:find('(bag 0)',1,true)~=nil and BAG_WORN==0 end

-- Achievement names contain ESO player-gender grammar. Format at display time only.
function P.AchievementName(v)
 local raw=type(v)=='string' and v or ''
 if raw=='' then return 'Unnamed achievement' end
 if not raw:find('<<',1,true) then return raw end
 if type(zo_strformat)=='function' then
  local ok,formatted=pcall(zo_strformat,raw)
  if ok and type(formatted)=='string' and formatted~='' and not formatted:find('<<',1,true) then return formatted end
  if not ok and ECA.ReportReadFailure then ECA.ReportReadFailure('zo_strformat',formatted) end
 end
 -- If the native formatter is unavailable, show both supplied forms rather than raw markup.
 local readable=raw:gsub('<<player{([^{}<>]+)}>>',function(forms) return (forms:gsub('/', ' / ')) end)
 return readable
end
