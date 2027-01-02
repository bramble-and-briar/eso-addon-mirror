
local L = LibCharacterKnowledge
local busy = false
local pending = false
local generation = 0
local schedule
local messages={
["ru"]={["TTC local item table is not available. Update TTC and reload UI."]="Локальный справочник TTC недоступен. Обнови TTC и перезагрузи интерфейс.",["Библиотека ещё не готова."]="Библиотека ещё не готова.",["Нет данных персонажей."]="Нет данных персонажей.",["Каталог ещё не готов."]="Каталог ещё не готов.",["Ошибка экспорта: "]="Ошибка экспорта: ",["Готово: %d предметов, %d обликов коллекций, %d персонажей. /reloadui сохранит файл."]="Готово: %d предметов, %d обликов коллекций, %d персонажей. /reloadui сохранит файл.",["Собираю локальный каталог. Можно продолжать играть."]="Собираю локальный каталог. Можно продолжать играть."},
["en"]={["TTC local item table is not available. Update TTC and reload UI."]="TTC local item table is not available. Update TTC and reload UI.",["Библиотека ещё не готова."]="The library is not ready yet.",["Нет данных персонажей."]="No character data.",["Каталог ещё не готов."]="The catalog is not ready yet.",["Ошибка экспорта: "]="Export error: ",["Готово: %d предметов, %d обликов коллекций, %d персонажей. /reloadui сохранит файл."]="Done: %d items, %d outfit styles, %d characters. /reloadui saves the file.",["Собираю локальный каталог. Можно продолжать играть."]="Building your local catalog. You can keep playing."},
["de"]={["TTC local item table is not available. Update TTC and reload UI."]="Lokaler TTC-Index fehlt. TTC aktualisieren und UI neu laden.",["Библиотека ещё не готова."]="Die Bibliothek ist noch nicht bereit.",["Нет данных персонажей."]="Keine Charakterdaten.",["Каталог ещё не готов."]="Der Katalog ist noch nicht bereit.",["Ошибка экспорта: "]="Exportfehler: ",["Готово: %d предметов, %d обликов коллекций, %d персонажей. /reloadui сохранит файл."]="Fertig: %d Gegenstände, %d Monturstile, %d Charaktere. /reloadui speichert die Datei.",["Собираю локальный каталог. Можно продолжать играть."]="Lokaler Katalog wird erstellt. Du kannst weiterspielen."},
["fr"]={["TTC local item table is not available. Update TTC and reload UI."]="Index local TTC indisponible. Mettez TTC à jour puis rechargez l’interface.",["Библиотека ещё не готова."]="La bibliothèque n’est pas encore prête.",["Нет данных персонажей."]="Aucune donnée de personnage.",["Каталог ещё не готов."]="Le catalogue n’est pas encore prêt.",["Ошибка экспорта: "]="Erreur d’export : ",["Готово: %d предметов, %d обликов коллекций, %d персонажей. /reloadui сохранит файл."]="Terminé : %d objets, %d styles de tenue, %d personnages. /reloadui enregistre le fichier.",["Собираю локальный каталог. Можно продолжать играть."]="Création du catalogue local. Vous pouvez continuer à jouer."},
["es"]={["TTC local item table is not available. Update TTC and reload UI."]="Índice local de TTC no disponible. Actualiza TTC y recarga la interfaz.",["Библиотека ещё не готова."]="La biblioteca aún no está lista.",["Нет данных персонажей."]="Sin datos de personajes.",["Каталог ещё не готов."]="El catálogo aún no está listo.",["Ошибка экспорта: "]="Error de exportación: ",["Готово: %d предметов, %d обликов коллекций, %d персонажей. /reloadui сохранит файл."]="Listo: %d objetos, %d estilos de atuendo, %d personajes. /reloadui guarda el archivo.",["Собираю локальный каталог. Можно продолжать играть."]="Creando el catálogo local. Puedes seguir jugando."},
["jp"]={["TTC local item table is not available. Update TTC and reload UI."]="ローカルTTC索引が利用できません。TTCを更新してUIを再読み込みしてください。",["Библиотека ещё не готова."]="ライブラリの準備ができていません。",["Нет данных персонажей."]="キャラクターデータがありません。",["Каталог ещё не готов."]="カタログの準備ができていません。",["Ошибка экспорта: "]="エクスポートエラー：",["Готово: %d предметов, %d обликов коллекций, %d персонажей. /reloadui сохранит файл."]="完了：アイテム %d 件、スタイル %d 件、キャラクター %d 人。/reloadui で保存します。",["Собираю локальный каталог. Можно продолжать играть."]="ローカルカタログを作成中です。プレイを続けられます。"},
["zh"]={["TTC local item table is not available. Update TTC and reload UI."]="本地TTC物品索引不可用。请更新TTC并重新加载界面。",["Библиотека ещё не готова."]="库尚未准备就绪。",["Нет данных персонажей."]="没有角色数据。",["Каталог ещё не готов."]="目录尚未准备就绪。",["Ошибка экспорта: "]="导出错误：",["Готово: %d предметов, %d обликов коллекций, %d персонажей. /reloadui сохранит файл."]="完成：%d 件物品，%d 个外观，%d 个角色。/reloadui 保存文件。",["Собираю локальный каталог. Можно продолжать играть."]="正在建立本地目录，你可以继续游戏。"}
}
local function T(s) local lang=GetCVar('language.2'); local t=messages[lang] or messages.en;return t[s] or s end
local function say(s) d("[ESO Trade Knowledge] "..s) end
local function state(n)
    if n == L.KNOWLEDGE_KNOWN then return "K" end
    if n == L.KNOWLEDGE_UNKNOWN then return "U" end
    return "?"
