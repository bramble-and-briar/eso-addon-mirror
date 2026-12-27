AutoStylistData={themes={}}
local D=AutoStylistData
local function key(s)
    return (s:lower():gsub("[^a-z0-9]",""))
end
D.key=key
local function words(s,pattern)
    local out={}
    for x in s:gmatch(pattern) do
        local v=key(x)
        if #v>0 then out[#out+1]=v end
    end
    return out
end
function D.add(group,name,order,body,detail,tags,one,two,three,cue)
    local t={name,order,body,one,two,three,group=group,detail=detail,cue=cue,
        anchors=words(body,"[^|]+"),accents=words(detail,"[^|]+"),tags=words(tags,"%S+"),
        search=key(name.." "..group.." "..tags.." "..body.." "..detail.." "..cue)}
    local races={altmer="highelf",dunmer="darkelf",bosmer="woodelf",orc="orsimer",dwemer="dwarven"}
    for _,tag in ipairs(t.tags) do if races[tag] then t.search=t.search.." "..races[tag] end end
    D.themes[#D.themes+1]=t
end
AutoStylistData.add("Originals","Ash Knight","HML","ebony|daedric|dremora|kynreeve|xivkyn|dread|annihilarch|deadlands|molag|grim","dremora|xivkyn|waking flame|deadlands","dark fire plate daedric","242328 711c19 c18346","393741 171417 c4bcac","511411 231e22 f19f37","Charred plate with ember trim")
AutoStylistData.add("Originals","Green Pact Ranger","MLH","wood elf|bosmer|y'ffre|stag|glenmoril|huntsman|reach|sapiarch|vine|forest|thorn","stags of z'en|huntsman|ashlander|recollection","leather nature forest bosmer","29422e 563722 b49a58","544434 223b30 c6bc91","233635 6c472a 9fab62","Leaf leather with bone or antler details")
AutoStylistData.add("Originals","Sunspire Paladin","HML","divine|imperial|order|sunspire|meridia|high elf|trinimac|ivory|welkynar|knight|breton","divine prosecution|welkynar|meridian|sunspire","holy knight plate noble","e1d8bc 273759 d7aa48","b8baba 762126 f3c366","c4a161 f6ecce 376562","Pale plate with a gilded crest")
AutoStylistData.add("Originals","Nightblade","MLH","assassin|brotherhood|thieves|outlaw|morag|night|dark elf|shadow|ebonshadow|sithis","thieves guild|ebonshadow|assassins league","shadow stealth leather dark","151418 3e3842 8f172c","201e29 34204e a79cb1","252422 4a3125 b27d44","Dark leather, discreet hood and light boots")
AutoStylistData.add("Originals","Winterhold Sage","LMH","frost|ice|stalhrim|sovngarde|skaal|nord|winter|snow|sea giant|ancient orc","skaal|frostcaster|nord|iceheart","arcane frost cloth nord","203855 668fa2 d9eced","bdcfd3 344d64 85c6cf","414555 242435 d4d6da","Winter layers and pale silver")
AutoStylistData.add("Originals","Dwemer Artificer","HML","dwemer|dwarven|apostle|clockwork|factotum|arkthzand|refabricated|ebonsteel","apostle|arkthzand|refabricated|dwemer","mechanical dwemer plate","83532f 253c3c bca05b","393638 865035 54a3a0","ac804e 463127 d6bd80","Brass joints and dark enamel")
AutoStylistData.add("Originals","Vampire Court","LMH","vampire|greymoor|hollowjack|ancient elf|dark elf|dremora|blood|fang|dreadhorn|moongrave|sapiarch","nighthollow|greymoor|moongrave fane","noble dark undead ornate","491425 1a151c b2a59d","211921 642332 c89f61","382442 211c22 c9bbc4","Wine velvet with cold metal edges")
AutoStylistData.add("Originals","Maormer Corsair","MLH","pyandonean|sea|sail|pirate|drowned|systres|yokudan|redguard|abecean|ocean|corsair","dreadsails|drowned mariner|pyandonean","sea leather rugged","18505b 483126 d8ac64","273b54 c7b895 994532","4b3026 24716f ceccae","Sea glass, salt and worn leather")
AutoStylistData.add("Originals","Psijic Oracle","LMH","psijic|celestial|mage|telvanni|sapiarch|high elf|aldmeri|ancient elf|trinimac|prophet","celestial|psijic|sapiarch","scholarly arcane cloth altmer","332556 1e3945 d4b576","1c345c 689497 e6d3a1","d4c9ad 543865 bd8649","Indigo robes with star-metal details")
