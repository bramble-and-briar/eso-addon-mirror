local Catalog = {}
Catalog.__index = Catalog
ESOHousing.Catalog = Catalog

local function SearchText(value)
    local text = zo_strlower(value or ""):gsub("ё", "е"):gsub("’", "'")
    text = text:gsub("–", " "):gsub("—", " "):gsub("'", ""):gsub("[%p%c]+", " ")
    return text
end

local function LocalProperty(id)
    if not id or not GetCollectibleIdForHouse or not GetCollectibleName then return "" end
    local collectible = GetCollectibleIdForHouse(id)
    local name = collectible and collectible > 0 and GetCollectibleName(collectible) or ""
    return name:gsub("%^.*$", "")
end

local function Matches(text, query)
    for term in query:gmatch("%S+") do
        if not text:find(term, 1, true) then
            return false
        end
    end
    return true
end

local function Alphabetical(a, b)
    if a.sortName == b.sortName then
        return a.id < b.id
    end
    return a.sortName < b.sortName
end

local function PhotoTexture(path)
    return type(path) == "string" and path:match("^ESOHousing/Data/Previews/[%w_%-]+%.dds$") and path or nil
end

local function PaletteHex(value, fallback)
    return type(value) == "string" and value:match("^#%x%x%x%x%x%x$") and value or fallback
end

local function ReadPhotos(source)
    local photos = {}
    for _, photo in ipairs(source or {}) do
        local texture = PhotoTexture(photo.texture)
        if texture then
            photos[#photos + 1] = {
                texture = texture, detailTexture = PhotoTexture(photo.detailTexture),
                bottom = math.max(0.01, math.min(1, tonumber(photo.bottom) or 1)),
                aspect = tonumber(photo.aspect),
                caption = photo.caption, captionRu = photo.captionRu,
            }
        end
    end
    return photos
end

