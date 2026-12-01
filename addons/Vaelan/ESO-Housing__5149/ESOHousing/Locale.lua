local Locale = {}
ESOHousing.Locale = Locale

local text = {
    en = {
        favorites = "Favorites", recent = "Recently viewed", favoriteAdd = "Add to favorites", favoriteSaved = "In favorites",
        favoriteRemove = "Remove from favorites", photoLoading = "Loading image…",
        favoritesEmpty = "Select a house’s bookmark to save it here.", recentEmpty = "Open a house to find it here later.",
        activeQuery = "Search “%s”", foundOf = "%d of %d builds",
        releaseChanges = "What’s new", releaseNote = "0.7.4 · House travel restored; stable gallery carousel.",
        storyCollection = "Stories", moreCollections = "More collections", filters = "Filters", allProperties = "All properties",
        filtersCount = "Filters (%d)", sortCaption = "Sort: %s",
        carouselPause = "Pause", carouselResume = "Resume", carouselOpen = "View",
        resetShort = "Reset", galleryOpenFailed = "ESO Housing could not open. Try /esohousing after closing the map.",
        anchorHelp = "Stand outdoors beside the house entrance and use /esohousinganchor HOUSE_ID. Add reset to remove a saved anchor.",
        anchorSaved = "ESO Housing: saved the entrance for %s. Step back and look at the marker.",
        anchorReset = "ESO Housing: removed the saved entrance for %s.",
        storyFilter = "Houses with stories", enlargePhoto = "Enlarge photo", photoUnavailable = "Image unavailable. Reopen this house to retry.",
        readStory = "Read story", readChapter = "Return to chapter", chapters = "Chapters",
        chapterNumber = "Chapter %d of %d", backToHouse = "Back to house",
        contentsPage = "Chapters %d–%d of %d",
        propertyAuthors = "Builders: %s", markerInteract = "Press %s to browse house builds",
        markerTooltip = "%s\n%s\n%s", markerOpen = "Browse house builds",
        binding = "Open ESO Housing", gallery = "Gallery", builders = "Builder portfolios", directory = "Builders",
        builds = "Community builds", close = "Close", back = "Back", backGallery = "Back to gallery",
        backBuilders = "Back to builders", searchBuilders = "Search builders", searchBuilds = "Search builds",
        allServers = "All servers", clear = "Clear", galleryOrder = "Gallery order", titleOrder = "Title A–Z",
        nameOrder = "By builder name", previous = "Previous", next = "Next", page = "%d–%d of %d",
        zero = "0 results", server = "Server", style = "Style", size = "Size",
        website = "Open on website", portfolio = "Builder portfolio", openPortfolio = "Open portfolio",
        author = "Built by %s", noBuilders = "No builders found", noBuilds = "No builds found",
        filterHint = "Try a different search or reset the filters.", reset = "Reset filters",
        noPhoto = "Preview unavailable", sample = "Sample catalog", language = "Русский",
        featuredThisWeek = "Featured this week", featuredEmpty = "No featured builds",
        allBuilds = "All builds", featuredBuilds = "Featured", trendingBuilds = "Trending",
        anySize = "Any size", anyStyle = "Any style", newest = "Newest", signatureTours = "Signature tours",
        viewBuild = "View build", backToBuild = "Back to build", buildDetails = "Build details",
        sortBy = "Sort by", sortMostLiked = "Most liked",
        mostViewed = "Most viewed", mostDiscussed = "Most discussed", likesLabel = "%d likes",
        featuredNext = "Next featured build", featuredPrevious = "Previous featured build",
        galleryHelp = "Select a build to view its details.", showMore = "Show more",
        returnToGallery = "Back to gallery", results = "%s found",
        visit = "Visit house", visitMissing = "Visit details unavailable",
        visitWorld = "Available on %s", photos = "View photos (%d)",
        photoNumber = "Photo %d of %d", photoCredit = "Photos by %s",
        catalogStatus = "Catalog %s · %s", updatedDate = "Catalog updated %s",
        browseKeys = "Arrows · Enter · Ctrl+F search · F bookmark · Tab panel",
        photoKeys = "← → photos · Esc return",
        readerKeys = "↑ ↓ scroll · PgUp/PgDn · ← → chapter · Esc return",
        aboutHouse = "About", property = "Property", description = "Description", photoTab = "Photos",
        noDescription = "The builder hasn’t published a description for this house.",
        guideTitle = "Using ESO Housing", guideGallery = "Find a house",
        guideGalleryInfo = "Search by house or builder, or use the gallery filters.",
        guideBuilders = "Explore portfolios",
        guideBuildersInfo = "Open a builder’s portfolio to see all of their published houses.",
        guidePhotos = "Look through the photos",
        guidePhotosInfo = "Read the description or select a photo to enlarge it.",
        guideVisit = "Visit in ESO",
        guideVisitInfo = "Use Visit house for builds on your megaserver.",
        guideOpen = "Open gallery", guideDisable = "Don’t show again",
        guideHint = "Use /esohousing whenever you want to open the gallery.",
        guideCursorHint = "Type /esohousing to use these buttons or open the gallery.",
        navLeft = "Select left / previous photo", navRight = "Select right / next photo",
        navUp = "Select above", navDown = "Select below", navPrev = "Previous results page",
        navNext = "Next results page", navSelect = "Open selected item",
        navBack = "Back", navSearch = "Focus search", navTab = "Focus filters / switch Photos and About",
        navFavorite = "Toggle house bookmark", navStory = "Read house story",
        buildForms = { "build", "builds", "builds" },
    },
    ru = {
        favorites = "Избранное", recent = "Недавние", favoriteAdd = "В избранное", favoriteSaved = "В избранном",
        favoriteRemove = "Убрать из избранного", photoLoading = "Загрузка изображения…",
        favoritesEmpty = "Нажмите закладку у дома, чтобы сохранить его здесь.", recentEmpty = "Откройте дом, чтобы вернуться к нему позже.",
        activeQuery = "Поиск «%s»", foundOf = "Найдено %d из %d",
        releaseChanges = "Что нового", releaseNote = "0.7.4 · Переход в дома с карты и стабильная карусель галереи.",
        storyCollection = "Истории", moreCollections = "Другие подборки", filters = "Фильтры", allProperties = "Все владения",
        filtersCount = "Фильтры (%d)", sortCaption = "Порядок: %s",
        carouselPause = "Пауза", carouselResume = "Продолжить", carouselOpen = "Смотреть",
        resetShort = "Сбросить", galleryOpenFailed = "Не удалось открыть ESO Housing. Закройте карту и введите /esohousing.",
        anchorHelp = "Встаньте снаружи рядом со входом и введите /esohousinganchor ID_ДОМА. Добавьте reset, чтобы удалить сохранённую точку.",
        anchorSaved = "ESO Housing: вход в %s сохранён. Отойдите на несколько шагов и посмотрите на маркер.",
        anchorReset = "ESO Housing: сохранённый вход в %s удалён.",
        storyFilter = "Дома с историей", enlargePhoto = "Увеличить снимок", photoUnavailable = "Нет изображения. Откройте дом ещё раз.",
        readStory = "История", readChapter = "К главе", chapters = "Главы",
        chapterNumber = "Глава %d из %d", backToHouse = "К дому",
        contentsPage = "Главы %d–%d из %d",
        propertyAuthors = "Авторы: %s", markerInteract = "Нажмите %s, чтобы посмотреть работы",
        markerTooltip = "%s\n%s\n%s", markerOpen = "Посмотреть работы в этом доме",
        binding = "Открыть ESO Housing", gallery = "Галерея", builders = "Портфолио авторов", directory = "Авторы",
        builds = "Дома сообщества", close = "Закрыть", back = "Назад", backGallery = "К галерее",
        backBuilders = "К авторам", searchBuilders = "Поиск по авторам", searchBuilds = "Поиск по домам",
        allServers = "Все серверы", clear = "Очистить", galleryOrder = "Как в галерее", titleOrder = "По названию",
        nameOrder = "По имени автора", previous = "Назад", next = "Далее", page = "%d–%d из %d",
        zero = "Нет результатов", server = "Сервер", style = "Стиль", size = "Размер",
        website = "Открыть на сайте", portfolio = "Портфолио автора", openPortfolio = "Открыть портфолио",
        author = "Автор · %s", noBuilders = "Авторы не найдены", noBuilds = "Дома не найдены",
        filterHint = "Измените запрос или сбросьте фильтры.", reset = "Сбросить фильтры",
        noPhoto = "Нет снимка", sample = "Пример каталога", language = "English",
        featuredThisWeek = "Подборка недели", featuredEmpty = "В подборке пока нет работ",
        allBuilds = "Все работы", featuredBuilds = "Подборка", trendingBuilds = "В тренде",
        anySize = "Любой размер", anyStyle = "Любой стиль", newest = "Новые", signatureTours = "Авторские экскурсии",
        viewBuild = "Смотреть работу", backToBuild = "К работе", buildDetails = "О доме",
        sortBy = "Сортировка", sortMostLiked = "Больше отметок",
        mostViewed = "Больше просмотров", mostDiscussed = "Больше обсуждений", likesLabel = "Отметки «Нравится» · %d",
        featuredNext = "Следующая работа", featuredPrevious = "Предыдущая работа",
        galleryHelp = "Выберите работу, чтобы узнать о ней больше.", showMore = "Показать ещё",
        returnToGallery = "К галерее", results = "Найдено %s",
        visit = "Посетить дом", visitMissing = "Нет данных для посещения",
        visitWorld = "Можно посетить на %s", photos = "Снимки (%d)",
        photoNumber = "Снимок %d из %d", photoCredit = "Автор снимков · %s",
        catalogStatus = "Каталог от %s · %s", updatedDate = "Каталог обновлён %s",
        browseKeys = "Стрелки · Enter · Ctrl+F поиск · F закладка · Tab вкладка",
        photoKeys = "← → снимки · Esc назад",
        readerKeys = "↑ ↓ прокрутка · PgUp/PgDn · ← → глава · Esc назад",
        aboutHouse = "О доме", property = "Владение", description = "Описание", photoTab = "Снимки",
        noDescription = "Автор пока не опубликовал описание этого дома.",
        guideTitle = "Как пользоваться ESO Housing", guideGallery = "Найдите дом",
        guideGalleryInfo = "Ищите по дому или автору. Уточняйте поиск фильтрами.",
        guideBuilders = "Откройте портфолио",
        guideBuildersInfo = "В портфолио собраны все опубликованные дома автора.",
        guidePhotos = "Посмотрите снимки",
        guidePhotosInfo = "Читайте описание и нажимайте на снимки для увеличения.",
        guideVisit = "Посетите дом в ESO",
        guideVisitInfo = "Кнопка «Посетить дом» доступна для домов на вашем мегасервере.",
        guideOpen = "Открыть галерею", guideDisable = "Больше не показывать",
        guideHint = "Чтобы снова открыть галерею, введите /esohousing.",
        guideCursorHint = "Введите /esohousing, чтобы воспользоваться кнопками.",
        navLeft = "Влево / предыдущий снимок", navRight = "Вправо / следующий снимок",
        navUp = "Выбрать выше", navDown = "Выбрать ниже", navPrev = "Предыдущая страница",
        navNext = "Следующая страница", navSelect = "Открыть выбранное",
        navBack = "Назад", navSearch = "Перейти к поиску", navTab = "Фильтры / Снимки и О доме",
        navFavorite = "Добавить или убрать закладку", navStory = "Читать историю дома",
        buildForms = { "работа", "работы", "работ" },
    },
}

