IMPORTANT: This addon is currently in its testing stages. The Discord invite link will expire after 25 users have joined. There will be bugs, and there will be an update soon with a link that does not expire once testing is sufficient. Report any and all bugs here so that it is publicly visible, and report any suggestions to me on Discord (D.Sofren) via DMs.

(Also, we do not yet have EU channels implemented since most of the testing so far was done in NA. Let us know if you are an EU user during testing and we'll move the addition of those channels up on the docket. )

Description

Voice of Aurbis automatically moves you to the matching Discord voice channel when you change zones in Elder Scrolls Online. The ESO addon tracks your current zone and megaserver, writes it to SavedVariables, and a local Python bridge posts the change to our Discord relay. The server’s bot then moves you to the voice channel named after your zone (for example, “Rivenspire – NA”).

Basically, anyone that uses this mod and is in the same zone and megaserver as you will also be in the same voice channel as you, and you'll be able to talk to them on Discord.

Notable

This addon is almost entirely vibe-coded. It's true. I suck at code, and this is my first ever addon. I do test and review all changes to ensure security and safety.

This addon is, or at least pretends to be, completely open source. If you want to make a better version of this addon, go for it. If you want to contribute to making this mod better, even better.

ESO, to me, has an amazing community. For every person that talked bad about the console version's proximity chat, I heard other accounts of players just hanging out at inns and talking, singing together, what have you. That's inspiring to me. I wish I could have that experience on PC, though for now I can at least bring Zone-wide voice chat to the game.

This addon requires using Discord and joining a Discord server. I'm willing to take suggestions on a better alternative if you'd like to help out. My first thought was to use Mumble, but it didn't seem secure enough for my liking, and I want to make sure there's peace of mind when this addon is used. This also allows me to moderate the "rooms" and make sure the experience remains comfortable and fun.

This addon has also been tested by myself and a few others for about 4 weeks now before this submission. We can confirm that nobody has received any bans, nor should they. At its core, all it really does is utilize lua to watch and update the SavedVariables folder.

Requirements

    LibAddonMenu-2.0 (ESO addon dependency)
    Python 3.14 or later.


Installation Instructions

    Once downloaded, place the VoiceOfAurbis folder into "Documents\Elder Scrolls Online\live\AddOns\"
    Make sure LibAddonMenu-2.0 is also installed in your AddOns folder (required dependency).


In-game

    Log into ESO and enable "Voice of Aurbis".
    Open the addon settings.
    Toggle Enable Automatic ReloadUI if you want the UI to reload immediately on zone changes, flushing SavedVariables to disk right away. This is on by default. If disabled, the bridge (aurbis_bridge.py) relies on ESO’s background autosave (which may take several minutes). You can still use /reloadui any time to force the bridge to update properly.
    Expand the Bridge Code submenu, follow the instructions there to receive the code, and input it into the text input box within the menu. Afterward, click the Reload UI button to save changes.
    If you don't want to manually type in the Discord invite link, you can also open the link any time from the aurbis_bridge.py script. You will see errors due to not yet having a bridge code, but it shouldn't affect anything.
    Check the addon settings and Bridge Code submenu one more time. If your bridge status now says "configured," you may proceed to the next step.
    Ensure you're in the "Enable Voice" voice channel on the Discord server, then run aurbis_bridge.py from the AddOns folder. (This requires having Python installed on your machine. See requirements above.)
    Enjoy voice chat!


Review of Main Features

    Auto zone tracking – Detects zone changes from loading screens, wayshrines, delves, and travel.
    Discord voice sync – Moves you to the voice channel matching your current zone and megaserver. Join the "Enable Voice" channel on the Discord server, and the bridge and bot will communicate to move you into the proper zone.
    Fallback channel – Falls back to “Enable Voice” if your zone has no matching channel. This is intended to happen for homes and Cyrodiil. Please report if this happens elsewhere.
    Configurable auto-reload – Optional automatic /reloadui on zone change so your bridge sees the update immediately.
    Bridge code authentication – Each user gets a unique 32-character code from the bot; the bridge won’t post without it. This is to add an extra layer of security to your connection. Never share this code.
    Lightweight bridge script – Python standard library.


Shout outs

    LibAddonMenu-2.0 authors — for the settings panel framework that makes the addon configurable in-game.
    The ESO addon community — for documenting SavedVariables quirks



Voice of Aurbis is a fan-made community tool and is not affiliated with ZeniMax Online Studios or Bethesda Softworks.
The ESO addon uses and reads only the public Lua API and does not read game memory or modify game files.
The bridge runs entirely outside the game client.