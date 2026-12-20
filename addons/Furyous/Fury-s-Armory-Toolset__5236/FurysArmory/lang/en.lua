-- Fury's Armory Toolset: every text players see, in English.
-- Translations go in lang/<language>.lua (de, fr, ...) as
--   SafeAddString(ID, "translated text", 1)
-- The manifest loads this file first, then lang/$(language).lua.

-- Key name in Controls
ZO_CreateStringId("SI_BINDING_NAME_FURYSARMORY_WINDOW", "Open/close Fury's Armory Toolset") -- Controls > key name | ~40 chars | open the addon window

ZO_CreateStringId("FURYSARMORY_BASES", "Bases") -- copy window title and first part in a spreadsheet export | short | bases (curse plus mundus)
ZO_CreateStringId("FURYSARMORY_THE_BASES_YOUR_VARIATIONS_NEED_WHERE", "The bases your variations need, where each one is, and the champion stars still to buy. Press Select all, then Ctrl+C. Each line is part and value with a tab between them, so it pastes into two spreadsheet columns.") -- copy window help text | wraps, no limit | bases, spreadsheet export
ZO_CreateStringId("FURYSARMORY_SAVED_EVERY_PASSIVE_OF_FROM_THE", "Saved every passive of <<1>> (from the armory build you just loaded).") -- chat line | no limit | skills, armory builds
ZO_CreateStringId("FURYSARMORY_FRONT_BAR", "Front bar") -- skill bar name in build details | short, ~15 chars | skill bars
ZO_CreateStringId("FURYSARMORY_BACK_BAR", "Back bar") -- skill bar name in build details | short, ~15 chars | skill bars
ZO_CreateStringId("FURYSARMORY_WEREWOLF_BAR", "Werewolf bar") -- skill bar name in build details | short, ~15 chars | skill bars
ZO_CreateStringId("FURYSARMORY_THE_SAVED_DATA_OF", "The saved data of ") -- fragment: X .. character name or this character .. Y, chat line | no limit | saved data error
ZO_CreateStringId("FURYSARMORY_THIS_CHARACTER", "this character") -- stand-in for a character name inside <<2>> (of X s sets) | short | gear sets
ZO_CreateStringId("FURYSARMORY_COULD_NOT_BE_READ_IT_IS", " could not be read. It is kept as it is; nothing was thrown away.") -- fragment: X .. character name .. Y, chat line | no limit | saved data error
ZO_CreateStringId("FURYSARMORY_SCRIBED_WITH_OTHER_SCRIPTS_THAN_SAVED", "Scribed with other scripts than saved: ") -- fragment: X .. skill list .. period, notice text | no limit | scribing
ZO_CreateStringId("FURYSARMORY_CHANGE_THEM_AT_A_SCRIBING_ALTAR", ". Change them at a scribing altar.") -- fragment: appended after a list of scribed skill names, chat line | no limit | scribing, armory setup
ZO_CreateStringId("FURYSARMORY_NOT_BOUGHT", "not bought") -- short reason after a skill name | short | skills
ZO_CreateStringId("FURYSARMORY_RANK", "rank ") -- fragment: X .. rank number, reason after a skill name | short | skills
ZO_CreateStringId("FURYSARMORY_OF", " of ") -- fragment: number X number, progress 3 of 12 and rank 2 of 4 | -- | load progress, skill ranks
ZO_CreateStringId("FURYSARMORY_OTHER_MORPH", "other morph") -- short reason after a skill name | short | skill morphs
ZO_CreateStringId("FURYSARMORY_NONE_SAVED", "none saved") -- role value when no group role is saved | short | group role
ZO_CreateStringId("FURYSARMORY_BASE", "Base: ") -- fragment: X .. base text (checklist header and change line) | ~60 chars line | armory bases
ZO_CreateStringId("FURYSARMORY_QUICKSLOTS_CHANGED", "Quickslots changed") -- change list line after Update | no limit | armory build changes (guess)
ZO_CreateStringId("FURYSARMORY_QUICKSLOTS_SAVED_NEW", "Quickslots saved (new)") -- change list line after Update | no limit | armory build changes (guess)
ZO_CreateStringId("FURYSARMORY_LOOK_CHANGED", "Look changed") -- change list line after Update | no limit | armory build changes (guess) (appearance)
ZO_CreateStringId("FURYSARMORY_LOOK_SAVED_NEW", "Look saved (new)") -- change list line after Update | no limit | armory build changes (guess) (appearance)
ZO_CreateStringId("FURYSARMORY_ROLE", "Role: ") -- fragment: X .. role name (change line and build details) | no limit | group role
ZO_CreateStringId("FURYSARMORY_SCRIBING_SCRIPTS_CHANGED", "Scribing scripts changed") -- change list line after Update | no limit | armory build changes (guess)
ZO_CreateStringId("FURYSARMORY_SCRIBING_SCRIPTS_SAVED_NEW", "Scribing scripts saved (new)") -- change list line after Update | no limit | armory build changes (guess)
ZO_CreateStringId("FURYSARMORY_NEW_SKILLS", "New skills: ") -- fragment: X .. skill list, change line | no limit | skills
ZO_CreateStringId("FURYSARMORY_RANK_OR_MORPH", "Rank or morph: ") -- fragment: X .. skill list, change line | no limit | skill ranks and morphs
ZO_CreateStringId("FURYSARMORY_SKILLS_NO_LONGER_BOUGHT", "Skills no longer bought: ") -- fragment: X .. skill list, change line | no limit | skills
ZO_CreateStringId("FURYSARMORY_MADE_FROM_AN_ARMORY_BUILD_IT", "Made from an armory build: it now keeps all your skills and passives too.") -- change list line after Update | no limit | armory build changes (guess) (it = the variation)
ZO_CreateStringId("FURYSARMORY_WEREWOLF_BAR_ADDED", "Werewolf bar added") -- change list line after Update | no limit | armory build changes (guess)
ZO_CreateStringId("FURYSARMORY_BARS_CHANGED", "Bars changed") -- change list line after Update | no limit | armory build changes (guess)
ZO_CreateStringId("FURYSARMORY_HEALTH", "Health") -- attribute name (export and change lines) | short | attributes
ZO_CreateStringId("FURYSARMORY_MAGICKA", "Magicka") -- attribute name (export and change lines) | short | attributes
ZO_CreateStringId("FURYSARMORY_STAMINA", "Stamina") -- attribute name (export and change lines) | short | attributes
ZO_CreateStringId("FURYSARMORY_ATTRIBUTES", "Attributes: ") -- fragment: X .. attribute list (change line and build details) | no limit | attributes
ZO_CreateStringId("FURYSARMORY_CHAMPION_BAR_CHANGED", "Champion bar changed") -- change list line after Update | no limit | armory build changes (guess)
ZO_CreateStringId("FURYSARMORY_CHAMPION_POINTS_SAVED_STAR_BY_STAR", "Champion points saved star by star (new)") -- change list line after Update | no limit | armory build changes (guess)
ZO_CreateStringId("FURYSARMORY_CHAMPION_POINTS_CHANGED", "Champion points changed") -- change list line after Update | no limit | armory build changes (guess)
ZO_CreateStringId("FURYSARMORY_GEAR", "Gear: ") -- fragment: X .. gear slot list, change line | no limit | gear
ZO_CreateStringId("FURYSARMORY_A_SLOT_IS_EMPTY_NOW", "a slot is empty now") -- value after Gear:, change line (gear slot) | no limit | gear
ZO_CreateStringId("FURYSARMORY_VAMPIRE", "Vampire") -- curse name, used alone and inside sentences | short | vampire curse
ZO_CreateStringId("FURYSARMORY_WEREWOLF", "Werewolf") -- curse name, used alone and inside sentences | short | werewolf curse
ZO_CreateStringId("FURYSARMORY_CLEAN", "Clean") -- word for no curse (not vampire/werewolf), also part of a suggested build name (20 char limit) | short | curse
ZO_CreateStringId("FURYSARMORY_NO_MUNDUS", "no mundus") -- mundus value when none | short | mundus stone
ZO_CreateStringId("FURYSARMORY_EMPTY", "(empty)") -- label under an empty slot icon (champion, gear, skill) | tight, ~8 chars | icons view
ZO_CreateStringId("FURYSARMORY_NOT_SAVED_YOURS_STAY_AS_THEY", "not saved (yours stay as they are)") -- value after Attributes:, build details | no limit | attributes
ZO_CreateStringId("FURYSARMORY_CHAMPION_BAR", "Champion bar:") -- section heading in build details | no limit | champion bar
ZO_CreateStringId("FURYSARMORY_PASSIVE_CHAMPION_STARS", "Passive champion stars:") -- section heading in build details | no limit | champion points
ZO_CreateStringId("FURYSARMORY_GEAR_2", "Gear:") -- section heading in build details | no limit | gear
ZO_CreateStringId("FURYSARMORY_NO_PIECE_FOUND", "      |cFF6B86No piece found|r") -- indented line under a gear slot, build details | no limit | ESO-Hub gear
ZO_CreateStringId("FURYSARMORY_ESO_HUB_S_MUNDUS", "ESO-Hub's mundus: ") -- fragment: X .. mundus names, build details | no limit | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_SKILLS_BOUGHT", "Skills bought: <<1>>") -- heading line in build details, <<1>> = count | no limit | skills
ZO_CreateStringId("FURYSARMORY_NOT_FOUND_NO_COPY_IS_ON", "|c8A86B0Not found: no copy is on this character, in your bank or in a storage chest you opened since you logged in. Another character may have it.|r") -- grey note line in build details | no limit | gear storage
ZO_CreateStringId("FURYSARMORY_SCRIBED_SKILLS", "Scribed skills:") -- section heading in build details | no limit | scribing
ZO_CreateStringId("FURYSARMORY_A_STORAGE_CHEST", "a storage chest") -- fallback name for a house storage chest in lists | ~20 chars | bank and storage chests
ZO_CreateStringId("FURYSARMORY_WORN", "|c5EE6A0Worn|r") -- status text of a gear piece in a list (colored) | tight, ~15 chars | gear storage
ZO_CreateStringId("FURYSARMORY_WORN_OTHER_SLOT", "|c5EE6A0Worn, other slot|r") -- status text of a gear piece in a list (colored) | tight, ~25 chars | gear storage
ZO_CreateStringId("FURYSARMORY_BAG", "|c5CC2FFBag|r") -- status text of a gear piece in a list (colored) | tight, ~10 chars | gear storage
ZO_CreateStringId("FURYSARMORY_NOT_FOUND", "|cFF6B86Not found|r") -- status text of a gear piece in a list (colored) | tight, ~15 chars | gear storage
ZO_CreateStringId("FURYSARMORY_COPIES", " copies") -- fragment: joined as where, N .. X in a gear piece status | -- | gear storage
ZO_CreateStringId("FURYSARMORY_NEAR_MATCH", " |cFFC857(near match)|r") -- fragment: added after a gear piece status (colored) | tight, ~15 chars | gear storage
ZO_CreateStringId("FURYSARMORY_STILL_STORING_TRY_AGAIN_IN_A", "Still storing. Try again in a moment.") -- chat line | no limit | gear storage in the bank
ZO_CreateStringId("FURYSARMORY_STILL_LOADING_TRY_AGAIN_IN_A", "Still loading. Try again in a moment.") -- chat line | no limit | loading a variation
ZO_CreateStringId("FURYSARMORY_THE_BANK_IS_CLOSED_SO_NOTHING", "The bank is closed, so nothing was stored. Open it and press Store again.") -- chat line | no limit | gear storage in the bank
ZO_CreateStringId("FURYSARMORY_N1_PIECE", "1 piece") -- fragment: <<1>> of gear templates, with goes / it goes / itself | no limit | gear to bank
ZO_CreateStringId("FURYSARMORY_PIECES", " pieces") -- fragment: number .. X, <<1>> of gear templates | no limit | gear pieces
ZO_CreateStringId("FURYSARMORY_OUT_OF_THE_BANK_AND_ON", " out of the bank and on") -- fragment: joined as N pieces .. X, listed in the Finish pop-up | -- | gear waiting in the bank
ZO_CreateStringId("FURYSARMORY_YOU_TOOK_OFF_BACK_IN", " you took off back in") -- fragment: joined as N pieces .. X, listed in the Finish pop-up | -- | gear waiting in the bank
ZO_CreateStringId("FURYSARMORY_FINISH", "Finish ") -- fragment: pop-up title, joined as X .. variation name | -- | gear waiting in the bank
ZO_CreateStringId("FURYSARMORY_STILL_HAS_GEAR_WAITING_DO_IT", "<<1>> still has gear waiting: <<2>>.\n\nDo it now? Cancel forgets it and leaves everything where it is.") -- pop-up text, <<1>> variation name, <<2>> list of moves | long, wraps | gear waiting in the bank
ZO_CreateStringId("FURYSARMORY_DO_IT", "Do it") -- pop-up confirm button | Fury button, ~12 chars | gear waiting in the bank
ZO_CreateStringId("FURYSARMORY_LAST_RESPEC_SECONDS_AGO", " (last respec <<1>> seconds ago)") -- fragment: appended to a load note | no limit | respec cooldown
ZO_CreateStringId("FURYSARMORY_RESULT", "result ") -- fragment: X .. result number, when the game has no text | short | load errors
ZO_CreateStringId("FURYSARMORY_CLASS_SKILL_LINES_NOT_AVAILABLE_TRAIN", "Class skill lines not available (train them first): ") -- fragment: load note X .. list of lines | no limit | skill lines
ZO_CreateStringId("FURYSARMORY_LEFT_OFF_WITH", "Left off with <<1>>: <<2>>.") -- load note: lines left off: N skills | no limit | subclassing
ZO_CreateStringId("FURYSARMORY_N1_SKILL", "1 skill") -- count text 1 skill in load notes | short | skills
ZO_CreateStringId("FURYSARMORY_SKILLS", " skills") -- fragment: number .. X in load notes | short | skills
ZO_CreateStringId("FURYSARMORY_YOU_HAD_BEFORE_DIDN_T_FIT", "<<1>> you had before didn't fit next to this variation and came off: <<2>>.") -- load note | no limit | skills, subclassing
ZO_CreateStringId("FURYSARMORY_SKILL_RESPEC", "Skill respec") -- confirm dialog title | one line, ~30 chars | skill point respec
ZO_CreateStringId("FURYSARMORY_THIS_RESPEC_COSTS_GOLD_PAY_IT", "This respec costs <<1>> gold. Pay it?") -- confirm dialog text, <<1>> = gold | wraps | skill point respec
ZO_CreateStringId("FURYSARMORY_PAY", "Pay") -- confirm dialog button | tight, ~12 chars | respec cost
ZO_CreateStringId("FURYSARMORY_COULD_NOT_BE_BOUGHT", "Could not be bought: ") -- fragment: load note X .. list | no limit | skills, champion points
ZO_CreateStringId("FURYSARMORY_PLEASE_WAIT", "Please wait") -- heading of the waiting notice during a load | ~20 chars | respec cooldown
ZO_CreateStringId("FURYSARMORY_THE_GAME_S_RESPEC_COOLDOWN_ISN", "The game's respec cooldown isn't over yet (loading an armory build counts as a respec). This tries again by itself.") -- waiting notice text | wraps | respec cooldown
ZO_CreateStringId("FURYSARMORY_SKILLS_NOT_CHANGED", "Skills not changed: ") -- fragment: load note X .. game reason | no limit | skills
ZO_CreateStringId("FURYSARMORY_LEFT_OFF_YOUR_BARS_NOT_BOUGHT", "Left off your bars (not bought): ") -- fragment: load note X .. list | no limit | skill bars
ZO_CreateStringId("FURYSARMORY_SKILLS_NOT_CHANGED_THE_SKILLS_WINDOW", "Skills not changed: the Skills window was closed without Confirm.") -- load note | no limit | skills
ZO_CreateStringId("FURYSARMORY_MADE_FROM_AN_ARMORY_BUILD_YOUR", "Made from an armory build: your passives and other skills are bought again after its bar skills.") -- load note | no limit | skills, armory builds
ZO_CreateStringId("FURYSARMORY_YOUR_LAST_BUILD_CHANGE_WAS_A", "Your last build change was a few seconds ago. The game allows one respec every few seconds, so this one starts by itself when the wait is over.") -- waiting notice text | wraps | respec cooldown
ZO_CreateStringId("FURYSARMORY_SKILLS_NOT_CHANGED_THE_RESPEC_DID", "Skills not changed: the respec did not start") -- fragment: load note X .. time since last respec .. period | no limit | skills
ZO_CreateStringId("FURYSARMORY_NOT_ON_YOUR_BARS_SKILL_NOT", "Not on your bars (skill not found): ") -- fragment: load note X .. list | no limit | skill bars
ZO_CreateStringId("FURYSARMORY_CHANGE_ATTRIBUTES", "Change attributes") -- confirm dialog title | one line, ~30 chars | attribute respec
ZO_CreateStringId("FURYSARMORY_THE_GAME_ASKS_GOLD_TO_MOVE", "The game asks <<1>> gold to move your attribute points.") -- confirm dialog text, <<1>> = gold | wraps | attribute respec
ZO_CreateStringId("FURYSARMORY_ATTRIBUTES_NOT_CHANGED_YOU_KEPT_YOUR", "Attributes not changed: you kept your gold.") -- load note | no limit | attributes
ZO_CreateStringId("FURYSARMORY_THE_GAME_TURNED_DOWN_THE_ATTRIBUTE", "The game turned down the attribute change (") -- fragment: waiting text X .. game reason .. ). This tries again | wraps | attributes
ZO_CreateStringId("FURYSARMORY_THIS_TRIES_AGAIN_BY_ITSELF", "). This tries again by itself.") -- fragment: waiting text, closes the bracket after the game reason | wraps | attributes
ZO_CreateStringId("FURYSARMORY_ATTRIBUTES_NOT_CHANGED", "Attributes not changed: ") -- fragment: load note X .. game reason | no limit | attributes
ZO_CreateStringId("FURYSARMORY_ATTRIBUTES_COME_NEXT_THE_GAME_ALLOWS", "Attributes come next. The game allows one respec every few seconds, so they wait until the skill change has cooled down.") -- waiting notice text | wraps | attributes, respec cooldown
ZO_CreateStringId("FURYSARMORY_ATTRIBUTES_NOT_CHANGED_THIS_VARIATION_HAS", "Attributes not changed: this variation has <<1>> points, you have <<2>>.") -- load note | no limit | attributes
ZO_CreateStringId("FURYSARMORY_ATTRIBUTES_NOT_CHANGED_THE_RESPEC_DID", "Attributes not changed: the respec did not start") -- fragment: load note X .. time since last respec .. period | no limit | attributes
ZO_CreateStringId("FURYSARMORY_CHAMPION_POINTS_RAN_OUT_NOT_FULLY", "Champion points ran out: <<1>> not (fully) bought yet: <<2>>. Load this variation again when you have more points.") -- load note, <<1>> is 1 star or N stars | no limit | champion points
ZO_CreateStringId("FURYSARMORY_N1_STAR", "1 star") -- count text 1 star (champion star) in a load note | short | champion points
ZO_CreateStringId("FURYSARMORY_STARS", " stars") -- fragment: number .. X (champion stars) | short | champion points
ZO_CreateStringId("FURYSARMORY_NEEDS_UNSPENT_CHAMPION_POINTS_YOU_HAVE", "<<1>> needs <<2>> unspent champion points, you have <<3>>: load your base at the armory first to get your points back (free), then load this variation again.") -- load note | no limit | champion points, bases
ZO_CreateStringId("FURYSARMORY_STARS_MISSING_SLOT_LEFT_EMPTY", "Stars missing (slot left empty): ") -- fragment: load note X .. list | no limit | champion bar
ZO_CreateStringId("FURYSARMORY_CHAMPION_POINTS_NOT_BOUGHT", "Champion points not bought: ") -- fragment: load note X .. game reason .. Stars you own still go on | no limit | champion points
ZO_CreateStringId("FURYSARMORY_STARS_YOU_OWN_STILL_GO_ON", ". Stars you own still go on the bar.") -- fragment: end of the note after the game reason | no limit | champion bar
ZO_CreateStringId("FURYSARMORY_CHAMPION_POINTS", "champion points") -- list item in a load summary of what was done | short | champion points
ZO_CreateStringId("FURYSARMORY_CHAMPION_BAR_2", "champion bar") -- list item in a load summary of what was done | short | champion bar
ZO_CreateStringId("FURYSARMORY_CHAMPION_BAR_NOT_CHANGED", "Champion bar not changed: ") -- fragment: load note X .. game reason | no limit | champion bar
ZO_CreateStringId("FURYSARMORY_IN_YOUR_BANK_OPEN_YOUR_BANK", "<<1>> in your bank: <<2>>. Open your bank (a banker or your banker assistant) and Fury's Armory Toolset asks to take <<3>> out<<4>>.") -- load note, <<3>> is it or them, <<4>> is the put-back fragment or empty | no limit | gear storage, bank
ZO_CreateStringId("FURYSARMORY_N1_PIECE_IS", "1 piece is") -- fragment: <<1>> of bank gear templates, before in your bank | no limit | gear in bank
ZO_CreateStringId("FURYSARMORY_PIECES_ARE", " pieces are") -- fragment: number .. X, <<1>> of bank gear templates | no limit | gear in bank
ZO_CreateStringId("FURYSARMORY_IT", "it") -- fragment: pronoun for 1 gear piece, filled into a template | no limit | gear to bank
ZO_CreateStringId("FURYSARMORY_THEM", "them") -- fragment: pronoun for several gear pieces, filled into a template | no limit | gear to bank
ZO_CreateStringId("FURYSARMORY_AND_PUT_THE_GEAR_YOU_TAKE", " and put the gear you take off back in") -- fragment: goes into <<4>> of the bank note, after take .. out | no limit | gear storage, bank
ZO_CreateStringId("FURYSARMORY_IN_OPEN_THAT_CHEST_AND_FURY", "In <<1>>: <<2>>. Open that chest and Fury's Armory Toolset asks to take <<3>> out.") -- load note, <<1>> is a house storage chest, <<3>> is it or them | no limit | gear storage, housing
ZO_CreateStringId("FURYSARMORY_STAYED_IN_THE_BANK_IS_YOUR", "Stayed in the bank (is your bag full?): ") -- fragment: load note X .. list | no limit | gear storage, bank
ZO_CreateStringId("FURYSARMORY_NOT_FOUND_IN_YOUR_BAG_OR", "Not found in your bag or bank: ") -- fragment: X .. gear list .. period, checklist status | long, wraps | gear
ZO_CreateStringId("FURYSARMORY_IF_A_STORAGE_CHEST_HOLDS", ". If a storage chest holds ") -- fragment: note list .. X .. it/them .. open the chest .. it/them .. out | no limit | gear storage
ZO_CreateStringId("FURYSARMORY_OPEN_THE_CHEST_AND_FURY_S", ", open the chest and Fury's Armory Toolset asks to take ") -- fragment: middle part, see If a storage chest holds | no limit | gear storage, housing
ZO_CreateStringId("FURYSARMORY_OUT", " out.") -- fragment: last part, after it/them, see If a storage chest holds | no limit | gear storage
ZO_CreateStringId("FURYSARMORY_GEAR_NOT_IN_YOUR_BAG", "Gear not in your bag: ") -- fragment: load note X .. list | no limit | gear
ZO_CreateStringId("FURYSARMORY_WORN_IN_ANOTHER_SLOT_THAT_DIDN", "Worn in another slot that didn't come free: ") -- fragment: load note X .. list | no limit | gear slots
ZO_CreateStringId("FURYSARMORY_NO_EXACT_COPY_FOUND_SO_A", "No exact copy found, so a near match is on (another enchant or quality): ") -- fragment: load note X .. list | no limit | gear matching
ZO_CreateStringId("FURYSARMORY_STAYED_IN_YOUR_BAG_BANK_FULL", "Stayed in your bag (bank full, or the bank doesn't take it): ") -- note line, followed by a comma list of items and a period | wraps, no limit | armory load, bank gear moves
ZO_CreateStringId("FURYSARMORY_YOU_TOOK_OFF_CAN_GO_BACK", "<<1>> you took off can go back into your bank: the next time you open it, Fury's Armory Toolset asks first.") -- note line; <<1>> is a piece count like 3 pieces | wraps, no limit | armory load, putting gear back in bank
ZO_CreateStringId("FURYSARMORY_THE_BANK_WAS_CLOSED_BEFORE_THE", "The bank was closed before the gear was done. What is left waits there: open the bank again to finish.") -- note line in the load result window | wraps, no limit | armory load, bank gear moves
ZO_CreateStringId("FURYSARMORY_THE_BANK_DID_NOT_ANSWER_IN", "The bank did not answer in time, so the moves stopped. Open the bank again to finish.") -- note line in the load result window | wraps, no limit | armory load, bank gear moves
ZO_CreateStringId("FURYSARMORY_GEAR_PUT_BACK", "gear put back") -- item in the list of what a load did, joined with commas | short | armory load
ZO_CreateStringId("FURYSARMORY_PUTTING_GEAR_BACK", "Putting gear back") -- title of the please-wait panel during a load | one line, ~30 chars (guess) | armory load, gear moves
ZO_CreateStringId("FURYSARMORY_PUTTING_BACK_THE_LAST_VARIATION_USED", "Putting back <<1>> the last variation used.") -- body of the please-wait panel; <<1>> is a piece count like 3 pieces | wraps | putting gear back into the bank
ZO_CreateStringId("FURYSARMORY_CHANGING_GEAR", "Changing gear") -- title of the please-wait panel during a load | one line, ~30 chars (guess) | armory load, gear moves
ZO_CreateStringId("FURYSARMORY_PLEASE_WAIT_WHILE_MORE_ON", "Please wait while <<1>> more <<2>> on.") -- please-wait body; <<1>> piece count, <<2>> is the verb goes/go (separate string) | wraps | equipping gear
ZO_CreateStringId("FURYSARMORY_GOES", "goes") -- fragment: verb for 1 piece, <<2>> of gear templates (German: passive aux) | no limit | gear
ZO_CreateStringId("FURYSARMORY_GO", "go") -- fragment: verb for several pieces, <<2>> of gear templates (German: passive aux) | no limit | gear
ZO_CreateStringId("FURYSARMORY_PLEASE_WAIT_WHILE_ON_THE_GAME", "Please wait while <<1>> <<2>> on. The game takes them one at a time.") -- please-wait body; <<1>> piece count, <<2>> is the verb goes/go (separate string) | wraps | equipping gear
ZO_CreateStringId("FURYSARMORY_GEAR_FROM_THE_BANK", "gear from the bank") -- item in the list of what a load did, joined with commas | short | armory load
ZO_CreateStringId("FURYSARMORY_GEAR_FROM_THE_BANK_2", "Gear from the bank") -- title of the please-wait panel during a load | one line, ~30 chars (guess) | armory load, gear moves
ZO_CreateStringId("FURYSARMORY_TAKING_OUT_OF_THE_BANK_THEN", "Taking <<1>> out of the bank, then <<2>> on.") -- please-wait body; <<1>> piece count, <<2>> is it goes/they go (separate string) | wraps | taking gear from bank
ZO_CreateStringId("FURYSARMORY_IT_GOES", "it goes") -- fragment: <<3>> of bank put back templates, 1 piece | no limit | gear to bank
ZO_CreateStringId("FURYSARMORY_THEY_GO", "they go") -- fragment: <<3>> of bank put back templates, several pieces | no limit | gear to bank
ZO_CreateStringId("FURYSARMORY_ROLE_THE_GAME_WON_T_CHANGE", "Role: the game won't change it right now (in a queue?). Set ") -- fragment: X .. role name .. in the Group window after. (note line) | wraps | group finder role
ZO_CreateStringId("FURYSARMORY_IN_THE_GROUP_WINDOW_AFTER", " in the Group window after.") -- fragment: Role: the game won t change it .. Set .. role name .. X | wraps | group finder role
ZO_CreateStringId("FURYSARMORY_NO_WEREWOLF_BAR_SAVED_IN_THIS", "No werewolf bar saved in this variation yet: set your werewolf bar, then press Update.") -- note line in the load result window | wraps, no limit | werewolf skill bar
ZO_CreateStringId("FURYSARMORY_STILL_DIFFERENT_AFTER_THE_LOAD", "Still different after the load: ") -- fragment: X .. list of skills that differ (note line) | wraps | skill bars after load
ZO_CreateStringId("FURYSARMORY_SKILLS_2", "skills") -- plural noun after a number (N skills), note lines and ESO-Hub import window | short | skills
ZO_CreateStringId("FURYSARMORY_YOUR_BARS_STILL_DIFFER_FROM_THE", "Your bars still differ from the saved ones after the load.") -- note line in the load result window (or checklist) | wraps, no limit | armory load, skill bars
ZO_CreateStringId("FURYSARMORY_IS_ALREADY_ON", " is already on.") -- fragment: set or variation name .. X (chat line or dialog) | no limit | wearing gear
ZO_CreateStringId("FURYSARMORY_LOADED", "Loaded ") -- fragment: X .. variation name (checklist title, chat line) | ~40 chars title | loading builds
ZO_CreateStringId("FURYSARMORY_DONE", ": done.") -- fragment: gear set name .. X (first line of the done dialog) | one line | wearing a gear set
ZO_CreateStringId("FURYSARMORY_GEAR_FOR", "Gear for ") -- fragment: X .. set name .. is done. (done dialog first line) | one line | wearing a gear set
ZO_CreateStringId("FURYSARMORY_IS_DONE", " is done.") -- fragment: Gear for .. set name .. X | one line | wearing a gear set
ZO_CreateStringId("FURYSARMORY_BASE_THIS_VARIATION_WAS_SAVED_ON", "Base: this variation was saved on ") -- fragment: X .. base description .. ; you are on .. base description (note line) | wraps | armory build base
ZO_CreateStringId("FURYSARMORY_YOU_ARE_ON", "; you are on ") -- fragment: Base: this variation was saved on .. A .. X .. B | wraps | armory build base
ZO_CreateStringId("FURYSARMORY_ALREADY_ON", "Already on") -- title of the done dialog when nothing needed changing | one line, ~30 chars | armory load
ZO_CreateStringId("FURYSARMORY_DONE_2", "Done") -- title of the done dialog after a load | one line, ~30 chars | armory load
ZO_CreateStringId("FURYSARMORY_STILL_LOADING", "Still loading ") -- fragment: chat line X .. variation name .. period | no limit | armory load busy
ZO_CreateStringId("FURYSARMORY_LOAD_AFTER_THE_FIGHT", "Load after the fight.") -- chat line and checklist failure reason | no limit | loading in combat
ZO_CreateStringId("FURYSARMORY_NOTHING_TO_UNDO_YET", "Nothing to undo yet.") -- chat line | no limit | undo last load
ZO_CreateStringId("FURYSARMORY_BEFORE_LAST_LOAD", "Before last load") -- name shown for the undo load (dialog titles, chat) | ~30 chars | undo last load
ZO_CreateStringId("FURYSARMORY_CHANGE_GEAR_AFTER_THE_FIGHT", "Change gear after the fight.") -- chat line | no limit | in combat, gear swap refused
ZO_CreateStringId("FURYSARMORY_UNDO", "Undo") -- button in a load checklist row, also confirm title | tight, ~90 px (guess), font shrinks | load checklist
ZO_CreateStringId("FURYSARMORY_PUT_BACK_WHAT_YOU_HAD_ON", "Put back what you had on before the last load (") -- fragment: confirm dialog text X .. time ago .. )? | wraps | undo last load
ZO_CreateStringId("FURYSARMORY_IN_YOUR_BANK", "(in your bank)") -- backup text: shown in place of an item name | side panel text | armory backup, gear
ZO_CreateStringId("FURYSARMORY_MISSING", "(missing)") -- backup text: shown in place of an item name | side panel text | armory backup, gear
ZO_CreateStringId("FURYSARMORY_NO_BACKUP_YET_PRESS_BACK_UP", "No backup yet. Press Back up armory.") -- side panel text; Back up armory is a button name | wraps | armory backup
ZO_CreateStringId("FURYSARMORY_ARMORY_BACKUP", "Armory backup, ") -- backup text head: .. date and time, character name | side panel text | armory backup
ZO_CreateStringId("FURYSARMORY_NO_NAME", "(no name)") -- value in backup export when a build has no name | no limit | armory backup
ZO_CreateStringId("FURYSARMORY_CURSE", "   Curse: ") -- backup line start: Curse: .. curse name | side panel text | armory backup
ZO_CreateStringId("FURYSARMORY_MUNDUS", ".  Mundus: ") -- backup line fragment: .. Mundus: .. stone names | side panel text | armory backup
ZO_CreateStringId("FURYSARMORY_NONE", "none") -- value in backup export, for mundus or outfit | no limit | armory backup
ZO_CreateStringId("FURYSARMORY_ATTRIBUTES_2", "   Attributes: ") -- backup line start: Attributes: .. list | side panel text | armory backup
ZO_CreateStringId("FURYSARMORY_SKILL_POINTS", ".  Skill points: ") -- backup line fragment: .. Skill points: .. number | side panel text | armory backup
ZO_CreateStringId("FURYSARMORY_CHAMPION_POINTS_2", "   Champion points: ") -- backup line start: Champion points: .. list | side panel text | armory backup
ZO_CreateStringId("FURYSARMORY_CHAMPION_BAR_3", "   Champion bar: ") -- backup line start: Champion bar: .. star names | side panel text | armory backup
ZO_CreateStringId("FURYSARMORY_OUTFIT", "   Outfit: ") -- backup line start: Outfit: .. outfit name | side panel text | armory backup
ZO_CreateStringId("FURYSARMORY_SAVED_A_WRITTEN_COPY_OF_YOUR", "Saved a written copy of your <<1>> armory builds; it shows in the side panel. Your first copy is always kept too: /farmory first.") -- chat line: build count | no limit | armory backup
ZO_CreateStringId("FURYSARMORY_ARMORY", "Armory ") -- default build name prefix, followed by slot number | short | armory slots
ZO_CreateStringId("FURYSARMORY_BLANK", "Blank") -- name given to an empty variation | short, list row | variations
ZO_CreateStringId("FURYSARMORY_FULL_KEPT_AS_THEY_ARE_THEY", "<<1>> full <<2>> kept as they are (they hold every passive).") -- chat line: count, variation/variations word | no limit | variations made from armory builds
ZO_CreateStringId("FURYSARMORY_VARIATION", "variation") -- fragment: inserted as <<1>>/<<2>> in a sentence when the count is 1 | -- | variations
ZO_CreateStringId("FURYSARMORY_VARIATIONS", "variations") -- plural word, <<2>> in other texts | short | variations
ZO_CreateStringId("FURYSARMORY_MADE_VARIATIONS_FROM_YOUR_ARMORY_BUILDS", "Made <<1>> variations from your armory builds<<2>>. They hold both bars with their morphs, attributes, champion bar, gear and base; passives and skills not on the bars stay as you have them when you load one.") -- chat line: count, then the updated fragment | no limit | variations made from armory builds
ZO_CreateStringId("FURYSARMORY_UPDATED", " (<<1>> updated)") -- fragment: <<2>> of the made variations line, count | chat | variations
ZO_CreateStringId("FURYSARMORY_BAR_SLOTS_SCRIBED_SKILLS_COULDN_T", " <<1>> bar slots (scribed skills) couldn't be read and are left as they are when loading.") -- fragment appended to the made variations line: count | chat | variations, scribed skills
ZO_CreateStringId("FURYSARMORY_SLOT", "<<1>> (slot <<2>>)") -- text: base description (slot list) | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_YOUR_ARMORY_HOLDS", "Your armory holds <<1>> <<2>>: <<3>>.") -- text: count, base/bases word, list | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_BASE_2", "base") -- singular word, <<2>> in base count texts | short | armory bases
ZO_CreateStringId("FURYSARMORY_BASES_2", "bases") -- plural word, <<2>> in base count texts | short | armory bases
ZO_CreateStringId("FURYSARMORY_ONE_SLOT_PER_BASE_IS_ENOUGH", " One slot per base is enough, so slot <<1>> could be reused once you have checked that their variations load right. Back up armory first.") -- fragment appended to the armory holds line: slot numbers | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_LOAD_ARMORY_BUILD_SLOT_FOR_IT", "Load armory build <<1>> (slot <<2>>) for it.") -- hint text: build name, slot number | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_NOT_IN_YOUR_ARMORY_IF_YOU", "Not in your armory: if you have a spare slot, save this base there (Bases shows it). Otherwise cure at the Crown Store (free), then set the mundus at a mundus stone.") -- hint text | wraps | armory bases, curse, mundus stone
ZO_CreateStringId("FURYSARMORY_NONE_OF_YOUR_ARMORY_BUILDS_HAS", "None of your armory builds has this base yet. Bases shows what to add.") -- hint text; Bases is a tab name | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_ARMORY_SLOT", "armory slot <<1>> (<<2>>)") -- short text in a base heading of a list: slot number, build name | one line, ~40 chars | armory bases
ZO_CreateStringId("FURYSARMORY_NOT_IN_YOUR_ARMORY_SPARE_SLOT", "not in your armory: spare slot, or free cure + mundus stone") -- short text in a base heading of a list | one line, ~60 chars | armory bases
ZO_CreateStringId("FURYSARMORY_NOT_IN_YOUR_ARMORY_YET_SEE", "not in your armory yet: see Bases") -- short text in a base heading of a list; Bases is a tab name | one line, ~40 chars | armory bases
ZO_CreateStringId("FURYSARMORY_OTHER", "Other") -- champion tree name fallback in a list | short | champion points
ZO_CreateStringId("FURYSARMORY_SAVE_EVERY_BASE_AT_THE_ARMORY", "Save every base at the armory with no champion points spent (a new character starts that way; otherwise one Redistribute, <<1>> gold, before you save it). Loading a base then gives you every point back unspent, for free, and Fury's Armory Toolset spends them on the stars each variation uses, also free. After that setup: no champion point respec fees, ever. To change to a variation with other stars, load its base at the armory again first.") -- advice text: gold cost | wraps | champion points, armory bases
ZO_CreateStringId("FURYSARMORY_SKILL_POINTS_2", " skill points") -- fragment: number .. skill points, in a comma list | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_CHAMPION_POINTS_3", " champion points") -- fragment: number .. champion points, in a comma list | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_ATTRIBUTE_POINTS", " attribute points") -- fragment: number .. attribute points, in a comma list | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_N1_PIECE_OF_GEAR", "1 piece of gear") -- item in a comma list | wraps | armory bases, gear
ZO_CreateStringId("FURYSARMORY_PIECES_OF_GEAR", " pieces of gear") -- fragment: number .. pieces of gear, in a comma list | wraps | armory bases, gear
ZO_CreateStringId("FURYSARMORY_A_BASE_SHOULD_HOLD_ONLY_CURSE", "A base should hold only curse and mundus. Armory build <<1>> also has <<2>>: take those off (respec, gear off) and save it again at the armory.") -- advice text: build name, list of extras | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_BOUGHT_FOR_YOU_FROM_YOUR_UNSPENT", "Bought for you from your unspent points when you load (free): ") -- advice text start, champion star names follow | wraps | champion points
ZO_CreateStringId("FURYSARMORY_NEEDS_ABOUT_FREE", "<<1>> needs about <<2>>, <<3>> free") -- list item: tree name, needed points, free points | wraps | champion points
ZO_CreateStringId("FURYSARMORY_NOT_ENOUGH_UNSPENT_POINTS_FOR_YOUR", "Not enough unspent points for <<1>> (<<2>>). Your bar still works without them; the slot stays empty. To get your points back for free, load your base at the armory (saved with no points spent), then load this variation again. Otherwise Redistribute in Champion Points costs <<3>> gold each time.") -- advice text: star names, short list, gold cost | wraps | champion points, armory bases
ZO_CreateStringId("FURYSARMORY_NO_VARIATIONS_SAVED_YET", "No variations saved yet.") -- text in the Bases view | wraps | variations
ZO_CreateStringId("FURYSARMORY_SLOT_2", "<<1>>  - slot <<2>>, <<3>>") -- list line: base text, slot number, build name | one line, wraps | armory bases
ZO_CreateStringId("FURYSARMORY_YOUR_VARIATIONS_USE_OF_THEM_NEED", "Your variations use <<1>> <<2>>. <<3>> of them need an armory slot; you have <<4>> slots.") -- text in the Bases view: counts, base/bases word | wraps | armory bases
ZO_CreateStringId("FURYSARMORY_ADD_TO_YOUR_ARMORY", "Add to your armory:") -- section heading in Bases report | no limit | armory slots and bases
ZO_CreateStringId("FURYSARMORY_ALREADY_IN_YOUR_ARMORY", "Already in your armory:") -- section heading in Bases report | no limit | armory slots and bases
ZO_CreateStringId("FURYSARMORY_CLEAN_NO_SLOT_NEEDED_FREE_CURE", "Clean, no slot needed (free cure at the Crown Store, then a mundus stone):") -- section heading in Bases report | no limit | curse cure and mundus
ZO_CreateStringId("FURYSARMORY_FEWEST_SLOTS_POSSIBLE_ONE_PER_CURSE", "Fewest slots possible: <<1>>, one per curse, if you set the mundus at a mundus stone instead of keeping it in the armory.") -- line in Bases report, <<1>> = number | no limit | armory slots per curse
ZO_CreateStringId("FURYSARMORY_SLOT_3", "slot <<1>> (<<2>>, <<3>>)") -- list item: slot number, build name, base text | no limit | armory slots
ZO_CreateStringId("FURYSARMORY_NOT_USED_BY_ANY_VARIATION", "Not used by any variation: ") -- fragment: X .. list of slots .. period, in Bases report | no limit | armory slots
ZO_CreateStringId("FURYSARMORY_BASE_3", "Base") -- box heading in the guide and checklist label | short, ~15 chars | armory bases
ZO_CreateStringId("FURYSARMORY_VARIATIONS_2", "Variations") -- drop-down choice in the bank side window | ~25 chars | variations
ZO_CreateStringId("FURYSARMORY_ARMORY_2", "Armory") -- step name in load checklist row | tight, ~16 chars (guess) | load checklist (armory step) and Bases row label
ZO_CreateStringId("FURYSARMORY_SLOT_4", "slot <<1>> (<<2>>)") -- value: slot number and build name | no limit | armory slots
ZO_CreateStringId("FURYSARMORY_ADD_IT_TO_YOUR_ARMORY_A", "add it to your armory (a slot is free for it)") -- row value in Bases summary (after label and tab) | no limit | armory slots (it = the base)
ZO_CreateStringId("FURYSARMORY_NO_SLOT_LEFT_FREE_CURE_AT", "no slot left: free cure at the Crown Store, then a mundus stone") -- row value in Bases summary (after label and tab) | no limit | armory slots
ZO_CreateStringId("FURYSARMORY_NO_SLOT_LEFT_FOR_IT", "no slot left for it") -- row value in Bases summary (after label and tab) | no limit | armory slots
ZO_CreateStringId("FURYSARMORY_CHAMPION_POINTS_4", "Champion points") -- box heading in the guide and checklist step name | ~20 chars | champion points
ZO_CreateStringId("FURYSARMORY_SPENT_IN_THIS_ARMORY_BUILD_SAVE", "<<1>> spent in this armory build. Save it again with none spent, so every variation gets its stars for free") -- row value, <<1>> = number of champion points | no limit | champion points in armory builds
ZO_CreateStringId("FURYSARMORY_NONE_SPENT_GOOD_EACH_VARIATION_GETS", "none spent (good: each variation gets its stars for free)") -- row value in Bases summary | no limit | champion points in armory builds
ZO_CreateStringId("FURYSARMORY_ARMORY_SLOTS_USED", "Armory slots used") -- row label in Bases summary (label, tab, value) | short, ~25 chars | armory slots
ZO_CreateStringId("FURYSARMORY_OF_YOUR", "<<1>> of your <<2>>") -- row value: <<1>> used of your <<2>> armory slots | short | armory slots
ZO_CreateStringId("FURYSARMORY_NOT_ENOUGH_SLOTS", "Not enough slots") -- row label in Bases summary (label, tab, value) | short, ~25 chars | armory slots
ZO_CreateStringId("FURYSARMORY_BASES_SLOTS_FEWEST_POSSIBLE_ONE_PER", "<<1>> bases, <<2>> slots. Fewest possible: <<3>> (one per curse, mundus set at a mundus stone, Clean by the free cure)") -- row value in Bases summary, <<1>>..<<3>> numbers | no limit | armory slots
ZO_CreateStringId("FURYSARMORY_NOT_USED_BY_ANY_VARIATION_2", "Not used by any variation") -- row label in Bases summary (label, tab, value) | short, ~25 chars | armory slots
ZO_CreateStringId("FURYSARMORY_VARIATION_2", "Variation") -- box heading in the guide and column header in the main list (214 px) | ~25 chars | variations
ZO_CreateStringId("FURYSARMORY_THE_VARIATION_S_NAME_THE_STAR", "The variation's name. The star in front: click it to make the variation a favorite (gold, at the top of its group). The worn-gear mark: you have it on now. Shared builds sit at the top, with their variations under them.") -- column header tooltip (Variation column) | long, wraps | variation list, favorites
ZO_CreateStringId("FURYSARMORY_CLASS", "Class") -- ESO-Hub summary row label and main list column header (100 px) | tight, ~12 chars | character class
ZO_CreateStringId("FURYSARMORY_THE_CLASS_IT_WAS_MADE_ON", "The class it was made on. Dimmed: another class (it still loads; class skills you can't use are left off).") -- column header tooltip (Class column) | long, wraps | character class of a variation
ZO_CreateStringId("FURYSARMORY_THE_CURSE_AND_MUNDUS_IT_WAS", "The curse and mundus it was saved on. The list is grouped by base: yours first, then Clean, then the rest A to Z. Dimmed: not the base you are on now. Shared builds load on the base they were made on; the load checklist can skip it.") -- column header tooltip (Base column) | long, wraps | base = curse plus mundus stone
ZO_CreateStringId("FURYSARMORY_SAVED", "Saved") -- column header in the variation list | very tight, 84 px, ~10 chars | save date
ZO_CreateStringId("FURYSARMORY_WHEN_IT_WAS_SAVED", "When it was saved.") -- column header tooltip | long, wraps | save date
ZO_CreateStringId("FURYSARMORY_SHARED", " |cA08CFF(Shared)|r") -- fragment: tag after a variation name in a list row | short, ~12 chars | shared builds
ZO_CreateStringId("FURYSARMORY_CHANGED", " |cFFC857(changed)|r") -- fragment: tag after a variation name in a list row | short, ~12 chars | changed since last load
ZO_CreateStringId("FURYSARMORY_ANY_BASE", "any base") -- list cell in the Base column | tight, 168 px, ~20 chars | shared build base
ZO_CreateStringId("FURYSARMORY_NONE_SAVED_2", "None saved") -- dropdown choice after the prefix Role: | ~160 px dropdown | group finder role (none set)
ZO_CreateStringId("FURYSARMORY_BANK", "Bank") -- name of the bank in gear lists | short, ~10 chars | gear storage
ZO_CreateStringId("FURYSARMORY_BAG_2", "Bag") -- name of the inventory in gear lists | short, ~10 chars | gear storage
ZO_CreateStringId("FURYSARMORY_KEEP_IN", "Keep in: ") -- dropdown prefix, joined with Bank or Bag | tight, dropdown min 140 px | where gear is kept
ZO_CreateStringId("FURYSARMORY_WHERE_THIS_VARIATION_S_GEAR_STAYS", "Where this variation's gear stays when you load another variation.\n\nBank: it goes back into your bank (now, or the next time you open it).\nBag: it stays in your bag for fast swaps.\n\nA piece another variation set to Bag also uses stays in your bag.") -- dropdown tooltip | long, wraps | gear storage, bank or bag
ZO_CreateStringId("FURYSARMORY_GEAR_STAYS_IN_YOUR", ": gear stays in your ") -- fragment: chat line name .. X .. bag/bank .. when you load another variation | no limit | gear storage
ZO_CreateStringId("FURYSARMORY_BAG_3", "bag") -- fragment: chat line, joined as gear stays in your .. X .. when you load | no limit | inventory (bag)
ZO_CreateStringId("FURYSARMORY_BANK_2", "bank") -- fragment: chat line, joined as gear stays in your .. X .. when you load | no limit | bank
ZO_CreateStringId("FURYSARMORY_WHEN_YOU_LOAD_ANOTHER_VARIATION", " when you load another variation.") -- fragment: end of chat line name .. gear stays in .. bag/bank .. X | no limit | gear storage
ZO_CreateStringId("FURYSARMORY_THE_GROUP_FINDER_ROLE_THIS_VARIATION", "The group finder role this variation sets when it loads. Pick it here without loading the variation. Save new and Update take the role you have selected.") -- dropdown tooltip | long, wraps | group finder role (tank, healer, DPS)
ZO_CreateStringId("FURYSARMORY_ROLE_2", ": role ") -- fragment: chat line name .. X .. role name .. period | no limit | group finder role
ZO_CreateStringId("FURYSARMORY_NOT_YOUR_BASE_NOW_YOU_ARE", "|cFFC857Not your base now: you are on ") -- fragment: side panel warning, X .. base text .. hint | wraps, no limit | base = curse plus mundus
ZO_CreateStringId("FURYSARMORY_SHARED_WITH_ALL_CHARACTERS_MADE_ON", "|cA08CFFShared with all characters. Made on ") -- fragment: side panel line, X .. class name (.. who) | wraps, no limit | shared builds
ZO_CreateStringId("FURYSARMORY_BASED_ON", "Based on ") -- fragment: side panel line, X .. parent build name | wraps, no limit | shared builds
ZO_CreateStringId("FURYSARMORY_SET", "|c5CC2FFSet <<1>>: <<2>> (<<3>>)|r\n") -- side panel line: Set number, set name, kind | wraps, no limit | gear sets
ZO_CreateStringId("FURYSARMORY_SET_SET_DELETED", "|c5CC2FFSet <<1>>:|r |cFF6B86set deleted|r\n") -- side panel line: Set number, deleted marker | wraps, no limit | gear sets
ZO_CreateStringId("FURYSARMORY_GEAR_SETS", "Gear sets:\n") -- side panel heading before the set lines | one line | gear sets
ZO_CreateStringId("FURYSARMORY_PICK_A_VARIATION_ON_THE_LEFT", "Pick a variation on the left to see what it holds.\n\n") -- side panel help text (nothing picked) | wraps, no limit | variation list
ZO_CreateStringId("FURYSARMORY_TO_START_PUT_ON_YOUR_SKILLS", "To start: put on your skills, bars, attributes, gear and champion bar the way you want them, type a name in the box above the list and press Save new.\n\n") -- side panel help text (nothing picked) | wraps, no limit | saving a variation
ZO_CreateStringId("FURYSARMORY_DOUBLE_CLICK_A_VARIATION_TO_LOAD", "Double-click a variation to load it. Undo puts back what you had on before the last load.") -- side panel help text (nothing picked) | wraps, no limit | loading, undo
ZO_CreateStringId("FURYSARMORY_UNSHARE", "Unshare") -- main window toolbar button (Share on a shared build), pop-up button | Fury button, ~10 chars | sharing
ZO_CreateStringId("FURYSARMORY_SHARE", "Share") -- toolbar button in the main window and pop-up confirm button | Fury button, ~10 chars | sharing builds
ZO_CreateStringId("FURYSARMORY_SHARED_WITH_ALL_CHARACTERS", "Shared with all characters") -- group header row in the variation list | one line, ~35 chars | shared builds
ZO_CreateStringId("FURYSARMORY_EACH_ON_ITS_OWN_BASE_THE", "each on its own base; the checklist can skip it") -- hint after a group header in the list, muted | one line, ~50 chars (guess) | shared builds
ZO_CreateStringId("FURYSARMORY_YOUR_BASE_NOW_LOADS_IN_ONE", "your base now: loads in one click") -- hint after a group header in the list, muted | one line, ~50 chars (guess) | base = curse plus mundus
ZO_CreateStringId("FURYSARMORY_YOUR_BASE_NOW", "Your base now: ") -- fragment: window label, X .. base text | one line, ~60 chars | current base
ZO_CreateStringId("FURYSARMORY_ON_THIS_CHARACTER_CLICK_A_ROW", "<<1>> <<2>> on this character.  Click a row to see it, double-click to load it.") -- window footer, <<1>> count, <<2>> variation(s) | one line, ~90 chars | variation list
ZO_CreateStringId("FURYSARMORY_ANY_BASE_IT_GOES_ON_THE", "any base (it goes on the base you are on)") -- row tooltip line, after Base: | wraps | shared build base
ZO_CreateStringId("FURYSARMORY_SAVED_2", "Saved: ") -- fragment: row tooltip line, X .. date and time | wraps | save date
ZO_CreateStringId("FURYSARMORY_SHARED_WITH_ALL_CHARACTERS_MADE_ON_2", "Shared with all characters. Made on ") -- fragment: row tooltip line, X .. class name .. period | wraps | shared builds
ZO_CreateStringId("FURYSARMORY_ANOTHER_CLASS_IT_STILL_LOADS_CLASS", "Another class: it still loads; class skills you can't use are left off.") -- row tooltip line | wraps | character class, class skills
ZO_CreateStringId("FURYSARMORY_YOU_HAVE_THIS_ON_NOW", "You have this on now.") -- row tooltip line | wraps | worn variation
ZO_CreateStringId("FURYSARMORY_LOADED_LAST_AND_YOU_CHANGED_SOMETHING", "Loaded last, and you changed something since. Update keeps the changes.") -- row tooltip line | wraps | changed since last load
ZO_CreateStringId("FURYSARMORY_SAVED_ON_ANOTHER_BASE_LOADING_IT", "Saved on another base. Loading it changes everything else. ") -- fragment: row tooltip line, X .. base hint | wraps | base = curse plus mundus
ZO_CreateStringId("FURYSARMORY_DOUBLE_CLICK_TO_LOAD_IT_RIGHT", "Double-click to load it. Right-click puts its name in the name box.") -- row tooltip line | wraps | loading, name box
ZO_CreateStringId("FURYSARMORY_FAVORITE_CLICK_THE_STAR_TO_TAKE", "Favorite: click the star to take it off.") -- row tooltip line | wraps | favorites
ZO_CreateStringId("FURYSARMORY_CLICK_THE_STAR_IN_FRONT_TO", "Click the star in front to make it a favorite (gold, at the top of its group).") -- row tooltip line | wraps | favorites
ZO_CreateStringId("FURYSARMORY_VARIATION_3", "Variation <<1>>") -- default name for a new variation, <<1>> number | name box, ~30 chars | variation names
ZO_CreateStringId("FURYSARMORY_THERE_IS_ALREADY_A_VARIATION_CALLED", "There is already a variation called ") -- fragment: chat X .. name .. Type another name | no limit | variations
ZO_CreateStringId("FURYSARMORY_PICK_IT_AND_PRESS_UPDATE_OR", ". Pick it and press Update, or type another name.") -- fragment: chat line, There is already a variation called .. name .. X | no limit | variation names
ZO_CreateStringId("FURYSARMORY_SAVED_3", "Saved ") -- fragment: chat X .. build name .. from ESO-Hub / under .. | no limit | saving builds
ZO_CreateStringId("FURYSARMORY_TOOK_OUT_CLASS_FROM_VARIATIONS_THAT", "Took out <<1>> class <<2>> from variations that can't use them (Class Mastery goes to pure class builds only).") -- chat line, <<1>> count, <<2>> skill/skills | no limit | class skills, subclassing
ZO_CreateStringId("FURYSARMORY_SKILL", "skill") -- count word singular, 1 skill (active skills) in summary and chat | short | skills
ZO_CreateStringId("FURYSARMORY_ALREADY_MATCHES_WHAT_YOU_HAVE_ON", " already matches what you have on.") -- fragment: chat line, name .. X | no limit | updating a variation
ZO_CreateStringId("FURYSARMORY_UPDATE", "Update ") -- fragment: pop-up title / text start, joined as X .. variation name .. rest | -- | updating a variation
ZO_CreateStringId("FURYSARMORY_WITH_WHAT_YOU_HAVE_ON_NOW", " with what you have on now?\n\n") -- fragment: confirm dialog text, Update: .. name .. X .. change list | wraps | updating a variation
ZO_CreateStringId("FURYSARMORY_UPDATE_2", "Update") -- pop-up title and confirm button | Fury button, ~14 chars | updating a variation
ZO_CreateStringId("FURYSARMORY_UPDATED_2", "Updated ") -- fragment: chat line start, joined as X .. variation name .. rest | -- | updating a variation
ZO_CreateStringId("FURYSARMORY_YOUR_OTHER_VARIATIONS", "Your other variations") -- confirm dialog title | one line, ~40 chars | copying new skills to variations
ZO_CreateStringId("FURYSARMORY_ADD_THESE_TO_YOUR_OTHER_VARIATIONS", "Add these to your other variations that can use them?\n\n<<1>>\n\nClass skills only go to variations with that class line on, Class Mastery only to pure class ones. Their bars, morphs and everything else stay as they are.") -- confirm dialog text, <<1>> list of variations | wraps | copying new skills to variations
ZO_CreateStringId("FURYSARMORY_ADD_THEM", "Add them") -- confirm dialog button | ~15 chars | copying new skills to variations
ZO_CreateStringId("FURYSARMORY_ADDED_TO_OTHER", "Added to <<1>> other <<2>>.") -- chat line, <<1>> count, <<2>> variation(s) | no limit | copying new skills to variations
ZO_CreateStringId("FURYSARMORY_TYPE_THE_NEW_NAME_IN_THE", "Type the new name in the box above the list first (right-click a row to start from its name).") -- chat line | no limit | renaming a variation
ZO_CreateStringId("FURYSARMORY_RENAMED", "Renamed ") -- fragment: chat line X .. old name .. to .. new name | no limit | renaming a variation
ZO_CreateStringId("FURYSARMORY_TO", " to ") -- fragment: chat line Renamed .. old name .. X .. new name | no limit | renaming a variation
ZO_CreateStringId("FURYSARMORY_DELETE", "Delete") -- toolbar button and confirm dialog title/button | tight, Fury button (shrinks to 13) | gear sets
ZO_CreateStringId("FURYSARMORY_DELETE_2", "Delete ") -- fragment: pop-up text start, joined as X .. variation name .. rest | -- | deleting a variation
ZO_CreateStringId("FURYSARMORY_THIS_CAN_T_BE_UNDONE", "? This can't be undone.") -- fragment: confirm dialog text, Delete .. name .. X | wraps | deleting a variation
ZO_CreateStringId("FURYSARMORY_DELETED", "Deleted ") -- fragment: chat line, joined as X .. variation name .. period | -- | deleting a variation
ZO_CreateStringId("FURYSARMORY_LOAD", "Load") -- Fury main button (120 px) | ~14 chars, font shrinks | armory builds, variations
ZO_CreateStringId("FURYSARMORY_PUTS_THE_PICKED_VARIATION_ON_SKILLS", "Puts the picked variation on: skills and morphs, both bars, attributes, champion bar and gear from your bag. Uses the game's free respec when skills differ. Your curse and mundus stay as they are.") -- button tooltip (Load) | long, wraps | loading a variation, respec
ZO_CreateStringId("FURYSARMORY_SAVE_NEW", "Save new") -- toolbar button in the main window and pop-up title | Fury button, font shrinks, ~14 chars | saving a variation
ZO_CreateStringId("FURYSARMORY_SAVES_WHAT_YOU_HAVE_ON_NOW", "Saves what you have on now as a new variation, under the name in the box. With the box empty it takes the name of the armory build you loaded last.") -- button tooltip (Save new) | long, wraps | saving a variation
ZO_CreateStringId("FURYSARMORY_KEEPS_THE_CHANGES_YOU_MADE_TO", "Keeps the changes you made to the picked variation (new skill points, a rank, attributes, champion bar, a piece of gear). Shows what changed first. New skills and passive ranks can go to your other variations too.") -- button tooltip (Update) | long, wraps | updating a variation
ZO_CreateStringId("FURYSARMORY_MOVES_THE_PICKED_SHARED_BUILD_BACK", "Moves the picked shared build back to the list of the character that shared it. Your other characters stop seeing it. Variations saved under it stay shared. Asks first.") -- button tooltip (Unshare) | long, wraps | shared builds
ZO_CreateStringId("FURYSARMORY_MOVES_THE_PICKED_VARIATION_TO_SHARED", "Moves the picked variation to \"Shared with all characters\": every character on every account on this PC can load it, on the base it was made on (the load checklist can skip that). Its gear is found by description, so each character uses its own copies. Asks first.") -- button tooltip (Share) | long, wraps | shared builds
ZO_CreateStringId("FURYSARMORY_RENAME", "Rename") -- button in the window toolbar | ~112 px, font shrinks | renaming a variation
ZO_CreateStringId("FURYSARMORY_GIVES_THE_PICKED_VARIATION_THE_NAME", "Gives the picked variation the name in the box. Right-click a row to put its name in the box.") -- button tooltip (Rename) | long, wraps | renaming a variation
ZO_CreateStringId("FURYSARMORY_DELETES_THE_PICKED_VARIATION", "Deletes the picked variation.") -- button tooltip (Delete) | long, wraps | deleting a variation
ZO_CreateStringId("FURYSARMORY_WHICH_BASES_CURSE_AND_MUNDUS_YOUR", "Which bases (curse and mundus) your variations need, which your armory already has, which to add, and the champion stars each still needs, in a window you can copy from. Clean needs no slot.") -- button tooltip (Bases) | long, wraps | bases, armory slots, champion stars
ZO_CreateStringId("FURYSARMORY_PUTS_BACK_WHAT_YOU_HAD_ON", "Puts back what you had on before the last load.") -- button tooltip (Undo) | long, wraps | undo last load
ZO_CreateStringId("FURYSARMORY_BACK_UP_ARMORY", "Back up armory") -- LAM half width button | ~14 chars, cut off if longer | armory backup
ZO_CreateStringId("FURYSARMORY_SAVES_A_WRITTEN_COPY_OF_EVERY", "Saves a written copy of every armory build (name, curse, mundus, bars, champion bar, attributes, points, outfit, gear) and shows it on the right. Your first copy is always kept: /farmory first.") -- button tooltip (Back up armory) | long, wraps | armory backup
ZO_CreateStringId("FURYSARMORY_FROM_ARMORY", "From armory") -- LAM half width button and main window toolbar button (108 px, font shrinks) | ~14 chars | armory import
ZO_CreateStringId("FURYSARMORY_MAKES_ONE_VARIATION_FROM_EACH_ARMORY", "Makes one variation from each armory build: both bars with morphs, attributes, champion bar, gear and base. The armory doesn't tell which passives a build bought, so those stay as you have them when you load one. For a full copy, load the slot at the armory and press Save new.") -- button tooltip (From armory) | long, wraps | armory builds to variations
ZO_CreateStringId("FURYSARMORY_COPY_BACKUP", "Copy backup") -- button in the top toolbar | tight, 108 px, font shrinks to 13 | armory backup export
ZO_CreateStringId("FURYSARMORY_SHOWS_YOUR_LATEST_ARMORY_BACKUP_IN", "Shows your latest armory backup in a window you can copy from (Select all, then Ctrl+C). It pastes into a spreadsheet. /farmory copyfirst shows your first copy.") -- button tooltip (Copy backup) | long, wraps | armory backup export, spreadsheet
ZO_CreateStringId("FURYSARMORY_ESO_HUB", "ESO-Hub") -- button in the top toolbar, opens a menu | 108 px | ESO-Hub site name, keep
ZO_CreateStringId("FURYSARMORY_IMPORT_A_BUILD_FROM_ESO_HUB", "Import a build from ESO-Hub as a new variation, or send the picked variation (or, with none picked, the one you have on) to ESO-Hub: open it in ESO-Hub's build editor, or copy its build string.") -- button tooltip (ESO-Hub) | long, wraps | build import and export
ZO_CreateStringId("FURYSARMORY_CLICK_TO_SORT_CLICK_AGAIN_TO", " Click to sort; click again to turn the order around.") -- tooltip suffix appended after a column tip (leading space) | wraps | list sorting
ZO_CreateStringId("FURYSARMORY_NAME_FOR_SAVE_NEW_OR_RENAME", "Name for Save new or Rename") -- placeholder text inside the name box | 300 px box, ~38 chars | variation names
ZO_CreateStringId("FURYSARMORY_TYPE_A_NAME_THEN_PRESS_SAVE", "Type a name, then press Save new (or Rename for the picked variation).") -- name box tooltip | long, wraps | variation names
ZO_CreateStringId("FURYSARMORY_NEW_HERE_A_SHORT_GUIDE_BASE", "New here? A short guide: base and variations, the simple path for your armory slots, your first variations and switching.\n(also /farmory start)") -- title bar Start here button tooltip | long, wraps | armory setup guide
ZO_CreateStringId("FURYSARMORY_OPENS_SETTINGS_ADDONS_FURY_S_ARMORY", "Opens Settings > Addons > Fury's Armory Toolset.") -- title bar gear icon tooltip | long, wraps | addon settings menu path
ZO_CreateStringId("FURYSARMORY_GEAR_SETS_2", "Gear sets") -- drop-down choice in the bank side window | ~25 chars | gear sets
ZO_CreateStringId("FURYSARMORY_THIS_VARIATION_S_GEAR_SETS_SET", "This variation's gear sets: Set 1, Set 2 and so on, from the one list all your characters share. Their pieces go on over the gear the variation saved. Add a set, make a new one, or make them from what you wear.") -- button tooltip (Gear sets) | long, wraps | gear sets
ZO_CreateStringId("FURYSARMORY_FROM_WHAT_I_WEAR", "From what I wear") -- Fury button, w 160 to 190 px (shrinks to 13) | ~20 chars | gear sets from worn gear
ZO_CreateStringId("FURYSARMORY_NONE_OF_THE_GEAR_YOU_HAVE", "None of the gear you have on belongs to a set.") -- chat line | no limit | gear sets
ZO_CreateStringId("FURYSARMORY_GEAR_SET_S_FROM_WHAT_YOU", "<<1>>: <<2>> gear set(s) from what you wear (<<3>> made new, <<4>> already saved).") -- chat line, <<1>> name, <<2>>-<<4>> counts | no limit | gear sets from worn gear
ZO_CreateStringId("FURYSARMORY_MAKES_A_GEAR_SET_FOR_EVERY", "Makes a gear set for every set you have on (skipping the ones already saved), tags new ones with the role you have picked now, and gives them to this variation as Set 1, Set 2 and so on. Shown while the variation has no gear sets.") -- button tooltip (sets from worn gear) | long, wraps | gear sets, group role
ZO_CreateStringId("FURYSARMORY_SEARCH", "Search") -- placeholder in the search box, 318 px | ~30 chars | bank side window search
ZO_CreateStringId("FURYSARMORY_TYPE_PART_OF_A_VARIATION_S", "Type part of a variation's name or base to show only those.") -- search box tooltip | long, wraps | variation list filter
ZO_CreateStringId("FURYSARMORY_MAKE_A_VARIATION_FROM_EACH_OF", "Make a variation from each of your <<1>> armory builds? Ones made before from the same build are updated; nothing else changes.") -- confirm dialog text, <<1>> count | wraps | armory builds to variations
ZO_CreateStringId("FURYSARMORY_MAKE_THEM", "Make them") -- confirm dialog button | ~15 chars | armory builds to variations
ZO_CreateStringId("FURYSARMORY_ARMOR", "Armor") -- kind button label (100 px) and set kind name | ~12 chars | gear set kind
ZO_CreateStringId("FURYSARMORY_CUSTOM", "Custom") -- kind button label (100 px) and set kind name | ~12 chars | gear set kind
ZO_CreateStringId("FURYSARMORY_JEWELRY", "Jewelry") -- kind button label (100 px) and set kind name | ~12 chars | gear set kind
ZO_CreateStringId("FURYSARMORY_MONSTER", "Monster") -- kind button label (100 px) and set kind name | ~12 chars | gear set kind
ZO_CreateStringId("FURYSARMORY_HEAD", "Head") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_SHOULDERS", "Shoulders") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_CHEST", "Chest") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_HANDS", "Hands") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_WAIST", "Waist") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_LEGS", "Legs") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_FEET", "Feet") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_NECK", "Neck") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_RING_1", "Ring 1") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_RING_2", "Ring 2") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_FRONT_BAR_MAIN_HAND", "Front bar, main hand") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_FRONT_BAR_OFF_HAND", "Front bar, off hand") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_BACK_BAR_MAIN_HAND", "Back bar, main hand") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_BACK_BAR_OFF_HAND", "Back bar, off hand") -- slot name: slot button in the Edit gear set window (200 px, font shrinks) and in chat/tips | ~22 chars | gear slots
ZO_CreateStringId("FURYSARMORY_GEAR_SETS_OF_S_SETS_MOVED", "Gear sets: <<1>> of <<2>>'s sets moved into the one list all your characters share.") -- chat line once after an update; <<1>> count, <<2>> character name | no limit | gear sets
ZO_CreateStringId("FURYSARMORY_THAT_SET_WAS_DELETED", "That set was deleted.") -- reason shown when adding a set to a group | wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_IT_IS_IN_THE_LIST_ALREADY", "It is in the list already.") -- reason shown when adding a set to a group | wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_USED_BY", "<<1>> <<2>> used by <<3>>.") -- reason; <<1>> slot names, <<2>> is/are word, <<3>> set name | wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_IS", "is") -- verb inside <<2>> of slot list .. used by X (singular) | short | gear set groups
ZO_CreateStringId("FURYSARMORY_ARE", "are") -- verb inside <<2>> of slot list .. used by X (plural) | short | gear set groups
ZO_CreateStringId("FURYSARMORY_ONLY_ONE_MYTHIC_HOLDS_ONE_ALREADY", "Only one mythic: <<1>> holds one already.") -- reason; <<1>> set name | wraps | mythic items
ZO_CreateStringId("FURYSARMORY_LIGHT", "Light") -- armor weight word in set lists and tips | short | armor weight
ZO_CreateStringId("FURYSARMORY_MEDIUM", "Medium") -- armor weight word in set lists and tips | short | armor weight
ZO_CreateStringId("FURYSARMORY_HEAVY", "Heavy") -- armor weight word in set lists and tips | short | armor weight
ZO_CreateStringId("FURYSARMORY_PIECES_THE_SET_ONLY_COUNTS", "<<1>>: <<2>> pieces, the set only counts <<3>>") -- line in the set check dialog; <<1>> set, <<2>> pieces, <<3>> max | wraps | set bonuses
ZO_CreateStringId("FURYSARMORY_OF_2", "<<1>>: <<2>> of <<3>>") -- line in the set check dialog; <<1>> set, <<2>> pieces, <<3>> max | wraps | set bonuses
ZO_CreateStringId("FURYSARMORY_WITH", "With ") -- fragment: dialog text X .. set name .. on you would wear | wraps | set check
ZO_CreateStringId("FURYSARMORY_ON_YOU_WOULD_WEAR", " on you would wear:\n\n") -- fragment: With .. set name .. X, then a list of set counts | wraps | set check
ZO_CreateStringId("FURYSARMORY_NOTHING_HAS_MOVED_YET_PUT_IT", "\n\nNothing has moved yet. Put it on anyway? Cancel leaves everything as it is, so you can fix the set first.") -- end of the set check dialog text | wraps | set check
ZO_CreateStringId("FURYSARMORY_SET_CHECK", "Set check") -- title of the set check dialog | one line, ~30 chars | set check
ZO_CreateStringId("FURYSARMORY_PUT_IT_ON_ANYWAY", "Put it on anyway") -- confirm button in the set check dialog | ~20 chars | set check
ZO_CreateStringId("FURYSARMORY_YOU_WEAR_AND_THE_GAME_ALLOWS", "You wear <<1>>, and the game allows one mythic. No gear set of yours has a piece for that slot (<<2>>) to put in its place. Take it off yourself, then try again.") -- chat line; <<1>> item, <<2>> slot name | no limit | mythic items
ZO_CreateStringId("FURYSARMORY_COMES_OFF_ONE_MYTHIC_AT_A", "<<1>> comes off (one mythic at a time); <<2>> goes in its place.") -- note line after wearing a set; <<1>> old item, <<2>> new item | wraps | mythic items
ZO_CreateStringId("FURYSARMORY_YOUR_MYTHIC_STAYS_ON_SO_IS", "Your mythic stays on (<<1>>), so <<2>> is left off.") -- note line after wearing a set; <<1>> slot name, <<2>> item | wraps | mythic items
ZO_CreateStringId("FURYSARMORY_HAS_NO_PIECES_YET_PRESS_EDIT", " has no pieces yet. Press Edit and pick them.") -- fragment: chat set name .. X | no limit | gear sets
ZO_CreateStringId("FURYSARMORY_YOU_HAVE_NO_MYTHIC_ON", "You have no mythic on.") -- chat line | no limit | mythic items
ZO_CreateStringId("FURYSARMORY_NO_GEAR_SET_OF_YOURS_HAS", "No gear set of yours has a piece for the mythic's slot (<<1>>), so there is nothing to put in its place. Make or wear a gear set with that slot, or change the piece yourself.") -- chat line; <<1>> slot name | no limit | mythic items
ZO_CreateStringId("FURYSARMORY_GOES_BACK_ON_YOUR", "<<1>> goes back on your <<2>>.") -- note line; <<1>> item, <<2>> slot name forced to lower case by the code | wraps | mythic swap
ZO_CreateStringId("FURYSARMORY_OFF", " off") -- fragment: mythic item name .. X, used as the job name (dialog title) | ~30 chars | mythic swap
ZO_CreateStringId("FURYSARMORY_NO_PIECES_YET", "|c8A86B0No pieces yet|r") -- where column in the Gear sets list | ~25 chars | gear sets
ZO_CreateStringId("FURYSARMORY_ON", "|c5EE6A0On|r") -- where column part in the Gear sets list (pieces worn) | ~10 chars | gear sets
ZO_CreateStringId("FURYSARMORY_NEAR_MATCH_ON", "|cFFC857Near match on|r") -- where column part in the Gear sets list | ~15 chars | gear sets
ZO_CreateStringId("FURYSARMORY_ON_NOW", "|c5EE6A0On now|r") -- where column in the Gear sets list and bank side panel | ~12 chars | gear sets
ZO_CreateStringId("FURYSARMORY_HEAL", "Heal") -- tag button (100 px) in Edit gear set and tag word in lists | ~10 chars | gear set role tags
ZO_CreateStringId("FURYSARMORY_TANK", "Tank") -- tag button (100 px) in Edit gear set and tag word in lists | ~10 chars | gear set role tags
ZO_CreateStringId("FURYSARMORY_TYPE", "Type: ") -- fragment: set tip line X .. kind name | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_TAGS", "Tags: ") -- fragment: set tip line X .. tag list | wraps | gear set tags
ZO_CreateStringId("FURYSARMORY_PIECES_2", "Pieces:") -- heading line in the set tip, slot list follows | one line | gear sets
ZO_CreateStringId("FURYSARMORY_EMPTY_2", ": |c8A86B0(empty)|r") -- fragment: slot name .. X (set tip line) | short | gear sets
ZO_CreateStringId("FURYSARMORY_WEAR_PUTS_THESE_PIECES_ON_AND", "Wear puts these pieces on and leaves the rest of what you have on alone. Double-click the set to wear it.") -- set hover tip | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_PIECES_ARE_LOOKED_FOR_ON_YOU", "|c8A86B0Pieces are looked for on you and in your bag. To use your bank and storage chests too, turn on Fury's Armory Toolset settings > Gear storage.|r") -- set hover tip | wraps | gear storage
ZO_CreateStringId("FURYSARMORY_HAS_NO_SETS_WITH_PIECES_PRESS", " has no sets with pieces. Press Edit and pick its sets.") -- fragment: chat group name .. X | no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_OF_ITS_SETS_DELETED_SO_THOSE", "<<1>>: <<2>> of its sets <<3>> deleted, so those slots are left as they are.") -- chat line; <<1>> group, <<2>> count, <<3>> was/were word | no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_WAS", "was") -- verb inside <<3>> (singular) of N of its sets X deleted | short | gear set groups
ZO_CreateStringId("FURYSARMORY_WERE", "were") -- verb inside <<3>> (plural) of N of its sets X deleted | short | gear set groups
ZO_CreateStringId("FURYSARMORY_SET_DELETED", "|cFF6B86set deleted|r") -- stand-in name for a deleted set in group lists | ~20 chars | gear set groups
ZO_CreateStringId("FURYSARMORY_LGT", "Lgt") -- short armor weight in auto set names like Slimecraw Med Dev | ~4 chars | armor weight
ZO_CreateStringId("FURYSARMORY_MED", "Med") -- short armor weight in auto set names like Slimecraw Med Dev | ~4 chars | armor weight
ZO_CreateStringId("FURYSARMORY_HVY", "Hvy") -- short armor weight in auto set names like Slimecraw Med Dev | ~4 chars | armor weight
ZO_CreateStringId("FURYSARMORY_BLOOD", "Blood") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_CHARGED", "Charged") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_DEC", "Dec") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_DEF", "Def") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_DIV", "Div") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_IMPEN", "Impen") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_INF", "Inf") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_INTR", "Intr") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_INVIG", "Invig") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_NIRN", "Nirn") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_ORN", "Orn") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_POW", "Pow") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_PREC", "Prec") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_PROT", "Prot") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_REINF", "Reinf") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_SHARP", "Sharp") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_TRAIN", "Train") -- short trait in auto set names like Slimecraw Med Dev; only matched on English trait names | ~6 chars | gear traits
ZO_CreateStringId("FURYSARMORY_NO_SET_PIECES_ON_YOU_NOTHING", "No set pieces on you: nothing to make.") -- chat line | no limit | gear sets made from worn gear
ZO_CreateStringId("FURYSARMORY_FROM_WHAT_I_WEAR_NEW_SET", "From what I wear: <<1>> new set(s), <<2>> already saved. The group <<3>> already holds them.") -- chat line, <<1>>/<<2>> counts, <<3>> group name | no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_GROUP", "Group <<1>>") -- default group name, <<1>> = number | short, list row | gear set groups
ZO_CreateStringId("FURYSARMORY_FROM_WHAT_I_WEAR_NEW_SET_2", "From what I wear: <<1>> new set(s), <<2>> already saved, all in the new group <<3>>.") -- chat line, <<1>>/<<2>> counts, <<3>> group name | no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_SET_2", "|c5CC2FFSet <<1>>: <<2>> (<<3>>)|r") -- side panel line: Set <<1>> number, <<2>> set name, <<3>> type | wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_SET_SET_DELETED_2", "|c5CC2FFSet <<1>>:|r |cFF6B86set deleted|r") -- side panel line, <<1>> = set number in group | wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_WEAR_PUTS_EVERY_SET_OF_THE", "Wear puts every set of the group on in one go and leaves the other slots alone. Double-click the group to wear it.") -- side panel help text under a group | wraps, no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_SET_3", "Set") -- column header in the sets list | w 250 px | gear sets
ZO_CreateStringId("FURYSARMORY_THE_NAME_THE_WORN_GEAR_MARK", "The name. The worn-gear mark in front: all of it is on now.") -- column header tooltip | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_TYPE_2", "Type") -- column header in the sets list | very tight, w 104 px, ~10 chars | gear set type
ZO_CreateStringId("FURYSARMORY_A_SET_ARMOR_JEWELRY_MONSTER_OR", "A set: Armor, Jewelry, Monster or Custom (the slots it holds). A group: how many sets it holds.") -- column header tooltip | wraps | gear set type
ZO_CreateStringId("FURYSARMORY_WHERE_IT_IS", "Where it is") -- column header in the sets list | tight, ~12 chars | where gear pieces are stored
ZO_CreateStringId("FURYSARMORY_WHERE_ITS_PIECES_ARE_NOW_YOUR", "Where its pieces are now. Your bank and storage chests are only looked at with Gear storage on.") -- column header tooltip | wraps | gear storage bank
ZO_CreateStringId("FURYSARMORY_GROUPS", "Groups\n\n") -- side panel heading, joined with the 3 help texts after it | one line | gear set groups
ZO_CreateStringId("FURYSARMORY_A_GROUP_IS_A_LIST_OF", "A group is a list of gear sets under a name: Set 1, Set 2 and so on. Wear puts all of them on in one go, with one set check for the whole outfit. Groups are the same on all your characters.\n\n") -- side panel help paragraph | wraps, no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_TO_START_PUT_ON_THE_GEAR", "To start: put on the gear you want, press New group, press From what I wear, name it and save. Or add the sets yourself.\n\n") -- side panel help paragraph, names buttons New group and From what I wear | wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_A_GROUP_POINTS_AT_YOUR_GEAR", "A group points at your gear sets. Change a set and every group that holds it follows.") -- side panel help paragraph | wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_GEAR_SETS_3", "Gear sets\n\n") -- side panel heading, joined with help texts after it | one line | gear sets
ZO_CreateStringId("FURYSARMORY_A_GEAR_SET_IS_A_NAME", "A gear set is a name and the pieces for the slots you tick: Armor, Jewelry, Monster, or Custom (any 1 to 14 slots). Gear sets are one list for all your characters; each one uses its own copies of the pieces.\n\n") -- side panel help paragraph | wraps, no limit | gear sets and equipment slots
ZO_CreateStringId("FURYSARMORY_TO_START_PRESS_NEW_SET_PICK", "To start: press New set, pick Armor, Jewelry or Monster (or tick the slots), then pick a piece. The other slots fill in with pieces of the same set you own, and you can change any of them.\n\n") -- side panel help paragraph, names button New set | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_A_VARIATION_CAN_HOLD_GEAR_SETS", "A variation can hold gear sets too: pick it on the Variations tab and press Gear sets under it.\n\n") -- side panel help paragraph, names Variations tab | wraps | gear sets in variations
ZO_CreateStringId("FURYSARMORY_DOUBLE_CLICK_A_SET_TO_WEAR", "Double-click a set to wear it. A set check runs first, before anything moves.\n\n") -- side panel help paragraph | wraps | wearing gear sets
ZO_CreateStringId("FURYSARMORY_DPS_HEAL_AND_TANK_ARE_ONLY", "DPS, Heal and Tank are only tags to keep the list in order.") -- side panel help paragraph | wraps | role tags on sets
ZO_CreateStringId("FURYSARMORY_NEW_GROUP", "New group") -- toolbar button text and editor window title | tight, Fury button (shrinks to 13) | gear set groups
ZO_CreateStringId("FURYSARMORY_NEW_SET", "New set") -- toolbar button text and editor title | tight, Fury button (shrinks to 13) | gear sets
ZO_CreateStringId("FURYSARMORY_NONE_2", "None") -- drop-down choice (no mythic item) | tight, ~8 chars | mythic item
ZO_CreateStringId("FURYSARMORY_MYTHIC", "Mythic: ") -- drop-down prefix, followed by item name | tight, ~10 chars | mythic item
ZO_CreateStringId("FURYSARMORY_THE_MYTHIC_YOU_WEAR_PICKED_ON", "The mythic you wear, picked on its own: it goes over any gear set, in its own slot. None puts the piece of your gear set for that slot back.") -- drop-down tooltip | wraps | mythic item slot
ZO_CreateStringId("FURYSARMORY_SET_4", "set") -- word after a count (1 set) in chat/hints | short | gear sets
ZO_CreateStringId("FURYSARMORY_SETS", "sets") -- word after a count (2 sets) in chat/hints | short | gear sets
ZO_CreateStringId("FURYSARMORY_GROUP_2", "group") -- word after a count (1 group) in list hint and footer | short | gear set groups
ZO_CreateStringId("FURYSARMORY_GROUPS_2", "groups") -- word after a count (2 groups) in list hint and footer | short | gear set groups
ZO_CreateStringId("FURYSARMORY_NO_TAG", "No tag") -- group heading in the list (no DPS/Heal/Tank tag) | one line, ~30 chars | gear sets
ZO_CreateStringId("FURYSARMORY_ALL", "All") -- drop-down choice in the type filter | tight, ~8 chars | gear set type filter
ZO_CreateStringId("FURYSARMORY_SHOW_ONLY_ONE_TYPE_OF_SET", "Show only one type of set: Armor, Custom, Jewelry or Monster.") -- drop-down tooltip | wraps | gear set type filter
ZO_CreateStringId("FURYSARMORY_THE_SAME_ON_ALL_YOUR_CHARACTERS", "<<1>> <<2>>, the same on all your characters.  <<3>>") -- footer line under list: <<1>> count, <<2>> noun, <<3>> on-now text | one line, ~90 chars | gear sets
ZO_CreateStringId("FURYSARMORY_GEAR_SET", "gear set") -- noun after count in footer (1 gear set) | short | gear sets
ZO_CreateStringId("FURYSARMORY_GEAR_SETS_4", "gear sets") -- noun after count in footer (2 gear sets) | short | gear sets
ZO_CreateStringId("FURYSARMORY_ON_NOW_2", "On now: ") -- footer fragment, followed by list of names | short | worn gear sets
ZO_CreateStringId("FURYSARMORY_CLICK_A_ROW_TO_SEE_IT", "Click a row to see it, double-click to wear it.") -- footer hint under list | one line, ~50 chars | gear sets list
ZO_CreateStringId("FURYSARMORY_SETS_2", "Sets: ") -- row tooltip line prefix, followed by set names | wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_PIECES_3", "Pieces: <<1>>") -- row tooltip line, <<1>> = piece count | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_ALL_OF_IT_IS_ON_NOW", "All of it is on now.") -- row tooltip line | wraps | worn gear sets
ZO_CreateStringId("FURYSARMORY_DOUBLE_CLICK_TO_WEAR_IT", "Double-click to wear it.") -- row tooltip line | wraps | wearing gear sets
ZO_CreateStringId("FURYSARMORY_DELETE_THE_GROUP", "Delete the group ") -- fragment: X .. group name .. Y in confirm dialog (see next id) | wraps | deleting a group
ZO_CreateStringId("FURYSARMORY_ITS_GEAR_SETS_STAY_THIS_CAN", "? Its gear sets stay. This can't be undone.") -- fragment: X .. group name .. Y in confirm dialog (see previous id) | wraps | deleting a group
ZO_CreateStringId("FURYSARMORY_DELETED_THE_GROUP", "Deleted the group ") -- chat line fragment, followed by group name and a period | no limit | deleting a group
ZO_CreateStringId("FURYSARMORY_GROUP_3", " (group)") -- suffix after a group name in a list of names | short | gear set groups
ZO_CreateStringId("FURYSARMORY_DELETE_THE_GEAR_SET", "Delete the gear set ") -- fragment: X .. set name .. Y in confirm dialog (see next id) | wraps | deleting a gear set
ZO_CreateStringId("FURYSARMORY_FOR_ALL_YOUR_CHARACTERS_ITS_PIECES", " for all your characters? Its pieces stay where they are. This can't be undone.") -- fragment: X .. set name .. Y in confirm dialog (see previous id) | wraps | deleting a gear set
ZO_CreateStringId("FURYSARMORY_IT_LEAVES", "\n\nIt leaves: ") -- fragment in delete dialog: X .. list of groups/variations .. Y (next id) | wraps | deleting a gear set
ZO_CreateStringId("FURYSARMORY_VARIATIONS_ON_YOUR_OTHER_CHARACTERS_DROP", ". Variations on your other characters drop it too.") -- fragment ending the delete dialog after the list of names | wraps | deleting a gear set
ZO_CreateStringId("FURYSARMORY_DELETED_THE_GEAR_SET", "Deleted the gear set ") -- chat line fragment, followed by set name and a period | no limit | deleting a gear set
ZO_CreateStringId("FURYSARMORY_WEAR", "Wear") -- button in the bank side window, 150 px | ~14 chars, font shrinks | wear gear
ZO_CreateStringId("FURYSARMORY_PUTS_THE_PICKED_SET_S_PIECES", "Puts the picked set's pieces on (a group: every set of it, in one go) and leaves the rest of what you have on alone. A set check runs first, before anything moves. With Gear storage on, pieces come out of your open bank and the ones they replace go back in.") -- tooltip of the Wear button | wraps | wearing gear sets, bank
ZO_CreateStringId("FURYSARMORY_GEAR_SETS_MAKES_A_NEW_SET", "Gear sets: makes a new set (a name, its slots and a piece for each). Groups: makes a new group (a name and a list of gear sets).") -- tooltip of the New button | wraps | gear sets and groups
ZO_CreateStringId("FURYSARMORY_EDIT", "Edit") -- toolbar button | tight, Fury button (shrinks to 13) | gear sets
ZO_CreateStringId("FURYSARMORY_CHANGES_THE_PICKED_SET_NAME_TAGS", "Changes the picked set (name, tags, pieces) or the picked group (name, tags, sets).") -- tooltip of the Edit button | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_DELETES_THE_PICKED_SET_OR_GROUP", "Deletes the picked set or group. Pieces stay where they are, and deleting a group leaves its sets.") -- tooltip of the Delete button | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_MAKES_A_GEAR_SET_FOR_EVERY_2", "Makes a gear set for every set you have on (skipping the ones already saved) and puts them all in one group, ready to wear on any character.") -- tooltip of the From what I wear button | wraps | gear sets from worn gear
ZO_CreateStringId("FURYSARMORY_YOUR_VARIATIONS_SKILLS_BARS_ATTRIBUTES_GEAR", "Your variations: skills, bars, attributes, gear and champion bar, loaded as one.") -- tab tooltip (Variations tab) | wraps | builds
ZO_CreateStringId("FURYSARMORY_YOUR_GEAR_SETS_THE_SAME_ON", "Your gear sets, the same on all your characters: worn over any variation, or held by a variation.") -- tab tooltip (Gear sets tab) | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_GROUPS_3", "Groups") -- drop-down choice in the bank side window | ~25 chars | groups of gear sets
ZO_CreateStringId("FURYSARMORY_GROUPS_OF_GEAR_SETS_WORN_IN", "Groups of gear sets, worn in one go.") -- tab tooltip (Groups tab) | wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_TYPE_PART_OF_A_SET_S", "Type part of a set's name, type, tag or where it is to show only those.") -- search box tooltip | wraps | gear sets list filter
ZO_CreateStringId("FURYSARMORY_OF_14_SLOTS_TICKED", "<<1>> of 14 slots ticked") -- label in the Edit gear set window; <<1>> count | ~25 chars | gear set slots
ZO_CreateStringId("FURYSARMORY_USED_BY_2", "|c8A86B0Used by ") -- fragment: colored status X .. set name (slot taken by another set) | ~20 chars | gear set slots
ZO_CreateStringId("FURYSARMORY_THE_OTHER_HAND_HOLDS_IT", "|c8A86B0(the other hand holds it)|r") -- slot row button text when a two-hander blocks the off hand | ~25 chars, Fury button | gear set slots
ZO_CreateStringId("FURYSARMORY_TWO_HANDED", "|c8A86B0Two-handed|r") -- status label beside a slot row in the Edit gear set window | ~20 chars | gear sets
ZO_CreateStringId("FURYSARMORY_FILLED_IN", "|c5CC2FFFilled in|r") -- status label beside a slot row in the Edit gear set window | ~20 chars | gear sets
ZO_CreateStringId("FURYSARMORY_YOU_PICKED", "|c5EE6A0You picked|r") -- status label beside a slot row in the Edit gear set window | ~20 chars | gear sets
ZO_CreateStringId("FURYSARMORY_PICK_A_PIECE", "|c8A86B0Pick a piece|r") -- slot row button text in the Edit gear set window | ~25 chars, Fury button | gear set slots
ZO_CreateStringId("FURYSARMORY_NONE_OWNED", "|cFFC857None owned|r") -- status label beside a slot row in the Edit gear set window | ~20 chars | gear sets
ZO_CreateStringId("FURYSARMORY_STEP_1_PRESS_ARMOR_JEWELRY_OR", "|cFFC857Step 1: press Armor, Jewelry or Monster, or tick the slots yourself (Custom: any 1 to 14, for example only Feet for a mythic boot).|r") -- guide note under the slot rows, Edit gear set window | wraps, no limit | gear sets
ZO_CreateStringId("FURYSARMORY_STEP_2_PICK_ONE_PIECE_AND", "Step 2: pick one piece and the other ticked slots fill in with pieces of the same set you own. Change any of them as you like. \"None owned\": you own no piece of that set for the slot.") -- guide note under the slot rows, Edit gear set window | wraps, no limit | gear sets
ZO_CreateStringId("FURYSARMORY_ONLY_ONE_MYTHIC_IN_A_SET", "Only one mythic in a set: ") -- fragment: alert X .. item name .. is in .. slot name | no limit | mythic items
ZO_CreateStringId("FURYSARMORY_IS_IN", " is in ") -- fragment: item name .. X .. slot name (alert) | no limit | mythic items
ZO_CreateStringId("FURYSARMORY_A_TWO_HANDED_WEAPON_IS_IN", "A two-handed weapon is in the main hand") -- disabled entry in a right-click piece menu | ~40 chars | weapons
ZO_CreateStringId("FURYSARMORY_MORE_TYPE_PART_OF_THE_NAME", "<<1>> more. Type part of the name in Find a piece.") -- last entry in a piece menu; <<1>> count; Find a piece is the search box caption | ~50 chars | gear sets
ZO_CreateStringId("FURYSARMORY_NOTHING_YOU_OWN_FITS_HERE_WITH", "Nothing you own fits here with that in its name") -- disabled entry in a piece menu | ~50 chars | gear sets
ZO_CreateStringId("FURYSARMORY_NOTHING_YOU_OWN_FITS_HERE", "Nothing you own fits here") -- disabled entry in a piece menu | ~50 chars | gear sets
ZO_CreateStringId("FURYSARMORY_PICK_AT_LEAST_ONE_PIECE_FIRST", "Pick at least one piece first.") -- chat line | no limit | gear set save
ZO_CreateStringId("FURYSARMORY_THERE_IS_ALREADY_A_GEAR_SET", "There is already a gear set called ") -- fragment: chat X .. set name .. Type another name | no limit | gear set save
ZO_CreateStringId("FURYSARMORY_TYPE_ANOTHER_NAME", ". Type another name.") -- fragment: chat There is already a .. called .. name .. X | no limit | naming
ZO_CreateStringId("FURYSARMORY_SAVED_THE_GEAR_SET", "Saved the gear set ") -- fragment: chat X .. set name .. (kind). | no limit | gear set save
ZO_CreateStringId("FURYSARMORY_FILLS_IN_WHEN_YOU_PICK_A", "Fills in when you pick a piece") -- grey placeholder inside the name box | ~35 chars | gear set name
ZO_CreateStringId("FURYSARMORY_THE_SET_S_NAME_FOR_EXAMPLE", "The set's name, for example \"Pearlescent Ward\". Left empty, it is named after the set most of its pieces belong to.") -- hover tip on the name box | wraps | gear set name
ZO_CreateStringId("FURYSARMORY_TICK_TO_MAKE", "Tick to make ") -- fragment: tip X .. slot name .. part of this set, untick | wraps | gear set slots
ZO_CreateStringId("FURYSARMORY_PART_OF_THIS_SET_UNTICK_TO", " part of this set, untick to leave it out. A set's slots can't be shared with an earlier set of the same variation or group.") -- fragment: Tick to make .. slot name .. X (hover tip) | wraps | gear set slots
ZO_CreateStringId("FURYSARMORY_WHERE_IT_IS_2", "\nWhere it is: ") -- fragment: tip item text .. X .. location .. Click to pick | wraps | gear set slots
ZO_CreateStringId("FURYSARMORY_CLICK_TO_PICK_ANOTHER_PIECE", "\nClick to pick another piece.") -- fragment: end of slot button hover tip | wraps | gear set slots
ZO_CreateStringId("FURYSARMORY_CLICK_TO_PICK_A_PIECE_FOR", "Click to pick a piece for this slot from what you own.") -- slot button hover tip | wraps | gear set slots
ZO_CreateStringId("FURYSARMORY_TICKS_CHEST_HANDS_WAIST_LEGS_AND", "Ticks chest, hands, waist, legs and feet.") -- hover tip of the Armor kind button | wraps | gear set slots
ZO_CreateStringId("FURYSARMORY_TICKS_NECK_BOTH_RINGS_THE_FRONT", "Ticks neck, both rings, the front bar weapons and the back bar weapons. Untick the back bar if this set doesn't go there.") -- hover tip of the Jewelry kind button | wraps | gear set slots
ZO_CreateStringId("FURYSARMORY_TICKS_HEAD_AND_SHOULDERS", "Ticks head and shoulders.") -- hover tip of the Monster kind button | wraps | gear set slots
ZO_CreateStringId("FURYSARMORY_UNTICKS_EVERY_SLOT_TICK_THE_ONES", "Unticks every slot: tick the ones you want, 1 to 14 (for example only Feet for a mythic boot).") -- hover tip of the Custom kind button | wraps | gear set slots
ZO_CreateStringId("FURYSARMORY_NAME", "Name") -- label left of a name edit box | tight, ~10 chars | variations and set groups
ZO_CreateStringId("FURYSARMORY_SLOTS", "Slots") -- caption left of the kind buttons | tight, 92 px, ~11 chars | gear set slots
ZO_CreateStringId("FURYSARMORY_TAGS_2", "Tags") -- caption left of tag checkboxes (DPS, Healer, Tank) | tight, ~12 chars | gear set groups
ZO_CreateStringId("FURYSARMORY_LISTS_THE_SET_UNDER", "Lists the set under ") -- fragment: tip X .. tag word .. on the Gear sets page | wraps | gear set tags
ZO_CreateStringId("FURYSARMORY_ON_THE_GEAR_SETS_PAGE_ONLY", " on the Gear sets page. Only a tag to keep the list in order: tick any, several or none.") -- fragment: Lists the set under .. tag word .. X (hover tip) | wraps | gear set tags
ZO_CreateStringId("FURYSARMORY_FIND_A_PIECE", "Find a piece") -- caption left of the search box | 160 px, ~20 chars | gear set piece search
ZO_CreateStringId("FURYSARMORY_PART_OF_A_PIECE_OR_SET", "Part of a piece or set name") -- grey placeholder in the search box | 360 px, ~45 chars | gear set piece search
ZO_CreateStringId("FURYSARMORY_TYPE_PART_OF_A_PIECE_S", "Type part of a piece's or a set's name. Until you pick a piece, the slots tick for what you find, and the slot buttons list only the pieces with that name.") -- hover tip of the search box | wraps | gear set piece search
ZO_CreateStringId("FURYSARMORY_FILL_FROM_WHAT_I_WEAR", "Fill from what I wear") -- button, Edit gear set window | 200 px, ~25 chars (font shrinks to 13) | gear sets
ZO_CreateStringId("FURYSARMORY_PUTS_THE_PIECE_YOU_WEAR_NOW", "Puts the piece you wear now into every ticked slot of this set.") -- hover tip in the Edit gear set window | wraps, no limit | gear sets
ZO_CreateStringId("FURYSARMORY_CANCEL", "Cancel") -- Fury button (110 px) | ~13 chars, font shrinks | generic
ZO_CreateStringId("FURYSARMORY_CLOSES_WITHOUT_SAVING", "Closes without saving.") -- hover tip of the Cancel button | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_SAVE", "Save") -- Fury main button (100-110 px) | tight, ~12 chars, font shrinks | gear set groups
ZO_CreateStringId("FURYSARMORY_SAVES_THE_SET_FOR_ALL_YOUR", "Saves the set for all your characters. Nothing is put on: press Wear on the Gear sets page for that.") -- hover tip of the Save button | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_SAVED_IN_THIS_SET", "saved in this set") -- location text shown after Where it is: in a tip | short | gear sets
ZO_CreateStringId("FURYSARMORY_EDIT_GEAR_SET", "Edit gear set") -- window title | one line, ~35 chars | gear sets
ZO_CreateStringId("FURYSARMORY_NEW_GEAR_SET", "New gear set") -- window title | one line, ~35 chars | gear sets
ZO_CreateStringId("FURYSARMORY_SET_5", "Set <<1>>") -- row label in the group editor: Set 1, Set 2 | tight, ~8 chars | gear sets
ZO_CreateStringId("FURYSARMORY_NO_GEAR_SETS_YET_ADD_SET", "No gear sets yet. Add set picks a saved set, New set makes one, From what I wear finds the sets you have on.") -- note in the empty group editor, names three buttons | wraps | gear sets
ZO_CreateStringId("FURYSARMORY_ON_LOAD_THESE_SETS_GO_ON", "On load, these sets go on over the variation's saved gear; the slots no set has keep the saved gear. A set can't take a slot an earlier set has, and only one set may hold a mythic.") -- note in the group editor | wraps, no limit | gear sets, mythic items
ZO_CreateStringId("FURYSARMORY_WEAR_PUTS_EVERY_SET_ON_IN", "Wear puts every set on in one go. A set can't take a slot an earlier set has, and only one set may hold a mythic.") -- note in the group editor | wraps, no limit | gear sets, mythic items
ZO_CreateStringId("FURYSARMORY_CAN_T_BE_ADDED", " can't be added: ") -- fragment: alert set name .. X .. problem .. Nothing was added | no limit | gear sets
ZO_CreateStringId("FURYSARMORY_NOTHING_WAS_ADDED", " Nothing was added.") -- fragment: alert, last part, see Can not be added | no limit | gear sets
ZO_CreateStringId("FURYSARMORY_MORE_TYPE_PART_OF_THE_NAME_2", "<<1>> more. Type part of the name in the search box.") -- last item of a long drop-down menu | ~45 chars | gear set search
ZO_CreateStringId("FURYSARMORY_NO_GEAR_SET_WITH_THAT_IN", "No gear set with that in its name") -- menu item when the search finds nothing | ~40 chars | gear set search
ZO_CreateStringId("FURYSARMORY_NO_GEAR_SETS_YET_PRESS_NEW", "No gear sets yet: press New set") -- menu item when there are no sets | ~40 chars | gear sets
ZO_CreateStringId("FURYSARMORY_SET_6", "Set <<1>>: <<2>>") -- greyed-out reason in a menu: taken by Set N: name | ~40 chars | gear sets
ZO_CreateStringId("FURYSARMORY_FROM_WHAT_YOU_WEAR_MADE_NEW", "From what you wear: <<1>> <<2>> (<<3>> made new, <<4>> already saved).") -- chat line, <<2>> is the word set or sets | no limit | gear sets
ZO_CreateStringId("FURYSARMORY_GEAR_3", "<<1>>: <<2>> gear <<3>>.") -- chat line: variation name: N gear set(s), <<3>> is the word set or sets | no limit | gear sets
ZO_CreateStringId("FURYSARMORY_PICK_AT_LEAST_ONE_GEAR_SET", "Pick at least one gear set first.") -- chat line | no limit | gear sets
ZO_CreateStringId("FURYSARMORY_THERE_IS_ALREADY_A_GROUP_CALLED", "There is already a group called ") -- fragment: chat X .. name .. Type another name (group = group of gear sets) | no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_SAVED_THE_GROUP", "Saved the group ") -- fragment: chat X .. group name .. period | no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_FILLS_IN_WHEN_YOU_ADD_A", "Fills in when you add a set") -- grey hint in the empty name box | ~35 chars | gear set groups
ZO_CreateStringId("FURYSARMORY_THE_GROUP_S_NAME", "The group's name.") -- tooltip on the name box | no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_REMOVE", "Remove") -- Fury button per row (90 px) | tight, ~11 chars, font shrinks | gear sets
ZO_CreateStringId("FURYSARMORY_TAKES_THIS_SET_OUT_OF_THE", "Takes this set out of the list (the set itself stays saved). Its slots are free again for the sets after it.") -- tooltip on Remove | wraps, no limit | gear sets
ZO_CreateStringId("FURYSARMORY_LISTS_THE_GROUP_UNDER", "Lists the group under ") -- fragment: tooltip X .. tag name (DPS/Healer/Tank) .. on the Groups tab | no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_ON_THE_GROUPS_TAB_ONLY_A", " on the Groups tab. Only a tag to keep the list in order.") -- fragment: tooltip Lists the group under .. tag name .. X | no limit | gear set groups
ZO_CreateStringId("FURYSARMORY_GEAR_SETS_ARE_ONE_LIST_FOR", "Gear sets are one list for all your characters. Each one uses this character's own copies of the pieces.") -- intro text at the top of the group editor | wraps | gear sets, account wide
ZO_CreateStringId("FURYSARMORY_SEARCH_SETS", "Search sets") -- grey placeholder in a search box (220 px) | ~25 chars | gear set search
ZO_CreateStringId("FURYSARMORY_TYPE_PART_OF_A_SET_S_2", "Type part of a set's name to narrow the Add set list.") -- tooltip on the search box | wraps, no limit | gear set search
ZO_CreateStringId("FURYSARMORY_ADD_SET", "Add set") -- Fury button (130 px) | ~16 chars, font shrinks | gear sets
ZO_CreateStringId("FURYSARMORY_LISTS_EVERY_GEAR_SET_A_TO", "Lists every gear set A to Z (narrowed by the search box). Greyed out: it needs a slot an earlier set has, or it holds a second mythic.") -- tooltip on Add set | wraps, no limit | gear sets, mythic items
ZO_CreateStringId("FURYSARMORY_MAKES_A_NEW_GEAR_SET_THE", "Makes a new gear set. The slots the sets above use are greyed out in the editor, and the set joins this list when you save it.") -- tooltip on New set | wraps, no limit | gear sets
ZO_CreateStringId("FURYSARMORY_FINDS_THE_SETS_YOU_HAVE_ON", "Finds the sets you have on: your worn pieces by the game set they belong to (a mythic is its own set). A saved set with the same pieces is used; the others are made and saved for you. The list becomes those sets, most pieces first.") -- tooltip on From what I wear | wraps, no limit | gear sets, mythic items
ZO_CreateStringId("FURYSARMORY_CLOSES_WITHOUT_SAVING_THE_LIST_SETS", "Closes without saving the list. Sets made here stay saved.") -- tooltip on Cancel | wraps, no limit | gear sets
ZO_CreateStringId("FURYSARMORY_SAVES_THE_LIST_NOTHING_IS_PUT", "Saves the list. Nothing is put on now.") -- tooltip on Save | wraps, no limit | gear sets
ZO_CreateStringId("FURYSARMORY_EDIT_GROUP", "Edit group") -- window title | one line, ~30 chars | gear set groups
ZO_CreateStringId("FURYSARMORY_GEAR_SETS_5", "Gear sets: ") -- fragment: window title X .. variation name | one line ~40 chars | gear sets
ZO_CreateStringId("FURYSARMORY_BUILD", "Build") -- part column in armory backup export (tab, value) | no limit, plain | armory backup
ZO_CreateStringId("FURYSARMORY_CURSE_2", "Curse") -- step name in load checklist row | tight, ~16 chars (guess) | load checklist and backup export part
ZO_CreateStringId("FURYSARMORY_MUNDUS_2", "Mundus") -- step name in load checklist row | tight, ~16 chars (guess) | load checklist and row label
ZO_CreateStringId("FURYSARMORY_SKILL_POINTS_3", "Skill points") -- part column in armory backup export (tab, value) | no limit, plain | armory backup
ZO_CreateStringId("FURYSARMORY_POINTS", " points") -- fragment: champion tree name .. X, export part column | no limit | armory backup
ZO_CreateStringId("FURYSARMORY_CHAMPION_BAR_4", "Champion bar ") -- fragment: X .. slot number, export part column | no limit | armory backup
ZO_CreateStringId("FURYSARMORY_OUTFIT_2", "Outfit") -- part column in armory backup export (tab, value) | no limit, plain | armory backup
ZO_CreateStringId("FURYSARMORY_SELECT_ALL", "Select all") -- button in backup copy window | Fury button, font shrinks | copy text
ZO_CreateStringId("FURYSARMORY_SELECTS_ALL_THE_TEXT_THEN_PRESS", "Selects all the text. Then press Ctrl+C to copy it.") -- hover tip on a button | long, wraps | copy text
ZO_CreateStringId("FURYSARMORY_CLOSE", "Close") -- button at window bottom | Fury button, font shrinks | windows
ZO_CreateStringId("FURYSARMORY_CLOSES_THIS_WINDOW", "Closes this window.") -- hover tip on a button | long, wraps | windows
ZO_CreateStringId("FURYSARMORY_NEXT_PAGE_ALL_BUILDS_FIRST_THEN", "Next page: all builds first, then one build at a time.") -- hover tip on arrow button | long, wraps | armory backup pages
ZO_CreateStringId("FURYSARMORY_PAGE_BEFORE_THIS_ONE", "Page before this one.") -- hover tip on arrow button | long, wraps | armory backup pages
ZO_CreateStringId("FURYSARMORY_NO_ARMORY_BACKUP_YET_PRESS_BACK", "No armory backup yet. Press Back up armory first.") -- chat line, names the Back up armory button | no limit | armory backup
ZO_CreateStringId("FURYSARMORY_ARMORY_BACKUP_FIRST_COPY", "Armory backup (first copy)") -- window title | one line, ~35 chars | armory backup
ZO_CreateStringId("FURYSARMORY_ARMORY_BACKUP_LATEST", "Armory backup (latest)") -- window title | one line, ~35 chars | armory backup
ZO_CreateStringId("FURYSARMORY_SAVED_ON_THE_FIRST_PAGE_HOLDS", "Saved <<1>> on <<2>>. The first page holds all builds; the arrows at the bottom show one build at a time. Press Select all, then Ctrl+C. Each line is part and value with a tab between them, so it pastes into two spreadsheet columns.") -- hint text in window, <<1>> = date and time, <<2>> = character name | wraps | armory backup
ZO_CreateStringId("FURYSARMORY_ALL_BUILDS", "All <<1>> builds") -- page label between arrows, <<1>> = count | tight, ~20 chars | armory backup pages
ZO_CreateStringId("FURYSARMORY_BUILD_OF", "Build <<1>> of <<2>>") -- page label between arrows | tight, ~20 chars | armory backup pages
ZO_CreateStringId("FURYSARMORY_NO_SET", "No set") -- gear piece description part when no set | short | ESO-Hub gear
ZO_CreateStringId("FURYSARMORY_PERFECTED_OR_NOT", "perfected or not") -- short reason in near match list | short | ESO-Hub gear sets
ZO_CreateStringId("FURYSARMORY_OTHER_WEAPON", "other weapon") -- short reason in near match list | short | ESO-Hub gear
ZO_CreateStringId("FURYSARMORY_OTHER_WEIGHT", "other weight") -- short reason in near match list (armor weight) | short | ESO-Hub gear
ZO_CreateStringId("FURYSARMORY_OTHER_TRAIT", "other trait") -- short reason in near match list (item trait) | short | ESO-Hub gear
ZO_CreateStringId("FURYSARMORY_OTHER_ENCHANT", "other enchant") -- short reason in near match list | short | ESO-Hub gear
ZO_CreateStringId("FURYSARMORY_CLOSE_MATCHES_USED", "Close matches used: ") -- fragment: X .. list .. period, import notes | no limit | ESO-Hub gear
ZO_CreateStringId("FURYSARMORY_NO_PIECE_FOUND_FOR", "No piece found for: ") -- fragment: X .. slot list .. left as it is | no limit | ESO-Hub gear
ZO_CreateStringId("FURYSARMORY_LEFT_AS_IT_IS", " (left as it is).") -- fragment: chat note No piece found for .. list .. X | no limit | ESO-Hub import, gear
ZO_CreateStringId("FURYSARMORY_THAT_ISN_T_AN_ESO_HUB", "That isn't an ESO-Hub build. On ESO-Hub press Copy to Clipboard under Addon Export, then paste it here.") -- error line under the paste box (ESO-Hub button names stay English) | wraps, long ok | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_SKILL_LINE", " (skill line)") -- fragment: skill line name .. X, in a skipped list | no limit | ESO-Hub import, skills
ZO_CreateStringId("FURYSARMORY_CLASS_SKILL_YOU_CAN_T_USE", " (class skill you can't use)") -- fragment: skill name .. X, in a skipped list | no limit | ESO-Hub import, subclassing
ZO_CreateStringId("FURYSARMORY_SKILL_LINE_NOT_UNLOCKED", " (skill line not unlocked)") -- fragment: skill name .. X, in a skipped list | no limit | ESO-Hub import, skills
ZO_CreateStringId("FURYSARMORY_NOT_FOUND_2", " (not found)") -- fragment: skill name .. X, in a skipped list | no limit | ESO-Hub import, skills
ZO_CreateStringId("FURYSARMORY_FROM_ESO_HUB_NOTHING_ON_YOUR", " from ESO-Hub. Nothing on your character changes until you load it.") -- fragment: chat Saved .. name .. X | no limit | ESO-Hub import, variations
ZO_CreateStringId("FURYSARMORY_FOR_ESO_HUB", " for ESO-Hub") -- fragment: copy window title, variation name .. X | one line ~40 chars | ESO-Hub export
ZO_CreateStringId("FURYSARMORY_THE_BUILD_AS_ESO_HUB_S", "The build as ESO-Hub's addon string. Press Select all, then Ctrl+C.") -- copy window help text above the text box | wraps | ESO-Hub export
ZO_CreateStringId("FURYSARMORY_IMPORT_A_BUILD_FROM_ESO_HUB_2", "Import a build from ESO-Hub...") -- context menu item of the ESO-Hub button | ~40 chars | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_A_VARIATION", "a variation") -- fragment: stands in for the name in Copy X as ESO-Hub text menu items | short | variations
ZO_CreateStringId("FURYSARMORY_PICK_A_VARIATION_IN_THE_LIST", "Pick a variation in the list first, then use the ESO-Hub button.") -- chat line | no limit | ESO-Hub export, variations
ZO_CreateStringId("FURYSARMORY_COPY", "Copy ") -- fragment: menu item X .. variation name .. as ESO-Hub text | ~45 chars total | ESO-Hub export
ZO_CreateStringId("FURYSARMORY_AS_ESO_HUB_TEXT", " as ESO-Hub text") -- fragment: menu item Copy .. variation name .. X | ~45 chars total | ESO-Hub export
ZO_CreateStringId("FURYSARMORY_OPEN", "Open ") -- fragment: menu item X .. variation name .. on ESO-Hub (opens website) | ~45 chars total | ESO-Hub
ZO_CreateStringId("FURYSARMORY_ON_ESO_HUB", " on ESO-Hub") -- fragment: menu item Open .. variation name .. X | ~45 chars total | ESO-Hub
ZO_CreateStringId("FURYSARMORY_MATCHES_YOU", "Matches you") -- ESO-Hub import window, summary table status column (green) | tight, ~16 chars | character class
ZO_CreateStringId("FURYSARMORY_NOT_YOUR_CLASS", "Not your class") -- ESO-Hub import window, summary table status column (orange) | tight, ~18 chars | character class
ZO_CreateStringId("FURYSARMORY_CLASS_SKILLS_OF_ANOTHER_CLASS_LOAD", "Class skills of another class load only on skill lines you can switch to (subclassing). The others are listed and left out.") -- tooltip on the class row | wraps, no limit | subclassing, skills
ZO_CreateStringId("FURYSARMORY_SKILLS_3", "Skills") -- ESO-Hub import window, summary table row label | tight, ~12 chars | skills
ZO_CreateStringId("FURYSARMORY_AND", " and ") -- fragment: joins counts or list items, X and Y | -- | generic
ZO_CreateStringId("FURYSARMORY_PASSIVE", "passive") -- count word singular, 1 passive (passive skill) | short | skills
ZO_CreateStringId("FURYSARMORY_PASSIVES", "passives") -- count word plural, N passives (passive skills) | short | skills
ZO_CreateStringId("FURYSARMORY_ALL_ON_YOUR_LINES", "All on your lines") -- ESO-Hub import window, summary table status column (green): all skills are on lines you have | ~20 chars | skills
ZO_CreateStringId("FURYSARMORY_LEFT_OUT", "left out") -- count word, N left out (skills skipped), status column | short | ESO-Hub import, skills
ZO_CreateStringId("FURYSARMORY_LEFT_OUT_NEVER_GUESSED", "Left out (never guessed): ") -- fragment: tooltip X .. list of skipped skills | no limit | ESO-Hub import, skills
ZO_CreateStringId("FURYSARMORY_OF_3", "<<1>> of <<2>>") -- ESO-Hub import window, summary table status: N of 6 bar slots filled | short | skill bars
ZO_CreateStringId("FURYSARMORY_EMPTY_3", "empty") -- ESO-Hub import window, summary table value column: skill bar has no skills | short | skill bars
ZO_CreateStringId("FURYSARMORY_SCRIBED_SKILL_DIFFERS", "scribed skill differs") -- count word after a number, joined after bar status: , 1 X | ~25 chars | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBED_SKILLS_DIFFER", "scribed skills differ") -- count word after a number, joined after bar status: , 2 X | ~25 chars | scribing
ZO_CreateStringId("FURYSARMORY_A_SCRIBED_SKILL_KEEPS_THE_SCRIPTS", "\n\nA scribed skill keeps the scripts you scribed on it. Change them at a scribing altar to match ESO-Hub.") -- tooltip addition (starts with 2 line breaks) | wraps, no limit | scribing
ZO_CreateStringId("FURYSARMORY_ATTRIBUTES_3", "Attributes") -- step name in load checklist row | tight, ~16 chars (guess) | load checklist and row label
ZO_CreateStringId("FURYSARMORY_MAGICKA_STAMINA_HEALTH", "<<1>> Magicka, <<2>> Stamina, <<3>> Health") -- ESO-Hub import window, summary table value column | ~40 chars | attributes
ZO_CreateStringId("FURYSARMORY_FITS", "Fits") -- summary status column (green): enough points | tight, ~10 chars | attributes, champion points
ZO_CreateStringId("FURYSARMORY_YOU_HAVE_POINTS", "You have <<1>> points") -- ESO-Hub import window, summary table status column (orange) | ~20 chars | attributes
ZO_CreateStringId("FURYSARMORY_CHAMPION", "Champion") -- ESO-Hub import window, summary table row label | tight, ~12 chars | champion points
ZO_CreateStringId("FURYSARMORY_POINTS_2", "<<1>>, <<2>> points") -- ESO-Hub import window, summary table value: N slotted stars, N points | ~35 chars | champion points
ZO_CreateStringId("FURYSARMORY_SLOTTED_STAR", "slotted star") -- count word singular, 1 slotted star (champion star on the bar) | short | champion points
ZO_CreateStringId("FURYSARMORY_SLOTTED_STARS", "slotted stars") -- count word plural, N slotted stars (champion stars on the bar) | short | champion points
ZO_CreateStringId("FURYSARMORY_YOU_HAVE", "You have ") -- fragment: X .. mundus names or a number | long, wraps | load checklist
ZO_CreateStringId("FURYSARMORY_FOUND", "<<1>> found") -- ESO-Hub import window, summary table gear status, start: N found | short | gear matching
ZO_CreateStringId("FURYSARMORY_CLOSE_2", ", <<1>> close") -- fragment: gear status, appended: , N close (near match) | short | gear matching
ZO_CreateStringId("FURYSARMORY_MISSING_2", ", <<1>> missing") -- fragment: gear status, appended: , N missing | short | gear matching
ZO_CreateStringId("FURYSARMORY_GEAR_4", "Gear") -- step name in load checklist row | tight, ~16 chars (guess) | load checklist and row label
ZO_CreateStringId("FURYSARMORY_PIECE", "piece") -- count word singular, 1 piece (gear), summary and chat | short | gear
ZO_CreateStringId("FURYSARMORY_PIECES_4", "pieces") -- count word plural, N pieces (gear), summary and chat | short | gear
ZO_CreateStringId("FURYSARMORY_MATCHED_BY_DESCRIPTION", ", matched by description") -- fragment: summary value N pieces .. X | ~35 chars total | gear matching
ZO_CreateStringId("FURYSARMORY_PRESS_SHOW_GEAR_TO_SEE_EACH", "Press Show gear to see each piece and where a match is.") -- tooltip on the gear row | wraps, no limit | gear matching
ZO_CreateStringId("FURYSARMORY_SAME_AS_YOUR_BASE", "Same as your base") -- ESO-Hub import window, summary table status column (green), mundus row | ~20 chars | mundus, bases
ZO_CreateStringId("FURYSARMORY_NOT_YOUR_BASE", "Not your base") -- ESO-Hub import window, summary table status column (orange), mundus row | ~20 chars | mundus, bases
ZO_CreateStringId("FURYSARMORY_THE_VARIATION_IS_SAVED_ON_THE", "The variation is saved on the base you are on now (") -- fragment: tooltip X .. base name .. Loading it reminds you to visit .. mundus | no limit | mundus, bases
ZO_CreateStringId("FURYSARMORY_LOADING_IT_REMINDS_YOU_TO_VISIT", "). Loading it reminds you to visit ") -- fragment: tooltip ..base name .. X .. mundus stone name . | no limit | mundus, bases
ZO_CreateStringId("FURYSARMORY_NONE_IN_THE_BUILD", "none in the build") -- ESO-Hub import window, summary table value column: no mundus in the build | ~20 chars | mundus
ZO_CreateStringId("FURYSARMORY_YOUR_BASE_KEPT", "Your base kept") -- ESO-Hub import window, summary table status column (grey), mundus row | ~20 chars | mundus, bases
ZO_CreateStringId("FURYSARMORY_NOT_USED", "Not used") -- ESO-Hub import window, summary table row label | tight, ~12 chars | food, potions
ZO_CreateStringId("FURYSARMORY_FOOD_POTIONS_CURSE", "Food, potions, curse") -- ESO-Hub import window, summary table value column | ~30 chars | food, potions, vampire or werewolf curse
ZO_CreateStringId("FURYSARMORY_LEFT_OUT_2", "Left out") -- ESO-Hub import window, summary table status column (grey) | ~20 chars | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_ARMORY_DOESN_T_KEEP_FOOD_OR", "Armory doesn't keep food or potions, and the curse stays with your base.") -- tooltip on the Not used row | wraps, no limit | armory, curse
ZO_CreateStringId("FURYSARMORY_ESO_HUB_NAMES_A_PIECE_NOT", "|cB4B0D8ESO-Hub names a piece, not an item: slot, weight or weapon, set, trait and enchant. Armory looks for any piece of yours that matches, best quality and level first. Orange: a close match (same set and slot). Bank pieces are found with Gear storage on.|r") -- help text above the gear list (Show gear view) | wraps, no limit | gear matching
ZO_CreateStringId("FURYSARMORY_MISSING_3", "|cFF6B86Missing|r") -- gear list status per piece (red) | short | gear matching
ZO_CreateStringId("FURYSARMORY_NO_GEAR_IN_THIS_BUILD", "No gear in this build.") -- gear list line | no limit | gear
ZO_CreateStringId("FURYSARMORY_SHOW_SUMMARY", "Show summary") -- Fury button, toggles back from gear view (140 px) | ~18 chars, font shrinks | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_SHOW_GEAR", "Show gear") -- Fury button (140 px), shows the gear list | ~18 chars, font shrinks | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_PASTE_A_BUILD_ABOVE_TO_SEE", "|c8A86B0Paste a build above to see what it holds.|r") -- grey note under the summary when nothing is pasted | wraps | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_SAVE_ONLY_ADDS_A_VARIATION_NOTHING", "Save only adds a variation. Nothing on your character changes until you load it.") -- note under the summary | wraps, no limit | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_YOU_ARE_CHAMPION_POINTS_SHORT_THE", "You are <<1>> champion points short. The slotted stars go in first, then the rest in ESO-Hub's order until your points run out. The load says what is still missing.") -- note under the summary | wraps, no limit | champion points
ZO_CreateStringId("FURYSARMORY_ON_ESO_HUB_OPEN_A_BUILD", "On ESO-Hub, open a build, press Copy to Clipboard under Addon Export, then click the box below and press Ctrl+V.") -- how-to line at the top of the import window (ESO-Hub button names stay English) | wraps | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_PASTE_THE_ESO_HUB_BUILD_HERE", "Paste the ESO-Hub build here (Ctrl+V). A full eso-hub.com build editor link works too.") -- tooltip on the paste box | wraps, no limit | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_THE_NEW_VARIATION_S_NAME_FILLED", "The new variation's name. Filled in for you; change it if you like.") -- tooltip on the name box | wraps, no limit | variations
ZO_CreateStringId("FURYSARMORY_WHAT_THIS_BUILD_HOLDS", "What this build holds") -- section heading in the import window | one line, ~35 chars | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_CHECKED_AGAINST_THIS_CHARACTER", "checked against this character") -- small grey subheading beside the heading | ~35 chars | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_SAVE_AS_VARIATION", "Save as variation") -- Fury main button (170 px) | ~22 chars, font shrinks | ESO-Hub import, variations
ZO_CreateStringId("FURYSARMORY_SAVES_THE_BUILD_AS_A_NEW", "Saves the build as a new variation on the base you are on now. Nothing on your character changes until you load it.") -- tooltip on Save as variation | wraps, no limit | variations
ZO_CreateStringId("FURYSARMORY_SHOWS_EACH_PIECE_OF_THE_BUILD", "Shows each piece of the build by description, and which piece of yours matches it.") -- tooltip on Show gear | wraps, no limit | gear matching
ZO_CreateStringId("FURYSARMORY_CLOSES_THIS_WINDOW_NOTHING_IS_SAVED", "Closes this window. Nothing is saved.") -- tooltip on Cancel | wraps, no limit | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_IMPORT_FROM_ESO_HUB", "Import from ESO-Hub") -- window title (big font) | one line, ~30 chars | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_SHARE_2", "Share ") -- fragment: pop-up title, joined as X .. variation name | -- | sharing builds
ZO_CreateStringId("FURYSARMORY_MOVE", "Move ") -- fragment: pop-up text start, joined as X .. name .. to Shared / back to .. owner | -- | sharing builds
ZO_CreateStringId("FURYSARMORY_TO_SHARED_WITH_ALL_CHARACTERS_EVERY", " to \"Shared with all characters\"? Every character on every account on this PC will see it and can load it, on the base it was made on (the load checklist can skip that). It leaves this character's list, so there is still only one.\n\nIts gear is found by description, so each character uses its own copies.") -- fragment: pop-up text end, joined as Move .. name .. X | long, wraps | sharing builds
ZO_CreateStringId("FURYSARMORY_IS_SHARED_WITH_ALL_YOUR_CHARACTERS", " is shared with all your characters now.") -- fragment: chat line, joined as name .. X | -- | sharing builds
ZO_CreateStringId("FURYSARMORY_BACK_TO", " back to ") -- fragment: joined as Move .. name .. X .. character name .. 's own list | -- | unsharing builds
ZO_CreateStringId("FURYSARMORY_S_OWN_LIST_YOUR_OTHER_CHARACTERS", "'s own list? Your other characters won't see it any more. It still loads on the base it was made on, with its gear found by description.") -- fragment: pop-up text, joined as ... back to .. character name .. X | long, wraps | unsharing builds
ZO_CreateStringId("FURYSARMORY_YOU_ARE_ON_2", "\n\nYou are on ") -- fragment: joined as X .. your character name .. : it leaves ... | -- | unsharing builds
ZO_CreateStringId("FURYSARMORY_IT_LEAVES_THIS_CHARACTER_S_LIST", ": it leaves this character's list and shows on ") -- fragment: joined as You are on .. name .. X .. other character name .. the next time | -- | unsharing builds
ZO_CreateStringId("FURYSARMORY_THE_NEXT_TIME_YOU_LOG_IN", " the next time you log in there.") -- fragment: sentence end after the other character name | -- | unsharing builds
ZO_CreateStringId("FURYSARMORY_ITS_VARIATIONS_STAY_SHARED_AND_MOVE", "\n\nIts variations stay shared and move up a level: ") -- fragment: pop-up text, followed by a list of variation names | -- | unsharing builds
ZO_CreateStringId("FURYSARMORY_UNSHARE_2", "Unshare ") -- fragment: pop-up title, joined as X .. variation name | -- | unsharing builds
ZO_CreateStringId("FURYSARMORY_S_OWN_LIST_NOW", "'s own list now.") -- fragment: chat line end, joined as name .. is in .. character name .. X | -- | unsharing builds
ZO_CreateStringId("FURYSARMORY_TYPE_ANOTHER_NAME_IN_THE_BOX", ". Type another name in the box.") -- fragment: chat line end, joined as There is already a variation called .. name .. X | -- | variation names
ZO_CreateStringId("FURYSARMORY_SAVE_WHAT_YOU_HAVE_ON_NOW", "Save what you have on now as <<1>>, a variation of <<2>>?\n\nIt is saved under <<2>> in \"Shared with all characters\". It is its own build from now on: a later change to <<2>> doesn't change it. (To save a variation for this character only, pick one of its own first.)") -- pop-up text, <<1>> new name, <<2>> parent build name | long, wraps | saving a shared variation
ZO_CreateStringId("FURYSARMORY_UNDER", " under ") -- fragment: chat line, joined as Saved .. name .. X .. parent name | -- | saving a shared variation
ZO_CreateStringId("FURYSARMORY_THIS_BUILD_IS_SHARED_EVERY_CHARACTER", "This build is shared. Every character that loads it from now on gets what you have on now.") -- pop-up text start for updating a shared build | long, wraps | sharing builds
ZO_CreateStringId("FURYSARMORY_ITS_STAY_AS_THEY_ARE", " Its <<1>> (<<2>>) stay as they are.") -- fragment: pop-up text, <<1>> variation or N variations, <<2>> their names | -- | sharing builds
ZO_CreateStringId("FURYSARMORY_VARIATIONS_3", " variations") -- fragment: joined as number .. X, used as <<1>> in a sentence | -- | variations
ZO_CreateStringId("FURYSARMORY_FOR_ALL_YOUR_CHARACTERS", " for all your characters.") -- fragment: chat line end, joined as Updated .. name .. X | -- | sharing builds
ZO_CreateStringId("FURYSARMORY_FOR_ALL_YOUR_CHARACTERS_THIS_CAN", " for all your characters? This can't be undone.") -- fragment: pop-up text, joined as Delete .. name .. X | -- | deleting a shared build
ZO_CreateStringId("FURYSARMORY_ITS_VARIATIONS_STAY_AND_MOVE_UP", "\n\nIts variations stay and move up a level: ") -- fragment: pop-up text, followed by a list of variation names | -- | deleting a shared build
ZO_CreateStringId("FURYSARMORY_TIP_FILL_THE_EMPTY_BAR_SLOTS", "Tip: fill the empty bar slots with your own class skills, then press Save new. It saves as \"") -- fragment: hint, joined as X .. name - class .. closing quote, under .. name | -- | other class builds
ZO_CreateStringId("FURYSARMORY_UNDER_2", "\" under ") -- fragment: after the quoted new name, joined as X .. variation name | -- | other class builds
ZO_CreateStringId("FURYSARMORY_LOAD_2", "Load ") -- fragment: X .. build or variation name (checklist sentence, window title) | ~40 chars title | loading builds
ZO_CreateStringId("FURYSARMORY_WAS_SAVED_ON_A_ON_THIS", "<<1>> was saved on a <<2>>. On this <<3>>:\n\n") -- pop-up text, <<1>> build name, <<2>> and <<3>> class names | long, wraps | shared builds from another class
ZO_CreateStringId("FURYSARMORY_ACCOUNT_SYNC", " (Account Sync)") -- tag added after build names in lists, name of another addon | short, ~15 chars | Account Sync import
ZO_CreateStringId("FURYSARMORY_BROUGHT_OVER_FROM_ACCOUNT_SYNC", "Brought over from Account Sync") -- pop-up title | one line, ~40 chars | Account Sync import
ZO_CreateStringId("FURYSARMORY_FROM_ACCOUNT_SYNC_NOW_IN_SHARED", "<<1>> from Account Sync <<2>> now in \"Shared with all characters\", so every character on every account on this PC can load <<3>>.\n\nAccount Sync only kept the skill bars, champion bar, quickslots and gear: loading one buys and slots its bar skills, leaves your other skills and attributes as they are, and goes on any base.\n\nAccount Sync's builds section steps aside while Fury's Armory Toolset is on. Its copy is left as it was: Fury's Armory Toolset settings > Account Sync builds > Import from Account Sync runs this again.") -- pop-up text, <<1>> 1 build or N builds, <<2>> is or are, <<3>> it or them | long, wraps | Account Sync import
ZO_CreateStringId("FURYSARMORY_N1_BUILD", "1 build") -- fragment: used as <<1>> when the count is 1 | -- | Account Sync import
ZO_CreateStringId("FURYSARMORY_BUILDS", " builds") -- fragment: joined as number .. X, used as <<1>> | -- | Account Sync import
ZO_CreateStringId("FURYSARMORY_GOT_IT", "Got it") -- dialog button (OK) | ~14 chars | info dialogs
ZO_CreateStringId("FURYSARMORY_IMPORT_FROM_ACCOUNT_SYNC", "Import from Account Sync") -- LAM button half width and dialog title | ~14 chars, cut off | import from addon Account Sync
ZO_CreateStringId("FURYSARMORY_NOTHING_TO_BRING_OVER_ACCOUNT_SYNC", "Nothing to bring over: Account Sync has no saved builds, or it isn't turned on in your AddOns list at this login.") -- pop-up text | long, wraps | Account Sync import
ZO_CreateStringId("FURYSARMORY_BRING_ACCOUNT_SYNC_S_BUILDS_OVER", "Bring Account Sync's builds over again? Builds brought over before are replaced, with any changes you made to them here. Account Sync's copy is not changed.") -- pop-up question | long, wraps | Account Sync import
ZO_CreateStringId("FURYSARMORY_IMPORT", "Import") -- dialog confirm button | ~14 chars | import settings from another addon
ZO_CreateStringId("FURYSARMORY_NOT_BROUGHT_OVER_FROM_ACCOUNT_SYNC", "Not brought over from Account Sync yet.") -- settings description line (guess) | long, wraps | Account Sync import
ZO_CreateStringId("FURYSARMORY_BROUGHT_OVER_FROM_ACCOUNT_SYNC_ON", "Brought over from Account Sync on ") -- fragment: settings description line, joined as X .. date .. period | -- | Account Sync import
ZO_CreateStringId("FURYSARMORY_SKILLS_LEFT_OFF", "Skills: <<1>> left off (<<2>>).") -- summary line in the pick lines window | wraps | subclassing, skills
ZO_CreateStringId("FURYSARMORY_SKILLS_ALL_OF_THEM_COME_ALONG", "Skills: all of them come along.") -- summary line in the pick lines window | wraps | subclassing, skills
ZO_CreateStringId("FURYSARMORY_BARS_OF_SKILLS_GO_ON", "Bars: <<1>> of <<2>> skills go on.") -- summary line in the pick lines window | wraps | skill bars
ZO_CreateStringId("FURYSARMORY_GEAR_MATCHED_BY_DESCRIPTION_FOUND_MISSING", "Gear, matched by description: <<1>> found, <<2>> missing.") -- summary line in the pick lines window | wraps | gear matching
ZO_CreateStringId("FURYSARMORY_MUNDUS_3", "Mundus: ") -- fragment: summary line X .. mundus name .. (you have it) | wraps | mundus
ZO_CreateStringId("FURYSARMORY_YOU_HAVE_IT", " (you have it).") -- fragment: Mundus: .. stone name .. X | wraps | mundus
ZO_CreateStringId("FURYSARMORY_YOURS_STAYS_AS_IT_IS_VISIT", ", yours stays as it is. Visit that stone if you want it.") -- fragment: Mundus: .. stone name .. X | wraps | mundus
ZO_CreateStringId("FURYSARMORY_N1_BAR_SKILL", "1 bar skill") -- row info in the pick lines list, 1 skill on the bars | ~20 chars | subclassing, skills
ZO_CreateStringId("FURYSARMORY_BAR_SKILLS", " bar skills") -- fragment: number .. X in the pick lines list | ~20 chars | subclassing, skills
ZO_CreateStringId("FURYSARMORY_N1_OTHER_SKILL", "1 other skill") -- row info in the pick lines list | ~20 chars | subclassing, skills
ZO_CreateStringId("FURYSARMORY_OTHER_SKILLS", " other skills") -- fragment: number .. X in the pick lines list | ~20 chars | subclassing, skills
ZO_CreateStringId("FURYSARMORY_NO_SKILLS_IN_THE_BUILD", "no skills in the build") -- row info in the pick lines list | ~25 chars | skills
ZO_CreateStringId("FURYSARMORY_PURE", "|cFF6B86pure ") -- fragment: red row info X .. class name .. only (color code opens here) | ~30 chars | class mastery
ZO_CreateStringId("FURYSARMORY_ONLY", " only|r") -- fragment: red row info pure .. class name .. X (closes color) | ~30 chars | class mastery
ZO_CreateStringId("FURYSARMORY_CLASS_MASTERY_WORKS_ONLY_ON_A", "Class mastery works only on a pure ") -- fragment: tooltip X .. class name .. with all three of its own lines | no limit | class mastery
ZO_CreateStringId("FURYSARMORY_WITH_ALL_THREE_OF_ITS_OWN", " with all three of its own lines. It doesn't come along.") -- fragment: tooltip Class mastery works only on a pure .. class name .. X | no limit | class mastery
ZO_CreateStringId("FURYSARMORY_NOT_TRAINED_ON_THIS_CHARACTER", "|cFF6B86not trained on this character|r") -- red row info in the pick lines list | ~35 chars | skill lines
ZO_CreateStringId("FURYSARMORY_TRAIN_THIS_LINE_ON_THIS_CHARACTER", "Train this line on this character first.") -- tooltip on a row | no limit | skill lines
ZO_CreateStringId("FURYSARMORY_TICK_TO_BRING_THIS_LINE_THE", "Tick to bring this line. The game allows one line from each other class.") -- tooltip on a row checkbox | no limit | subclassing
ZO_CreateStringId("FURYSARMORY_TICK_TO_KEEP_THIS_LINE_OF", "Tick to keep this line of your own class.") -- tooltip on a row checkbox | no limit | subclassing
ZO_CreateStringId("FURYSARMORY_THIS_BUILD_USES_A_CLASS_YOUR", "This build uses a class your character isn't part of. The game allows only one <<1>> line on a <<2>>, so we can only load one of the class lines, and you will lose any class mastery it may have. Pick the one to bring. Your <<2>> lines fill the other slots.") -- intro text of the pick lines window, <<1>> and <<2>> are class names | wraps | subclassing
ZO_CreateStringId("FURYSARMORY_THIS_BUILD_USES_CLASSES_YOUR_CHARACTER", "This build uses <<1>> classes your character isn't part of. We can only load <<2>> of the class lines, and you will lose any class mastery it may have. Pick the <<2>> to bring. Your <<3>> lines fill the other slots.") -- intro text of the pick lines window, <<3>> is a class name | wraps | subclassing
ZO_CreateStringId("FURYSARMORY_BUILD_LINES_PICK_ONE", "Build lines (pick one)") -- section heading in the pick lines window | ~30 chars | subclassing
ZO_CreateStringId("FURYSARMORY_BUILD_LINES_PICK", "Build lines (pick <<1>>)") -- section heading in the pick lines window | ~30 chars | subclassing
ZO_CreateStringId("FURYSARMORY_OF_PICKED", "<<1>> of <<2>> picked") -- small count right of a section heading | ~15 chars | subclassing
ZO_CreateStringId("FURYSARMORY_YOUR_LINES_PICK", "Your <<1>> lines (pick <<2>>)") -- section heading, <<1>> is a class name | ~35 chars | subclassing
ZO_CreateStringId("FURYSARMORY_TIP_FILL_THE_EMPTY_BAR_SLOTS_2", "Tip: fill the empty bar slots with your own <<1>> skills, then press Save new. It saves as \"<<2>> - <<1>>\" under <<2>>, and loads without this question next time.") -- grey tip at the bottom of the pick lines window (584 px) | wraps | subclassing, variations
ZO_CreateStringId("FURYSARMORY_FOREIGN", "Foreign") -- row tag for skill lines of another class (guess) | tight, ~8 chars | subclassing
ZO_CreateStringId("FURYSARMORY_OWN", "Own") -- row tag for skill lines of your own class (guess) | tight, ~8 chars | subclassing
ZO_CreateStringId("FURYSARMORY_LOADS_THE_BUILD_WITH_THE_LINES", "Loads the build with the lines you picked.") -- tooltip on Load | no limit | subclassing
ZO_CreateStringId("FURYSARMORY_CLOSES_THIS_WINDOW_NOTHING_CHANGES", "Closes this window. Nothing changes.") -- tooltip on Cancel | no limit | generic
ZO_CreateStringId("FURYSARMORY_YOUR_ASSISTANT_ISN_T_READY_YET", "Your assistant isn't ready yet. Try again in <<1>> s.") -- alert, <<1>> = seconds | no limit | armory assistant
ZO_CreateStringId("FURYSARMORY_CAN_T_CALL_YOUR_ASSISTANT_HERE", "Can't call your assistant here: ") -- fragment: alert X .. reason | no limit | armory assistant
ZO_CreateStringId("FURYSARMORY_VAMPIRE_WEREWOLF_CURE", "vampire/werewolf cure") -- Crown Store search text, must match the German product name | search box | vampire/werewolf cure
ZO_CreateStringId("FURYSARMORY_SKILLS_AND_BARS", "Skills and bars") -- step name in load checklist row | tight, ~16 chars (guess) | load checklist
ZO_CreateStringId("FURYSARMORY_ROLE_3", "Role") -- step name in load checklist row | tight, ~16 chars (guess) | load checklist
ZO_CreateStringId("FURYSARMORY_ANY_BASE_A_SHARED_BUILD_GOES", "Any base: a shared build goes on the base you are on. Recommended: ") -- fragment: X .. base text .. (armory build name) .. Y | long, wraps | shared builds
ZO_CreateStringId("FURYSARMORY_ARMORY_BUILD", " (armory build ") -- fragment: X .. build name .. ) inside checklist status | long, wraps | armory builds
ZO_CreateStringId("FURYSARMORY_THE_BASE_IT_WAS_MADE_ON", ", the base it was made on.") -- fragment: end of shared build status sentence | long, wraps | shared builds
ZO_CreateStringId("FURYSARMORY_YOU_ARE_ON_ITS_BASE", "You are on its base: ") -- fragment: X .. base text .. period | long, wraps | armory bases
ZO_CreateStringId("FURYSARMORY_LOAD_ARMORY_BUILD_SLOT_AT_AN", "Load armory build <<1>> (slot <<2>>) at an armory station or your armory assistant. It sets curse and mundus in one go.") -- status text in load checklist row | long, wraps | armory builds, curse and mundus
ZO_CreateStringId("FURYSARMORY_IT_ALSO_GIVES_YOUR_CHAMPION_POINTS", " It also gives your champion points back unspent, so this variation gets its stars for free.") -- fragment: appended sentence, checklist status | long, wraps | champion points
ZO_CreateStringId("FURYSARMORY_LOAD_ARMORY_BUILD_SLOT_AT_AN_2", "Load armory build <<1>> (slot <<2>>) at an armory station or your armory assistant for its mundus. The free Crown Store cure then takes the curse off.") -- status text in load checklist row | long, wraps | armory builds, curse cure
ZO_CreateStringId("FURYSARMORY_NONE_OF_YOUR_ARMORY_BUILDS_HOLDS", "None of your armory builds holds this base. Bases shows which one to save it in; for now, curse and mundus below.") -- status text in load checklist row | long, wraps | armory bases
ZO_CreateStringId("FURYSARMORY_CLEAN_AFTER_THE_ARMORY_BUILD_THE", "Clean: after the armory build, the Crown Store's Vampire/Werewolf Cure (free).") -- status text in load checklist row | long, wraps | curse cure
ZO_CreateStringId("FURYSARMORY_YOU_ARE", "You are ") -- fragment: X .. curse or role name .. period | long, wraps | load checklist
ZO_CreateStringId("FURYSARMORY_CLOSE_THE_CROWN_STORE_ESC_OR", " Close the Crown Store (Esc or Alt) to go on.") -- fragment: appended sentence, checklist status | long, wraps | Crown Store
ZO_CreateStringId("FURYSARMORY_COMES_WITH_THE_ARMORY_BUILD", ": comes with the armory build.") -- fragment: curse name .. X | long, wraps | curse
ZO_CreateStringId("FURYSARMORY_CROWN_STORE_VAMPIRE_WEREWOLF_CURE_FREE", "Crown Store: Vampire/Werewolf Cure (free). The store opens to it: claim it there, then this ticks itself.") -- status text in load checklist row | long, wraps | curse cure in Crown Store
ZO_CreateStringId("FURYSARMORY_NEEDS", "Needs ") -- fragment: X .. curse name .. Y | long, wraps | curse
ZO_CreateStringId("FURYSARMORY_SAVE_IT_IN_AN_ARMORY_BUILD", ". Save it in an armory build once (Bases shows which), then the armory swaps it for you.") -- fragment: needs .. curse name .. X | long, wraps | curse
ZO_CreateStringId("FURYSARMORY_THIS_BUILD_WAS_MADE_WITH", "This build was made with ") -- fragment: X .. mundus names .. Y | long, wraps | mundus stone
ZO_CreateStringId("FURYSARMORY_VISIT_THAT_STONE_IF_YOU_WANT", ". Visit that stone if you want it; yours stays as it is.") -- fragment: made with .. mundus names .. X | long, wraps | mundus stone
ZO_CreateStringId("FURYSARMORY_ANY_BASE_YOU_HAVE", "Any base: you have ") -- fragment: X .. mundus names .. period | long, wraps | mundus stone
ZO_CreateStringId("FURYSARMORY_SAVED_WITH_NO_MUNDUS", "Saved with no mundus.") -- status text in load checklist row | long, wraps | mundus stone
ZO_CreateStringId("FURYSARMORY_VISIT_THE", "Visit the ") -- fragment: X .. mundus names .. stone(s) .. Y | long, wraps | mundus stone
ZO_CreateStringId("FURYSARMORY_MUNDUS_STONE", " mundus stone") -- fragment: visit the .. name .. X, 1 stone | long, wraps | mundus stone
ZO_CreateStringId("FURYSARMORY_MUNDUS_STONES", " mundus stones") -- fragment: visit the .. names .. X, several stones | long, wraps | mundus stone
ZO_CreateStringId("FURYSARMORY_PLURAL_S", "s") -- plural suffix, empty in German on purpose | none | grammar helper
ZO_CreateStringId("FURYSARMORY_MOST_GUILD_HALLS_HAVE_MUNDUS_STONES", ". Most guild halls have mundus stones.") -- fragment: end of mundus status sentence | long, wraps | mundus stone
ZO_CreateStringId("FURYSARMORY_POINTS_ARE_ON_STARS_THIS_VARIATION", "<<1>>: <<2>> points are on stars this variation doesn't use.") -- status text in load checklist row | long, wraps | champion points, <<1>> = tree name
ZO_CreateStringId("FURYSARMORY_NEEDS_YOU_HAVE_IN_ALL_NOT", "<<1>>: needs <<2>>, you have <<3>> in all. Not enough champion points: the load spends what it can.") -- status text in load checklist row | long, wraps | champion points, <<1>> = tree name
ZO_CreateStringId("FURYSARMORY_ARMORY_BUILD_2", "armory build ") -- fragment: load .. X .. build name .. (slot N) | long, wraps | armory builds
ZO_CreateStringId("FURYSARMORY_SLOT_5", " (slot ") -- fragment: build name .. X .. slot number .. ) | long, wraps | armory slots
ZO_CreateStringId("FURYSARMORY_YOUR_BASE", "your base") -- fragment: load .. X .. at the armory | long, wraps | armory bases
ZO_CreateStringId("FURYSARMORY_AT_THE_ARMORY_FREE_TO_GET", " at the armory (free) to get them back, then this starts by itself.") -- fragment: load .. build .. X (them = champion points) | long, wraps | champion points
ZO_CreateStringId("FURYSARMORY_THAT_BUILD_HAS_POINTS_SPENT_SAVE", " That build has points spent: save it with none spent first.") -- fragment: appended sentence | long, wraps | champion points
ZO_CreateStringId("FURYSARMORY_OR_PRESS_LOAD_THE_REST_NOW", " Or press Load the rest now.") -- fragment: appended sentence, names the Load the rest now button | long, wraps | loading builds
ZO_CreateStringId("FURYSARMORY_NO_CHAMPION_POINTS_YET_NOTHING_TO", "No champion points yet: nothing to do.") -- status text in load checklist row | long, wraps | champion points
ZO_CreateStringId("FURYSARMORY_CHAMPION_POINTS_AND_BAR_MATCH", "Champion points and bar match.") -- status text in load checklist row | long, wraps | champion points
ZO_CreateStringId("FURYSARMORY_BAR_SWAP_FREE_EVERY_STAR_ON", "Bar swap (free): every star on it is bought. Starts by itself.") -- status text in load checklist row | long, wraps | champion bar
ZO_CreateStringId("FURYSARMORY_FREE_YOUR_UNSPENT_POINTS_GO_ON", "Free: your unspent points go on the stars this variation uses, then the bar. Starts by itself.") -- status text in load checklist row | long, wraps | champion points
ZO_CreateStringId("FURYSARMORY_SKILLS_MORPHS_AND_BOTH_BARS_MATCH", "Skills, morphs and both bars match.") -- status text in load checklist row | long, wraps | skills and bars
ZO_CreateStringId("FURYSARMORY_FREE_RESPEC_STARTS_BY_ITSELF_AFTERWARDS", "Free respec, starts by itself. Afterwards the game waits about 7 seconds before the next respec.") -- status text in load checklist row | long, wraps | skill respec
ZO_CreateStringId("FURYSARMORY_BARS_ONLY_NO_RESPEC_INSTANT_EVERYTHING", "Bars only: no respec, instant. Everything it uses is already bought.") -- status text in load checklist row | long, wraps | skill bars
ZO_CreateStringId("FURYSARMORY_NEEDS_ABOUT_SKILL_POINTS_YOU_HAVE", "Needs about <<1>> skill points, you have <<2>> in all: the load buys what it can.") -- status text in load checklist row | long, wraps | skill points
ZO_CreateStringId("FURYSARMORY_GEAR_MATCHES", "Gear matches.") -- status text in load checklist row | long, wraps | gear
ZO_CreateStringId("FURYSARMORY_ON_WITH_A_NEAR_MATCH_ANOTHER", "On, with a near match (another enchant or quality): ") -- fragment: X .. gear list .. period, on = worn | long, wraps | gear
ZO_CreateStringId("FURYSARMORY_OUT_OF_THE_BANK_AND_ON_2", "<<1>> out of the bank and <<2>> on by <<3>><<4>>.") -- status text in load checklist row | long, wraps | gear from bank; <<1>>..<<4>> are piece/verb fragments
ZO_CreateStringId("FURYSARMORY_N1_PIECE_COMES", "1 piece comes") -- fragment: <<1>> of out of the bank template, 1 piece | long, wraps | gear from bank
ZO_CreateStringId("FURYSARMORY_PIECES_COME", " pieces come") -- fragment: number .. X, <<1>> of out of the bank template | long, wraps | gear from bank
ZO_CreateStringId("FURYSARMORY_ITSELF", "itself") -- fragment: by .. X, 1 piece, in gear templates | long, wraps | gear
ZO_CreateStringId("FURYSARMORY_THEMSELVES", "themselves") -- fragment: by .. X, several pieces, in gear templates | long, wraps | gear
ZO_CreateStringId("FURYSARMORY_THE_LAST_VARIATION_S_GEAR_GOES", "; the last variation's gear goes back in") -- fragment: optional <<4>> at sentence end | long, wraps | gear to bank
ZO_CreateStringId("FURYSARMORY_IN_YOUR_BANK_OR_A_CHEST", "<<1>> in your bank or a chest. Open it and <<2>> by <<3>><<4>>. Gear in your bag is put on now.") -- status text in load checklist row | long, wraps | gear in bank; <<1>>..<<4>> are piece/verb fragments
ZO_CreateStringId("FURYSARMORY_IT_COMES_OUT", "it comes out") -- fragment: <<2>> of in your bank template, 1 piece | long, wraps | gear from bank
ZO_CreateStringId("FURYSARMORY_THEY_COME_OUT", "they come out") -- fragment: <<2>> of in your bank template, several pieces | long, wraps | gear from bank
ZO_CreateStringId("FURYSARMORY_AND_THE_GEAR_YOU_TAKE_OFF", ", and the gear you take off goes back in") -- fragment: optional <<4>> at sentence end | long, wraps | gear to bank
ZO_CreateStringId("FURYSARMORY_NOT_IN_YOUR_BAG", "Not in your bag: ") -- fragment: X .. gear list .. period | long, wraps | gear
ZO_CreateStringId("FURYSARMORY_GOES_ON_BY_ITSELF_WHILE_THE", "Goes on by itself, while the game's respec wait runs.") -- status text in load checklist row | long, wraps | gear
ZO_CreateStringId("FURYSARMORY_YOU_TOOK_OFF_BACK_INTO_YOUR", "<<1>> you took off <<2>> back into your bank. Open your bank (a banker or your banker assistant) and <<3>> in by <<4>>, or Skip to leave <<5>> in your bag.") -- status text in load checklist row | long, wraps | gear to bank; <<1>>..<<5>> are piece/verb/pronoun fragments
ZO_CreateStringId("FURYSARMORY_NOT_SAVED_IN_THIS_BUILD_YOURS", "Not saved in this build: yours stay as they are.") -- status text in load checklist row | long, wraps | attributes
ZO_CreateStringId("FURYSARMORY_ATTRIBUTES_MATCH", "Attributes match.") -- status text in load checklist row | long, wraps | attributes
ZO_CreateStringId("FURYSARMORY_SPENDS_YOUR_UNSPENT_POINTS_NO_RESPEC", "Spends your unspent points: no respec, no wait.") -- status text in load checklist row | long, wraps | attribute points
ZO_CreateStringId("FURYSARMORY_FREE_RESPEC_ABOUT_7_SECONDS_AFTER", "Free respec, about 7 seconds after the skill respec. Starts by itself.") -- status text in load checklist row | long, wraps | attribute respec
ZO_CreateStringId("FURYSARMORY_FREE_RESPEC_STARTS_BY_ITSELF", "Free respec, starts by itself.") -- status text in load checklist row | long, wraps | attribute respec
ZO_CreateStringId("FURYSARMORY_NO_ROLE_SAVED_PICK_ONE_FOR", "No role saved. Pick one for it in the Fury's Armory Toolset window, or press Update.") -- status text in load checklist row | long, wraps | group role
ZO_CreateStringId("FURYSARMORY_SET_BY_ITSELF_AT_THE_END", ": set by itself at the end.") -- fragment: role name .. X | long, wraps | group role
ZO_CreateStringId("FURYSARMORY_THE_GAME_WON_T_CHANGE_IT", ": the game won't change it right now (in a queue?). Set it in the Group window after.") -- fragment: role name .. X (it = the role) | long, wraps | group role
ZO_CreateStringId("FURYSARMORY_SKIPPED_IT_LOADS_ON_THE_BASE", "Skipped: it loads on the base you are on, ") -- fragment: X .. base text .. period | long, wraps | armory bases
ZO_CreateStringId("FURYSARMORY_SKIPPED_LEFT_AS_YOU_HAVE_IT", "Skipped: left as you have it.") -- status text in load checklist row | long, wraps | skipped step
ZO_CreateStringId("FURYSARMORY_SKIP", "Skip") -- button in a load checklist row | tight, ~90 px, font shrinks | load checklist
ZO_CreateStringId("FURYSARMORY_SKIPS_THE_BASE_ARMORY_CURSE_AND", "Skips the base (armory, curse and mundus) for this load: it loads on the base you are on. Click again to undo.") -- hover tip on a button | long, wraps | load checklist
ZO_CreateStringId("FURYSARMORY_SKIPS_THIS_STEP_FOR_THIS_LOAD", "Skips this step for this load: it stays as you have it. Click again to undo.") -- hover tip on a button | long, wraps | load checklist
ZO_CreateStringId("FURYSARMORY_TRAVEL_TO_NUBER_GUILD_HALL", "Travel to nUber Guild Hall") -- LAM half width button and setup guide button | ~14 chars in LAM, English is already longer | guild hall travel
ZO_CreateStringId("FURYSARMORY_TRAVELS_TO_FURY_S_GUILD_HALL", "Travels to Fury's guild hall. It has every mundus stone.") -- tooltip of travel button | wraps | guild hall, mundus stones
ZO_CreateStringId("FURYSARMORY_SUMMON_ARMORY_ASSISTANT", "Summon armory assistant") -- Fury button, w 220 px (shrinks to 13) | ~28 chars | armory assistant
ZO_CreateStringId("FURYSARMORY_CALLS_YOUR_ARMORY_ASSISTANT_TALK_TO", "Calls your armory assistant. Talk to it to load the armory build this step names.") -- hover tip on a button | long, wraps | armory assistant
ZO_CreateStringId("FURYSARMORY_OPEN_CROWN_STORE", "Open Crown Store") -- Fury button, w 180 px (shrinks to 13) | ~22 chars | Crown Store cure
ZO_CreateStringId("FURYSARMORY_OPENS_THE_CROWN_STORE_SEARCHED_FOR", "Opens the Crown Store searched for the cure (free). Claim it there; the step ticks itself.") -- button tooltip | wraps | Crown Store cure
ZO_CreateStringId("FURYSARMORY_SUMMON_BANKER_ASSISTANT", "Summon banker assistant") -- button in load checklist | 220 px, font shrinks | banker assistant
ZO_CreateStringId("FURYSARMORY_CALLS_YOUR_BANKER_ASSISTANT_TALK_TO", "Calls your banker assistant. Talk to it to open your bank, and a pop-up asks to take the gear out.") -- hover tip on a button | long, wraps | banker assistant
ZO_CreateStringId("FURYSARMORY_LEAVES_THE_GEAR_YOU_TOOK_OFF", "Leaves the gear you took off in your bag. Nothing is put back.") -- hover tip on a button | long, wraps | gear to bank
ZO_CreateStringId("FURYSARMORY_LOAD_THE_REST_NOW", "Load the rest now") -- button in load checklist | Fury button, font shrinks | loading builds
ZO_CreateStringId("FURYSARMORY_LOADS_EVERYTHING_AFTER_THE_BASE_NOW", "Loads everything after the base now, without waiting for the base or a free champion point reset at the armory. What doesn't fit is named.") -- hover tip on a button | long, wraps | loading builds
ZO_CreateStringId("FURYSARMORY_CLOSES_THE_CHECKLIST_A_LOAD_ALREADY", "Closes the checklist. A load already running carries on.") -- hover tip on a button | long, wraps | load checklist
ZO_CreateStringId("FURYSARMORY_WORKING_ON_IT_NOW", "Working on it now.") -- status text in load checklist row | long, wraps | loading builds
ZO_CreateStringId("FURYSARMORY_S", "<<1>> (<<2>> s)") -- status text: wait text and seconds left | long, wraps | loading builds
ZO_CreateStringId("FURYSARMORY_NOT_NEEDED", "Not needed. ") -- fragment: X .. status text, checklist row | long, wraps | load checklist
ZO_CreateStringId("FURYSARMORY_UNDO_SKIP", "Undo skip") -- button in the base row of load checklist (same button as Skip base) | tight, ~90 px (guess) | load checklist
ZO_CreateStringId("FURYSARMORY_SKIP_BASE", "Skip base") -- button in the base row of load checklist | tight, ~90 px (guess), font shrinks | load checklist
ZO_CreateStringId("FURYSARMORY_IS_ON", " is on") -- fragment: variation name .. X, checklist title | ~40 chars | loading builds
ZO_CreateStringId("FURYSARMORY_LOADING", "Loading ") -- fragment: X .. variation name, checklist title | ~40 chars | loading builds
ZO_CreateStringId("FURYSARMORY_YOU_ARE_ON_3", ". You are on ") -- fragment: Base: .. base .. X .. base .. period, checklist header | ~60 chars line | armory bases
ZO_CreateStringId("FURYSARMORY_LOADING_ARMORY_BUILD_FOR", "Loading armory build <<1>> for <<2>>.") -- chat line, <<1>> = armory build, <<2>> = variation | no limit | loading builds
ZO_CreateStringId("FURYSARMORY_NO_PIECES", "|c8A86B0no pieces|r") -- list row status, colored | ~25 chars | where gear pieces are
ZO_CreateStringId("FURYSARMORY_NOT_FOUND_3", " not found|r") -- fragment: colored count .. not found | list row, tight | where gear pieces are
ZO_CreateStringId("FURYSARMORY_C", "|c") -- color code start, keep | none | code
ZO_CreateStringId("FURYSARMORY_IN", " in ") -- fragment: count .. in .. place name (bank, bag, chest) | list row, tight | where gear pieces are
ZO_CreateStringId("FURYSARMORY_ON_2", " on|r") -- fragment: count .. on (worn now) | list row, tight | where gear pieces are
ZO_CreateStringId("FURYSARMORY_PICK_A_ROW_THEN_WEAR_DOUBLE", "Pick a row, then Wear. Double-click wears it at once. Each row says where its pieces are now.") -- detail text in the bank side window | wraps | wear gear
ZO_CreateStringId("FURYSARMORY_SET_7", " set") -- fragment: set kind name .. set (e.g. body set) | detail text | gear sets
ZO_CreateStringId("FURYSARMORY_SHOW", "Show: ") -- drop-down prefix: Show: .. choice, 318 px | ~10 chars | bank side window
ZO_CreateStringId("FURYSARMORY_WHAT_THE_LIST_SHOWS_YOUR_GEAR", "What the list shows: your gear sets, your groups of sets, or your variations.") -- drop-down tooltip | wraps | bank side window
ZO_CreateStringId("FURYSARMORY_YOUR_BASE_NOW_2", "  (your base now)") -- fragment after a group heading in the list | one line | armory bases
ZO_CreateStringId("FURYSARMORY_NO_VARIATIONS_YET_PRESS_FULL_WINDOW", "No variations yet. Press Full window to save one.") -- detail text | wraps; Full window is a button name | variations
ZO_CreateStringId("FURYSARMORY_NO_GROUPS_YET_PRESS_FULL_WINDOW", "No groups yet. Press Full window and make one on the Groups tab.") -- detail text | wraps; Full window and Groups are names in the UI | groups of gear sets
ZO_CreateStringId("FURYSARMORY_NO_GEAR_SETS_YET_PRESS_FULL", "No gear sets yet. Press Full window and make one on the Gear sets tab.") -- detail text | wraps; Full window and Gear sets are names in the UI | gear sets
ZO_CreateStringId("FURYSARMORY_OPEN_YOUR_BANK_OR_A_STORAGE", "Open your bank or a storage chest first.") -- chat line | no limit | store gear in bank
ZO_CreateStringId("FURYSARMORY_NO_PIECE_OF", "No piece of ") -- fragment: No piece of .. set name .. this | chat | store gear in bank
ZO_CreateStringId("FURYSARMORY_IS_ON_YOU_OR_IN_YOUR", " is on you or in your bag, so there is nothing to store.") -- fragment: No piece of .. set name .. this | chat | store gear in bank
ZO_CreateStringId("FURYSARMORY_PUT_OF_INTO_THIS_BANK", "Put <<1>> of <<2>> into this bank?") -- confirm dialog text: this piece / these N pieces, set name | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_THIS_PIECE", "this piece") -- fragment: <<1>> of the store question, one piece | short | store gear in bank
ZO_CreateStringId("FURYSARMORY_THESE", "these ") -- fragment: these .. N .. pieces | short | store gear in bank
ZO_CreateStringId("FURYSARMORY_FROM_YOUR_BAG", "\n\nFrom your bag:\n") -- dialog text fragment, item list follows | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_YOU_ARE_WEARING", "\n\n|cFFC857You are wearing ") -- dialog fragment: You are wearing .. this one .. off and .. N .. into the bank too, and .. empty | wraps | store gear
ZO_CreateStringId("FURYSARMORY_THIS_ONE_IT_COMES", "this one. It comes") -- dialog fragment, one worn piece (see You are wearing) | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_THESE_THEY_COME", "these. They come") -- dialog fragment, several worn pieces (see You are wearing) | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_OFF_AND", " off and ") -- dialog fragment between it comes and a count (see You are wearing) | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_INTO_THE_BANK_TOO_AND", " into the bank too, and ") -- dialog fragment after the count (see You are wearing) | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_THAT_SLOT_STAYS", "that slot stays") -- dialog fragment, one gear slot (see You are wearing) | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_THOSE_SLOTS_STAY", "those slots stay") -- dialog fragment, several gear slots (see You are wearing) | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_EMPTY_4", " empty:|r\n") -- dialog fragment end, item list follows (see You are wearing) | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_THE_BANK_WAS_CLOSED_BEFORE_STORE", "The bank was closed before Store was done: <<1>> of <<2>> stored. Still in your bag: <<3>>.") -- chat line: stored count, total, item list | no limit | store gear in bank
ZO_CreateStringId("FURYSARMORY_THE_BANK_DID_NOT_ANSWER_IN_2", "The bank did not answer in time, so Store stopped: <<1>> of <<2>> stored. Still in your bag: <<3>>.") -- chat line: stored count, total, item list | no limit | store gear in bank
ZO_CreateStringId("FURYSARMORY_STORED_OF_STAYED_IN_YOUR_BAG", "Stored <<1>> of <<2>>. Stayed in your bag (bank full, or the bank doesn't take it): <<3>>.") -- chat line: stored count, total, item list | no limit | store gear in bank
ZO_CreateStringId("FURYSARMORY_STORED_OF", "Stored <<1>> <<2>> of <<3>>.") -- chat line: count, piece/pieces, set name | no limit | store gear in bank
ZO_CreateStringId("FURYSARMORY_STORE", "Store") -- dialog title and button in the bank side window, 150 px | ~14 chars, font shrinks | store gear in bank
ZO_CreateStringId("FURYSARMORY_STORE_1_PIECE", "Store 1 piece") -- dialog confirm button | ~20 chars | store gear in bank
ZO_CreateStringId("FURYSARMORY_STORE_2", "Store ") -- dialog confirm button start: Store .. N .. pieces | ~20 chars | store gear in bank
ZO_CreateStringId("FURYSARMORY_DIDN_T_COME_OFF_IS_YOUR", "Didn't come off (is your bag full?): ") -- chat line start, item list follows | no limit | store gear in bank
ZO_CreateStringId("FURYSARMORY_WHERE_ITS_PIECES_ARE", "Where its pieces are: ") -- row tooltip start, place list follows | wraps | where gear pieces are
ZO_CreateStringId("FURYSARMORY_DOUBLE_CLICK_TO", "\nDouble-click to ") -- row tooltip fragment: new line, Double-click to .. load/wear .. it | wraps | bank side window
ZO_CreateStringId("FURYSARMORY_LOAD_3", "load") -- verb inside Double-click to .. it | short | variations
ZO_CreateStringId("FURYSARMORY_WEAR_2", "wear") -- verb inside Double-click to .. it | short | gear sets
ZO_CreateStringId("FURYSARMORY_IT_2", " it.") -- end of Double-click to .. load/wear .. it | short | bank side window
ZO_CreateStringId("FURYSARMORY_CLOSE_IT_OPENS_AGAIN_THE_NEXT", "Close. It opens again the next time you open the bank, or your inventory when that is turned on.") -- tooltip of the window close button | wraps | bank side window
ZO_CreateStringId("FURYSARMORY_TYPE_PART_OF_A_NAME_TO", "Type part of a name to show only those.") -- search box tooltip | wraps | bank side window search
ZO_CreateStringId("FURYSARMORY_PUTS_THE_PICKED_ROW_ON_RIGHT", "Puts the picked row on, right here: the set check, pieces out of the open bank, on, and the replaced pieces back in. A variation loads in full through its checklist.") -- button tooltip (Wear) | wraps | wear gear from the bank
ZO_CreateStringId("FURYSARMORY_PUTS_THE_PICKED_ROW_S_PIECES", "Puts the picked row's pieces into the open bank or chest, after showing you which: the ones in your bag, and the ones you wear (those are named apart, and come off only if you confirm).") -- button tooltip (Store) | wraps | store gear in bank
ZO_CreateStringId("FURYSARMORY_FULL_WINDOW", "Full window") -- button in the bank side window | ~14 chars (guess), font shrinks | open main window
ZO_CreateStringId("FURYSARMORY_OPENS_THE_WHOLE_FURY_S_ARMORY", "Opens the whole Fury's Armory Toolset window right here, without closing the bank or your inventory: make and change gear sets, groups and variations. This small window comes back when you close it.") -- button tooltip (Full window) | wraps | open main window
ZO_CreateStringId("FURYSARMORY_S_2", "<<1>> s") -- countdown number in a small wait window, <<1>> seconds | very tight, ~5 chars | wait between changes
ZO_CreateStringId("FURYSARMORY_EVERY_SAVED_PIECE_ON_YOU_IN", "Every saved piece on you, in your bag and in your bank is locked already.") -- chat line | no limit | item lock (protect saved gear)
ZO_CreateStringId("FURYSARMORY_LOCKED_SAVED_IN_YOUR_GEAR_SETS", "Locked <<1>> saved in your gear sets and variations.") -- chat line; <<1>> is 1 piece or N pieces | no limit | item lock
ZO_CreateStringId("FURYSARMORY_HEAD_MARKINGS", "head markings") -- fragment: collectible kind, joined after taking off your .. X and used in look lists | short | appearance
ZO_CreateStringId("FURYSARMORY_BODY_MARKINGS", "body markings") -- fragment: collectible kind, joined after taking off your .. X and used in look lists | short | appearance
ZO_CreateStringId("FURYSARMORY_FACIAL_HAIR_OR_HORNS", "facial hair or horns") -- fragment: collectible kind, joined after taking off your .. X and used in look lists | short | appearance
ZO_CreateStringId("FURYSARMORY_MAJOR_ADORNMENT", "major adornment") -- fragment: collectible kind, joined after taking off your .. X and used in look lists | short | appearance
ZO_CreateStringId("FURYSARMORY_MINOR_ADORNMENT", "minor adornment") -- fragment: collectible kind, joined after taking off your .. X and used in look lists | short | appearance
ZO_CreateStringId("FURYSARMORY_LOOK_NOT_SAVED_FURY_S_ARMORY", "Look: not saved (Fury's Armory Toolset settings > Look, then Update).") -- side panel text, saved look summary | wraps | appearance
ZO_CreateStringId("FURYSARMORY_OUTFIT_3", "outfit ") -- fragment: X .. outfit number, part of the look summary list | short | appearance outfit
ZO_CreateStringId("FURYSARMORY_TITLE", "title ") -- fragment: X .. player title, part of the look summary list | short | appearance title
ZO_CreateStringId("FURYSARMORY_SKILL_STYLE", " skill style") -- fragment: number .. X (singular), look summary list | short | skill styles
ZO_CreateStringId("FURYSARMORY_SKILL_STYLES", " skill styles") -- fragment: number .. X (plural), look summary list | short | skill styles
ZO_CreateStringId("FURYSARMORY_LOOK", "Look: ") -- fragment: X .. comma list of look parts (side panel) | wraps | appearance
ZO_CreateStringId("FURYSARMORY_NOTHING_OUT", "nothing out") -- fragment: after Look: or build name: when nothing is out | short | appearance
ZO_CreateStringId("FURYSARMORY_LOOK_THE_GAME_REFUSED", "Look: the game refused ") -- fragment: chat line X .. what was tried .. period | no limit | appearance
ZO_CreateStringId("FURYSARMORY_THE_RANDOM_MOUNT_SETTING", "the random mount setting") -- fragment: what the look step tried, shown after Look: the game refused .. X | short | appearance
ZO_CreateStringId("FURYSARMORY_LOOK_FOR_PUT_BACK", "Look for <<1>>: <<2>> put back.") -- chat line; <<1>> variation name, <<2>> 1 thing or N things | no limit | appearance restore
ZO_CreateStringId("FURYSARMORY_THIS_VARIATION", "this variation") -- stand-in for a variation name inside <<1>> of chat lines | short | armory variation
ZO_CreateStringId("FURYSARMORY_N1_THING", "1 thing") -- count inside <<2>> of Look for X: N put back | short | appearance items
ZO_CreateStringId("FURYSARMORY_THINGS", " things") -- fragment: number .. X, inside <<2>> of Look for X: N put back | short | appearance items
ZO_CreateStringId("FURYSARMORY_TAKING_OFF_THE_SKILL_STYLE", "taking off the skill style ") -- fragment: X .. skill style name, after Look: the game refused | short | skill styles
ZO_CreateStringId("FURYSARMORY_PUTTING_AWAY_YOUR_PET", "putting away your pet ") -- fragment: X .. pet name, after Look: the game refused | short | vanity pets
ZO_CreateStringId("FURYSARMORY_TAKING_OFF_YOUR", "taking off your ") -- fragment: X .. collectible kind word, after Look: the game refused | short | appearance
ZO_CreateStringId("FURYSARMORY_LOOK_SKIPPED", "Look: skipped ") -- fragment: chat line X .. collectible name .. , the game won t let you.. | no limit | appearance
ZO_CreateStringId("FURYSARMORY_THE_GAME_WON_T_LET_YOU", ", the game won't let you use it right now.") -- fragment: Look: skipped .. collectible name .. X | no limit | appearance
ZO_CreateStringId("FURYSARMORY_SKILL_STYLE_2", " (skill style)") -- fragment: collectible name .. X, after Look: the game refused | short | skill styles
ZO_CreateStringId("FURYSARMORY_QUICKSLOTS_NOT_SAVED_FURY_S_ARMORY", "Quickslots: not saved (Fury's Armory Toolset settings > Quickslots, then Update).") -- side panel text, saved quickslots summary | wraps | quickslots
ZO_CreateStringId("FURYSARMORY_QUICKSLOTS", "Quickslots: ") -- fragment: X .. comma list of quickslot items (side panel) | wraps | quickslots
ZO_CreateStringId("FURYSARMORY_ALL_EMPTY", "all empty") -- fragment: after Quickslots: when every slot is empty | short | quickslots
ZO_CreateStringId("FURYSARMORY_QUICKSLOTS_FOR_SET", "Quickslots for <<1>>: <<2>> set.") -- chat line; <<1>> variation name, <<2>> 1 slot or N slots | no limit | quickslots
ZO_CreateStringId("FURYSARMORY_N1_SLOT", "1 slot") -- count inside <<2>> of Quickslots for X: N set | short | quickslots
ZO_CreateStringId("FURYSARMORY_SLOTS_2", " slots") -- fragment: number .. X, inside Quickslots for X: N set | short | quickslots
ZO_CreateStringId("FURYSARMORY_NOT_IN_YOUR_BAG_2", " Not in your bag: ") -- fragment: chat line .. X .. comma list of missing items | no limit | quickslots
ZO_CreateStringId("FURYSARMORY_BUILD_2", "build ") -- fragment: build .. number, fallback name of an unnamed armory build | short | armory builds
ZO_CreateStringId("FURYSARMORY_FRONT", "front") -- fragment: front .. bar, slot N (adjective for skill bar) | chat | armory build check
ZO_CreateStringId("FURYSARMORY_BACK", "back") -- fragment: back .. bar, slot N (adjective for skill bar) | chat | armory build check
ZO_CreateStringId("FURYSARMORY_BAR_SLOT", " bar, slot ") -- fragment: front/back .. bar, slot .. N | chat | armory build check, skill bar slot
ZO_CreateStringId("FURYSARMORY_BAR_ULTIMATE", " bar ultimate") -- fragment: front/back .. bar ultimate (the ultimate skill slot) | chat | armory build check
ZO_CreateStringId("FURYSARMORY_THE_BUILD_HAS", ": the build has ") -- fragment: slot place .. the build has .. skill .. you have .. skill | chat | armory build check
ZO_CreateStringId("FURYSARMORY_YOU_HAVE_2", ", you have ") -- fragment: .. the build has X .. you have .. Y | chat | armory build check
ZO_CreateStringId("FURYSARMORY_THE_BUILD_S_PIECE_IS_NOT", ": the build's piece is not worn (it is in a bag)") -- fragment: gear slot name .. this | chat | armory build check, gear
ZO_CreateStringId("FURYSARMORY_THE_BUILD_S_PIECE_IS_WORN", ": the build's piece is worn in another slot") -- fragment: gear slot name .. this | chat | armory build check, gear
ZO_CreateStringId("FURYSARMORY_EMPTY_IN_THE_BUILD_YOU_WEAR", ": empty in the build, you wear something there") -- fragment: gear slot name .. this | chat | armory build check, gear
ZO_CreateStringId("FURYSARMORY_THE_BUILD_S_PIECE_IS_MISSING", ": the build's piece is missing or out of reach") -- fragment: gear slot name .. this | chat | armory build check, gear
ZO_CreateStringId("FURYSARMORY_THIS_CHARACTER_HAS_NO_ARMORY_BUILDS", "This character has no armory builds.") -- chat line | no limit | armory build check
ZO_CreateStringId("FURYSARMORY_MATCHES_WHAT_YOU_HAVE_ON", ": matches what you have on.") -- fragment: build name .. this, chat line | no limit | armory build check
ZO_CreateStringId("FURYSARMORY_CURRENT_BUILD", "Current build:  ") -- label at top of the game Armory window, followed by icon and build name | ~20 chars | current armory build
ZO_CreateStringId("FURYSARMORY_CURRENT_BUILD_UNK", "Current build: UNK") -- label at top of the game Armory window (UNK = unknown, keep) | ~25 chars | current armory build
ZO_CreateStringId("FURYSARMORY_FURY_S_ARMORY_TOOLSET_THE_ARMORY", "Fury's Armory Toolset: the armory build you have on now, found by comparing your skills on both bars and your gear (the very same items) with each build. Champion points are not compared. UNK means none of your builds matches what you have on, for example after you changed a skill or a piece of gear by hand. Type /farmory armorycheck to see what differs for each build.") -- hover tooltip of the current build label | wraps, no limit | current armory build
ZO_CreateStringId("FURYSARMORY_SKILL_STYLE_3", ", %d skill style%s") -- fragment inside the saved look chat line: count of skill styles + plural suffix | chat | armory look
ZO_CreateStringId("FURYSARMORY_SAVED_YOUR_LOOK_WITH_COLLECTIBLES", "Saved your look with %s: %d collectibles%s%s%s.") -- chat line: build name, collectible count, then title/role/skill style fragments | no limit | armory look
ZO_CreateStringId("FURYSARMORY_TITLE_2", ", title ") -- fragment: , title .. title name, inside saved look chat line | chat | armory look
ZO_CreateStringId("FURYSARMORY_NO_TITLE", ", no title") -- fragment inside saved look chat line | chat | armory look
ZO_CreateStringId("FURYSARMORY_GROUP_ROLE", ", group role") -- fragment inside saved look chat line | chat | armory look, group finder role
ZO_CreateStringId("FURYSARMORY_THE_GAME_HIDES_HERE_BUT_IT", "The game hides %s here, but it is still out, so this build keeps it.") -- chat line: collectible name | no limit | armory look, collectibles
ZO_CreateStringId("FURYSARMORY_IS_LOCKED_SO_IT_CAN_T", " is locked, so it can't be saved over. Click the lock at the top right of the build to unlock it.") -- fragment: build name .. this, chat or dialog | no limit | armory build lock
ZO_CreateStringId("FURYSARMORY_MOUNT", "Mount: ") -- tooltip prefix: Mount: .. random mount type | wraps | armory look, mounts
ZO_CreateStringId("FURYSARMORY_GROUP_FINDER_ROLE", "Group finder role: ") -- tooltip prefix: .. role name (Tank/Healer/DPS) | wraps | armory look, group finder
ZO_CreateStringId("FURYSARMORY_SKILL_STYLES_2", "Skill styles: ") -- tooltip prefix: .. list of skill style names | wraps | armory look, skill styles
ZO_CreateStringId("FURYSARMORY_OTHER_SKILL_WITHOUT_A_STYLE", " (%d other skill%s without a style)") -- fragment appended to skill styles tooltip: count + plural suffix | wraps | armory look, skill styles
ZO_CreateStringId("FURYSARMORY_SKILL_STYLES_SAVED_NONE_OF_THE", "Skill styles: saved, none of the slotted skills has a style on") -- icon tooltip | wraps | armory look, skill styles
ZO_CreateStringId("FURYSARMORY_FURY_S_ARMORY_TOOLSET_THIS_BUILD", "Fury's Armory Toolset: this build is locked. Save is turned off for it, so you can't overwrite it by accident. Loading it still works. Click to unlock.") -- hover tooltip of the lock icon on an armory build | wraps, no limit | armory build lock
ZO_CreateStringId("FURYSARMORY_FURY_S_ARMORY_TOOLSET_LOCK_THIS", "Fury's Armory Toolset: lock this build so Save can't overwrite it by accident. Loading it still works. Click again to unlock.") -- hover tooltip of the lock icon on an armory build | wraps, no limit | armory build lock
ZO_CreateStringId("FURYSARMORY_NO_LOOK_SAVED_YET", "No look saved yet") -- label at right of an armory build header in the game Armory window | tight, ~20 chars | armory look
ZO_CreateStringId("FURYSARMORY_FURY_S_ARMORY_TOOLSET_THIS_BUILD_2", "Fury's Armory Toolset: this build has no saved look yet. With \"Save my look with armory builds\" on, save the build once and its look shows here.") -- hover tooltip of the no look label | wraps, no limit | armory look
ZO_CreateStringId("FURYSARMORY_SAVED_WITH_THIS_BUILD", "Saved with this build:") -- label in an armory build header before look icons | ~25 chars, shares line with icons | armory look
ZO_CreateStringId("FURYSARMORY_SAVED_WITH_THIS_BUILD_TITLE", "Saved with this build (title ") -- fragment: .. title name .. ): label before look icons | ~30 chars | armory look
ZO_CreateStringId("FURYSARMORY_LOOK_SAVED_NOTHING_OUT", "Look saved: nothing out") -- label at right of an armory build header | tight, ~25 chars | armory look
ZO_CreateStringId("FURYSARMORY_ALSO_SAVED_WITH_THIS_BUILD", "Also saved with this build:\n") -- tooltip head of the +N icon, list follows | wraps | armory look
ZO_CreateStringId("FURYSARMORY_GAME_ORDER", "Game order") -- sort menu entry for the armory build list | ~20 chars | sorting armory builds
ZO_CreateStringId("FURYSARMORY_THE_GAME_S_OWN_ORDER_BUILD", "The game's own order (build 1, 2, 3...).") -- tooltip of the sort menu entry | wraps | sorting armory builds
ZO_CreateStringId("FURYSARMORY_NAME_A_TO_Z", "Name A to Z") -- sort menu entry for the armory build list | ~20 chars | sorting armory builds
ZO_CreateStringId("FURYSARMORY_BY_THE_BUILD_S_NAME_A", "By the build's name, A to Z.") -- tooltip of the sort menu entry | wraps | sorting armory builds
ZO_CreateStringId("FURYSARMORY_FIRST_SAVED", "First saved") -- sort menu entry (order by first save time) | ~20 chars | sorting armory builds
ZO_CreateStringId("FURYSARMORY_OLDEST_FIRST_BY_THE_FIRST_TIME", "Oldest first, by the first time the build was saved. The game keeps no dates, so this counts from the first save with Sort on.") -- tooltip of the sort menu entry | wraps | sorting armory builds
ZO_CreateStringId("FURYSARMORY_LAST_SAVED", "Last saved") -- sort menu entry (order by last save time) | ~20 chars | sorting armory builds
ZO_CreateStringId("FURYSARMORY_NEWEST_FIRST_BY_THE_LAST_TIME", "Newest first, by the last time the build was saved.") -- tooltip of the sort menu entry | wraps | sorting armory builds
ZO_CreateStringId("FURYSARMORY_LAST_LOADED", "Last loaded") -- sort menu entry (order by last load time) | ~20 chars | sorting armory builds
ZO_CreateStringId("FURYSARMORY_NEWEST_FIRST_BY_THE_LAST_TIME_2", "Newest first, by the last time the build was loaded.") -- tooltip of the sort menu entry | wraps | sorting armory builds
ZO_CreateStringId("FURYSARMORY_GROUP_ROLE_2", "Group role") -- sort menu entry (order by Tank/Healer/DPS role) | ~20 chars | sorting armory builds
ZO_CreateStringId("FURYSARMORY_TANK_THEN_HEALER_THEN_DAMAGE_THE", "Tank, then healer, then damage (the role you had when you last saved the build), then by name.") -- tooltip of the sort menu entry | wraps | sorting armory builds
ZO_CreateStringId("FURYSARMORY_SORT", "Sort: ") -- clickable label prefix: Sort: .. sort name + arrow icon, in the Armory window | ~30 chars total | sorting
ZO_CreateStringId("FURYSARMORY_FURY_S_ARMORY_TOOLSET_CLICK_TO", "Fury's Armory Toolset: click to choose the order your builds are listed in. Now: ") -- tooltip start of the sort label, sort name and its tip follow | wraps | sorting armory builds
ZO_CreateStringId("FURYSARMORY_ONLY_THE_LIST_ORDER_CHANGES_BUILD", "\nOnly the list order changes; build numbers and what each build holds stay the same.") -- tooltip end of the sort label (starts with a line break) | wraps | sorting armory builds
ZO_CreateStringId("FURYSARMORY_VAMP", "Vamp") -- short word for vampire inside a suggested build name (20 char limit) | very tight, ~4 chars | curse
ZO_CreateStringId("FURYSARMORY_SUGGEST_A_NAME", "Suggest a name") -- clickable link label in the build rename dialog | ~20 chars | build names
ZO_CreateStringId("FURYSARMORY_NOTHING_TO_NAME_THIS_BUILD_BY", "Nothing to name this build by yet: save it first.") -- on-screen alert | no limit | build names
ZO_CreateStringId("FURYSARMORY_FURY_S_ARMORY_TOOLSET_FILLS_IN", "Fury's Armory Toolset: fills in a short name made from what this build holds (as last saved): ") -- tooltip of the name link, part 1 of 4 (joined in order) | wraps | build names
ZO_CreateStringId("FURYSARMORY_ROLE_TANK_HEAL_OR_DPS_THE", "role (Tank, Heal or DPS), the classes its slotted skills come from, most used first (Arc, DK, NB, Sorc, Plar, Den, Necro), ") -- tooltip of the name link, part 2 of 4; role words and class short names stay as is | wraps | build names
ZO_CreateStringId("FURYSARMORY_THEN_UP_TO_THREE_GEAR_SETS", "then up to three gear sets by their common nicknames. ") -- tooltip of the name link, part 3 of 4 | wraps | build names, gear sets
ZO_CreateStringId("FURYSARMORY_EXAMPLE_TANK_ARC_DK_NB_NULL", "Example: Tank Arc/DK/NB Null/Spat/Slime. Parts are dropped from the end to fit the game's name limit. You can still edit it before closing.") -- tooltip of the name link, part 4 of 4; example name stays as is | wraps | build names
ZO_CreateStringId("FURYSARMORY_ARMORY_STYLE_THE_GAME_REFUSED", "Armory style: the game refused ") -- fragment: chat prefix .. collectible name .. period | chat | armory look, collectibles
ZO_CreateStringId("FURYSARMORY_ARMORY_STYLE_THE_GAME_REFUSED_A", "Armory style: the game refused a collectible, but Fury's Armory Toolset had not asked for one yet. It came from the game's own Armory or another addon.") -- chat line | no limit | armory look, collectibles
ZO_CreateStringId("FURYSARMORY_SKIPPED_THE_MOUNT_SETTING_FOR_THIS", "Skipped the %s mount setting for this build: the game won't take it right now.") -- chat line: random mount type name | no limit | armory look, mounts
ZO_CreateStringId("FURYSARMORY_PUT_BACK_COLLECTIBLE_FOR_THIS_BUILD", "Put back %d collectible%s for this build.") -- chat line: count + plural suffix | no limit | armory look, collectibles
ZO_CreateStringId("FURYSARMORY_SKIPPED_FOR_THIS_BUILD_THE_GAME", "Skipped %s for this build: the game won't let you use it right now.") -- chat line: collectible name | no limit | armory look, collectibles
ZO_CreateStringId("FURYSARMORY_HAS_NO_SAVED_LOOK_YET_SAVE", " has no saved look yet. Save the build once to keep your look with it.") -- fragment: build name .. this, chat line | no limit | armory look
ZO_CreateStringId("FURYSARMORY_ROLE_4", "role ") -- fragment: role .. role name, in a comma list in chat | chat | armory look
ZO_CreateStringId("FURYSARMORY_SKILL_STYLE_4", "%d skill style%s") -- fragment: count + plural suffix, in a comma list in chat | chat | armory look, skill styles
ZO_CreateStringId("FURYSARMORY_NO_ARMORY_BUILD_OF_THIS_CHARACTER", "No armory build of this character has a saved look yet. Save a build at the Armory to keep your look with it.") -- chat line | no limit | armory look
ZO_CreateStringId("FURYSARMORY_SAVE_MY_LOOK", "Save my look") -- switch name listed in the import summary dialog (comma list) | wraps | armory look settings
ZO_CreateStringId("FURYSARMORY_THE_TITLE_TOO", "The title too") -- switch name listed in the import summary dialog (comma list) | wraps | armory look settings
ZO_CreateStringId("FURYSARMORY_THE_GROUP_FINDER_ROLE_TOO", "The group finder role too") -- switch name listed in the import summary dialog (comma list) | wraps | armory look settings
ZO_CreateStringId("FURYSARMORY_SKILL_STYLES_TOO", "Skill styles too") -- switch name listed in the import summary dialog (comma list) | wraps | armory look settings
ZO_CreateStringId("FURYSARMORY_CURRENT_BUILD_2", "Current build") -- switch name listed in the import summary dialog (comma list) | wraps | current build label setting
ZO_CreateStringId("FURYSARMORY_SHOW_THE_SAVED_LOOK", "Show the saved look") -- switch name listed in the import summary dialog (comma list) | wraps | armory look settings
ZO_CreateStringId("FURYSARMORY_LOCK_BUTTON", "Lock button") -- switch name listed in the import summary dialog (comma list) | wraps | armory build lock setting
ZO_CreateStringId("FURYSARMORY_SORT_2", "Sort") -- switch name listed in the import summary dialog (comma list) | wraps | sorting setting
ZO_CreateStringId("FURYSARMORY_SUGGEST_BUILD_NAMES", "Suggest build names") -- switch name listed in the import summary dialog (comma list) | wraps | build names setting
ZO_CreateStringId("FURYSARMORY_SAVED_LOOKS_ARMORY_BUILD_ON_CHARACTER", "Saved looks: %d armory build%s on %d character%s.\nLocks: %d. Build times and last loaded: kept.\nSwitches on: %s.") -- summary text in the import dialog: counts + plural suffixes, switch list | wraps | import armory look data
ZO_CreateStringId("FURYSARMORY_YOUR_ARMORY_STYLE_SETTINGS_AND_SAVED", "Your Armory style settings and saved looks are now in Fury's Armory Toolset:\n\n") -- dialog text start, summary follows | wraps | import armory look data from Quality of Life
ZO_CreateStringId("FURYSARMORY_QUALITY_OF_LIFE_NO_LONGER_DOES", "\n\nQuality of Life no longer does anything with the armory while Fury's Armory Toolset is on. Its copy is left as it was: Fury's Armory Toolset settings > Armory style > Import from Quality of Life runs this again.") -- dialog text end; menu path must match the settings names | wraps | import from Quality of Life
ZO_CreateStringId("FURYSARMORY_BROUGHT_OVER_FROM_QUALITY_OF_LIFE", "Brought over from Quality of Life") -- dialog title | one line, ~40 chars | import from Quality of Life
ZO_CreateStringId("FURYSARMORY_IMPORT_FROM_QUALITY_OF_LIFE", "Import from Quality of Life") -- settings button name and dialog title | ~30 chars (full width button) | import from Quality of Life
ZO_CreateStringId("FURYSARMORY_NOTHING_TO_BRING_OVER_QUALITY_OF", "Nothing to bring over: Quality of Life has no Armory style settings or saved looks, or it isn't turned on in your AddOns list at this login.") -- dialog text | wraps | import from Quality of Life
ZO_CreateStringId("FURYSARMORY_REPLACE_FURY_S_ARMORY_TOOLSET_S", "Replace Fury's Armory Toolset's Armory style settings and saved looks with Quality of Life's copy? Quality of Life's copy is not changed.") -- confirm dialog text | wraps | import from Quality of Life
ZO_CreateStringId("FURYSARMORY_NOT_BROUGHT_OVER_FROM_QUALITY_OF", "Not brought over from Quality of Life yet.") -- settings description line | wraps | import from Quality of Life
ZO_CreateStringId("FURYSARMORY_BROUGHT_OVER_FROM_QUALITY_OF_LIFE_2", "Brought over from Quality of Life on ") -- fragment: .. date .. period, settings description line | wraps | import from Quality of Life
ZO_CreateStringId("FURYSARMORY_LOOKS_NOW_GO_WITH_YOUR_VARIATIONS", "Looks now go with your variations: <<1>> <<1[variation/variations]>> of this character got the saved look of <<2>> armory build, so loading the variation puts it back. Loading an armory build no longer changes your look. The old armory looks are still in your saved file.") -- dialog/chat text: count, its/their word | wraps | armory look moved to variations
ZO_CreateStringId("FURYSARMORY_ITS", "its") -- fragment: <<2>> in the moved looks text when count is 1 (its armory build) | short | variations
ZO_CreateStringId("FURYSARMORY_THEIR", "their") -- fragment: <<2>> in the moved looks text when count is more than 1 (their armory build) | short | variations
ZO_CreateStringId("FURYSARMORY_ALSO_GOT_ITS_GROUP_FINDER_ROLE", " <<1>> <<1[variation/variations]>> also got its group finder role.") -- fragment appended to the moved looks text: count | wraps | variations, group finder role
ZO_CreateStringId("FURYSARMORY_LOOKS_MOVED_TO_YOUR_VARIATIONS", "Looks moved to your variations") -- dialog title | one line, ~40 chars | armory look moved to variations
ZO_CreateStringId("FURYSARMORY_FURY_S_ARMORY_TOOLSET_IS_ON", "Fury's Armory Toolset is on. Type /farmory to open it.") -- chat line on login | no limit | addon start
ZO_CreateStringId("FURYSARMORY_FURY_S_ARMORY_TOOLSET", "|cA08CFFFury's Armory Toolset|r") -- LAM panel display name (addon name, color code) | one line | addon name
ZO_CreateStringId("FURYSARMORY_MORE_BUILDS_THAN_THE_ARMORY_HAS", "More builds than the armory has slots. Your armory keeps your curse and mundus (your base); Fury's Armory Toolset keeps everything else as variations: skills and morphs, both bars, attributes, gear and champion bar. Load one with one click, using the game's free respec.") -- LAM description at top of settings | wraps, no limit | armory builds and variations
ZO_CreateStringId("FURYSARMORY_START_HERE", "Start here") -- LAM button half width | ~14 chars, cut off | setup guide
ZO_CreateStringId("FURYSARMORY_A_SHORT_GUIDE_TO_GET_YOU", "A short guide to get you started. Its first step turns Fury's Armory Toolset on.") -- LAM button tooltip | wraps | setup guide
ZO_CreateStringId("FURYSARMORY_TURN_ON_FURY_S_ARMORY_TOOLSET", "Turn on Fury's Armory Toolset") -- settings checkbox label | ~45 chars, wraps | addon on/off
ZO_CreateStringId("FURYSARMORY_TURNS_FURY_S_ARMORY_TOOLSET_ON", "Turns Fury's Armory Toolset on. Off, it does nothing at all: no window, no chat lines.") -- LAM checkbox tooltip | wraps | addon on/off
ZO_CreateStringId("FURYSARMORY_OPEN_WINDOW", "Open window") -- LAM button half width | ~14 chars, cut off | main window
ZO_CreateStringId("FURYSARMORY_OPENS_THE_FURY_S_ARMORY_TOOLSET", "Opens the Fury's Armory Toolset window (also /farmory).") -- settings tooltip | long, wraps | main window
ZO_CreateStringId("FURYSARMORY_SAVES_A_WRITTEN_COPY_OF_EVERY_2", "Saves a written copy of every armory build and shows it in the window. Your first copy is always kept (/farmory first).") -- LAM button tooltip | wraps | armory backup
ZO_CreateStringId("FURYSARMORY_ARMORY_BUILDS_TO_VARIATIONS", "Armory builds to variations") -- LAM button half width | ~14 chars, cut off (EN already long) | armory builds to variations
ZO_CreateStringId("FURYSARMORY_MAKES_ONE_VARIATION_FROM_EACH_ARMORY_2", "Makes one variation from each armory build: both bars with morphs, attributes, champion bar, gear and base. The armory doesn't tell which passives a build bought, so those stay as you have them when you load one. For a full copy, load the slot at the armory and press Save new in the window.") -- LAM button tooltip | wraps | armory builds to variations
ZO_CreateStringId("FURYSARMORY_COPY_LATEST_BACKUP", "Copy latest backup") -- LAM button half width | ~14 chars, cut off (EN already long) | armory backup copy
ZO_CreateStringId("FURYSARMORY_SHOWS_YOUR_LATEST_ARMORY_BACKUP_IN_2", "Shows your latest armory backup in a window you can copy from (Select all, then Ctrl+C). One line per detail with tabs between the columns, so it pastes into a spreadsheet.") -- LAM button tooltip | wraps | armory backup, spreadsheet export
ZO_CreateStringId("FURYSARMORY_COPY_FIRST_BACKUP", "Copy first backup") -- LAM button half width | ~14 chars, cut off (EN already long) | armory backup copy
ZO_CreateStringId("FURYSARMORY_THE_SAME_FOR_YOUR_VERY_FIRST", "The same for your very first backup, kept for good even after later backups.") -- LAM button tooltip | wraps | armory backup
ZO_CreateStringId("FURYSARMORY_GEAR_STORAGE", "Gear storage") -- LAM header | one line, ~40 chars | gear storage in bank
ZO_CreateStringId("FURYSARMORY_WHEN_YOU_LOAD_A_VARIATION_AT", "When you load a variation at your bank or a storage chest in your house, its gear comes out and the last variation's gear goes back in. Away from the bank, gear in your bag goes on and the checklist tells you what is waiting; the next time you open your bank or the chest, a small pop-up asks whether to finish it.") -- LAM description | wraps, no limit | gear storage in bank and house chests
ZO_CreateStringId("FURYSARMORY_USE_THE_BANK_AND_STORAGE_CHESTS", "Use the bank and storage chests") -- settings checkbox label | ~45 chars, wraps | gear storage in the bank
ZO_CreateStringId("FURYSARMORY_LOADING_A_VARIATION_TAKES_ITS_GEAR", "Loading a variation takes its gear out of your open bank or storage chest. Items only move while the bank or chest is open.") -- LAM checkbox tooltip | wraps | gear storage in bank
ZO_CreateStringId("FURYSARMORY_PUT_BACK_GEAR_THE_NEW_VARIATION", "Put back gear the new variation doesn't use") -- LAM checkbox label | ~45 chars, wraps | gear storage in bank
ZO_CreateStringId("FURYSARMORY_AFTER_THE_NEW_GEAR_IS_ON", "After the new gear is on, the gear of the variation you just left goes into the open bank or chest. Nothing else in your bag is ever touched. What doesn't fit stays in your bag and is named.") -- LAM checkbox tooltip | wraps | gear storage in bank
ZO_CreateStringId("FURYSARMORY_KEEP_GEAR_OTHER_VARIATIONS_OF_THIS", "Keep gear other variations of this character use in my bag") -- LAM checkbox label | ~45 chars, wraps (2 lines ok) | gear storage in bank
ZO_CreateStringId("FURYSARMORY_ON_A_PIECE_ANOTHER_VARIATION_OF", "On: a piece another variation of this character also uses stays in your bag when you switch. Off: it goes back to the bank like the rest.") -- LAM checkbox tooltip | wraps | gear storage in bank
ZO_CreateStringId("FURYSARMORY_SIDE_WINDOW_AT_THE_BANK", "Side window at the bank") -- LAM checkbox label | ~45 chars | bank side window
ZO_CreateStringId("FURYSARMORY_A_SMALL_FURY_S_ARMORY_TOOLSET", "A small Fury's Armory Toolset window opens next to your bank or a storage chest and closes with it. Pick a gear set, a group or a variation there and it goes on without leaving the bank. Store puts a set's pieces from your bag into the bank.") -- LAM checkbox tooltip | wraps | bank side window
ZO_CreateStringId("FURYSARMORY_SIDE_WINDOW_AT_THE_INVENTORY", "Side window at the inventory") -- settings checkbox label, also a line in a summary list | ~45 chars, wraps | inventory side window
ZO_CreateStringId("FURYSARMORY_THE_SAME_SMALL_WINDOW_OPENS_NEXT", "The same small window opens next to your inventory and closes with it, so you can look at your gear sets, groups and variations while you go through your bag. Wear puts on what is in your bag. It does not need Gear storage.") -- LAM checkbox tooltip | wraps | inventory side window
ZO_CreateStringId("FURYSARMORY_DUPLICATE_SETS_KEEP_AS_MANY_COPIES", "Duplicate sets: keep as many copies in the bank as you like, so several characters can use the same build. Fury's Armory Toolset takes the copy it saved if it is there, otherwise any copy that matches (same item, trait, quality, enchant and level) and is still in the bank. Two identical rings take two copies.") -- LAM description | wraps, no limit | duplicate gear in bank
ZO_CreateStringId("FURYSARMORY_LOOK_2", "Look") -- settings header and summary line | one line, ~40 chars | appearance (look)
ZO_CreateStringId("FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP", "Save new and Update also keep your look: the skill style on every skill the variation has, your outfit, title, costume, hat, hair, skin, polymorph, markings, adornments, personality, mount and pet. Loading the variation puts them back at the end, one at a time. If you have an addon that puts your look back when you load an armory build, it still works for the base; this covers each variation.") -- LAM description | wraps, no limit | appearance (outfit, collectibles) per variation
ZO_CreateStringId("FURYSARMORY_SAVE_AND_PUT_BACK_MY_LOOK", "Save and put back my look") -- settings checkbox label | ~45 chars, wraps | appearance (look)
ZO_CreateStringId("FURYSARMORY_VARIATIONS_SAVED_BEFORE_YOU_TURN_THIS", "Variations saved before you turn this on have no look yet: load one, put on its look, and press Update. Nothing changes in a fight or while you talk to someone; it carries on once you step away.") -- LAM checkbox tooltip | wraps | appearance per variation
ZO_CreateStringId("FURYSARMORY_QUICKSLOTS_2", "Quickslots") -- settings header and summary line | one line, ~40 chars | quickslots
ZO_CreateStringId("FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_2", "Save new and Update also keep your quickslot wheel: potions, food, mementos and the rest. Loading the variation puts the same things back in the same slots, so a tank and a damage variation on the same base each get their own.") -- LAM description | wraps, no limit | quickslot wheel per variation
ZO_CreateStringId("FURYSARMORY_SAVE_AND_PUT_BACK_MY_QUICKSLOTS", "Save and put back my quickslots") -- settings checkbox label | ~45 chars, wraps | quickslots
ZO_CreateStringId("FURYSARMORY_AN_ITEM_IS_TAKEN_FROM_YOUR", "An item is taken from your bag: the exact one you saved first, otherwise another of the same kind. One you have none of is named in chat and its slot is left as it is. Variations saved before you turn this on have no quickslots yet: load one, set its quickslots, and press Update.") -- LAM checkbox tooltip | wraps | quickslot wheel per variation
ZO_CreateStringId("FURYSARMORY_SAVED_GEAR", "Saved gear") -- LAM header | one line, ~40 chars | locking saved gear
ZO_CreateStringId("FURYSARMORY_FOR_THE_PIECES_SAVED_IN_THIS", "For the pieces saved in this character's gear sets and variations. If you have an addon that locks or marks your gear, pick one of the two so they don't get in each other's way.") -- LAM description | wraps | locking or marking saved gear
ZO_CreateStringId("FURYSARMORY_LOCK_SAVED_GEAR", "Lock saved gear") -- settings checkbox label and summary line | ~45 chars, wraps | item lock
ZO_CreateStringId("FURYSARMORY_EVERY_PIECE_YOU_SAVE_IN_A", "Every piece you save in a gear set or a variation gets the game's own lock, so it can't be sold, taken apart or traded by mistake. Pieces on you, in your bag and in your bank are locked when you save, when you log in and when you turn this on. Fury's Armory Toolset never unlocks a piece: right-click it and choose Unlock when you want it free again.") -- LAM checkbox tooltip | wraps | item lock
ZO_CreateStringId("FURYSARMORY_MARK_SAVED_GEAR_IN_MY_BAG", "Mark saved gear in my bag and bank") -- settings checkbox label | ~45 chars, wraps | marking saved gear
ZO_CreateStringId("FURYSARMORY_SAVED_PIECES_SHOW_A_SMALL_VIOLET", "Saved pieces show a small violet armory icon on the corner of their picture in your bag, bank and storage chest lists.") -- settings tooltip | long, wraps | marking saved gear
ZO_CreateStringId("FURYSARMORY_AUTO_LOAD_THE_BASE", "Auto load the base") -- settings header and summary line | one line, ~40 chars | armory bases
ZO_CreateStringId("FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_ITS", "When a load waits for its base and you open an armory station or your armory assistant, Fury's Armory Toolset loads the armory build that holds that base and closes the game's \"Build Equipped\" pop-up. The load then carries on by itself. With no load waiting, the armory works as usual.") -- LAM description | wraps, no limit | armory station auto load
ZO_CreateStringId("FURYSARMORY_AUTO_LOAD_THE_BASE_AT_THE", "Auto load the base at the armory") -- settings checkbox label | ~45 chars, wraps | armory bases
ZO_CreateStringId("FURYSARMORY_LOADS_ONLY_THE_ARMORY_BUILD_THE", "Loads only the armory build the load checklist names. For champion points waiting on a free armory load, only a build saved with no points spent. Nothing happens in a fight.") -- LAM checkbox tooltip | wraps | armory station auto load
ZO_CreateStringId("FURYSARMORY_SUMMON_MY_ARMORY_ASSISTANT", "Summon my armory assistant") -- settings checkbox label and summary line | ~45 chars, wraps | armory assistant
ZO_CreateStringId("FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_AN", "When a load waits for an armory build and you own an armory assistant, it is called once, so you only have to talk to it. The load checklist always has a Summon armory assistant button for this step.") -- LAM checkbox tooltip | wraps | armory assistant summon
ZO_CreateStringId("FURYSARMORY_SUMMON_MY_BANKER_ASSISTANT", "Summon my banker assistant") -- settings checkbox label and summary line | ~45 chars, wraps | banker assistant
ZO_CreateStringId("FURYSARMORY_WHEN_THE_LOAD_CHECKLIST_S_GEAR", "When the load checklist's Gear step waits on your bank (gear to take out, or gear you took off to put back) and you own a banker assistant, it is called, so you only have to talk to it. The Gear step always has a Summon banker assistant button too.") -- LAM checkbox tooltip | wraps | banker assistant summon
ZO_CreateStringId("FURYSARMORY_ARMORY_STYLE", "Armory style") -- LAM header | one line, ~40 chars | armory screen extras
ZO_CreateStringId("FURYSARMORY_EXTRAS_FOR_THE_GAME_S_OWN", "Extras for the game's own armory screen. Your look (outfit, title, costume, mount, pet, skill styles and the rest) now goes with each variation instead: see Look above. Loading an armory build no longer changes your look.\n\nThis used to be in Quality of Life. Your settings from there are brought over by themselves the first time Fury's Armory Toolset is on.") -- LAM description | wraps, no limit | armory screen extras
ZO_CreateStringId("FURYSARMORY_CURRENT_BUILD_ON_THE_ARMORY_SCREEN", "Current build on the armory screen") -- LAM checkbox label | ~45 chars, wraps | armory screen extras
ZO_CreateStringId("FURYSARMORY_SHOWS_CURRENT_BUILD_WITH_THE_ICON", "Shows \"Current build:\" with the icon and name of the build you have on now, at the top of the armory screen. It compares your skills on both bars and your gear (the very same items) with each build; champion points are not compared. If none matches, for example after you changed a skill or a piece of gear by hand, it says UNK (/farmory armorycheck says why). Keyboard mode only.") -- LAM checkbox tooltip | wraps | armory screen extras
ZO_CreateStringId("FURYSARMORY_LOCK_BUTTON_FOR_ARMORY_BUILDS", "Lock button for armory builds") -- LAM checkbox label | ~45 chars | armory screen extras
ZO_CreateStringId("FURYSARMORY_ADDS_A_LOCK_NEXT_TO_THE", "Adds a lock next to the open build's arrow on the armory screen. Click it to lock that build: Save is greyed out for it so you can't overwrite it by accident; loading still works. Locks are per character. Turning this switch off lifts every lock (they come back if you turn it on again).") -- LAM checkbox tooltip | wraps | armory build lock
ZO_CreateStringId("FURYSARMORY_SORT_THE_ARMORY_BUILDS", "Sort the armory builds") -- LAM checkbox label | ~45 chars | armory screen extras
ZO_CreateStringId("FURYSARMORY_ADDS_SORT_AT_THE_TOP_RIGHT", "Adds \"Sort:\" at the top right of the armory screen. Click it to list your builds in the game's order, by name, by first saved, last saved, last loaded or group role. Only the order of the list changes: build numbers and what each build holds stay the same. The game keeps no dates for builds, so the times start counting from the first save or load with this on. Keyboard mode only.") -- LAM checkbox tooltip | wraps | armory build sorting
ZO_CreateStringId("FURYSARMORY_ADDS_SUGGEST_A_NAME_TO_THE", "Adds \"Suggest a name\" to the armory's build settings window (where you rename a build and pick its icon). Click it to fill in the base's name: B and a number, the curse (Clean, Vamp or WW), then the mundus without \"The\". Example: B1 WW Thief. A build already named B1, B2 and so on keeps its number; otherwise it gets the lowest number not used yet. You can edit the name before closing. Keyboard mode only.") -- LAM checkbox tooltip (example names stay English codes) | wraps | armory build names
ZO_CreateStringId("FURYSARMORY_COPIES_QUALITY_OF_LIFE_S_ARMORY", "Copies Quality of Life's Armory style settings and saved looks (every character) into Fury's Armory Toolset, replacing what is here, and gives the looks to your variations that have none. Quality of Life has to be on in your AddOns list. Its own copy is never changed.") -- LAM button tooltip | wraps | import from addon Quality of Life
ZO_CreateStringId("FURYSARMORY_ACCOUNT_SYNC_BUILDS", "Account Sync builds") -- LAM header | one line, ~40 chars | builds from addon Account Sync
ZO_CreateStringId("FURYSARMORY_FURY_S_ACCOUNT_SYNC_USED_TO", "Fury's Account Sync used to save character builds too. The first time Fury's Armory Toolset is on, those builds are brought over by themselves as shared builds, so every character on every account on this PC sees them. Account Sync only kept the skill bars, champion bar, quickslots and gear: loading one buys and slots its bar skills and leaves your other skills and attributes as they are.\n\nAccount Sync's builds section steps aside while Fury's Armory Toolset is on.") -- LAM description | wraps, no limit | builds from addon Account Sync
ZO_CreateStringId("FURYSARMORY_BRINGS_ACCOUNT_SYNC_S_SAVED_BUILDS", "Brings Account Sync's saved builds over again as shared builds, replacing the ones brought over before. Account Sync has to be on in your AddOns list. Its own copy is never changed.") -- LAM button tooltip | wraps | builds from addon Account Sync
ZO_CreateStringId("FURYSARMORY_THIS_GUIDE_SHOWS_YOU_EVERY_PART", "This guide shows you every part of Fury's Armory Toolset, one step at a time. Back, Next and Skip are at the bottom. Every switch here is the real one: what you set here is set.") -- guide note on the first step | long, wraps | walkthrough
ZO_CreateStringId("FURYSARMORY_EVERY_SWITCH_HERE_IS_ALSO_IN", "Every switch here is also in Fury's Armory Toolset settings, with more details.") -- guide note on middle steps | long, wraps | walkthrough
ZO_CreateStringId("FURYSARMORY_YOU_CAN_OPEN_THIS_GUIDE_AGAIN", "You can open this guide again at any time: Fury's Armory Toolset settings > Start here, or type /farmory start.") -- guide note on the last step | long, wraps | walkthrough
ZO_CreateStringId("FURYSARMORY_OPEN_FURY_S_ARMORY_TOOLSET", "Open Fury's Armory Toolset") -- LAM half width button | ~14 chars, English is already longer | main window
ZO_CreateStringId("FURYSARMORY_OPENS_THE_FURY_S_ARMORY_TOOLSET_2", "Opens the Fury's Armory Toolset window next to this guide.\n(also /farmory, or a key you set in Controls > Fury's Addons)") -- tooltip of that button | long, wraps | main window, keybinds
ZO_CreateStringId("FURYSARMORY_WELCOME_TO_FURY_S_ARMORY_TOOLSET", "Welcome to Fury's Armory Toolset") -- guide step title | one line, ~40 chars | walkthrough
ZO_CreateStringId("FURYSARMORY_THE_GAME_S_ARMORY_HAS_ONLY", "The game's armory has only a few slots. Fury's Armory Toolset lets you keep as many builds as you like.") -- guide intro text | long, wraps | walkthrough
ZO_CreateStringId("FURYSARMORY_IT_STARTS_TURNED_OFF_WHILE_IT", "It starts turned off. While it is off, it does nothing at all. Turn it on to begin:") -- guide text | long, wraps | addon on/off
ZO_CreateStringId("FURYSARMORY_OFF_IT_DOES_NOTHING_AT_ALL", "Off, it does nothing at all: no window, no chat lines. You can turn it off again here or in Fury's Armory Toolset settings.") -- tooltip of the turn on checkbox | long, wraps | addon on/off
ZO_CreateStringId("FURYSARMORY_TWO_WORDS_TO_KNOW_BASE_AND", "Two words to know: base and variation") -- guide step title | one line, ~40 chars | armory bases and variations
ZO_CreateStringId("FURYSARMORY_YOUR_CURSE_CLEAN_VAMPIRE_OR_WEREWOLF", "Your curse (Clean, Vampire or Werewolf) and your mundus. Only the game's armory can change those, so the base lives in an armory slot.") -- guide box text under the heading Base | long, wraps | curse and mundus
ZO_CreateStringId("FURYSARMORY_SAVE_EACH_BASE_WITH_ONLY_THE", "Save each base with only the curse and mundus: no champion, attribute or skill points spent. Changing points you already spent takes a respec, and a respec takes time and sometimes gold. With nothing spent, no respec is needed: Fury's Armory Toolset just spends your points on what each variation uses. That saves you time and trouble.") -- guide box text | long, wraps | respec, armory bases
ZO_CreateStringId("FURYSARMORY_SAVE_BASES_WITH_NOTHING_SPENT", "Save bases with nothing spent") -- guide box heading | one line, ~40 chars | armory bases
ZO_CreateStringId("FURYSARMORY_EVERYTHING_ELSE_SKILLS_AND_MORPHS_ALL", "Everything else: skills and morphs, all your bars (werewolf bar too), attributes, gear, champion points and the champion bar. Fury's Armory Toolset keeps those, as many as you like.") -- guide box text under the heading Variation | long, wraps | skills, champion points
ZO_CreateStringId("FURYSARMORY_CHANGING_TO_ANOTHER_VARIATION_IS_FREE", "Changing to another variation is free, and Fury's Armory Toolset does it for you.") -- guide text | long, wraps | variations
ZO_CreateStringId("FURYSARMORY_CHANGING_THE_BASE_TAKES_A_TRIP", "Changing the base takes a trip to an armory: your armory assistant, or an armory station in a guild hall or a house.") -- guide text | long, wraps | armory station
ZO_CreateStringId("FURYSARMORY_DON_T_WORRY_ABOUT_GETTING_ANYTHING", "Don't worry about getting anything wrong. All of this can be changed later, for free.") -- guide box text | long, wraps | walkthrough
ZO_CreateStringId("FURYSARMORY_TAKE_THE_SIMPLE_PATH", "Take the simple path") -- guide step title | one line, ~40 chars | armory bases plan
ZO_CreateStringId("FURYSARMORY_EVERYTHING_EXCEPT_YOUR_CURSE_CAN_BE", "Everything except your curse can be changed in a well equipped guild hall: the armory station and every mundus stone. Your guild doesn't have one? There are plenty of free ones you can visit.") -- guide box text | long, wraps | guild hall, mundus stones
ZO_CreateStringId("FURYSARMORY_A_GUILD_HALL_DOES_THE_REST", "A guild hall does the rest") -- guide box heading | one line, ~40 chars | guild hall
ZO_CreateStringId("FURYSARMORY_SO_ONE_VAMPIRE_BASE_AND_ONE", "So one Vampire base and one Werewolf base cover every variation you may ever want. Clean needs no slot: the cure is free in the Crown Store.") -- guide text | long, wraps | vampire/werewolf bases
ZO_CreateStringId("FURYSARMORY_MORE_SLOTS_LET_YOU_SKIP_THE", "More slots let you skip the trip to a mundus stone for the builds you play most:") -- guide text | long, wraps | armory slots
ZO_CreateStringId("FURYSARMORY_YOU_HAVE_ARMORY_YOUR_PLAN_IS", "|cFFC857You have <<1>> armory <<2>>.|r Your plan is marked in yellow.") -- guide text (colored), <<1>> number, <<2>> slot or slots | long, wraps | armory slots
ZO_CreateStringId("FURYSARMORY_SLOT_6", "slot") -- fragment: used as <<2>> when the count is 1 | -- | armory slots
ZO_CreateStringId("FURYSARMORY_SLOTS_3", "slots") -- fragment: used as <<2>> when the count is not 1 | -- | armory slots
ZO_CreateStringId("FURYSARMORY_VAMPIRE_AND_WEREWOLF_EACH_WITH_THE", "Vampire and Werewolf, each with the mundus for your role.") -- guide box text | long, wraps | armory bases plan
ZO_CreateStringId("FURYSARMORY_N2_SLOTS_1_ROLE_DPS_TANK", "2 slots: 1 role (DPS, Tank or Heal)") -- guide box heading | one line, ~40 chars | armory bases plan
ZO_CreateStringId("FURYSARMORY_THE_2_BASES_ABOVE_PLUS_VAMPIRE", "The 2 bases above, plus Vampire and Werewolf with the mundus for your second role.") -- guide box text | long, wraps | armory bases plan
ZO_CreateStringId("FURYSARMORY_N4_SLOTS_2_ROLES", "4 slots: 2 roles") -- guide box heading | one line, ~40 chars | armory bases plan
ZO_CreateStringId("FURYSARMORY_THE_4_BASES_ABOVE_PLUS_VAMPIRE", "The 4 bases above, plus Vampire and Werewolf with the mundus for your third role.") -- guide box text | long, wraps | armory bases plan
ZO_CreateStringId("FURYSARMORY_N6_SLOTS_ALL_3_ROLES", "6 slots: all 3 roles") -- guide box heading | one line, ~40 chars | armory bases plan
ZO_CreateStringId("FURYSARMORY_ALL_6_PLUS_ONE_OFF_MUNDUS", "All 6, plus one-off mundus bases for specialty builds. Handy where you can't reach a mundus stone, like in a trial: call your armory assistant before the scoring starts.") -- guide box text | long, wraps | armory bases plan, trials
ZO_CreateStringId("FURYSARMORY_N10_SLOTS_SPECIALTY_BUILDS", "10 slots: specialty builds") -- guide box heading | one line, ~40 chars | armory bases plan
ZO_CreateStringId("FURYSARMORY_THE_FIRST_TWO_SLOTS_ARE_FREE", "The first two slots are free. More slots have to be bought in the Crown Store.") -- guide text | long, wraps | armory slots, Crown Store
ZO_CreateStringId("FURYSARMORY_THE_NUBER_GUILD_HALL_HAS_AN", "The nUber Guild Hall has an armory station and every mundus stone. Or get the Armory Station free in the Crown Store and place it in any of your homes. Don't have a home? The quest Room to Spare gives you a free inn room: Felande Demarie, in your alliance's capital (Vulkhel Guard, Daggerfall or Ebonheart, among others).") -- guide box text | long, wraps | guild hall, housing, quest
ZO_CreateStringId("FURYSARMORY_NO_GUILD_HALL_YET", "No guild hall yet?") -- guide box heading | one line, ~40 chars | guild hall
ZO_CreateStringId("FURYSARMORY_TRAVELS_TO_FURY_S_GUILD_HALL_2", "Travels to Fury's guild hall. It has an armory station and every mundus stone.") -- tooltip of the guild hall travel button | long, wraps | guild hall travel
ZO_CreateStringId("FURYSARMORY_ALREADY_USING_THE_ARMORY", "Already using the armory?") -- guide step title | one line, ~40 chars | armory import
ZO_CreateStringId("FURYSARMORY_YOU_LOSE_NOTHING_TWO_BUTTONS_GET", "You lose nothing. Two buttons get you started (turn Fury's Armory Toolset on in step 1 first).") -- guide intro text | long, wraps | armory import
ZO_CreateStringId("FURYSARMORY_N1_CLICK_BACK_UP_ARMORY_IT", "1. Click Back up armory. It writes down every armory build you have. Your first copy is kept for good.") -- guide text, names the Back up armory button | long, wraps | armory backup
ZO_CreateStringId("FURYSARMORY_A_WRITTEN_COPY_OF_EVERY_ARMORY", "A written copy of every armory build. Your first copy is kept for good.") -- tooltip of the Back up armory button | long, wraps | armory backup
ZO_CreateStringId("FURYSARMORY_N2_CLICK_FROM_ARMORY_IT_MAKES", "2. Click From armory. It makes one variation from each armory build.") -- guide text, names the From armory button | long, wraps | armory import
ZO_CreateStringId("FURYSARMORY_ONE_VARIATION_FROM_EACH_ARMORY_BUILD", "One variation from each armory build. Empty armory slots make one variation called Blank.") -- tooltip of the From armory button | long, wraps | armory import
ZO_CreateStringId("FURYSARMORY_THE_GAME_DOESN_T_TELL_ADDONS", "The game doesn't tell addons which passives an armory build bought. So load each armory build at the armory once, and Fury's Armory Toolset keeps a full copy by itself.") -- guide box text | long, wraps | skill passives, armory
ZO_CreateStringId("FURYSARMORY_GOOD_TO_KNOW", "Good to know") -- guide box heading | one line, ~40 chars | walkthrough
ZO_CreateStringId("FURYSARMORY_LOADING_A_BLANK_ARMORY_BUILD_AT", "Loading a blank armory build at the armory resets everything on that character: mundus, curse, attributes, skills, gear, everything.") -- guide warning box text | long, wraps | armory reset
ZO_CreateStringId("FURYSARMORY_CAREFUL", "Careful") -- guide warning box heading | one line, short | armory reset
ZO_CreateStringId("FURYSARMORY_NO_ARMORY_BUILDS_YET_GO_ON", "No armory builds yet? Go on to the next step.") -- guide text | long, wraps | armory import
ZO_CreateStringId("FURYSARMORY_SAVE_YOUR_FIRST_VARIATION", "Save your first variation") -- guide step title | one line, ~40 chars | saving a variation
ZO_CreateStringId("FURYSARMORY_N1_SET_UP_YOUR_CHARACTER_THE", "1. Set up your character the way you want it: skills, bars, attributes, gear and champion points.") -- guide text | long, wraps | saving a variation
ZO_CreateStringId("FURYSARMORY_N2_CLICK_OPEN_FURY_S_ARMORY", "2. Click Open Fury's Armory Toolset below (or type /farmory).") -- guide text, names the Open button | long, wraps | saving a variation
ZO_CreateStringId("FURYSARMORY_N3_CLICK_SAVE_NEW_AND_GIVE", "3. Click Save new and give it a name. That's it.") -- guide text, names the Save new button | long, wraps | saving a variation
ZO_CreateStringId("FURYSARMORY_A_GOOD_START_ONE_DPS_VARIATION", "A good start: one DPS variation and one Crafting variation (crafting passives on, a gear set for writs). Switching between them shows what Fury's Armory Toolset does.") -- guide text | long, wraps | crafting writs, gear sets
ZO_CreateStringId("FURYSARMORY_LOAD_A_VARIATION", "Load a variation") -- guide step title | one line, ~40 chars | loading a variation
ZO_CreateStringId("FURYSARMORY_N1_PICK_A_VARIATION_IN_THE", "1. Pick a variation in the list.") -- guide text | long, wraps | loading a variation
ZO_CreateStringId("FURYSARMORY_N2_CLICK_LOAD_OR_DOUBLE_CLICK", "2. Click Load, or double-click it.") -- guide text | long, wraps | loading a variation
ZO_CreateStringId("FURYSARMORY_N3_A_CHECKLIST_OPENS_WITH_EVERY", "3. A checklist opens with every step: Armory, Curse, Mundus, Champion points, Skills and bars, Gear, Attributes. Steps that are already right tick themselves. The rest run on their own.") -- guide text, names the checklist steps | long, wraps | load checklist
ZO_CreateStringId("FURYSARMORY_N4_SOME_STEPS_WAIT_A_FEW", "4. Some steps wait a few seconds, because the game makes you wait between changes. You see a countdown.") -- guide text | long, wraps | load checklist
ZO_CreateStringId("FURYSARMORY_SKILLS_YOU_ALREADY_BOUGHT_STAY_BOUGHT", "Skills you already bought stay bought, so a swap that only moves skills on your bars is instant.") -- guide box text | long, wraps | skills
ZO_CreateStringId("FURYSARMORY_CHANGED_SOMETHING_LATER_LOAD_IT_CHANGE", "Changed something later? Load it, change it, and click Update.") -- guide text, names the Update button | long, wraps | updating a variation
ZO_CreateStringId("FURYSARMORY_MADE_A_MISTAKE_UNDO_PUTS_BACK", "Made a mistake? Undo puts back what you had before the last load.") -- guide text, names the Undo button | long, wraps | loading a variation
ZO_CreateStringId("FURYSARMORY_LIKE_ONE_A_LOT_CLICK_THE", "Like one a lot? Click the star at the front of its row. Favorites show in gold, at the top.") -- guide text | long, wraps | favorites
ZO_CreateStringId("FURYSARMORY_KEEP_YOUR_GEAR_IN_THE_BANK", "Keep your gear in the bank") -- guide step title | one line, ~40 chars | gear storage in the bank
ZO_CreateStringId("FURYSARMORY_BAG_FULL_OF_GEAR_SETS_TURN", "Bag full of gear sets? Turn this on and your sets can live in the bank.") -- guide intro text | long, wraps | gear storage in the bank
ZO_CreateStringId("FURYSARMORY_LOADING_A_VARIATION_AT_YOUR_BANK", "Loading a variation at your bank or a storage chest in your house takes its gear out, and puts the last variation's gear back in. Items only move while the bank or chest is open.") -- text under a guide switch | long, wraps | gear storage in the bank
ZO_CreateStringId("FURYSARMORY_LOAD_AWAY_FROM_THE_BANK_GEAR", "Load away from the bank? Gear in your bag goes on, and the checklist tells you what is waiting. The next time you open the bank, a pop-up asks if you want to finish.") -- guide text | long, wraps | gear storage in the bank
ZO_CreateStringId("FURYSARMORY_WANT_A_VARIATION_S_GEAR_TO", "Want a variation's gear to stay in your bag for fast swaps? Under the list, set Keep in to Bag.") -- guide text, names the Keep in drop-down | long, wraps | gear storage
ZO_CreateStringId("FURYSARMORY_A_SMALL_FURY_S_ARMORY_TOOLSET_2", "A small Fury's Armory Toolset window opens next to your inventory and closes with it, so your gear sets, groups and variations are in view while you go through your bag. It does not need the bank switch above.") -- text under a guide switch | long, wraps | inventory side window
ZO_CreateStringId("FURYSARMORY_GEAR_SETS_AND_GROUPS", "Gear sets and groups") -- guide step title | one line, ~40 chars | gear sets
ZO_CreateStringId("FURYSARMORY_WANT_TO_SWAP_JUST_ONE_SET", "Want to swap just one set, not a whole build? Use the Gear sets tab in the window.") -- guide intro text | long, wraps | gear sets
ZO_CreateStringId("FURYSARMORY_N1_OPEN_THE_GEAR_SETS_TAB", "1. Open the Gear sets tab and press New set. Pick Armor, Jewelry, Monster or Custom (any 1 to 14 slots), then pick one piece: the other slots fill in with matching pieces you own. Every character shares the same set list.") -- guide text, names tab and button | long, wraps | gear sets
ZO_CreateStringId("FURYSARMORY_N2_CLICK_WEAR_ONLY_THAT_SET", "2. Click Wear. Only that set goes on. The rest of your gear stays.") -- guide text, names the Wear button | long, wraps | gear sets
ZO_CreateStringId("FURYSARMORY_N3_THE_GROUPS_TAB_PUTS_SEVERAL", "3. The Groups tab puts several sets together under one name, like your off tank outfit. Wear puts them all on at once.") -- guide text | long, wraps | gear set groups
ZO_CreateStringId("FURYSARMORY_N4_A_VARIATION_CAN_USE_SETS", "4. A variation can use sets too: pick it and press Gear sets under the side panel. Add sets from the list, or From what I wear makes them from what you have on.") -- guide text, names buttons | long, wraps | gear sets in variations
ZO_CreateStringId("FURYSARMORY_BEFORE_ANYTHING_MOVES_FURY_S_ARMORY", "Before anything moves, Fury's Armory Toolset counts your sets. If one would be short or over, it tells you and asks first.") -- guide text | long, wraps | gear sets
ZO_CreateStringId("FURYSARMORY_YOUR_LOOK_QUICKSLOTS_AND_SAVED_GEAR", "Your look, quickslots and saved gear") -- guide step title | one line, ~40 chars | look, quickslots, item lock
ZO_CreateStringId("FURYSARMORY_EXTRAS_THAT_GO_WITH_EACH_VARIATION", "Extras that go with each variation. All of them start turned off.") -- guide intro text | long, wraps | look, quickslots, item lock
ZO_CreateStringId("FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_3", "Save new and Update also keep your skill styles, outfit, title, costume, mount, pet and the rest of your look. Loading the variation puts them back. Variations saved before you turn this on have no look yet: load one, put on its look, and press Update.") -- text under a guide switch | long, wraps | appearance (look)
ZO_CreateStringId("FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_4", "Save new and Update also keep your quickslot wheel: potions, food, mementos and the rest. Loading the variation puts the same things back in the same slots. Variations saved before you turn this on have none yet: load one, set its quickslots, and press Update.") -- text under a guide switch | long, wraps | quickslots
ZO_CreateStringId("FURYSARMORY_EVERY_PIECE_YOU_SAVE_IN_A_2", "Every piece you save in a gear set or a variation gets the game's own lock, so it can't be sold, taken apart or traded by mistake. Fury's Armory Toolset never unlocks a piece: right-click it and choose Unlock when you want it free again.") -- text under a guide switch | long, wraps | item lock
ZO_CreateStringId("FURYSARMORY_IF_YOU_HAVE_AN_ADDON_THAT", "If you have an addon that locks or marks your gear, pick only one of the two, so they don't get in each other's way.") -- guide text | long, wraps | item lock and marks
ZO_CreateStringId("FURYSARMORY_TRIPS_TO_THE_ARMORY", "Trips to the armory") -- guide step title | one line, ~40 chars | armory trips
ZO_CreateStringId("FURYSARMORY_WHEN_A_VARIATION_NEEDS_ANOTHER_BASE", "When a variation needs another base, the checklist waits for you at an armory. These switches save you clicks.") -- guide intro text | long, wraps | armory trips
ZO_CreateStringId("FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_ITS_2", "When a load waits for its base and you open an armory station or your armory assistant, Fury's Armory Toolset loads the armory build that holds that base. The load then carries on by itself. With no load waiting, the armory works as usual.") -- text under a guide switch | long, wraps | armory bases
ZO_CreateStringId("FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_AN_2", "When a load waits for an armory build and you own an armory assistant, it is called once, so you only have to talk to it. The checklist always has a Summon armory assistant button for this step too.") -- text under a guide switch | long, wraps | armory assistant
ZO_CreateStringId("FURYSARMORY_WHEN_THE_CHECKLIST_S_GEAR_STEP", "When the checklist's Gear step waits on your bank and you own a banker assistant, it is called, so you only have to talk to it.") -- text under a guide switch | long, wraps | banker assistant
ZO_CreateStringId("FURYSARMORY_NEED_TO_BE_CURED_OF_VAMPIRE", "Need to be cured of Vampire or Werewolf and no armory build is Clean? The checklist opens the Crown Store at the free cure. You buy it yourself: addons never buy anything.") -- guide text | long, wraps | vampire/werewolf cure, Crown Store
ZO_CreateStringId("FURYSARMORY_SHARE_BUILDS_AND_USE_ESO_HUB", "Share builds and use ESO-Hub") -- guide step title | one line, ~40 chars | sharing, ESO-Hub
ZO_CreateStringId("FURYSARMORY_PICK_A_VARIATION_AND_CLICK_SHARE", "Pick a variation and click Share. Now every character on every account on this PC can load it. Each character uses its own copies of the gear. Unshare moves it back to the character that shared it.") -- guide box text | long, wraps | sharing builds
ZO_CreateStringId("FURYSARMORY_SHARED_BUILDS", "Shared builds") -- guide box heading | one line, ~40 chars | sharing builds
ZO_CreateStringId("FURYSARMORY_ON_ESO_HUB_CLICK_COPY_TO", "On ESO-Hub, click Copy to Clipboard under Addon Export. In Fury's Armory Toolset, click ESO-Hub at the top and paste it. You see what the build holds, checked against your character. Save as variation adds it. Nothing changes until you load it.") -- guide box text, ESO-Hub site labels stay English | long, wraps | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_ESO_HUB_BUILDS", "ESO-Hub builds") -- guide box heading | one line, ~40 chars | ESO-Hub import
ZO_CreateStringId("FURYSARMORY_YOU_CAN_ALSO_SEND_A_VARIATION", "You can also send a variation the other way: Open on ESO-Hub fills in ESO-Hub's build editor (the game asks first).") -- guide text | long, wraps | ESO-Hub export
ZO_CreateStringId("FURYSARMORY_ON_3", "|c7CD992on|r  ") -- fragment: colored on prefix, joined as X .. setting name in a summary list | very tight | settings summary
ZO_CreateStringId("FURYSARMORY_OFF_2", "|c8A86B0off|r  ") -- fragment: colored off prefix, joined as X .. setting name in a summary list | very tight | settings summary
ZO_CreateStringId("FURYSARMORY_YOU_RE_SET", "You're set") -- walkthrough step title (last step) | one line, ~40 chars | armory setup guide
ZO_CreateStringId("FURYSARMORY_GEAR_IN_THE_BANK", "Gear in the bank") -- walkthrough summary line after an on/off mark | one line, ~40 chars | gear storage feature
ZO_CreateStringId("FURYSARMORY_MARK_SAVED_GEAR", "Mark saved gear") -- walkthrough summary line after an on/off mark | one line, ~40 chars | inventory icons on saved gear
ZO_CreateStringId("FURYSARMORY_WANT_A_KEY_TO_OPEN_THE", "Want a key to open the window? Press Esc, click Controls, then click Fury's Addons. Look under Fury's Armory Toolset.") -- walkthrough step text, wraps | no limit | keybinds, Controls menu
ZO_CreateStringId("FURYSARMORY_OPEN_SETTINGS", "Open settings") -- button in walkthrough window (Start here), half width | ~250 px, font shrinks | addon settings
ZO_CreateStringId("FURYSARMORY_OPENS_FURY_S_ARMORY_TOOLSET_SETTINGS", "Opens Fury's Armory Toolset settings.") -- button tooltip | long, wraps | addon settings
ZO_CreateStringId("FURYSARMORY_VIDEO_TUTORIAL", "Video tutorial") -- button in walkthrough window (Start here), half width | ~250 px, font shrinks | help video
ZO_CreateStringId("FURYSARMORY_OPENS_THE_VIDEO_TUTORIAL_ON_YOUTUBE", "Opens the video tutorial on YouTube in your web browser. The game asks first.") -- button tooltip | long, wraps | help video, opens web browser
ZO_CreateStringId("FURYSARMORY_FURY_S_ARMORY_TOOLSET_START_HERE", "Fury's Armory Toolset: Start here") -- window title of the walkthrough | one line, ~50 chars | armory setup guide

