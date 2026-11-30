local moduleStrings = { BANKING = "Banco", BANKING_TOOLTIP = "Activa transferencias automáticas de moneda al abrir tu banco personal.", BANKING_PANEL = "Universal Assistant Banco" }
local strings = {
    CURRENCIES = "Monedas", CURRENCY_GOLD = "Oro", CURRENCY_ALLIANCE_POINTS = "Puntos de alianza", CURRENCY_TEL_VAR_STONES = "Piedras de Tel Var", CURRENCY_WRIT_VOUCHERS = "Vales de encargo",
    CRAFTING_ITEMS = "OBJETOS DE ARTESANÍA", ENABLE_CRAFTING_ITEMS = "Permitir banca automática para objetos de artesanía", ALL_CRAFTING_ITEMS_MODE = "Todos los objetos de artesanía", BLACKSMITHING = "Herrería", CLOTHING_CRAFT = "Sastrería", WOODWORKING = "Carpintería", JEWELRY_CRAFTING = "Joyería", ALCHEMY = "Alquimia", ENCHANTING = "Encantamiento", PROVISIONING = "Cocina", SCRIBING_MATERIALS = "Materiales de escribanía", LUMINOUS_INK = "Tinta luminosa", STYLE_MATERIALS = "Materiales de estilo", TRAIT_ITEMS = "Materiales de rasgo", FURNISHINGS = "Mobiliario", RAW_MATERIAL = "Material en bruto", MATERIAL = "Material", TEMPER = "Temple", PLATING = "Revestimiento", REAGENT = "Reactivo", POISON_BASE = "Disolvente de veneno", POTION_BASE = "Disolvente de poción", ASPECT_RUNE = "Runa de aspecto", ESSENCE_RUNE = "Runa de esencia", POTENCY_RUNE = "Runa de potencia", INGREDIENT = "Ingrediente", LURE = "Cebo de pesca", STYLE_MATERIAL = "Material de estilo", FURNISHING_MATERIAL = "Material de mobiliario",
    SPECIAL_ITEMS = "OBJETOS ESPECIALES", ENABLE_SPECIAL_ITEMS = "Permitir banca automática para objetos especiales", MOTIFS = "Motivos", RECIPES_FURNISHING_PLAN = "Recetas / Planos de mobiliario", STYLE_PAGE = "Página de estilo", POTIONS = "Pociones", FOODS_DRINKS = "Comidas y bebidas", MASTER_WRITS = "Encargos maestros", UNIDENTIFIED_SURVEYS = "Informes de prospección sin identificar", KNOWN_ITEM = "%s conocidos", UNKNOWN_ITEM = "%s desconocidos", MOTIF = "motivos", RECIPE = "recetas", FURNISHING_PLAN = "planos de mobiliario", STYLE_PAGE_ITEM = "páginas de estilo",
    WEAPON = "Armas", CLOTHING = "Armadura", JEWELRY = "Joyería", MODE_NONE = "No hacer nada", MODE_DEPOSIT = "Depositar en el banco", MODE_WITHDRAW = "Retirar al inventario",
    PVP = "PvP", ENABLE_PVP = "Permitir banca automática para objetos PvP", PVP_SUPPORT = "Consumibles", PVP_SIEGE_WEAPONS = "Armas de asedio", OTHER = "Otro", SOUL_GEMS = "Gemas de alma llenas",
    STACK_PLACEMENT_RULES = "Reglas de colocación de pilas", STACK_PLACEMENT_NONE = "No hacer nada", STACK_PLACEMENT_BANK = "Número de pilas en el banco", STACK_PLACEMENT_GUILD = "Guardar en el banco de gremio", STACK_PLACEMENT_HOUSE = "Guardar en el cofre", BANK_FULL_STACK_COUNT = "Pilas completas que guardar en el banco", TARGET_GUILD_BANK = "Banco de gremio", SELECT_GUILD_BANK = "Seleccionar un banco de gremio", TARGET_HOUSE_STORAGE = "Cofre de almacenamiento", SELECT_HOUSE_STORAGE = "Seleccionar un cofre", HOUSE_STORAGE_NUMBER = "Cofre de almacenamiento %d",
    STACK_BANK_ON_OPEN = "Apilar contenido del banco al abrir", STACK_BACKPACK_ON_OPEN = "Apilar contenido del inventario al abrir", CHAT_REPORT = "Informe de UABanking", REPORT_MODE_NONE = "No mostrar", REPORT_MODE_ITEMS = "Mostrar cada objeto movido", REPORT_MODE_SUMMARY = "Mostrar solo el total", REPORT_DEPOSITED = "Depositado en el banco: %s x%d.", REPORT_DEPOSITED_GUILD = "Depositado en el banco de gremio « %s »: %s x%d.", REPORT_DEPOSITED_HOUSE = "Depositado en el cofre « %s »: %s x%d.", REPORT_WITHDRAWN = "Retirado al inventario: %s x%d.", REPORT_SUMMARY = "Objetos movidos: %d.",
    ENABLE_TRANSFER = "Depositar / retirar", MINIMUM_TO_KEEP = "Mínimo para mantener en el personaje", MAXIMUM_TO_KEEP = "Máximo para mantener en el personaje",
}
UAssistant.AddLanguageStrings("es", moduleStrings)
UAssistant.AddLanguageStrings("es", strings, "BANKING")

