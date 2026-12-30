IntelligentESO
Companion dialogue for the English ESO client

IntelligentESO gives eight companions new things to say about your adventures.
They can comment on a long ride, react to a tough fight or remember a place
where you fought together. The extra lines appear as subtitles only you see.
ESO's own companion dialogue and voice audio continue as usual.

SETUP

Dialogue starts off. Only Bastian's vocabulary is loaded by default.

1. In keyboard mode, press Esc and open Settings > IntelligentESO.
   If you use LibAddonMenu-2.0, open Settings > Addons > IntelligentESO.
2. Turn on Enable companion dialogue.
3. Select the companions you use. Loading fewer vocabularies saves memory.
4. If you changed the selection, use Reload UI or type /reloadui.
5. Summon a selected companion and play. Try mounting or finishing a fight.
   Companions sometimes stay quiet, especially after a recent remark.

These choices are saved for each character. Switching between companions
whose vocabularies are already loaded requires no reload.

QUICK SETUP IN CHAT

For Bastian with the default settings, just type /ieso dialogue on.
To use only Ember, enter these commands one at a time.

    /ieso packs all off
    /ieso packs ember on
    /ieso dialogue on
    /reloadui

The command names are bastian, mirri, ember, isobel, sharp, azandar,
tanlorin and zerith. Use /ieso packs all on to select all eight, then
/reloadui to load them.

IF YOUR COMPANION STAYS QUIET

    /ieso dialogue status   Check dialogue and the active companion.
    /ieso packs             Check loaded and pending vocabularies.
    /ieso preview           Try a sample subtitle on the normal game screen.
    /ieso cancel            Dismiss a subtitle.
    /ieso dialogue off      Stop extra dialogue for this character.

If a vocabulary is pending, type /reloadui. If the companion isn't recognized,
check that your game is in English. The command /ieso on enables chat logging.
Use /ieso dialogue on for companion dialogue.

INSTALLATION

Extract the IntelligentESO player ZIP into ESO's live\AddOns folder.
If you downloaded the source repository instead, copy only the folder
addon\IntelligentESO into live\AddOns and include the root LICENSE there.
On Windows, check that the resulting file path ends with

    Documents\Elder Scrolls Online\live\AddOns\IntelligentESO\IntelligentESO.txt

Enable IntelligentESO in the game's Add-Ons menu. No extra libraries are
required. LibAddonMenu-2.0 is optional.

LOCAL DATA

The add-on selects prewritten lines on your computer. No external service,
AI model or Python installation is needed. It saves settings, quest focus,
recent dialogue history and companion memories of fights and places locally.
Collect diagnostics and manual event recording are off by default. Both can
stay off for normal play. Use /ieso diagnostics status to check collection.

SOURCE AND LICENSE

https://github.com/antonymouse/IntelligentESO

The MIT License covers all original project material, including the code,
tools, documentation and companion dialogue. See LICENSE.txt in the player
ZIP or LICENSE at the root of the source repository. Third-party content
and trademarks remain with their respective owners.

ESO ADD-ON TERMS

Use and distribution of ESO add-ons are also subject to ZeniMax's terms,
including their non-commercial restrictions.
https://account.elderscrollsonline.com/en-us/add-on-terms

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