-- Window titles in the XML files
ZO_CreateStringId("FURYSARMORY_LOADING_2", "Loading") -- window title placeholder (XML) | one line, ~30 chars | load checklist
ZO_CreateStringId("FURYSARMORY_ARMORY_BACKUP_2", "Armory backup") -- window title placeholder (XML) | one line, ~35 chars | armory backup
ZO_CreateStringId("FURYSARMORY_GEAR_SET_2", "Gear set") -- window title of the gear set editor | one line, ~30 chars | gear sets
ZO_CreateStringId("FURYSARMORY_GROUP_4", "Group") -- column header (groups mode) and editor window title | w 250 px / one line | gear set groups
ZO_CreateStringId("FURYSARMORY_SET_SHORT", "set") -- word after a count in the type column (1 set) | very tight, w 104 px | gear set groups
ZO_CreateStringId("FURYSARMORY_SETS_SHORT", "sets") -- word after a count in the type column (2 sets) | very tight, w 104 px | gear set groups
ZO_CreateStringId("FURYSARMORY_SETS_HEAD", "Sets") -- column header (groups mode) | very tight, w 104 px | gear set groups
ZO_CreateStringId("FURYSARMORY_COUNT_WORDS", "<<1>> <<2>>") -- count and noun, <<1>> number <<2>> word | short | lists