end
local function normalize(n)
    if type(n)~="string" then return "" end
    return (zo_strlower and zo_strlower(n) or string.lower(n)):gsub("\194\160"," "):gsub("\227\128\128"," "):gsub("^%s+",""):gsub("%s+$","")
end
local function isStyleType(t)
    return (SPECIALIZED_ITEMTYPE_COLLECTIBLE_STYLE_PAGE and t==SPECIALIZED_ITEMTYPE_COLLECTIBLE_STYLE_PAGE)
      or (SPECIALIZED_ITEMTYPE_CONTAINER_STYLE_PAGE and t==SPECIALIZED_ITEMTYPE_CONTAINER_STYLE_PAGE)
end
local function bound(link)
    if not GetItemLinkBindType then return false end
    local b=GetItemLinkBindType(link)
    return (BIND_TYPE_ON_PICKUP~=nil and b==BIND_TYPE_ON_PICKUP)
        or (BIND_TYPE_ON_PICKUP_BACKPACK~=nil and b==BIND_TYPE_ON_PICKUP_BACKPACK)
end
local function lookupItem(lookup,link,name,styleOnly)
    if bound(link) then return nil end
    local _,specialized=GetItemLinkItemType(link)
    if not specialized or (styleOnly and not isStyleType(specialized)) then return nil end
    local types=lookup[normalize(name)] or lookup[string.lower(name)]
    local id=types and types[specialized]
    if type(id)=="number" and id>0 then return id end
end
local function styleIndex(lookup)
    local idx={}
    for name,types in pairs(lookup) do
        if type(name)=="string" and type(types)=="table" then
            for t,id in pairs(types) do
                if isStyleType(t) and type(id)=="number" and id>0 then
                    local suffix=name:gsub("：",":"):match("^[^:]+:%s*(.+)$")
                    if suffix then
                        local key=normalize(suffix); local prev=idx[key]
                        if prev==nil then idx[key]={id=id,name=name}
                        elseif prev and prev.id~=id then idx[key]=false end
                    end
                end
            end
        end
    end
    return idx
