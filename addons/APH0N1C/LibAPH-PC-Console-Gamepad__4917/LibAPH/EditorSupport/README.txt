LibAPH editor support: autocomplete, hover help and parameter hints for LibAPH's functions while you write your own add-on. The game never loads these files.

VS Code: install the "Lua" extension (sumneko), then add this EditorSupport folder to "Lua.workspace.library" in your settings.
IntelliJ IDEA and other JetBrains IDEs: install the EmmyLua or SumnekoLua plugin, then add this EditorSupport folder as a library (EmmyLua: Settings > Languages & Frameworks > EmmyLua > Library; SumnekoLua uses the same Lua.workspace.library setting as VS Code).
Neovim, Sublime Text and other editors using lua-language-server: add this folder to Lua.workspace.library.
Notepad++: back up "autoCompletion\lua.xml" in your Notepad++ folder, copy LibAPH-NotepadPlusPlus-lua.xml there as lua.xml, restart Notepad++ and turn on Settings > Preferences > Auto-Completion.