-- 2026.12.19.14: icon view, scribed skills link, scribing at an altar
ZO_CreateStringId("FURYSARMORY_VIEW", "View: ") -- dropdown prefix, joined with Icons or Text | tight, dropdown min 120 px | side panel view
ZO_CreateStringId("FURYSARMORY_VIEW_ICONS", "Icons") -- dropdown choice | tight, ~10 chars | side panel view
ZO_CreateStringId("FURYSARMORY_VIEW_TEXT", "Text") -- dropdown choice | tight, ~10 chars | side panel view
ZO_CreateStringId("FURYSARMORY_VIEW_TIP", "Show the picked variation as icons (hover one for the game's tooltip) or as a text list.") -- dropdown tooltip | long, wraps | side panel view
ZO_CreateStringId("FURYSARMORY_ICONS_CHAMPION", "Champion bar") -- section heading in the icons view | one line, ~25 chars | champion bar
ZO_CreateStringId("FURYSARMORY_ICONS_GEAR", "Gear") -- section heading in the icons view | one line, ~25 chars | gear
ZO_CreateStringId("FURYSARMORY_ICONS_SETS", "Sets") -- section heading in the icons view | one line, ~25 chars | gear sets
ZO_CreateStringId("FURYSARMORY_ICONS_SET_COUNT", "<<1>> / <<2>>") -- right-aligned count beside a set name, pieces worn / max | 128 px | gear sets
ZO_CreateStringId("FURYSARMORY_ICONS_SET_COUNT_BACK", "<<1>> / <<2>> back bar") -- right-aligned count, pieces on the back bar / max (128 px, small font) | ~18 chars | gear sets, back bar
ZO_CreateStringId("FURYSARMORY_SCRIBED_SHOW_ALL", "Show all scribed skills (<<1>> more)") -- clickable text link in the side panel, <<1>> count | one line, ~45 chars | scribed skills (Scribing)
ZO_CreateStringId("FURYSARMORY_SCRIBED_SHOW_SLOTTED", "Show only the scribed skills on the bars") -- clickable text link in the side panel | one line, ~45 chars | scribed skills (Scribing)
ZO_CreateStringId("FURYSARMORY_SCRIBE_AT_ALTAR", " Open a scribing altar and Fury's Armory Toolset offers to scribe them (<<1>> ink).") -- fragment: appended sentence, <<1>> = ink count | no limit | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_WHY_LOCKED", "a script or the grimoire isn't unlocked yet") -- reason after a skill name in the scribe dialog list | wraps | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_WHY_COMBO", "these scripts don't go together") -- reason after a skill name in the scribe dialog list | wraps | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_TITLE", "Scribe skills") -- title of the scribe confirm dialog | one line, ~30 chars | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_ASK", "Scribe <<1[nothing/1 skill/$d skills]>> for <<2>>?") -- scribe confirm dialog text; <<1>> count with plural forms, <<2>> variation name | wraps | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_COST", "This uses <<1>> <<2>>. You have <<3>>.") -- scribe dialog text; <<1>> amount, <<2>> ink name, <<3>> amount owned | wraps | scribing ink
ZO_CreateStringId("FURYSARMORY_SCRIBE_BUTTON", "Scribe") -- confirm button in the scribe dialog | ~14 chars | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_NONE", "<<1>> needs other scripts, but none of them can be scribed:") -- scribe dialog text; <<1>> variation name, a list follows | wraps | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_NO_INK", "<<1>> needs <<2>> <<3>> to scribe these. You have <<4>>.") -- scribe dialog text; <<1>> variation, <<2>> amount, <<3>> ink name, <<4>> owned | wraps | scribing ink
ZO_CreateStringId("FURYSARMORY_SCRIBE_GO", "Scribing <<1>>: <<2>>.") -- chat line; <<1>> skill name, <<2>> list of scripts | no limit | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_ALL_DONE", "Scribing done.") -- chat line | no limit | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_FAILED", "Scribing stopped:") -- chat line, followed by the game reason text | no limit | scribing

