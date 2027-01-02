Advanced Stack Splitter v0.1.2-alpha
Author: MasterFeldan

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

INSTALLATION
1. Install or update LibCustomMenu (7.3.0 or later) separately using Minion or ESOUI:
   https://www.esoui.com/downloads/info1146-LibCustomMenu.html
2. Extract the AdvancedStackSplitter folder from this archive into:
   Documents/Elder Scrolls Online/live/AddOns/
3. Enable Advanced Stack Splitter and LibCustomMenu in ESO's Add-Ons menu.
4. If necessary, use /reloadui.

USAGE (keyboard/mouse)
Right-click an unlocked stack containing at least 2 items in your backpack
or at your open personal bank. Select Advanced Stack Splitter.
- Amount to split: how many units to take from the selected stack.
- Items per new stack: the desired size for each resulting stack.
- The preview shows the selected-item breakdown, contents left in the
  original slot, and required versus available empty slots.
- Select Split stacks once to begin. Use Stop to halt further moves.
- When the whole source is split, the original slot retains the last group.
  When only part of the source is split, the original slot retains the
  unselected units and the selected amount goes to new slots, including
  a smaller final stack if the selected amount is not evenly divisible.

EXAMPLES
18 -> split 18 into 1: eighteen individual stacks, 17 free slots required.
200 -> split 200 into 1: 200 individual stacks, 199 free slots required.
18 -> split 10 into 3: three stacks of 3 and one stack of 1, with 8 left
in the original slot; 4 free slots required.
18 -> split 18 into 5: three stacks of 5 and one of 3; 3 free slots required.

SAFETY AND SCOPE
This is a one-time, player-confirmed operation. All moves are made within
the selected bag and only to empty slots. Each request must be verified
before the next is made; no automatic retries or unattended restart.
The batch does not start if there is insufficient space. If inventory
changes, the bank closes, combat begins, a move fails or is unverified,
the add-on stops. Inspect your inventory after an unverified move.
Only documented public or secure-protected request functions are used;
private or unavailable functions cause the operation to be refused.
Keyboard/mouse backpack and open personal bank only. No Craft Bag,
guild bank, gamepad menus, cross-bag transfers, or persistent queue.
No LibGroupBroadcast, protocol ID, saved variables or network integration.

TEST STATUS
This is an alpha intended for in-game testing, NOT a release certification.
16 engine simulation tests and an integration mock passed under Lua 5.4.
The ESO live client, LibCustomMenu itself, and actual server acceptance
have not been tested in this environment. Start with a small low-value
stack, verify quantities and slots, then test a larger stack, stop,
insufficient slots, and the personal bank. Live-test before publishing.
Developed with AI assistance; disclose this in any future ESOUI listing
according to its applicable submission rules.

CREDITS
Developed by MasterFeldan with AI-assisted coding and testing. Thanks to
votan for LibCustomMenu and its documented inventory context-menu API.
The author's FarmForecast project provided a reference for the guarded
inventory API and UI patterns. Acknowledgment to Harven's Stack Split
Slider, Architectura's Stack Master, and Muffins714's Muffin's Utility
Tree for earlier related inventory-splitting functionality. Those
third-party add-ons are not bundled; their published feature descriptions
were reviewed, not their source code.

CHANGELOG
0.1.2-alpha: Require LibCustomMenu 7.3.0+; document attribution and
submission preparation. No change to the splitting engine or dialog.
0.1.1-alpha: Antique-gold and bronze window and input accents.
0.1.0-alpha: Initial implementation.
