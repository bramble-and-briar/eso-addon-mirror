-- Loaded first: creates the addon table and points the shared core at it.
RidingTrainer = {
    name = "RidingTrainer",
    title = "Riding Trainer",
    shortTitle = "Riding Trainer",
    slash = "/ridetrain",
    savedVariables = "RidingTrainer_SV",
}

-- A text of Localization/ with its values filled in.
function RidingTrainer.Say(key, ...) return zo_strformat(RidingTrainer.Text[key], ...) end

TrainerCore_Target = RidingTrainer