-- 2026.12.19.16: Set up my bases
ZO_CreateStringId("FURYSARMORY_SETUP_TITLE", "Set up my bases") -- button (half width, font shrinks) and box title in walkthrough | ~30 chars | base setup guide
ZO_CreateStringId("FURYSARMORY_SETUP_INTRO", "Fury's Armory Toolset does the work. You only do what the game doesn't let an addon do. Close this any time: /farmory setup brings you back to the same step.") -- intro label at the top of the base setup window, font 16 | wraps, ~3 lines | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_CLOSE", "Close (pick up later)") -- Fury button in setup guide (shrinks to 13) | ~25 chars | setup guide
ZO_CreateStringId("FURYSARMORY_SETUP_CLOSE_TIP", "Closes this window. Your place is kept: /farmory setup or Start here opens it at the same step.") -- button tooltip | wraps | setup guide
ZO_CreateStringId("FURYSARMORY_SETUP_S_BACKUP", "Back up your armory") -- setup guide step name and page header | one line, ~35 chars | armory backup
ZO_CreateStringId("FURYSARMORY_SETUP_S_EARLY", "Keep your <<1>> curse") -- setup guide step name, <<1>> = curse name | one line, ~35 chars | vampire/werewolf curse
ZO_CreateStringId("FURYSARMORY_SETUP_S_PASSIVES", "Save each build's passives") -- setup guide step name and page header | one line, ~35 chars | skill passives
ZO_CreateStringId("FURYSARMORY_SETUP_S_PLAN", "Choose your bases") -- setup guide step name and page header | one line, ~35 chars | bases (curse + mundus)
ZO_CreateStringId("FURYSARMORY_SETUP_S_CURSE", "Get your curse") -- setup walkthrough step title | one line, ~30 chars (guess) | vampire/werewolf curse for armory bases
ZO_CreateStringId("FURYSARMORY_SETUP_S_BASE", "Make base: <<1>>") -- setup guide step name, <<1>> = base text | one line, ~40 chars | bases
ZO_CreateStringId("FURYSARMORY_SETUP_S_DONE", "Done") -- setup guide step name and page header | one line | setup guide
ZO_CreateStringId("FURYSARMORY_SETUP_BACKUP_TEXT", "Start makes a written copy of every armory build, a variation from each one, and a variation called \"Before base setup\" of what you have on now. Nothing in your armory changes yet.") -- setup guide body text | wraps, no limit | armory backup
ZO_CreateStringId("FURYSARMORY_SETUP_BEFORE_NAME", "Before base setup") -- name given to a saved variation | ~25 chars, list row | variations
ZO_CreateStringId("FURYSARMORY_SETUP_START", "Start") -- Fury button and dialog button | tight, ~12 chars | setup guide
ZO_CreateStringId("FURYSARMORY_SETUP_START_TIP", "Backs up your armory and saves what you have on now. Changes nothing in the game.") -- button tooltip | wraps | setup guide
ZO_CreateStringId("FURYSARMORY_SETUP_EARLY_TEXT", "You are a <<1>> now and none of your armory builds holds that curse. Loading your other builds would take it away, so this base is made first, while you still have it. It goes into armory slot <<2>> (<<3>>).") -- setup guide body text, <<1>> curse, <<2>> slot, <<3>> slot name | wraps | vampire/werewolf curse
ZO_CreateStringId("FURYSARMORY_SETUP_EARLY_LOST", "That slot's build is already saved as a variation; only its passives can't be read.") -- setup guide text appended to the previous one | wraps | armory slot passives
ZO_CreateStringId("FURYSARMORY_SETUP_PASS_TEXT", "The armory doesn't tell addons which passives a build has. Each build is loaded once at an armory station and I copy everything it holds. Open the armory (in a house, a guild hall, or with your armory assistant) and I load them one by one.") -- setup guide body text (addon speaks as I) | wraps | skill passives, armory station
ZO_CreateStringId("FURYSARMORY_SETUP_PASS_OPEN", "Open an armory station: I load slot <<1>> as soon as it opens.") -- setup guide status line, <<1>> = slot | wraps | armory station
ZO_CreateStringId("FURYSARMORY_SETUP_PASS_COOLDOWN", "Waiting for the game's respec cooldown, then slot <<1>>.") -- setup guide status line, <<1>> = slot | wraps | respec cooldown
ZO_CreateStringId("FURYSARMORY_SETUP_PASS_READING", "Reading the passives of slot <<1>>.") -- setup guide status line, <<1>> = slot | wraps | skill passives
ZO_CreateStringId("FURYSARMORY_SETUP_PASS_ROW_DONE", "Slot <<1>>, <<2>>: saved") -- setup guide checklist row, <<1>> slot, <<2>> name | one line, ~45 chars | skill passives
ZO_CreateStringId("FURYSARMORY_SETUP_PASS_ROW_NEXT", "Slot <<1>>, <<2>>: next") -- setup guide checklist row, <<1>> slot, <<2>> name | one line, ~45 chars | skill passives
ZO_CreateStringId("FURYSARMORY_SETUP_PASS_ROW_WAIT", "Slot <<1>>, <<2>>: waiting") -- setup guide checklist row, <<1>> slot, <<2>> name | one line, ~45 chars | skill passives
ZO_CreateStringId("FURYSARMORY_SETUP_PASS_ROW_SKIP", "Slot <<1>>, <<2>>: skipped") -- setup guide checklist row, <<1>> slot, <<2>> name | one line, ~45 chars | skill passives
ZO_CreateStringId("FURYSARMORY_SETUP_SKIP_BUILD", "Skip this build") -- Fury button in setup guide (shrinks to 13) | ~20 chars | skill passives
ZO_CreateStringId("FURYSARMORY_SETUP_SKIP_BUILD_TIP", "Its skills on the bars stay saved; only its passives are not read.") -- button tooltip | wraps | skill passives
ZO_CreateStringId("FURYSARMORY_SETUP_SUMMON_TIP", "Calls your armory assistant. Talk to it to open the armory; this guide does the rest.") -- button tooltip | wraps | armory assistant
ZO_CreateStringId("FURYSARMORY_SETUP_PLAN_TEXT", "Your variations use these bases (a curse and a mundus stone). Each gets its own armory slot. Every armory build is saved as a variation now, so overwriting a slot loses nothing.") -- setup guide body text | wraps, no limit | bases (curse + mundus)
ZO_CreateStringId("FURYSARMORY_SETUP_PLAN_ROW", "<<1>>: armory slot <<2>> (now <<3>>). For: <<4>>") -- setup guide list row: <<1>> base, <<2>> slot, <<3>> slot name, <<4>> variations | wraps | bases
ZO_CreateStringId("FURYSARMORY_SETUP_PLAN_NOSLOT", "<<1>>: no slot left (<<2>>). Load these on another base with the same curse; change the mundus at a stone.") -- setup guide warning row: <<1>> base, <<2>> variations | wraps | bases, mundus stone
ZO_CreateStringId("FURYSARMORY_SETUP_PLAN_NONE", "No variations yet, so there are no bases to make. Save a variation first.") -- setup guide body text | wraps | bases
ZO_CreateStringId("FURYSARMORY_SETUP_USE_BASES", "Use these bases") -- Fury button in setup guide (shrinks to 13) | ~20 chars | bases
ZO_CreateStringId("FURYSARMORY_SETUP_USE_BASES_TIP", "Fixes the list above. Nothing in the game changes yet.") -- button tooltip | wraps | bases
ZO_CreateStringId("FURYSARMORY_SETUP_KEEP_OFF", "Points in the bases: nothing spent") -- Fury toggle button in setup guide | ~35 chars | skill/attribute/CP points in bases
ZO_CreateStringId("FURYSARMORY_SETUP_KEEP_OFF_TIP", "Nothing spent (recommended): I clear skills, attributes and champion points once now. After that every load is free. Click to keep your points instead.") -- button tooltip | wraps | skill/attribute/CP points in bases
ZO_CreateStringId("FURYSARMORY_SETUP_KEEP_ON", "Points in the bases: keep my points") -- Fury toggle button in setup guide | ~35 chars | skill/attribute/CP points in bases
ZO_CreateStringId("FURYSARMORY_SETUP_KEEP_ON_TIP", "No respec now. Loads that change spent points cost the game's respec fees each time. Click for nothing spent.") -- button tooltip | wraps | respec costs
ZO_CreateStringId("FURYSARMORY_SETUP_CURSE_TEXT", "A curse saved in an armory build comes back when that build loads, so no quest for those. These bases need a curse that no armory build holds and you don't have. This step waits as long as it takes.") -- setup walkthrough step text | wraps, no limit | vampire/werewolf curse for armory bases
ZO_CreateStringId("FURYSARMORY_SETUP_CURSE_HAVE", "<<1>>: in armory slot <<2>> (<<3>>).") -- setup step status line: curse name, armory slot number, build name | wraps | curse for armory bases
ZO_CreateStringId("FURYSARMORY_SETUP_CURSE_ON", "<<1>>: you have it now.") -- setup step status line: curse name | wraps | curse for armory bases
ZO_CreateStringId("FURYSARMORY_SETUP_CURSE_NEED", "<<1>>: not in your armory and you don't have it.") -- setup step status line: curse name | wraps | curse for armory bases
ZO_CreateStringId("FURYSARMORY_SETUP_CURSE_SKIPPED", "<<1>>: skipped for now.") -- setup step status line: curse name | wraps | curse for armory bases
ZO_CreateStringId("FURYSARMORY_SETUP_VAMP_HOW", "Vampire: talk to Azisa the Keeper at the vampire shrine in Auridon (north of Tanzelwil Wayshrine), Glenumbra (west of Crosswych Wayshrine) or Stonefalls (just east of Fort Virak Wayshrine). Take the quest \"Scion of the Blood Matron\": solo, free, about 10 to 15 minutes. Been a vampire before? Azisa gives it back at once. This ticks by itself.") -- setup guide help text (NPC, zone, wayshrine, quest names) | wraps, no limit | becoming a vampire
ZO_CreateStringId("FURYSARMORY_SETUP_WW_HOW", "Werewolf: talk to Firralthel at the werewolf shrine in Auridon (west of Greenwater Wayshrine), Glenumbra (just north of Hag Fen Wayshrine) or Stonefalls (just east of Sulfur Pools Wayshrine). Take the quest \"Hircine's Gift\". Been a werewolf before? Firralthel gives it back at once. A bite from a player werewolf works too. This ticks by itself.") -- setup guide help text (NPC, zone, wayshrine, quest names) | wraps, no limit | becoming a werewolf
ZO_CreateStringId("FURYSARMORY_SETUP_SKIP_CURSE", "Skip these bases") -- button in the setup walkthrough step | ~25 chars (guess) | skip bases needing a curse
ZO_CreateStringId("FURYSARMORY_SETUP_SKIP_CURSE_TIP", "The bases that need this curse are left out. Run this again later to make them.") -- button tooltip | wraps, no limit | skip bases needing a curse
ZO_CreateStringId("FURYSARMORY_SETUP_BASE_TEXT", "Each line ticks by itself when it's right. Armory slot <<1>> becomes this base.") -- setup guide body text, <<1>> = slot | wraps | bases
ZO_CreateStringId("FURYSARMORY_SETUP_L_CURSE_OK", "Curse: <<1>>") -- setup checklist line, <<1>> = curse | wraps | curse
ZO_CreateStringId("FURYSARMORY_SETUP_L_CURSE_LOAD", "Curse: <<1>>. At the armory I load slot <<2>>, which holds it.") -- setup checklist line, <<1>> curse, <<2>> slot | wraps | curse, armory
ZO_CreateStringId("FURYSARMORY_SETUP_L_CURSE_CURE", "Curse: Clean. Claim the free Vampire/Werewolf cure in the Crown Store.") -- setup checklist line | wraps | curse cure, Crown Store
ZO_CreateStringId("FURYSARMORY_SETUP_L_CURSE_NEED", "Curse: <<1>>. Get it from the quest below. This ticks by itself.") -- setup checklist line, <<1>> = curse | wraps | curse quest
ZO_CreateStringId("FURYSARMORY_SETUP_L_MUNDUS_OK", "Mundus: <<1>>") -- setup checklist line, <<1>> = mundus | wraps | mundus stone
ZO_CreateStringId("FURYSARMORY_SETUP_L_MUNDUS_GO", "Mundus: <<1>>. Most guild halls have every mundus stone: go to your guild hall and use it. No stones in yours? Use the nUber guild hall.") -- setup checklist line, <<1>> = mundus | wraps | mundus stone, guild hall
ZO_CreateStringId("FURYSARMORY_SETUP_L_POINTS_OK", "Points: nothing spent") -- setup checklist line | wraps | spent points
ZO_CreateStringId("FURYSARMORY_SETUP_L_POINTS_KEEP", "Points: kept as they are") -- setup checklist line | wraps | spent points
ZO_CreateStringId("FURYSARMORY_SETUP_L_POINTS_DO", "Points: I clear skills (subclass lines back to your own class), attributes and champion points, right where you stand.") -- setup checklist line | wraps | respec of skills, attributes, CP
ZO_CreateStringId("FURYSARMORY_SETUP_L_SAVE", "Save to armory slot <<1>> at an armory station. Your gear comes off into your bag first: a base holds no gear.") -- setup checklist line, <<1>> = slot | wraps | saving a base to armory
ZO_CreateStringId("FURYSARMORY_SETUP_L_SAVE_OK", "Saved to armory slot <<1>>.") -- setup checklist line, <<1>> = slot | wraps | saving a base to armory
ZO_CreateStringId("FURYSARMORY_SETUP_LOAD_SLOT_BTN", "Load slot <<1>>") -- Fury button, <<1>> = slot number (shrinks to 13) | ~18 chars | armory slots
ZO_CreateStringId("FURYSARMORY_SETUP_LOAD_SLOT_TIP", "Loads that armory build at the armory.") -- button tooltip | wraps | armory slots
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_BTN", "Clear my points") -- Fury button in setup guide (shrinks to 13) | ~20 chars | respec points
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_WAIT", "Waiting for the cooldown") -- same button while waiting (status) | ~25 chars | respec cooldown
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_TIP", "Runs the game's respec right where you stand. Asks first.") -- button tooltip | wraps | respec
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_ASK", "Clear all skill points (subclass lines go back to your own class), attribute points and champion points? Each variation buys its own points back when it loads.") -- confirm dialog text | wraps | respec of skills, attributes, CP
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_ASK_CP", "Clearing champion points costs <<1>> gold (the game's price).") -- confirm dialog text appended, <<1>> = gold | wraps | CP respec cost
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_YES", "Clear") -- confirm dialog button | tight, ~12 chars | respec
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_DONE", "Points cleared.") -- chat line | no limit | respec
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_SKILLS_FAIL", "Skills not cleared: <<1>>") -- chat/checklist line, <<1>> = reason (lowercase start) | wraps | skill respec
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_ATTR_FAIL", "Attributes not cleared: <<1>>") -- chat/checklist line, <<1>> = reason (lowercase start) | wraps | attribute respec
ZO_CreateStringId("FURYSARMORY_SETUP_CLEAR_CP_FAIL", "Champion points not cleared: <<1>>") -- chat/checklist line, <<1>> = reason | wraps | CP respec
ZO_CreateStringId("FURYSARMORY_SETUP_CANCELED", "you said no.") -- reason fragment inserted after Skills not cleared: | short | respec
ZO_CreateStringId("FURYSARMORY_SETUP_NO_ANSWER", "the game didn't answer. Try again.") -- reason fragment inserted after Skills not cleared: | short | respec
ZO_CreateStringId("FURYSARMORY_SETUP_SAVE_BTN", "Save base to slot <<1>>") -- Fury button and dialog button, <<1>> = slot | ~25 chars (shrinks to 13) | saving a base to armory
ZO_CreateStringId("FURYSARMORY_SETUP_SAVE_TIP", "Saves what you have on now into that armory slot. Asks first.") -- button tooltip | wraps | saving a base to armory
ZO_CreateStringId("FURYSARMORY_SETUP_SAVE_ASK", "Save this base into armory slot <<1>> (<<2>>)? Your gear goes into your bag first. What the slot held is already saved as a variation.") -- confirm dialog text, <<1>> slot, <<2>> slot name | wraps | saving a base to armory
ZO_CreateStringId("FURYSARMORY_SETUP_SAVE_NEED_ARMORY", "Open an armory station first (or summon your armory assistant).") -- center screen alert | no hard limit | armory station
ZO_CreateStringId("FURYSARMORY_SETUP_SAVED_BASE", "Saved base <<1>> to armory slot <<2>>.") -- chat line after saving a base, <<1>> base name, <<2>> slot number | no limit | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_SAVE_FAIL", "The armory didn't save: <<1>>") -- chat line, <<1>> is the game's own save error text | no limit | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_LOAD_FAIL", "The armory didn't load slot <<1>>: <<2>>") -- chat line, <<1>> slot number, <<2>> game error text | no limit | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_SKIP_BASE", "Skip this base") -- button in the base setup guide window | Fury button, font shrinks, ~20 chars | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_SKIP_BASE_TIP", "Leaves this base out. Run this again later to make it.") -- tooltip of the Skip this base button | long, wraps | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_DONE_TEXT", "Your bases are made. From now on, load a variation and Fury's Armory Toolset brings the right base.") -- body text of the last step in the base setup guide window | long, wraps | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_DONE_SKIPPED", "Skipped: <<1>>. Run this again any time to make them.") -- body text, added after the done text, <<1>> list of skipped bases | long, wraps | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_LOAD_BEFORE", "Load \"Before base setup\"") -- setup guide button, quoted part is a variation name | Fury button, ~30 chars | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_LOAD_BEFORE_TIP", "Puts back what you had on when you started.") -- tooltip of that button | long, wraps | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_FINISH", "Finish") -- button that closes the base setup guide window | Fury button, short, ~10 chars | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_FINISH_TIP", "Closes this guide.") -- tooltip of the Finish button | long, wraps | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_START_OVER", "Start over") -- setup guide button and pop-up confirm button | Fury button, ~16 chars | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_START_OVER_TIP", "Forgets this setup and starts again from the first step. Your armory and variations stay as they are.") -- tooltip of the Start over button | long, wraps | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_START_OVER_ASK", "Start the base setup again from the first step?") -- confirm pop-up question | long, wraps | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_OFFER_TEXT", "Fury's Armory Toolset can make your bases for you: it saves every armory build's passives, then turns your armory slots into bases, step by step. Start now? You can also start later with /farmory setup or Start here.") -- confirm pop-up text offered once after install | long, wraps | armory bases setup
ZO_CreateStringId("FURYSARMORY_SETUP_STARTHERE_TEXT", "Let Fury's Armory Toolset make your bases for you. It loads each armory build once to save its passives, then makes one base per curse and mundus your variations use, step by step. You only do what an addon isn't allowed to: use a mundus stone, and get a curse if you have none.") -- walkthrough note box text | long, wraps | base setup: curse, mundus, armory passives
ZO_CreateStringId("FURYSARMORY_SETUP_STARTHERE_TIP", "Opens the guide that makes your bases for you, step by step.") -- button tooltip | long, wraps | base setup guide

