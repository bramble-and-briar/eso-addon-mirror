-- Englische Texte: Grundlage für alle Sprachen. Die Datei der Spielsprache (lang/$(language).lua) überschreibt sie.
FocusAbilities = FocusAbilities or {}

FocusAbilities.L =
{
    intro = "Shows which skill to use when. " ..
        "The active bar is laid out as an arc around your character, the other bar as small rings underneath. " ..
        "A skill you just used is faint; the coloured part of the icon grows and the ring fills as it gets closer to being due again. " ..
        "Fully visible with a pulsing glow frame, or a glowing dot = use this next. " ..
        "Yellow = about to run out, red = expired, green = offered, or ultimate or potion ready.\n" ..
        "The display is only visible in the game world, not in menus. Commands: /fa (settings), /fa move (reposition), /fa debug (diagnostic output).",

    headerPosition = "Position and size",
    unlock = "Unlock position",
    unlockTip = "Unlock to move, close the menu and drag the display with the mouse in cursor mode. Lock it again afterwards.",
    resetPosition = "Reset position",
    iconSize = "Icon size",
    iconSizeTip = "Size of the icons in the middle of the arc. They get smaller towards the edges.",
    follow3d = "Arc follows the camera (3D)",
    follow3dTip = "The icons sit on a circle around your character in the game world. Camera height and zoom change the arc as if the icons were floating around your character. " ..
        "In first-person view the fixed arc is used automatically.",
    radius3d = "3D: distance from character (m)",
    radius3dTip = "Radius of the circle around your character in metres.",
    height3d = "3D: height above ground (m)",
    height3dTip = "0 = the circle lies on the ground, larger = it floats higher.",
    radius = "Without 3D: arc radius",
    radiusTip = "Larger = icons are further apart and further away from your character. Only applies when 3D mode is off.",
    arcAngle = "Arc angle (degrees)",
    arcAngleTip = "120 = a third of a circle.",
    tilt = "Without 3D: tilt (%)",
    tiltTip = "Smaller = flatter arc, like a circle on the ground. 100 = circular arc without depth. Only applies when 3D mode is off.",
    dotSize = "Ring size of the other bar",
    dotSizeTip = "Diameter of the small rings below the icons.",

    headerDisplay = "Display",
    iconAlpha = "Idle opacity (%)",
    iconAlphaTip = "How faint the icons of the active bar are while there is nothing to do. They become clear on their own when action is needed.",
    iconAlphaCombat = "Idle opacity in combat (%)",
    iconAlphaCombatTip = "In combat there are often bright effects behind the display, so the icons are a little stronger there while there is nothing to do.",
    shadowStrength = "Dark backing (%)",
    shadowStrengthTip = "Soft dark shadow behind icons and rings so they stay readable in front of bright areas and effects. 0 = off.",
    backBarIcons = "Inactive bar as icons instead of rings",
    backBarIconsTip = "Shows the skills of the other bar as icons with the same markers. They sit slightly offset behind the active bar so both bars can be told apart.",
    showBackBar = "Show inactive bar as rings",
    showBackBarTip = "Shows a small ring below each icon for the skill on the other bar. The ring fills as the skill gets closer to being due, then turns into a glowing dot.",
    showUltimate = "Show ultimates",
    showUltReady = "Highlight ultimate when ready",
    showUltReadyTip = "Green frame or green dot once you have enough ultimate.",
    showPotion = "Show potion",
    showPotionTip = "Shows the current quickslot item at the far left of the arc. The icon fills during the cooldown; a green frame means it is usable again in combat.",
    hideOutOfCombat = "Show only in combat or with a target",
    hideOutOfCombatTip = "The display appears in combat and as soon as you aim at an attackable target. It disappears two seconds afterwards. While it is hidden, a small digit shows the active bar (1 or 2).",
    hideActionBar = "Hide the game's action bar",
    hideActionBarTip = "Hides the regular action bar at the bottom of the screen, including quickslot and ultimate. The keys keep working.",

    headerHints = "Hints",
    showDot = "Show hints",
    showDotTip = "Yellow = about to run out, red = expired, green = potion ready.",
    dotCombatOnly = "Hints only in combat",
    dotCombatOnlyTip = "Expired or inactive skills are not marked outside of combat.",
    highlightNext = "Fully highlight only the next skill",
    highlightNextTip = "When several skills are due, only the most urgent one pulses fully visible; the others are marked subtly. " ..
        "Expired comes before \"about to run out\". Offered skills (proc, Crux, enemy health) are always fully visible. " ..
        "Off = all due skills are highlighted equally.",
    pulse = "Pulse",
    pulseTip = "The frame of the next skill pulses gently.",
    leadActive = "Lead time, active bar (sec.)",
    leadActiveTip = "This long before it runs out, a skill on the active bar counts as \"renew now\". About one second equals one action.",
    leadOther = "Lead time, other bar (sec.)",
    leadOtherTip = "As above, for the bar that is not active. It needs more lead time because you have to swap bars first.",
    executeThreshold = "Enemy health threshold (%)",
    executeThresholdTip = "For \"Offer at low enemy health\": the skill is offered once your target (otherwise the boss) has at most this much health.",
    showNumbers = "Also show numbers",
    showNumbersTip = "Additionally shows the remaining time as a number.",
    showDecimals = "Tenths of a second shortly before expiry",
    showDecimalsTip = "Only when numbers are shown.",
    useFallback = "Use fallback timer",
    useFallbackTip = "If the game provides no timer of its own for a skill, the duration from the skill description is counted down when you use it.",

    headerSkills = "Skills",
    skillsIntro = "Behaviour per skill:\n" ..
        "|cffffffRenew before expiry|r – reminds you shortly before (lead time) and after it runs out. For damage over time and buffs.\n" ..
        "|cffffffRenew after expiry|r – no early warning, only after it runs out. For skills with damage at the end.\n" ..
        "|cffffffPrebuff|r – like \"Renew before expiry\", but already offered in green before combat as soon as you aim at an attackable target.\n" ..
        "|cffffffMust always be active|r – for toggles such as the banner: hint while it is not on.\n" ..
        "|cffffffOffer at 3 Crux|r – for the Arcanist's beam: fills by a third per Crux.\n" ..
        "|cffffffOffer on proc|r – offered when the game lights the skill up on the action bar.\n" ..
        "|cffffffOffer at low enemy health|r – for execute skills, threshold see above.\n" ..
        "|cffffffSituational|r – always fully visible, but without a coloured frame and without reminders. For heals and the like that you use as needed.\n" ..
        "|cffffffOff|r – keeps its place but is almost invisible. For spammable skills.\n" ..
        "Skills to renew, prebuffs and \"must always be active\" are shown in full colour while they are not running and you are fighting or aiming at an enemy. Before combat, the skill that starts the rotation is also marked in red.\n" ..
        "The choice applies to the skill itself, no matter which slot it is on. The list shows the currently slotted skills.",
    modeBefore = "Renew before expiry",
    modeAfter = "Renew after expiry",
    modePrebuff = "Prebuff (already before combat)",
    modeAlways = "Must always be active",
    modeCrux = "Offer at 3 Crux",
    modeProc = "Offer on proc",
    modeExecute = "Offer at low enemy health",
    modeSituational = "Situational (no hint)",
    modeOff = "Off",
    skillLabel = "Bar %d, %s: %s",
    slot = "Slot %d",
    ultimate = "Ultimate",
    empty = "(empty)",
}
