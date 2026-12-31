local runtime=GrilloGamepadRuntime
local L=runtime.L
-- Frame, fill, beam, wave, rings, cast, stacks.
-- Last two fields are adapted and full RGB triples: health, stamina, magicka.
local groups={
 {L("Clásicos"),
  {"Grillo Classic",nil,"C20B1221AD0D1730D1","C20B1221AD0D1730D1"},
  {"Imperial","805017 F6C351 FFDC88 FFB340 FFAC45 DCA435 FFE78A","D7232991AF36335DD9","A85421EEB63DFFE692"},
  {"Lunar","7586A7 D5E9FF E9F6FF D9F3FF 92BEFF A9D2FF DAF6FF","E15B765DD7AA79BFFF","789BCDD6E8FFA4CCFA"},
  {"Eclipse","30233D BA6BFF DCA4FF FF9040 BD6AFF 8548D7 F9ADFF","BE264E44B986785FEF","C44C54F99C429856DF"},
  {"Royal","462782 9156F4 EAC6FF FFE590 933CFF C499FF FFD774","C0275428B9744655EC","7A34C7FFD363A77AF0"}},
 {L("Verdes y naturaleza"),
  {"Grillo Emerald","086B42 39FF88 65FF9A 00FF66 20E895 00C878 80FFAA","D6194739FF8800BFC7","008F5039FF8800E5BD"},
  {"Toxic","122600 93FF00 C6FF41 A7FF00 57EE00 8DDB00 E4FF38","FF292993FF0000DBFC","62AD00A9FF05DEFF37"},
  {"Forest","184328 44A548 FFE7A3 B9DE63 64CF64 509247 E3E68E","C6363744A5482182AE","246438A2CF4EDBBB54"},
  {"Jade","005749 20DD93 7FFFE1 31FFBA 36ECA2 08BE99 A7FFEF","D8295920DD931CB9D2","007E6120DD9350F2DA"},
  {"Apocrypha","173D0B 78D51A 9FFF36 8CFF11 98EE1A 5CC221 BBFF4C","DE214078D51A16A0CF","3978188BE72635FC83"}},
 {L("Oscuros y neón"),
  {"Cyberpunk","50105C FF27CB FF83FF 00F9FF F92DE8 E73CC4 54FFFF","FF23872CED9100C5FF","FF27CB00EDFA9847FB"},
  {"Blood Moon","4B0614 E0183B FF807E FF172C B51440 B71C36 FFA099","D0133263B6515F51BF","B90A30FF6438EA356C"},
  {"Shadow","191627 61469F B693FF 9261FF 7862C5 654AA0 DDBFFF","AD355938A3796861CC","593A8DB291FF7E71CC"},
  {"Neon Blue","003964 009DFF 6AEAFF 00B7FF 0F92FF 008DEF 81EEFF","E4335E02E883009DFF","0066C140FFFF009DFF"},
  {"Infernal","5D1600 FF460B FF9E4D FF5400 FF3410 D34200 FFB74A","EF280F97C916487DF0","C62D04FFAF17FF570D"}},
 {L("Pastel y Kawaii"),
  {"Pink Kitty","DD397E FF9CCA FFE3F5 FF60B0 FF499F FF80B7 FFD1EC","FF408174EBC175C9FF","FF4081FF9CCECE93FF"},
  {"Sakura","B95376 FFBDD0 FFC7E5 FF89AC FF9CBE EF8DA9 FFE0EB","F05E8691D9A08BAFF3","E54F79FFBDD0FFCE85"},
  {"Unicorn","835CB9 91DDFF FFF0FF F3A6FF FF98D8 C58BFA FFD1FA","F568B270EBC889ACFF","EF75C591DDFFBD92FF"},
  {"Strawberry","B01B3E FF859B FFA3BF FF4166 FF375B ED5364 FFCDDB","E832517ED8546DA5FB","E62948FF9BB5FF615D"},
  {"Gothic Pink","160C19 F9169F FF4BD4 FF0099 D81592 C72C8B FF96E3","F9169F20C8809F59F4","CA0078FF59C7C447FF"},
  {"Cotton Candy","449ECF FFABED EFFFFF 80EBFF FFA4E5 77CAF7 FFDEFC","F678BC83EBD055BFFF","F881D0A7F3FF67C6FA"},
  {"Lavender","694A96 C3A2FF EAD9FF CF98FF A282EC B494F0 ECD8FF","E65E907BCDA49A93FF","9556CCEACDFFC3A2FF"}},
 {L("Elementales"),
  {L("Fuego"),"882300 FF741A FFCA55 FF510A FF4933 F9780D FFE567","F73818A3CB2E357BD8","E64012FFCE34FF7715"},
  {L("Hielo"),"3979A4 77D8FF C8FAFF 8CF2FF 55B8FF 5ACFFD CBFDFF","E9487172E7BD53BAFF","389ED8CEFAFF6ED9FF"},
  {L("Tormenta"),"392577 8252FF DED2FF A787FF 8562FF 895CFF BEC5FF","E0346638D496736FFF","6A49CBCAB6FF578CF9"},
  {L("Océano"),"073F70 00BABF 7DEFFF 009BFF 05A3CF 008EBB 87F8FF","DB365B22CF87009FE0","0269AA2BFFD700BABF"},
  {L("Tierra"),"664328 C99351 FFD790 D79143 C99D6B AA7840 FFE3AF","C7442B89AF454C8DC1","965D30EDC675C99351"}},
 {L("Clases"),
  {L("Arcanista"),"205B21 5BFF35 B9FF67 51FA42 61F134 51C839 CCFF86","E5254C5BFF3516BED2","26923A5BFF35B9FF67"},
  {L("Nigromante"),"1D346B 4987EE 88D7FF 00BBFF 6180EF 4685CD 9FEAFF","D127581AD2A24987EE","365CBB5BEBFF6B9FFF"},
  {L("Templario"),"996718 FFDF67 FFF5B8 FFE563 FFC331 E8B532 FFFFBD","E72C22A0D043568CEF","D9911EFFF69BFFCC38"},
  {L("Caballero Dragón"),"832E1A F26829 FF985B FF6024 FB4918 E75C27 FFC590","E537198ECC38377CDD","D43813FFA633F26829"},
  {L("Hechicero"),"4F208A 9C48FF D9A5FF A956FF A351FF 9344E0 E1BAFF","DE216541DA897958F7","7F35D16BA6FFB46CFF"},
  {L("Custodio"),"006259 34DCCC 91FFF4 28FFE1 23DCCF 1AB8AC BBFFF1","DD335146E69323ADDC","00968887FFAD34DCCC"},
  {L("Hoja de la Noche"),"6F0925 D61442 FF678C FF0D41 DA124A C11742 FF90AA","D6144253B66E634AE2","AA092FFF5962FF2374"}},
 {L("Metálicos"),
  {L("Oro"),"AC7418 F3BE30 FFE68B FFCD3D EDB241 E5AB29 FFF09B","E735279BC2373A85E4","B77811FFDD5CF3BE30"},
  {L("Plata"),"727E8F C1CCDE F3F8FF CFDFFF BCC6D4 A7B6CB F3FCFF","E4536468D39B619CEF","7D91B0E9F3FFB2C7E5"},
  {L("Bronce"),"75421C CE7D37 FFB473 D5843A CC803B BD703A FFC08C","D4462C86B6504F89CA","A15528F6A95DCE7D37"},
  {L("Platino"),"8D969B E0F0EA FFFDF0 F0FFFC D4E9EA C2D5D4 F4FFFC","E25B777FDAB36CB3F0","93A6AAFFFDF5D1E7E1"},
  {L("Obsidiana"),"15171C 746F85 C7B5EA 977AB9 8A809E 706B87 D9D2EE","BA2A57409A726661BA","554A71B0A6D3817BA0"}},
}
local function rgb(hex)
    local v=tonumber(hex,16)
    return {r=math.floor(v/65536)/255,g=math.floor(v/256)%256/255,b=v%256/255}