-- 2026.12.19.17: mundus from an armory slot, gear comes off before a base is saved
ZO_CreateStringId("FURYSARMORY_SETUP_L_MUNDUS_LOAD", "Mundus: <<1>>. At the armory I load slot <<2>>, which has it.") -- step line in the setup guide, <<1>> mundus name, <<2>> slot number | long, wraps | mundus stone, armory
ZO_CreateStringId("FURYSARMORY_SETUP_GEAR_NO_ROOM", "Your gear comes off before the save: free <<1>> bag slots first.") -- center screen alert, <<1>> number of bag slots | no limit | inventory space before armory save

-- 2026.12.19.18: suggested Vampire and Werewolf bases
ZO_CreateStringId("FURYSARMORY_SETUP_PLAN_SUGGESTED", "suggested, so any variation can go Vampire or Werewolf") -- fragment: shown in a plan row instead of variation names | one row, ~60 chars | vampire/werewolf curse bases
ZO_CreateStringId("FURYSARMORY_SETUP_L_CURSE_SWAP", "Curse: your <<1>> curse goes first (you can't have both). At the armory I load slot <<2>>, which has no curse.") -- step line in the setup guide, <<1>> curse name, <<2>> slot number | long, wraps | vampire/werewolf curse
ZO_CreateStringId("FURYSARMORY_SETUP_L_CURSE_CURE_FIRST", "Curse: your <<1>> curse goes first (you can't have both). Claim the free Vampire/Werewolf cure in the Crown Store.") -- step line in the setup guide, <<1>> curse name | long, wraps | vampire/werewolf cure, Crown Store

