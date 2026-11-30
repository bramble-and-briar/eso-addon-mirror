local A = AddOnAddOff
A.Lines = {
    any = {
        "Putting your crafting add-ons to sleep.",
        "Benching the add-ons that sit this one out.",
        "Telling your other add-ons to take five.",
        "Sending idle add-ons on a long vacation.",
        "Firing the add-ons with nothing to do.",
        "Waking up the add-ons you actually need.",
        "Tucking in the add-ons you won't need.",
        "Rotating the add-on roster.",
        "Handing out new add-on assignments.",
        "Some add-ons get a day off. Lucky them.",
        "Swapping add-ons. No mudcrabs were harmed.",
        "Unloading the dead weight.",
        "Your add-ons are changing shifts.",
    },
    PvE = {
        "Your crafting add-ons can sit this one out.",
        "Waking up the raid crew. Crafters, back to bed.",
        "Bringing the boss timers, leaving the shopping list.",
        "Leaving the guild traders at the door.",
        "No time for writs in here.",
        "Packing combat tools. The hat collection stays home.",
        "The Infinite Archive does not care about your inventory.",
        "Trial gear on, fishing rod away.",
    },
    World = {
        "Trial add-ons, off you go. Crafters, back to work.",
        "Welcome back. The writ helpers missed you.",
        "Off the clock. The raid tools can rest now.",
        "Your merchants and maps are waking up.",
        "Combat timers can take a breather.",
        "Home sweet home. Unpacking the comfy add-ons.",
    },
    PvP = {
        "Leaving the crafters at home. Cyrodiil is no place for them.",
        "War mode on. Hobbies off.",
        "Only the fighters come along.",
        "Packing light for the front lines.",
        "The writ helpers refused to enlist.",
    },
}
function A.PickLine(profileName)
    local any, here = A.Lines.any, A.Lines[profileName] or {}
    local pick = math.random(#any + #here)
    return pick <= #any and any[pick] or here[pick - #any]
end