end
local function export(quiet)
    if busy then pending=true; return end
    local lookup=TamrielTradeCentre and TamrielTradeCentre.ItemLookUpTable
    if type(lookup)~="table" or not next(lookup) then say(T("TTC local item table is not available. Update TTC and reload UI.")); return end
    local indexByName=styleIndex(lookup)
    local server = L.GetServerList()[1]
    if not server then say(T("Библиотека ещё не готова.")); return end
    local snapshot = {schema=3, server=server, account=GetDisplayName(), api=GetAPIVersion(),
        timestamp=GetTimeStamp(), language=GetCVar("language.2"), characters={},
        items={}, styles={}, outfits={}, coverage={stylePages="legacy-seed-plus-native-outfit-collection",styleSeedCount=#ESOTradeKnowledgeStyleSeeds},
        counts={recipe=0,plan=0,motif=0,style=0,styleUnresolved=0,outfit=0}}
    local chars = L.GetCharacterList(server)
    for _,ch in ipairs(chars) do
        if ch.account == snapshot.account then
            snapshot.characters[#snapshot.characters+1]={id=tostring(ch.id),name=ch.name,scan=L.GetLastScanTime(server,ch.id)}
        end
    end
    if #snapshot.characters==0 then say(T("Нет данных персонажей.")); return end
    local categories={
        {key="recipe",id=L.ITEM_CATEGORY_RECIPE},
        {key="plan",id=L.ITEM_CATEGORY_PLAN},
        {key="motif",id=L.ITEM_CATEGORY_MOTIF},
    }
    local jobs={}
    for _,cat in ipairs(categories) do
        for _,id in ipairs(L.GetItemIdsForCategory(cat.id)) do
            jobs[#jobs+1]={id=id,category=cat.key}
        end
    end
    if #jobs==0 then say(T("Каталог ещё не готов.")); return end
    for _,id in ipairs(ESOTradeKnowledgeStyleSeeds) do
        jobs[#jobs+1]={id=id,category="style"}
    end
    if GetTotalCollectiblesByCategoryType and GetCollectibleIdFromType and COLLECTIBLE_CATEGORY_TYPE_OUTFIT_STYLE then
        local count=GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_OUTFIT_STYLE) or 0
        snapshot.coverage.nativeOutfitCount=count
        for n=1,count do jobs[#jobs+1]={id=n,category="outfit"} end
    end
    busy=true
    local index=1
    local function step()
        local ok,err=pcall(function()
            local last=math.min(index+79,#jobs)
            for i=index,last do
                local job=jobs[i]
                if job.category=="outfit" then
                    local id=GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_OUTFIT_STYLE,job.id)
                    if id and id>0 then
                        local name=GetCollectibleName(id)
                        local unlocked=IsCollectibleUnlocked(id)
                        if name and name~="" then
                            local match=indexByName[normalize(name)]
                            snapshot.outfits[#snapshot.outfits+1]={id=id,name=name,knowledge=type(unlocked)=="boolean" and (unlocked and "K" or "U") or "?",
                                ttcId=match and match.id or 0,marketName=match and match.name or ""}
                            snapshot.counts.outfit=snapshot.counts.outfit+1
                        end
                    end
                else
                local link=L.GetItemLinkFromItemId(job.id)
                local name=L.GetItemName(link)
                if job.category=="style" then
                    local col=type(GetItemLinkContainerCollectibleId)=="function" and GetItemLinkContainerCollectibleId(link) or 0
                    local known="?"
                    if col and col>0 and type(IsCollectibleUnlocked)=="function" then
                        local unlocked=IsCollectibleUnlocked(col)
                        if type(unlocked)=="boolean" then known=unlocked and "K" or "U" end
                    end
                    if known=="?" or not name or name=="" then snapshot.counts.styleUnresolved=snapshot.counts.styleUnresolved+1 end
                    if name and name~="" then
                        snapshot.styles[#snapshot.styles+1]={id=job.id,name=name,collectible=col or 0,knowledge=known,ttcId=lookupItem(lookup,link,name,true) or 0}
                        snapshot.counts.style=snapshot.counts.style+1
                    end
                elseif name and name~="" then
                    local kb={}
                    for ci,ch in ipairs(snapshot.characters) do
                        kb[ci]=state(L.GetItemKnowledgeForCharacter(job.id,server,ch.id))
                    end
                    local quality=type(GetItemLinkQuality)=="function" and GetItemLinkQuality(link) or 0
                    snapshot.items[#snapshot.items+1]={id=job.id,name=name,category=job.category,quality=quality,knowledge=table.concat(kb),ttcId=lookupItem(lookup,link,name,false) or 0}
                    snapshot.counts[job.category]=snapshot.counts[job.category]+1
                end
                end
            end
            index=last+1
        end)
        if not ok then busy=false; say(T("Ошибка экспорта: ")..tostring(err)); return end
        if index<=#jobs then zo_callLater(step,25) else
            ESOTradeKnowledgeData = snapshot
            busy=false
            if not quiet then
                say(string.format(T("Готово: %d предметов, %d обликов коллекций, %d персонажей. /reloadui сохранит файл."),#snapshot.items,#snapshot.outfits,#snapshot.characters))
            end
            if pending then pending=false; schedule() end
        end
    end
    if not quiet then say(T("Собираю локальный каталог. Можно продолжать играть.")) end
    zo_callLater(step,25)
end
schedule=function()
    generation=generation+1
    local token=generation
    zo_callLater(function()
        if token==generation then export(true) end
    end,500)
end
-- Rebuild only after a knowledge event; never use a permanent polling loop.
L.RegisterForCallback("ESOTradeKnowledge",L.EVENT_INITIALIZED,schedule)
L.RegisterForCallback("ESOTradeKnowledge",L.EVENT_UPDATE_REFRESH,schedule)
if EVENT_COLLECTIBLE_UPDATED then
    EVENT_MANAGER:RegisterForEvent("ESOTradeKnowledge",EVENT_COLLECTIBLE_UPDATED,function(_,id)
        local data=ESOTradeKnowledgeData
        if busy then pending=true; return end
        if not data or data.schema~=3 or type(id)~="number" then return end
        local v=IsCollectibleUnlocked(id)
        if type(v)~="boolean" then return end
        local k=v and "K" or "U"
        local changed=false
        for _,row in ipairs(data.outfits or {}) do
            if row.id==id and row.knowledge~=k then row.knowledge=k; changed=true end
        end
        for _,row in ipairs(data.styles or {}) do
            if row.collectible==id and row.knowledge~=k then row.knowledge=k; changed=true end
        end
        if changed then data.timestamp=GetTimeStamp() end
    end)
end
-- The unlock-state event is distinct from equipment/collectible updates.
if EVENT_COLLECTIBLES_UNLOCK_STATE_CHANGED then
    EVENT_MANAGER:RegisterForEvent("ESOTradeKnowledgeUnlock",EVENT_COLLECTIBLES_UNLOCK_STATE_CHANGED,function()
        schedule()
    end)
end
SLASH_COMMANDS["/esoknowledge"]=function() export(false) end