-- 2026.12.19.19: ways to an armory station
ZO_CreateStringId("FURYSARMORY_SETUP_HALL_ARMORY_TIP", "Travels to the nUber guild hall, which has an armory station.") -- tooltip of the Travel to nUber Guild Hall button | long, wraps | guild hall travel, armory station
ZO_CreateStringId("FURYSARMORY_SETUP_ARMORY_WHERE", "This needs an armory station. Summon your armory assistant if you have one, or go to a guild hall that has one (the nUber guild hall does). You can also place an armory station in your own home and do this there.") -- body text appended to setup guide steps | long, wraps | where to find an armory station

-- 2026.12.19.22: armory link lost after a respec
ZO_CreateStringId("FURYSARMORY_SETUP_ARMORY_REOPEN", "The respec closed your armory's link, so I closed the armory. Open it again (or summon your armory assistant) to go on.") -- chat line | no limit | armory respec, armory window

-- 2026.12.19.26: Scribing step on the load checklist
ZO_CreateStringId("FURYSARMORY_SCRIBE_STEP", "Scribing") -- checklist step name | one line, ~20 chars | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_STEP_OK", "Your scribed skills on the bars have the saved scripts.") -- checklist step text, done | 3 lines max | scribing
ZO_CreateStringId("FURYSARMORY_SCRIBE_STEP_TODO", "<<1>>. Open a scribing altar and Fury's Armory Toolset rescribes them (<<2>> ink). This ticks by itself.") -- checklist step text; <<1>> list of skills with scripts, <<2>> ink count | 3 lines max | scribing

-- 2026.12.19.27: scribed skill tooltip in the icon view
ZO_CreateStringId("FURYSARMORY_SCRIBE_TIP_DIFFERS", "You have other scripts on this skill now. Open a scribing altar after loading and the addon rescribes it.") -- extra line in the game skill tooltip on the icon view | wraps | scribing