end
local keys={"skillFrame","skillFill","beamColor","fxColor","themePotion","themeCast","stackColor"}
function runtime.ResourceColors(cfg,original)
    local mode=cfg.resourceStyle or 2
    local group=groups[cfg.themeGroup or 1]
    local row=group and group[cfg.themeIndex or 2]
    if mode==1 or not row or (mode==2 and not row[2]) then return original end
    local hex=row[mode==3 and 4 or 3]
    local function triple(i)
        return {tonumber(hex:sub(i,i+1),16),tonumber(hex:sub(i+2,i+3),16),tonumber(hex:sub(i+4,i+5),16)}
    end
    return {health=triple(1),stamina=triple(7),magicka=triple(13)}
end
function runtime.ThemeMenu(saved,defaults,refresh)
    local styles={"Original",L("Adaptado al tema"),L("Completamente temático")}
    local style=styles[saved.resourceStyle] and saved.resourceStyle or 2
    local cats,all={},{}
    for i,g in ipairs(groups) do
        cats[i]=g[1]
        for j=2,#g do all[#all+1]=g[j][1] end
    end
    local cat,idx=saved.themeGroup or 1,saved.themeIndex or 2
    if not groups[cat] or not groups[cat][idx] then cat,idx=1,2 end
    local console=not IsKeyboardUISupported()
    local function names()
        local t={}
        for j=2,#groups[cat] do t[#t+1]=groups[cat][j][1] end
        return t
    end
    local filtered=not console
    local picker={type="dropdown",name=L("Tema visual"),reference="GrilloThemePicker",
        choices=console and all or names(),default=all[1],
        getFunc=function() return groups[cat][idx][1] end,
        setFunc=function(v)
            for j=2,#groups[cat] do if groups[cat][j][1]==v then idx=j return end end
            if not filtered then
                for i,g in ipairs(groups) do
                    for j=2,#g do if g[j][1]==v then cat,idx=i,j return end end
                end
            end
        end}
    local items
    local function sync()
        local list=names()
        if items then
            filtered=true
            for i=#items,1,-1 do items[i]=nil end
            for i,v in ipairs(list) do items[i]={name=v,data=v} end
        elseif not console then
            picker.choices=list
            if GrilloThemePicker and GrilloThemePicker.UpdateChoices then
                GrilloThemePicker:UpdateChoices(list)
                GrilloThemePicker:UpdateValue()
            end
        end
    end
    function runtime.BindThemes(menu,id)
        local conversion=menu.LHASConversion
        local panel=conversion and conversion.optionControls and conversion.optionControls[id]
        if panel then
            for _,entry in ipairs(panel.indexed) do
                if entry.label==picker.name then items=entry.items break end
            end
            sync()
        end
    end
    local function apply()
        local row=groups[cat][idx]
        if row[2] then
            local i=0
            for hex in row[2]:gmatch("%x+") do i=i+1 saved[keys[i]]=rgb(hex) end
        else
            for _,k in ipairs(keys) do
                local c=defaults[k]
                saved[k]=c and {r=c.r,g=c.g,b=c.b} or nil
            end
        end
        saved.themeGroup,saved.themeIndex=cat,idx
        saved.resourceStyle=style
        if runtime.RefreshResources then runtime.RefreshResources() end
        if runtime.ApplyHudTheme then runtime.ApplyHudTheme(true) end
        refresh()
        if CALLBACK_MANAGER and GrilloGamepadPanel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel",GrilloGamepadPanel) end
        d("Grillo UI · "..row[1])
    end
    return {type="submenu",name=L("Temas"),controls={
        {type="dropdown",name=L("Categoría"),choices=cats,default=cats[1],
            getFunc=function() return cats[cat] end,
            setFunc=function(v)
                for i,name in ipairs(cats) do
                    if name==v then cat,idx=i,2 sync() break end
                end
            end},
        picker,
        {type="dropdown",name=L("Estilo de recursos"),choices=styles,default=styles[2],
            getFunc=function() return styles[style] end,
            setFunc=function(value)
                for i,label in ipairs(styles) do if label==value then style=i break end end
            end},
        {type="button",name=L("Aplicar tema"),func=apply},
        {type="button",name=L("Restaurar colores originales"),func=function() cat,idx,style=1,2,2 sync() apply() end},
    }}
end