local extraStrings = {
    ARMOR_TRAIT = "Material de rasgo de armadura",
    WEAPON_TRAIT = "Material de rasgo de arma",
    JEWELRY_RAW_TRAIT = "Material de rasgo de joyería sin refinar",
    JEWELRY_TRAIT = "Material de rasgo de joyería",
    SELECT_POTION = "Poción",
    NO_POTIONS_FOUND = "No se encontraron pociones",
    SELECT_FOOD_DRINK = "Comida o bebida",
    NO_FOOD_DRINK_FOUND = "No se encontraron comidas ni bebidas",
    EQUIPMENT_INTRICATE = "Equipo - %s",
    INTRICATE = "Complejo",
    CRAFTING_CATEGORY_TOOLTIP = "Reglas automáticas de banco personal para materiales de %s.",
    CRAFTING_ITEM_MODE_TOOLTIP = "Define qué hace el add-on con cada pila de %s al abrir el banco personal.",
    SPECIAL_ITEM_MODE_TOOLTIP = "Define qué hace el add-on con %s al abrir el banco personal.",
    MASTER_WRIT_MODE_TOOLTIP = "Define qué hace el add-on con %s al abrir el banco personal.",
    UNIDENTIFIED_SURVEY_MODE_TOOLTIP = "Define qué hace el add-on con %s al abrir el banco personal.",
    EQUIPMENT_INTRICATE_TOOLTIP = "Reglas automáticas de banco personal para equipo con el rasgo %s.",
    INTRICATE_MODE_TOOLTIP = "Define qué hace el add-on con %s con el rasgo %s al abrir el banco personal.",
    PVP_CATEGORY_TOOLTIP = "Límites automáticos de banco personal para la categoría %s.",
    CURRENCY_TOOLTIP = "Reglas automáticas de banco personal para %s.",
    ENABLE_TRANSFER_TOOLTIP = "Mantiene %s entre el mínimo y máximo configurados depositando o retirando automáticamente.",
    MINIMUM_TO_KEEP_TOOLTIP = "Si el personaje tiene menos, se retira suficiente %s del banco.",
    MAXIMUM_TO_KEEP_TOOLTIP = "Si el personaje tiene más, el exceso de %s se deposita en el banco.",
}
local tooltipKeys = {
    "ENABLE_CRAFTING_ITEMS_TOOLTIP", "ALL_CRAFTING_ITEMS_MODE_TOOLTIP", "ENABLE_SPECIAL_ITEMS_TOOLTIP", "SELECT_POTION_TOOLTIP", "NO_POTIONS_FOUND_TOOLTIP", "POTION_MINIMUM_TOOLTIP", "POTION_MAXIMUM_TOOLTIP", "SELECT_FOOD_DRINK_TOOLTIP", "NO_FOOD_DRINK_FOUND_TOOLTIP", "FOOD_DRINK_MINIMUM_TOOLTIP", "FOOD_DRINK_MAXIMUM_TOOLTIP", "ENABLE_PVP_TOOLTIP", "STACK_PLACEMENT_RULES_TOOLTIP", "BANK_FULL_STACK_COUNT_TOOLTIP", "TARGET_GUILD_BANK_TOOLTIP", "TARGET_HOUSE_STORAGE_TOOLTIP", "STACK_BANK_ON_OPEN_TOOLTIP", "STACK_BACKPACK_ON_OPEN_TOOLTIP", "CHAT_REPORT_TOOLTIP",
}
for _, key in ipairs(tooltipKeys) do
    extraStrings[key] = "Describe cómo funciona esta opción."
end
UAssistant.AddLanguageStrings("es", extraStrings, "BANKING")
