<div align="center">

# LibAPH-ccessibilityFonts

*Free fonts any add-on can use, and a whole-UI font switch.*

![Version](https://img.shields.io/badge/version-2026.12.09.01.04-9CD04C?style=flat-square)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-00FFFF?style=flat-square)
![License](https://img.shields.io/badge/license-All%20Rights%20Reserved-fa9c1b?style=flat-square)
![Platform](https://img.shields.io/badge/platform-PC-FF69B4?style=flat-square)

</div>

## Dependencies

Optionals for additional features:
- **[LibAPH](https://www.esoui.com/downloads/info4917-LibAPH.html):** lists this add-on's build hash in `/libaphhash`.
- **[LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html):** required for the PC Settings Menu.

Without them, other add-ons still get the fonts. Only the settings panel and the build hash are missing.

## Fonts

Shared fonts, so add-ons can use the same typefaces instead of each bundling a copy and making people download the same files twice.

**Readable**

| Font | Look | Languages | Based on |
|------|------|-----------|----------|
| Atkinson Hyperlegible Next | made for low vision | Latin only |  |
| Clean Sans 3 | plain humanist sans | +Cyrillic | Source Sans 3 |
| Comic Neue | casual, rounded letters | Latin only |  |
| Dyslexia Reader | weighted bottoms for dyslexic readers | +Cyrillic | OpenDyslexic |
| Lexend | wide spacing for easier reading | Latin only |  |
| Literacy Sans | made for people learning to read | +Cyrillic | Andika |
| Luciole | made for visually impaired readers | Latin only |  |
| Noto Sans | neutral sans | +Cyrillic |  |

**Book and carved**

| Font | Look | Languages | Based on |
|------|------|-----------|----------|
| Cinzel | Roman inscription capitals | Latin only |  |
| EB Garamond | old book serif | +Cyrillic |  |
| Roboto Slab | heavy slab serif | +Cyrillic |  |

**Handwritten**

| Font | Look | Languages | Based on |
|------|------|-----------|----------|
| Caveat | quick pen handwriting | +Cyrillic |  |
| Scribe Calligraphy | broad-nib calligraphy | Latin only | Almendra |

**Machine**

| Font | Look | Languages | Based on |
|------|------|-----------|----------|
| JetBrains Mono | code monospace | +Cyrillic |  |
| Special Elite | worn typewriter | Latin only |  |

**Loud**

| Font | Look | Languages | Based on |
|------|------|-----------|----------|
| Arcade Pixel | 8-bit arcade | +Cyrillic | Press Start 2P |
| Old Blackletter | German blackletter | Latin only | UnifrakturCook |
| Old Slavic | Slavic display capitals | +Cyrillic | Ruslan Display |
| Oswald | tall and condensed | +Cyrillic |  |
| Nunito | fully rounded ends | +Cyrillic |  |
| Rubik | rounded square corners | +Cyrillic |  |

**Japanese, Korean and Chinese**

| Font | Look | Languages | Based on |
|------|------|-----------|----------|
| Galmuri11 | pixel | +CJK: Cyrillic, Japanese, Korean, part of Chinese |  |
| Noto Sans CJK | plain sans | All: Cyrillic, Japanese, Korean, Chinese |  |
| Noto Serif CJK | book serif | +CJK: Cyrillic, Japanese, the 2,350 common hangul syllables, part of Chinese |  |
| Pencil Script | soft pencil handwriting | +CJK: Cyrillic, Japanese, the 2,350 common hangul syllables, part of Chinese | LXGW WenKai |

Each typeface name ends in a language tag. Pick one that covers your client's language, or that text shows up empty:

- **Latin only:** English, French, German, Spanish
- **+Cyrillic:** adds Russian
- **+CJK:** adds Cyrillic, Japanese, Korean and part of Chinese
- **All:** every language the game has, plus Korean. Noto Sans CJK is the only one, with all 6,763 GB 2312 hanzi and the extra Latin letters (Ł, Š, Ÿ) from Source Sans 3.

Atkinson Hyperlegible Next and Dyslexia Reader also have a bold file. The eight game faces (Antique, Bold, Chat, Gamepad Bold, Gamepad Light, Gamepad Medium, Handwritten, Stone Tablet) have no tag, since their coverage follows the client's language. The whole library is about 88 MB on disk, mostly the three CJK faces.

## Adding your own fonts

ESO add-ons can't scan a folder, so fonts aren't detected on their own. A dropped file works as soon as it's named once.

1. Convert it. The game only loads `.slug` fonts, so an `.otf` or `.ttf` won't work as it is. The steps are in [Converting a font to .slug](#converting-a-font-to-slug) below.
2. Drop the `.slug` file into the `LibAPH-ccessibilityFonts` folder.
3. Open the settings panel, type `filename.slug = Display Name` in **Add a font** under **Your own fonts** and press Enter. The name is optional. Add as many as you like, one at a time.
4. The list under **Your own fonts** shows each font as loaded in green, or in red when its file isn't in the folder, so it can't load. **Remove a font** takes one off the list; its file stays in the folder.

It then shows up wherever these fonts are offered, including other add-ons that read the library.

## Converting a font to .slug

`slugfont.exe` is the converter ZeniMax ships with the game, next to `eso64.exe`. It turns one `.ttf` or `.otf` into one `.slug`. It's a Windows program, so Linux runs it through Wine or Proton.

### Where to find it

Install Folder `The Elder Scrolls Online/game/client`. These are the default folders:

- **Steam on Linux:** `~/.local/share/Steam/steamapps/common/Zenimax Online/The Elder Scrolls Online/game/client`
- **Steam on Windows:** `C:\Program Files (x86)\Steam\steamapps\common\Zenimax Online\The Elder Scrolls Online\game\client`
- **ZeniMax launcher on Windows:** `C:\Program Files (x86)\Zenimax Online\The Elder Scrolls Online\game\client`

A Steam library on another drive has the same folders from `steamapps` on. On Windows, search File Explorer for `slugfont.exe`. On Linux, this finds it:

```bash
find ~ /mnt -name slugfont.exe 2>/dev/null
```

### On Windows

1. Put the font in a folder of its own, such as `C:\Fonts`.
2. Open that folder in File Explorer, type `cmd` in the address bar and press Enter.
3. Run the converter, with your install's folder and your font's file name:

```bat
"C:\Program Files (x86)\Zenimax Online\The Elder Scrolls Online\game\client\slugfont.exe" "MyFont-Regular.ttf" -o "MyFont-Regular.slug"
```

`MyFont-Regular.slug` shows up next to the font. To convert every font in the folder:

```bat
for %f in (*.ttf *.otf) do "C:\Program Files (x86)\Zenimax Online\The Elder Scrolls Online\game\client\slugfont.exe" "%f" -o "%~nf.slug"
```

PowerShell needs `&` in front of the quoted path:

```powershell
& "C:\Program Files (x86)\Zenimax Online\The Elder Scrolls Online\game\client\slugfont.exe" "MyFont-Regular.ttf" -o "MyFont-Regular.slug"
```

### On Linux

1. Install Wine from your distro's packages, or use Proton below.
2. Open a terminal in the font's folder. These are bash commands, so type `bash` first if you use another shell.
3. Save the converter's path, with your own library's folder:

```bash
SLUG="$HOME/.local/share/Steam/steamapps/common/Zenimax Online/The Elder Scrolls Online/game/client/slugfont.exe"
```

4. Run the converter:

```bash
wine "$SLUG" MyFont-Regular.ttf -o MyFont-Regular.slug
```

5. Check the file. This prints `guls` for a good one:

```bash
head -c 4 MyFont-Regular.slug
```

To convert every font in the folder:

```bash
for f in *.ttf *.otf; do wine "$SLUG" "$f" -o "${f%.*}.slug"; done
```

With no Wine installed, Steam's Proton runs it too. Use a Proton version you have and a new empty folder for `STEAM_COMPAT_DATA_PATH`, which keeps the game's own Proton files out of it. The first run takes longer while it sets that folder up.

```bash
mkdir -p "$HOME/slug-prefix"
STEAM_COMPAT_CLIENT_INSTALL_PATH="$HOME/.local/share/Steam" \
STEAM_COMPAT_DATA_PATH="$HOME/slug-prefix" \
"$HOME/.local/share/Steam/steamapps/common/Proton 10.0/proton" run "$SLUG" MyFont-Regular.ttf -o MyFont-Regular.slug
```

### If it doesn't work

- `Error: Cannot open input file.` The font's name or path is wrong.
- `Error: No input file name specified.` The command has no font in it.
- The game shows a different font and no error. The path still ends in `.ttf` or `.otf` instead of `.slug`.

`slugfont_readme.txt` sits next to the converter, and the Font Conversion section of the [Slug manual](https://sluglibrary.com/SlugManual.pdf) lists every option.

## Typeface for the whole UI

- Points the game's fonts at one typeface: most UI text, other add-ons, names above characters, prompts and combat numbers. Off by default.
- The Preview shows each language in your typeface; blanks or boxes mean it lacks that language.
- Changes apply with no reload. A few things, such as ability-bar numbers, need a game restart, and tight layouts may overflow.
- **Fit text to its boxes** (on by default) sizes the typeface to take the game font's room, so menu entries stay on one line.
- Dyslexia Reader also sets font size 18, indent 2 and line spacing 0.
- Text unreadable? Type `/aphfontsoff` in chat to turn every setting off.

## Font size

- **Use one font size for the whole UI:** 1 to 100 on the slider, any size in the box. Names above characters and combat numbers keep theirs.
- **Thicker Text:** the game's heavier shadow or outline.
- **Bold:** swaps in the bold file (Atkinson Hyperlegible Next and Dyslexia Reader only).

## Text format

- **Align text:** left, center or right.
- **Line spacing** and **Indent:** -100 to 100, 0 is the game's own. Indent moves wrapped lines; **Move the first line too** (experimental) moves the whole label.
- **Move left or right** and **Move up or down:** -50 to 50.
- **Change case:** Sentence case, lowercase, UPPERCASE, Capitalize Each Word or tOGGLE cASE.
- **Underline**, **Strikethrough** and one font color. Item quality and other in-line colors stay.
- Labels only: buttons, edit boxes and chat keep their look. **Reset Text Format** undoes it.

## Each kind of text

- Size (25 to 300%), line spacing, indent and moves for one kind: body text, headings, announcements, conversations, books, key hints, gamepad menus, Tales of Tribute, or other add-ons' text.
- Values add to the whole-UI ones. **Reset This Kind** and **Reset Every Kind** put them back.
- A preview under the sliders shows the kind with text the game already has; with a controller it shows beside the menu.

## For other add-on authors

Depend on it so you never bundle the files yourself:

```
## OptionalDependsOn: LibAPH-ccessibilityFonts
```

Then read the global `LibAPHccessibilityFonts`, and fall back to a built-in font when it's missing:

```lua
if LibAPHccessibilityFonts then
    for _, font in ipairs(LibAPHccessibilityFonts.GetFonts()) do
        d(font.name, font.file)
    end
    local fontString = LibAPHccessibilityFonts.BuildFont("dyslexiareader", 24, "soft-shadow-thick")
    if fontString then myLabel:SetFont(fontString) end
end
```

| Function | What it does |
|----------|--------------|
| `LibAPHccessibilityFonts.GetFonts()` | Lists every face as `{ id, name, file, bold }`. `bold` is `nil` for a face with no bold file. |
| `LibAPHccessibilityFonts.GetFontFile(id)` | Gives the file path of a face, or `nil`. |
| `LibAPHccessibilityFonts.GetBoldFile(id)` | Gives the bold file path of a face, or `nil` when it has none. |
| `LibAPHccessibilityFonts.HasBold(id)` | Says whether a face has a bold file. |
| `LibAPHccessibilityFonts.BuildFont(id, size, style, bold)` | Gives a ready font string, `file\|size\|style`, or `nil`. With `bold` set to `true` it uses the bold file, or the regular one when the face has none. |
| `LibAPHccessibilityFonts.Register(id, name, file, bold)` | Adds a face from your own add-on to the list, for everyone. `bold` is the path of its bold file and can be left out. |
| `LibAPHccessibilityFonts.FormatLabel(label, options)` | Sets a label's typeface, size, alignment, line spacing, indent, case, underline, strikethrough and color in one call. |
| `LibAPHccessibilityFonts.ConvertCase(text, mode)` | Gives the text in another case. Color codes stay, and text with a link comes back unchanged. |
| `LibAPHccessibilityFonts.ChosenSize()` | Gives the size the player set for the whole UI, or `nil` when that's off. |

IDs are the font's name in lower case with no spaces, such as `caveat`, `ebgaramond`, `notosanscjk` and `dyslexiareader`. `gameantique`, `gamebold`, `gamechat`, `gamepadbold`, `gamepadlight`, `gamepadmedium`, `gamehandwritten` and `gamestonetablet` are the game's own faces, and `user:<filename>` is a font a player listed.

### Styling your own labels

`FormatLabel` takes a label and the options you want changed. Anything you leave out stays as it is:

```lua
local fonts = LibAPHccessibilityFonts
if fonts then
    fonts.FormatLabel(myLabel, {
        font = "dyslexiareader",
        size = 24,
        style = "soft-shadow-thick",
        align = TEXT_ALIGN_CENTER,
        line_spacing = 4,
        indent = -8,
        case = fonts.CASE_SENTENCE,
        underline = true,
        strikethrough = false,
        color = { 1, 0.8, 0.2, 1 },
    })
end
```

| Option | Values | Game call behind it |
|--------|--------|---------------------|
| `font` | A font ID. | `SetFont` |
| `size` | The font size, 18 if you leave it out. Needs `font`. | `SetFont` |
| `style` | A font effect, `soft-shadow-thin` if you leave it out. Needs `font`. | `SetFont` |
| `bold` | `true` uses the face's bold file, or its regular one when it has none. Needs `font`. | `SetFont` |
| `align` | `TEXT_ALIGN_LEFT`, `TEXT_ALIGN_CENTER` or `TEXT_ALIGN_RIGHT`. | `SetHorizontalAlignment` |
| `line_spacing` | Above 0 adds room between lines, below 0 pulls them closer, 0 is the game's own. | `SetLineSpacing` |
| `indent` | Above 0 moves wrapped lines to the right, below 0 to the left, 0 is the game's own. | `SetNewLineX` |
| `case` | `CASE_NONE`, `CASE_UPPER`, `CASE_LOWER`, `CASE_SENTENCE`, `CASE_CAPITALIZE` or `CASE_TOGGLE`, read from the library. | `SetModifyTextType`, `SetText` |
| `underline` | `true` or `false`. | `SetUnderline` |
| `strikethrough` | `true` or `false`. | `SetStrikethrough` |
| `color` | `{ r, g, b, a }`, each from 0 to 1. | `SetColor` |

- `CASE_UPPER` stays on the label through later `SetText` calls. The other modes rewrite the text once, so new text needs its own call: `myLabel:SetText(fonts.ConvertCase(newText, fonts.CASE_SENTENCE))`.
- `FormatLabel` is for labels. For a button or an edit box, pass the `BuildFont` string to its own `SetFont`.
- A player's Text format settings reach your labels too and win while they're on. They belong to the player, so add-ons have no call to change them.
- To ship a font with your add-on, convert it, put it in your folder and name it once: `LibAPHccessibilityFonts.Register("myfont", "My Font", "MyAddOn/fonts/MyFont.slug")`.

## License

Copyright © 2026 @APHONlC. All rights reserved. See LICENSE.md

The fonts keep their own licenses, reproduced in full in LICENSE.md: the SIL Open Font License 1.1, the Apache License 2.0 (Roboto Slab, Special Elite) and CC BY 4.0 (Luciole). All of them were converted to `.slug`, some were set to fixed weights or cut to a subset, and LICENSE.md lists the changes for each one. Fonts whose license reserves their name carry a new name here, with the original named in the Based on column. The Lua loader is the only part under my terms.

> [!NOTE]
> This add-on is not created by, affiliated with, or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

For permissions or inquiries, contact @APHONlC on ESOUI.

## Credits

I would like to thank the following, for providing resources and their awesome projects:

- [ESOUI Wiki](https://wiki.esoui.com/Main_Page)
- [@sirinsidiator](https://github.com/esoui/esoui)
- [@Flat-Badger-1971](https://www.esoui.com/downloads/info4074-ESOluaAPIintellisenseforVisualStudioCode.html)
- [@Baertram](https://www.esoui.com/downloads/info2601.html) <sub>*(Mer Torchbug - Fixed and Improved "Variable inspector/Scripts/Events/and more")*</sub>
- [@sirinsidiator & @Seerah](https://www.esoui.com/downloads/info7.html) <sub>*(LibAddonMenu-2.0)*</sub>
- [Abbie Gonzalez](https://abbiecod.es) <sub>*(Dyslexia Reader, from OpenDyslexic)*</sub>
- [Adobe](https://github.com/adobe-fonts/source-sans) <sub>*(Clean Sans 3 from Source Sans 3, and the added Latin letters in Noto Sans CJK)*</sub>
- [Adobe](https://github.com/notofonts/noto-cjk) <sub>*(Noto Sans CJK, Noto Serif CJK)*</sub>
- [Ana Sanfelippo](https://fonts.google.com/specimen/Almendra) <sub>*(Scribe Calligraphy, from Almendra)*</sub>
- [Brian J. Bonislawsky, Astigmatic](https://fonts.google.com/specimen/Special+Elite) <sub>*(Special Elite)*</sub>
- [j. 'mach' wust](https://fonts.google.com/specimen/UnifrakturCook) <sub>*(Old Blackletter, from UnifrakturCook)*</sub>
- [Laurent Bourcellier & Jonathan Fabreguettes](https://ctan.org/pkg/luciole) <sub>*(Luciole)*</sub>
- [Lee Minseo](https://github.com/quiple/galmuri) <sub>*(Galmuri11)*</sub>
- [LXGW](https://github.com/lxgw/LxgwWenKai) <sub>*(Pencil Script, from LXGW WenKai)*</sub>
- [The Klee Project Authors](https://github.com/fontworks-fonts/Klee) <sub>*(Pencil Script, from Klee One through LXGW WenKai)*</sub>
- [Oleg Snarsky, Denis Masharov, Vladimir Rabdu](https://fonts.google.com/specimen/Ruslan+Display) <sub>*(Old Slavic, from Ruslan Display)*</sub>
- [SIL International](https://software.sil.org/andika) <sub>*(Literacy Sans, from Andika)*</sub>
- [The Atkinson Hyperlegible Next Project Authors](https://github.com/googlefonts/atkinson-hyperlegible-next) <sub>*(Atkinson Hyperlegible Next)*</sub>
- [The Caveat Project Authors](https://github.com/googlefonts/caveat) <sub>*(Caveat)*</sub>
- [The Cinzel Project Authors](https://github.com/NDISCOVER/Cinzel) <sub>*(Cinzel)*</sub>
- [The Comic Neue Project Authors](https://github.com/crozynski/comicneue) <sub>*(Comic Neue)*</sub>
- [The EB Garamond Project Authors](https://github.com/octaviopardo/EBGaramond12) <sub>*(EB Garamond)*</sub>
- [The JetBrains Mono Project Authors](https://github.com/JetBrains/JetBrainsMono) <sub>*(JetBrains Mono)*</sub>
- [The Lexend Project Authors](https://github.com/googlefonts/lexend) <sub>*(Lexend)*</sub>
- [The Noto Project Authors](https://github.com/notofonts/latin-greek-cyrillic) <sub>*(Noto Sans)*</sub>
- [The Nunito Project Authors](https://github.com/googlefonts/nunito) <sub>*(Nunito)*</sub>
- [The Oswald Project Authors](https://github.com/googlefonts/OswaldFont) <sub>*(Oswald)*</sub>
- [The Press Start 2P Project Authors](https://fonts.google.com/specimen/Press+Start+2P) <sub>*(Arcade Pixel, from Press Start 2P)*</sub>
- [The Roboto Slab Project Authors](https://github.com/googlefonts/robotoslab) <sub>*(Roboto Slab)*</sub>
- [The Rubik Project Authors](https://github.com/googlefonts/rubik) <sub>*(Rubik)*</sub>

Requested By:
- @AHB182
- @HeyIt'sAmber

**Testers & Suggestions:**

<!-- TESTERS:START -->
- @Drakius192
- @AHB182
- @HeyIt'sAmber
<!-- TESTERS:END -->

**Check out my other addons/projects:**

- [Auto Lua Memory Cleaner](https://www.esoui.com/downloads/fileinfo.php?id=4388#info)
- [Permanent Memento](https://www.esoui.com/downloads/fileinfo.php?id=4116#info)
- [Tamriel Trade Center, HarvestMap, ESO-Hub, ESOUI Auto-Updater](https://www.esoui.com/downloads/fileinfo.php?id=3249#info) <sub>*(Linux, macOS, SteamDeck, & Windows)*</sub>
- [APH Search](https://www.esoui.com/downloads/fileinfo.php?id=4965#info)
- [APH-On Manager](https://www.esoui.com/downloads/fileinfo.php?id=4964#info)
- [APH Profiler](https://www.esoui.com/downloads/fileinfo.php?id=4963#info)
- [APH FPS Graph](https://www.esoui.com/downloads/fileinfo.php?id=4962#info)
- [APH CodeRunner](https://www.esoui.com/downloads/fileinfo.php?id=4961#info)
- [Character Bound Item Hider](https://www.esoui.com/downloads/fileinfo.php?id=4922#info)
- [One APH a Time](https://www.esoui.com/downloads/fileinfo.php?id=4923#info)
- [ALC Benchmark](https://www.esoui.com/downloads/fileinfo.php?id=4960#info)
- [LibAPH](https://www.esoui.com/downloads/fileinfo.php?id=4917#info)

If you like the addon and are considering donating, here's a link. Thank you!

[![Buy Me A Coffee](https://img.shields.io/badge/Support-Buy%20Me%20A%20Coffee-FFDD00?style=flat&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/aph0nlc)

### Bug Reports

If you encounter any issues, please submit a report [here](https://www.esoui.com/portal.php?id=360&a=listbugs)

For feature requests, please submit them [here](https://www.esoui.com/portal.php?id=360&a=listfeatures)