local terms = {
    Inn = "Комната в таверне", Apartment = "Квартира", Small = "Малый", Medium = "Средний",
    Large = "Большой", Notable = "Особняк", Manor = "Поместье", Classic = "Классический",
    Alinor = "Алинорский", Altmer = "Альтмерский", Argonian = "Аргонианский", Ayleid = "Айлейдский",
    Barbaric = "Варварский", Bosmer = "Босмерский", Breton = "Бретонский", Daedric = "Даэдрический",
    Dwemer = "Двемерский", Dunmer = "Данмерский", Elsweyr = "Эльсвейрский", Haunted = "С привидениями",
    Imperial = "Имперский", Khajiit = "Каджитский", Murkmire = "Мрачные Трясины",
    Nord = "Нордский", Orc = "Орочий", Redguard = "Редгардский", ["Dark Brotherhood"] = "Тёмное Братство",
}
Locale.language = GetCVar("language.2") == "ru" and "ru" or "en"

local galleryAliases = {
    featuredHeading = "featuredThisWeek",
    openBuild = "viewBuild",
    trending = "trendingBuilds",
    mostLiked = "sortMostLiked",
}

function Locale:Get(key)
    return text[self.language][galleryAliases[key] or key]
end

function Locale:Term(value, language)
    return (language or self.language) == "ru" and (terms[value] or value) or value
