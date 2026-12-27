local add=AutoStylistData.add
add("Portraits","Titanborn Vanguard","HML","lyris titanborn|ancestral nord|sovngarde","lyris titanborn|nord|ivory brigade","nord martial plate frost","454b52 692923 b29969","79766b 2b3542 c6b8a2","382f2a 6b4832 a7a6a3","Lyris • steel shoulders and a warm hide belt")
add("Portraits","Tharn Chancellor","LHM","abnur tharn|imperial|house hexos","abnur tharn|order of the hour|sapiarch","imperial noble ornate arcane","35192b 843532 cba453","1b2836 633248 b99859","543537 242229 d6bb79","Abnur • wine silk framed by antique gilt")
add("Portraits","Sword Saint of the Pass","MLH","sai sahan|yokudan|redguard","sai sahan|ra gada|abah's watch","redguard desert leather martial","6a3723 29454f cda369","423027 82512c c4b394","51372f 772322 d9b066","Sai Sahan • wrapped wrists and riding leathers")
add("Portraits","The Blind Seer","LMH","the prophet|prophet|soul shriven","the prophet|breton|psijic","scholarly cloth arcane rugged","5b5246 39383d a8916e","373936 686151 b0a991","553e36 342932 998670","The Prophet • weathered robes and muted wraps")
add("Portraits","Virian Operative","MLH","morag tong|redoran|dark elf","morag tong|thieves guild|ebonshadow","dunmer stealth leather shadow","292c30 56342d 988169","1e2528 394552 877264","392523 242129 9c8983","Naryu • close leather and quiet shoulders")
add("Portraits","Cadwell's Cook","MHL","cadwell|soul shriven|breton","cadwell|nord|mercenary","rugged martial cloth","8b7860 483326 bcb6a6","64645e 603b2b b9a578","4d5353 977b52 a59984","Cadwell • one absurd accent on worn gear")
add("Lookbook","Coral Vesper","HML","grim harlequin|dead keeper|redoran","silver dawn|shield of senchal|ja'zennji|redoran","dark ornate martial shadow","90243b 151218 333442","701827 221823 6d6869","572433 181b25 b79772","A red cuirass over a dark flowing skirt")
add("Lookbook","Moonlit Gravekeeper","LMH","wayward guardian|new moon priest|crowborne","shroomtender|wayward guardian|crowborne","dark undead nature cloth","343344 452d42 9b9883","27312d 594633 b5a580","33292c 542227 938077","Crow feathers, fungal wraps and heavy boots")
add("Lookbook","Ivory Stormcaller","HML","ivory brigade|sunspire|imperial","ja'zennji|sunspire|ivory brigade","plate holy ornate arcane","cbc7b1 425577 cca660","596373 233451 e9e3c4","e3d6b9 4a2537 c8a16c","Ivory plate with ornate cuffs and spaulders")
-- Overrides in station row order. Leave unspecified slots to the theme.
AutoStylistData.recipes={
 ["Coral Vesper"]={"grimharlequin","jazennji","deadkeeper","silverdawn","redoran","shieldofsenchal"},
 ["Moonlit Gravekeeper"]={[1]="newmoonpriest",[3]="crowborne",[5]="shroomtender",[6]="waywardguardian"},
 ["Ivory Stormcaller"]={[1]="ivorybrigade",[3]="jazennji",[5]="sunspire"},
 ["Cadwell's Cook"]={[7]="cadwell"},
 ["Titanborn Vanguard"]={[1]="lyristitanborn",[3]="lyristitanborn"},
 ["Tharn Chancellor"]={[1]="abnurtharn"},
 ["Sword Saint of the Pass"]={[1]="saisahan",[5]="saisahan"},
 ["The Blind Seer"]={[1]="prophet",[7]="prophet"},
 ["Virian Operative"]={[1]="moragtong"},
}
