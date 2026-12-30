-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0002-modelo-de-dominio-captura-y-codec-de-comparticion.md
-- Ref: docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
-- Ref: docs/adr/0013-protocolo-versionado-de-esquema-y-migraciones-de-misiones.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
-- Ref: docs/adr/0018-ejes-de-victoria-modo-freeform-y-objetivos-requeridos.md
-- Ref: docs/adr/0019-protocolo-world-profile-rpqw1-y-sincronizacion-correo.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
-- Ref: docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
-- Ref: docs/adr/0024-pergaminos-desbloqueables-en-puntos-de-descubrimiento.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.Constants = {
    METADATA = {
        NAME = "RPQuest",
        TITLE = "RPQuest",
        VERSION = "2.5.0",
        AUTHOR = "JerbilX",
    },
    QUEST_SCHEMA = {
        CURRENT_VERSION = 12,
    },
    COOP = {
        MAX_GROUP_SIZE = 4,
        MAX_PARTNERS = 3,
        MAX_DISTANCE_UNITS = 6000,
        GRACE_SECONDS = 15,
        POLL_INTERVAL_MS = 1000,
    },
    STEALTH_MODE = {
        DISABLED = "disabled",
        OPTIONAL = "optional",
        REQUIRED = "required",
    },
    QUEST_ICONS = {
        {
            id = "black_hand",
            localeKey = "QUEST_ICON_BLACK_HAND",
            texture = "/esoui/art/floatingmarkers/darkbrotherhood_target.dds",
        },
        {
            id = "search",
            localeKey = "QUEST_ICON_SEARCH",
            texture = "/esoui/art/miscellaneous/gamepad/gp_icon_search_64.dds",
        },
        {
            id = "steal",
            localeKey = "QUEST_ICON_STEAL",
            texture = "/esoui/art/inventory/inventory_stolenitem_icon.dds",
        },
    },
    PARCHMENT_MEDIUMS = {
        { id = "scroll", wireId = 1, localeKey = "PARCHMENT_MEDIUM_SCROLL", medium = BOOK_MEDIUM_SCROLL },
        { id = "letter", wireId = 2, localeKey = "PARCHMENT_MEDIUM_LETTER", medium = BOOK_MEDIUM_LETTER },
        { id = "note", wireId = 3, localeKey = "PARCHMENT_MEDIUM_NOTE", medium = BOOK_MEDIUM_NOTE },
        { id = "yellowed_paper", wireId = 4, localeKey = "PARCHMENT_MEDIUM_YELLOWED_PAPER", medium = BOOK_MEDIUM_YELLOWED_PAPER },
        { id = "bloody_yellowed_paper", wireId = 5, localeKey = "PARCHMENT_MEDIUM_BLOODY_YELLOWED_PAPER", medium = BOOK_MEDIUM_BLOODY_YELLOWED_PAPER },
        { id = "stone_tablet", wireId = 6, localeKey = "PARCHMENT_MEDIUM_STONE_TABLET", medium = BOOK_MEDIUM_STONE_TABLET },
        { id = "elven_scroll", wireId = 7, localeKey = "PARCHMENT_MEDIUM_ELVEN_SCROLL", medium = BOOK_MEDIUM_ELVEN_SCROLL },
        { id = "animal_skin", wireId = 8, localeKey = "PARCHMENT_MEDIUM_ANIMAL_SKIN", medium = BOOK_MEDIUM_ANIMAL_SKIN },
        { id = "metal_tablet", wireId = 9, localeKey = "PARCHMENT_MEDIUM_METAL_TABLET", medium = BOOK_MEDIUM_METAL_TABLET },
        { id = "rubbing_paper", wireId = 10, localeKey = "PARCHMENT_MEDIUM_RUBBING_PAPER", medium = BOOK_MEDIUM_RUBBING_PAPER },
        { id = "metal", wireId = 11, localeKey = "PARCHMENT_MEDIUM_METAL", medium = BOOK_MEDIUM_METAL },
    },
    SAVED_VARS = {
        NAME = "RPQuest_SavedVariables",
        VERSION = 1,
    },
    SHARE_CODEC = {
        PREFIX = "RPQ3",
        COMPLETION_PREFIX = "RPQC1",
        WORLD_PROFILE_PREFIX = "RPQW1",
        WORLD_PROFILE_VERSION = 1,
        VERSION = 3,
    },
    TARGET = {
        MAX_TARGETS = 4,
    },
    DISCOVERY = {
        MAX_POINTS = 10,
    },
    DIALOGUE = {
        MAX_NPCS = 4,
        SOURCE_LOCALE_KEYS = {
            dialogue = "LABEL_DIALOGUE_SOURCE_DIALOGUE",
            feed = "LABEL_DIALOGUE_SOURCE_FEED",
            mesmerize = "LABEL_DIALOGUE_SOURCE_MESMERIZE",
        },
    },
    TEXT_LIMITS = {
        TITLE = 80,
        DESCRIPTION = 1000,
        ACCOUNT_NAME = 64,
        CHARACTER_NAME = 64,
        SHORT_MESSAGE = 100,
        DIALOGUE_OPTION = 60,
        DIALOGUE_RESPONSE = 600,
        DIALOGUE_PARCHMENT_TITLE = 60,
        DIALOGUE_PARCHMENT_BODY = 3000,
        DIALOGUE_VAMPIRE_ALT_TEXT = 600,
        MAIL_ROLE_MESSAGE = 1000,
    },
    QUEST_ROLE = {
        PREPARED = "prepared",
        RECEIVED = "received",
    },
    QUEST_STATUS = {
        OFFERED = "offered",
        ACTIVE = "active",
    },
    QUEST_LIFECYCLE = {
        DRAFT = "draft",
        SENT = "sent",
        RECEIVED = "received",
    },
    QUEST_RESOLUTION = {
        ACCEPTED = "accepted",
        REJECTED = "rejected",
        COMPLETED = "completed",
        FAILED = "failed",
    },
    AREA_RADIUS = {
        TINY = 0.008,
        SMALL = 0.0235,
        MEDIUM = 0.039,
        LARGE = 0.0545,
        HUGE = 0.070,
    },
    AREA_SUBZONE_MULTIPLIER = 1.6,
    AREA_OFFSET = {
        MIN_RATIO = 0.25,
        MAX_RATIO = 0.65,
    },
    DISCOVERY_RADIUS = {
        TINY = 800,
        SMALL = 2350,
        MEDIUM = 3900,
        LARGE = 5450,
        HUGE = 7000,
    },
    DISCOVERY_POLL_INTERVAL_MS = 750,
    COMPASS_AREA_GLOW_POLL_INTERVAL_MS = 500,
    UI = {
        CHAT_PREFIX = "|cE8D5A0[RPQuest]|r ",
        TAB_DESCRIPTOR = "rpquest_custom_quests",
        COMPASS_AREA_GLOW_COLOR = { r = 1.0, g = 0.78, b = 0.22, a = 1.0 },
        PIN_TYPE_STRING = "RPQUEST_SEARCH_AREA_PIN",
        SEARCH_AREA_COLOR = { r = 0.16, g = 0.78, b = 0.48, a = 0.65 },
        LOCATION_PIN_TYPE_STRING = "RPQUEST_TARGET_LOCATION_PIN",
        LOCATION_AREA_COLOR = { r = 1.0, g = 0.58, b = 0.18, a = 0.65 },
        DISCOVERY_PIN_TYPE_STRING = "RPQUEST_DISCOVERY_AREA_PIN",
        DISCOVERY_AREA_COLOR = { r = 0.68, g = 0.35, b = 0.95, a = 0.65 },
        ZOOM_OUT_PIN_TYPE_STRING = "RPQUEST_ZOOM_OUT_PIN",
        TARGET_PING_PIN_TYPE_STRING = "RPQUEST_TARGET_PING_PIN",
        TARGET_PING_TEXTURE = "EsoUI/Art/MapPins/QuestPing.dds",
        TARGET_PING_DURATION_MS = 4500,
        ICON_TAB_UP = "EsoUI/Art/Journal/journal_tabIcon_loreLibrary_up.dds",
        ICON_TAB_DOWN = "EsoUI/Art/Journal/journal_tabIcon_loreLibrary_down.dds",
        ICON_TAB_OVER = "EsoUI/Art/Journal/journal_tabIcon_loreLibrary_over.dds",
        ICON_TAB_DISABLED = "EsoUI/Art/Journal/journal_quests_tabIcon_disabled.dds",
        ICON_QUEST = "EsoUI/Art/Compass/quest_icon_assisted.dds",
        DIVIDER_TEXTURE = "EsoUI/Art/Quest/questJournal_divider.dds",
        EDITOR_TABS = {
            {
                key = "general",
                localeKey = "LABEL_EDITOR_TAB_GENERAL",
                normal = "/esoui/art/journal/journal_tabicon_quest_up.dds",
                pressed = "/esoui/art/journal/journal_tabicon_quest_down.dds",
                over = "/esoui/art/journal/journal_tabicon_quest_over.dds",
            },
            {
                key = "target",
                localeKey = "LABEL_EDITOR_TAB_TARGETS",
                normal = "/esoui/art/worldmap/map_indexicon_locations_up.dds",
                pressed = "/esoui/art/worldmap/map_indexicon_locations_down.dds",
                over = "/esoui/art/worldmap/map_indexicon_locations_over.dds",
            },
            {
                key = "discovery",
                localeKey = "LABEL_EDITOR_TAB_DISCOVERIES",
                normal = "/esoui/art/journal/journal_tabicon_antiquities_up.dds",
                pressed = "/esoui/art/journal/journal_tabicon_antiquities_down.dds",
                over = "/esoui/art/journal/journal_tabicon_antiquities_over.dds",
            },
            {
                key = "dialogue",
                localeKey = "LABEL_EDITOR_TAB_DIALOGUES",
                normal = "/esoui/art/chatwindow/chat_cs_up.dds",
                pressed = "/esoui/art/chatwindow/chat_cs_down.dds",
                over = "/esoui/art/chatwindow/chat_cs_over.dds",
            },
            {
                key = "flow",
                localeKey = "LABEL_EDITOR_TAB_FLOW",
                normal = "/esoui/art/worldmap/map_indexicon_quests_up.dds",
                pressed = "/esoui/art/worldmap/map_indexicon_quests_down.dds",
                over = "/esoui/art/worldmap/map_indexicon_quests_over.dds",
            },
            {
                key = "rules",
                localeKey = "LABEL_EDITOR_TAB_RULES",
                normal = "/esoui/art/skillsadvisor/advisor_tabicon_settings_up.dds",
                pressed = "/esoui/art/skillsadvisor/advisor_tabicon_settings_down.dds",
                over = "/esoui/art/skillsadvisor/advisor_tabicon_settings_over.dds",
            },
            {
                key = "presentation",
                localeKey = "LABEL_EDITOR_TAB_PRESENTATION",
                normal = "/esoui/art/journal/journal_tabicon_lorelibrary_up.dds",
                pressed = "/esoui/art/journal/journal_tabicon_lorelibrary_down.dds",
                over = "/esoui/art/journal/journal_tabicon_lorelibrary_over.dds",
            },
        },
    },
}