end

local entities = { amp = "&", lt = "<", gt = ">", quot = '"', apos = "'", nbsp = " ",
    ndash = "–", mdash = "—", hellip = "…", laquo = "«", raquo = "»" }
local function Codepoint(number)
    if not number or number < 0 or number > 0x10ffff or (number >= 0xd800 and number <= 0xdfff) then return "" end
    if number < 0x80 then return string.char(number) end
    if number < 0x800 then return string.char(0xc0 + math.floor(number / 64), 0x80 + number % 64) end
    if number < 0x10000 then
        return string.char(0xe0 + math.floor(number / 4096), 0x80 + math.floor(number / 64) % 64, 0x80 + number % 64)
    end
    return string.char(0xf0 + math.floor(number / 262144), 0x80 + math.floor(number / 4096) % 64,
        0x80 + math.floor(number / 64) % 64, 0x80 + number % 64)
end

-- Website formatting becomes plain native text; paragraph boundaries survive.
function Locale:Content(value)
    if type(value) ~= "string" then return "" end
    return (value:gsub("<[bB][rR]%s*/?>", "\n"):gsub("</[pP]%s*>", "\n\n")
        :gsub("</[dD][iI][vV]%s*>", "\n\n"):gsub("<[^>]+>", "")
        :gsub("&(%a+);", entities)
        :gsub("&#(%d+);", function(code) return Codepoint(tonumber(code)) end)
        :gsub("&#[xX]([%da-fA-F]+);", function(code) return Codepoint(tonumber(code, 16)) end))
