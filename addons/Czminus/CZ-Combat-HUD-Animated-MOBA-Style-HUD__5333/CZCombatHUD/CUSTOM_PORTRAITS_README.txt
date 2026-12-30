CZ Combat HUD — Optional local personal portraits (experimental)
CZ 峡谷战斗面板 — 本地自定义头像（实验功能）

1. Personal files go in:
   Documents\Elder Scrolls Online\live\AddOns\CZCombatHUD\CustomPortraits
   Windows typical path: %USERPROFILE%\Documents\Elder Scrolls Online\live\AddOns\CZCombatHUD\CustomPortraits
   For redirected Documents, use Win+R, shell:Personal, then navigate
   through Elder Scrolls Online/live/AddOns/CZCombatHUD/CustomPortraits.
   On Mac, use the corresponding Documents folder.
   Create CustomPortraits manually if an addon manager omits the empty folder.
2. Use only rights-cleared, appropriate personal artwork. DDS is the ONLY
   supported format. For JPG/PNG/WebP conversion, see the CZ Combat HUD
   description on ESOUI for free optional conversion tools and instructions.
   Convert a square
   picture outside the game to 256 x 256 DDS, DXT5 (BC3). Do not copy PNG or
   JPEG directly, and do not just rename their extension.
3. Close ESO before adding or replacing image files. Exact names: Portrait01.dds, Portrait02.dds, ... Portrait10.dds.
   Empty slots remain unlisted. Test without converting a photo by copying
   a bundled file from Textures/Portraits into CustomPortraits, then
   renaming the copy to Portrait01.dds.
4. In Settings > CZ Combat HUD > Character portrait, click Refresh personal
   portraits; wait for the temporary visible texture preview (up to five seconds). Available options are inserted into
   Portrait style. Choose one. Native circle masking clips the square
   image inside the existing gold frame. This is experimental.
5. If an added or replaced DDS does not appear, exit and restart ESO,
   then refresh. /reloadui may not clear the game's texture cache.
   A selected missing/invalid file falls back to the native class emblem.
   If detection remains at zero, /czhud portraitdebug reports each slot
   and a known built-in reference without reading or listing local files.
6. Preserve a backup of the personal files when updating the add-on.
   An addon manager may replace its folder.
7. The add-on never opens File Explorer, runs external programs, scans
   directories, lists arbitrary names, reads raw bytes, uploads or shares
   images. The 10 allowlisted relative DDS paths are loaded using the
   public ESO texture API; native loading status and 256×256 dimensions
   determine candidate availability. File format and content are the
   player's responsibility. No official approval of this particular
   experimental version is claimed.

1. 自定义目录：文档\Elder Scrolls Online\live\AddOns\CZCombatHUD\CustomPortraits。
   设置中的路径可手动选中复制；插件不会直接打开文件资源管理器。
   文档重定向时按Win+R输入shell:Personal，再逐层进入上述相对目录。
   如插件管理器省略空目录，请手动新建 CustomPortraits 文件夹。
2. 仅支持DDS，不支持JPG、PNG、WebP及其他格式。免费可选转换工具及说明
   请见ESOUI插件简介。将有权使用、符合内容规范的图片在游戏外转换为
   256×256 DDS（DXT5/BC3）。
   不要直接放PNG/JPG或仅更改文件扩展名。
3. 请先关闭ESO再放入或替换贴图。文件名必须为 Portrait01.dds 到 Portrait10.dds。测试时可将
   Textures/Portraits内任意一个现成DDS复制到该文件夹并重命名为Portrait01.dds。
4. 设置→CZ Combat HUD→角色头像→刷新自定义头像，等待几秒；成功加载的
   选项进入头像显示模式下拉菜单；临时贴图预览最多5秒，原生圆形遮罩自动裁切方形图像。
5. 如刚放入的图片仍未显示，退出整个ESO客户端再进入并刷新；/reloadui
   不一定能清除贴图缓存。当前文件无效时回退原生职业徽记。
   如仍检测为0，可输入 /czhud portraitdebug 查看固定槽位及内置参考图的加载结果。
6. 更新插件之前请备份该文件夹内的个人DDS，插件管理器可能替换文件夹。
7. 不扫描磁盘、不调用外部程序、不上传或共享；仅调用公开ESO UI贴图API
   尝试加载十个固定路径。实机行为待测试，不声明官方审核批准。