-- A snapshot contains arrays of public builders and houses. The houses array is
-- in gallery order. Stable string IDs connect records and preserve UI selection.
function Catalog:New(snapshot)
    local catalog = setmetatable({
        builders = {},
        builderById = {},
        houses = {},
        houseById = {},
        propertyById = {},
        notice = snapshot.notice,
        date = snapshot.catalogDate,
        revision = snapshot.catalogRevision,
    }, self)

    for _, source in ipairs(snapshot.builders) do
        local profile = ESOHousing.Presentation.builders[source.id]
        local builder = {
            id = source.id,
            name = profile and profile.name or source.name,
            nameRu = profile and profile.nameRu or (source.nameRu ~= "" and source.nameRu or nil),
            handle = source.handle,
            bio = source.bio,
            bioRu = source.bioRu ~= "" and source.bioRu or nil,
            portraitTexture = profile and profile.portraitTexture or PhotoTexture(source.portraitTexture),
            profilePath = profile and profile.profilePath,
            sortName = SearchText(source.name),
            searchText = SearchText(table.concat({source.name, source.nameRu or "", source.handle or "", source.id}, " ")),
            houses = {},
            serverCounts = {},
        }
        catalog.builders[#catalog.builders + 1] = builder
        catalog.builderById[builder.id] = builder
    end
    table.sort(catalog.builders, Alphabetical)

    for _, source in ipairs(snapshot.houses) do
        local builder = catalog.builderById[source.builderId]
        local correctedId = ESOHousing.Presentation.corrections[source.id]
        local propertyId = correctedId or tonumber(source.propertyId) or tonumber(source.visitHouseId)
        local property = ESOHousing.Presentation.properties[propertyId] or source.property
        local localProperty = LocalProperty(propertyId)
        if GetCVar("language.2") == "en" and localProperty ~= "" then property = localProperty end
        local propertyRu = GetCVar("language.2") == "ru" and localProperty ~= "" and localProperty
            or (not correctedId and source.propertyRu ~= "" and source.propertyRu or nil)
        local colors = ESOHousing.Presentation.houses[source.id] or {}
        local propertyDefaults = ESOHousing.Presentation.propertyDefaults[propertyId] or {}
        local featured = source.featured
        if featured == nil then
            featured = type(source.featuredOrder) == "number" and source.featuredOrder > 0
        end
        local photos = ReadPhotos(source.photos)
        local cover = photos[1]
        if not cover and PhotoTexture(source.previewTexture) then
            cover = { texture = source.previewTexture, bottom = source.previewBottom or 1 }
            photos[1] = cover
        end
        local house = {
            id = source.id,
            title = source.title,
            titleRu = source.titleRu ~= "" and source.titleRu or nil,
            builder = builder,
            server = source.server,
            style = source.style and source.style ~= "" and source.style or propertyDefaults.style,
            size = source.size and source.size ~= "" and source.size or propertyDefaults.size,
            summary = source.summary,
            summaryRu = source.summaryRu,
            previewTexture = cover and cover.texture,
            previewDetailTexture = cover and cover.detailTexture,
            previewBottom = cover and cover.bottom,
            photos = photos,
            photoCredit = source.photoCredit,
            property = property,
            propertyRu = propertyRu,
            propertyId = propertyId,
            themeColor = PaletteHex(source.themeColor, colors.themeColor),
            bgColor = PaletteHex(source.bgColor, colors.bgColor),
            visitOwner = (source.visitOwner and source.visitOwner ~= "" and source.visitOwner)
                or (correctedId and builder and builder.handle),
            visitHouseId = correctedId or source.visitHouseId,
            webSlug = source.webSlug,
            portfolioPage = source.portfolioPage,
            chapters = source.chapters or {},
            storyPhotos = source.storyPhotos and ReadPhotos(source.storyPhotos) or photos,
            storyTheme = source.storyTheme,
            submissionId = source.submissionId,
            featured = featured == true,
            featuredOrder = source.featuredOrder,
            signatureTour = source.signatureTour == true,
            likeCount = source.likeCount,
            viewCount = source.viewCount,
            commentCount = source.commentCount,
            trendingScore = source.trendingScore,
            sortName = SearchText(source.title),
            sortNameRu = SearchText(source.titleRu or source.title),
            searchText = SearchText(table.concat({
                source.title, builder and builder.searchText or "", source.server or "",
                source.style or "", source.size or "", source.titleRu or "", source.property or "", source.propertyRu or "",
                property or "", propertyRu or "", localProperty, source.visitOwner or "",
                propertyDefaults.style or "", propertyDefaults.size or "",
                ESOHousing.Locale:Term(source.style, "ru") or "",
                ESOHousing.Locale:Term(source.size, "ru") or "",
            }, " ")),
        }
        if builder and builder.id == "vaelarn" and type(house.photoCredit) == "string" then
            house.photoCredit = house.photoCredit:gsub("Andrey Kuznetsov", "Andrey"):gsub("Андрей Кузнецов", "Andrey")
        end
        catalog.houses[#catalog.houses + 1] = house
        catalog.houseById[house.id] = house
        if propertyId then
            local group = catalog.propertyById[propertyId]
            if not group then
                group = { propertyId = propertyId, property = property, propertyRu = propertyRu,
                    houses = {}, builders = {}, builderIds = {} }
                catalog.propertyById[propertyId] = group
            end
            group.houses[#group.houses + 1] = house
            if builder and not group.builderIds[builder.id] then
                group.builderIds[builder.id] = true
                group.builders[#group.builders + 1] = builder
            end
        end
        if builder then
            builder.houses[#builder.houses + 1] = house
            if house.server and house.server ~= "" then
                builder.serverCounts[house.server] = (builder.serverCounts[house.server] or 0) + 1
            end
        end
    end

    return catalog
end

function Catalog:FindBuilders(query)
    local matches = {}
    local search = SearchText(query)
    for _, builder in ipairs(self.builders) do
        if Matches(builder.searchText, search) then
            matches[#matches + 1] = builder
        end
    end
    return matches
end

function Catalog:FindHouses(query, server, alphabetical, builder, propertyId)
    local source = builder and builder.houses or self.houses
    local matches = {}
    local search = SearchText(query)
    for _, house in ipairs(source) do
        if (not server or house.server == server) and (not propertyId or house.propertyId == propertyId)
            and Matches(house.searchText, search) then
            matches[#matches + 1] = house
        end
    end
    if alphabetical then
        if ESOHousing.Locale.language == "ru" then
            table.sort(matches, function(a, b)
                if a.sortNameRu == b.sortNameRu then return a.id < b.id end
                return a.sortNameRu < b.sortNameRu
            end)
        else
            table.sort(matches, Alphabetical)
        end
    end
    return matches
end

function Catalog:PropertyName(record)
    return ESOHousing.Locale.language == "ru" and record.propertyRu or record.property or ""
end
