-- Loaded first: creates the addon table and points the shared core at it.
AlchemyTrainer = {
    name = "AlchemyTrainer",
    title = "Alchemy Trainer",
    shortTitle = "AlchemyTrainer",
    slash = "/alchtrain",
    slashWords = { "alch", "alchemy" }, -- "/train alch plan"
    stationName = "alchemy",
    craftingType = CRAFTING_TYPE_ALCHEMY,
    craftFunctionName = "CraftAlchemyItem",
    stationScene = "alchemy",
    savedVariables = "AlchemyTrainer_SV",
}
TrainerCore_Target = AlchemyTrainer