end

function Locale:BuildCount(count)
    local form = count == 1 and 1 or 3
    if self.language == "ru" then
        local last, lastTwo = count % 10, count % 100
        form = 3
        if lastTwo < 11 or lastTwo > 14 then
            if last == 1 then
                form = 1
            elseif last >= 2 and last <= 4 then
                form = 2
            end
        end
    end
    return string.format("%d %s", count, self:Get("buildForms")[form])
end

function Locale:GalleryCount(count)
    local message = self:Get("results")
    if self.language == "ru" and count % 10 == 1 and count % 100 ~= 11 then
        message = "Найдена %s"
    end
    return string.format(message, self:BuildCount(count))
end

function Locale:Switch()
    self.language = self.language == "en" and "ru" or "en"
    self.settings.language = self.language
end

function Locale:Restore(settings)
    self.settings = settings
    if settings.language == "en" or settings.language == "ru" then
        self.language = settings.language
    end
end

ZO_CreateStringId("SI_BINDING_NAME_ESOHOUSING_TOGGLE_BROWSER", Locale:Get("binding"))
for name, key in pairs({
    LEFT = "navLeft", RIGHT = "navRight", UP = "navUp", DOWN = "navDown",
    PREV = "navPrev", NEXT = "navNext", SELECT = "navSelect", BACK = "navBack", SEARCH = "navSearch",
    TAB = "navTab", FAVORITE = "navFavorite", STORY = "navStory",
}) do
    ZO_CreateStringId("SI_BINDING_NAME_ESOHOUSING_NAV_" .. name, Locale:Get(key))
end
