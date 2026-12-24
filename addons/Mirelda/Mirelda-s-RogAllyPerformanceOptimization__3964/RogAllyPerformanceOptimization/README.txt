ROG Ally Performance Optimization (RAPO)


01  WHAT IT DOES

RAPO automatically balances image quality and performance in ESO on
handhelds like the ROG Ally and Ally X. You can see farther while
exploring, and when a fight gets busy, RAPO adjusts your graphics to
keep gameplay smooth.


02  PERFORMANCE MODES

45fps mode (default)
  I recommend this mode for the ROG Ally and Ally X with the
  Ryzen Z1 Extreme. It offers a good balance between smooth gameplay
  and image quality, especially in crowded towns and large group fights.

60fps mode
  This mode is mainly for handhelds with Intel Panther Lake (PTL)
  processors and other devices with more performance to spare in ESO.
  You can try it on the Z1 Extreme, but you may see frequent frame rate
  drops in busy areas. If that happens, I recommend switching back
  to 45fps mode.

To try 60 FPS with a gamepad, open Options > RAPO Settings. Move left
or right on Performance Mode, then press Apply to reload the UI.
Press Back instead if you'd like to keep your current mode.

You can also type /rapo mode 60fps in chat, then /rapo confirm.


03  HOW IT WORKS

When enabled, RAPO applies your selected mode's graphics settings on
startup. Outside Cyrodiil, it starts with FSR set to Quality. RAPO then
adjusts a few settings as you play.

While exploring
  When FPS drops, RAPO usually shortens View Distance first. It can then
  turn off Sunlight Rays, Distortion and Show Additional Ally Effects,
  in that order. As performance improves, RAPO gives priority to bringing
  back your allies' effects.

During and after combat
  RAPO keeps View Distance short during combat while it continues to
  adjust visual effects. After the fight, it gradually extends your view
  again. If FPS drops, RAPO may stop at a shorter distance.

When FPS stays low
  RAPO can temporarily keep View Distance at its minimum and all three
  effects off. As your frame rate recovers, RAPO tries increasing
  View Distance one step at a time.


04  WHEN DOES FSR CHANGE?

RAPO adjusts View Distance and effects first to preserve image clarity.
If FPS stays low even at those minimum settings, RAPO may lower FSR
by one step, for example from Quality to Balanced.

When FPS stays high with View Distance fully restored, RAPO may raise
FSR again. A brief dip or spike alone won't trigger a change. ESO can
pause briefly when FSR changes, so RAPO spaces out these adjustments.

Outside Cyrodiil, if you turn FSR off and leave it off, RAPO will try
once to restore Quality.

In Cyrodiil
  RAPO pauses automatic FSR changes. If you stay for a while, RAPO
  sets FSR to Balanced once, unless you choose a setting yourself.
  View Distance and effects still adapt during battles. When you leave,
  RAPO resumes adjustments from your current FSR setting.


05  INSTALLATION AND IMPORTANT NOTES

Back up your existing addon folder, SavedVariables and UserSettings.txt.
Place the RogAllyPerformanceOptimization folder in ESO's AddOns folder.

RAPO may lower your fullscreen resolution. Some graphics changes may
take effect only after you restart ESO.

To use your own graphics settings, turn off Enable RAPO in the gamepad
menu. Adjustments stop right away and your current settings stay in
place. RAPO still counts your total playtime. Turn Enable RAPO back on
and choose a mode before pressing Apply. ESO will reload the UI once.

You can also check RAPO's status and your play statistics, turn the
15-minute chat summary on or off, and enable or clear the debug log.
Debug logging turns off when you reload the UI. When you update RAPO,
only the most recent 10,000 log entries are kept.

Automatic adjustments pause during loading screens, in menus, when ESO
loses focus or when RAPO detects ESO's energy saving mode.

Chat messages and command replies follow your game language.
After an update, check your gamepad notifications to see what's new.

To avoid conflicts, check that other addons aren't changing the same
graphics settings as RAPO.


06  COMMANDS

/rapo or /rapo stats
  Show session and lifetime statistics for the active mode.

/rapo mode
  Show your active mode and any pending change.

/rapo mode 45fps or /rapo mode 60fps
  Select a new mode.

/rapo confirm
  Apply the selected mode and reload the UI.

/rapo cancel
  Cancel the pending change.

/rapo sync
  Check your current graphics settings in one short message.

/rapo sync detail
  Show each setting and any differences from your startup profile.

/rapo debug
  Toggle debug logging for this session. Chat shows key events.
  The saved log includes further details in English.


07  CODE REFERENCES

Votan's Advanced Settings
Votan's Adaptive (Video-)Settings

Thanks, Votan!


08  WHY 45 FPS?

You might be wondering why I recommend 45 FPS when the ROG Ally can
run ESO at 60 FPS.

Try riding through a crowded town and turning the camera. Even if your
average FPS looks good, you may notice the scenery moving in little
jumps. How long it takes to draw each frame makes a difference here.

At 60 FPS, the game has about 16.7 milliseconds to draw each frame.
At 45 FPS, it has about 22.2 milliseconds. A frame that takes 20 ms
is a little late at 60 FPS, but still on time at 45 FPS.

After trying different settings on my ROG Ally, I found that 45 FPS
gave me the best balance between smooth camera movement, responsive
controls and image quality.


09  WHAT LIMITS PERFORMANCE ON THE ROG ALLY?

Screen resolution
  The ROG Ally and Ally X both have a 1080p screen. Drawing over two
  million pixels per frame can be quite demanding for the
  Ryzen Z1 Extreme. FSR (FidelityFX Super Resolution) helps by drawing
  the scene at a lower resolution and scaling it up to fit your screen.
  You may lose some detail, which is why RAPO adjusts FSR last.

Power
  The CPU and GPU share the same power budget. In a large group fight,
  the CPU has to keep track of more players while the GPU draws all
  those skill effects. Both need more power at the same time.

Memory
  The original ROG Ally has 16 GB of RAM and the Ally X has 24 GB.
  On both devices, the CPU and GPU share the same memory. When they
  both need to move a lot of data, memory bandwidth can become a
  bottleneck.

Heat and fan noise
  For the ROG Ally, I recommend trying Turbo mode at 25 W on battery
  or 30 W when plugged in. The extra power helps, but it can also mean
  more heat and fan noise. Even at 30 W, it can be difficult to keep
  ESO running at a steady 60 FPS in busy areas.

That's why I prefer 45fps mode on the Z1 Extreme. If you're happy with
how 60fps mode runs in the places you play most, feel free to use it!
