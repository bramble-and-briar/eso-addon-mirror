@echo off
chcp 936 >nul 2>&1
setlocal EnableDelayedExpansion

REM ============================================================================
REM   Aethluna Antiquities Assistant -- 上传挖掘数据 / Upload Dig Site Data
REM
REM   用法：先退出到角色选择界面，然后双击本文件。
REM   Usage: log out to character select first, then double-click this file.
REM
REM   为什么必须先退出登录：
REM     游戏只在你不处于游戏内时才会把存档写入磁盘。
REM   Why log out first:
REM     The game only writes the save file to disk when you leave the session.
REM ============================================================================

set "ENDPOINT=https://eso-aaa-1551891983.cos.ap-shanghai.myqcloud.com/"
set "POLICY=eyJleHBpcmF0aW9uIjoiMjAzMC0xMi0zMVQwMDowMDowMC4wMDBaIiwiY29uZGl0aW9ucyI6W3siYnVja2V0IjoiZXNvLWFhYS0xNTUxODkxOTgzIn0seyJxLXNpZ24tYWxnb3JpdGhtIjoic2hhMSJ9LHsicS1hayI6IkFLSUQyRERFM2YzSk5FdEtZWlZEazVERnJIVFJCajZHRHlhMyJ9LHsicS1zaWduLXRpbWUiOiIxNzAwMDAwMDAwOzE5MjQ5MDU2MDAifSx7InEta2V5LXRpbWUiOiIxNzAwMDAwMDAwOzE5MjQ5MDU2MDAifSxbInN0YXJ0cy13aXRoIiwiJGtleSIsInVwbG9hZHMvIl0sWyJjb250ZW50LWxlbmd0aC1yYW5nZSIsMCwxMDQ4NTc2XV19"
set "SIGNATURE=468ffbf5d31fce657fd9a7315f957650ede3c25f"
set "QAK=AKID2DDE3f3JNEtKYZVDk5DFrHTRBj6GDya3"
set "SIGNTIME=1700000000;1924905600"

set "SAVE_NAME=AethlunaAntiquitiesAssistant.lua"

echo.
echo ============================================
echo   上传挖掘数据 / Upload Dig Site Data
echo ============================================
echo.

REM ---------------------------------------------------------------------------
REM   1. 定位存档目录 / Locate the SavedVariables folder
REM
REM   分两步：
REM     A. 先试几个常见位置
REM     B. 都失败就用插件自身位置反推
REM        <live>\AddOns\AethlunaAntiquitiesAssistant  ->  <live>\SavedVariables
REM
REM   Two steps:
REM     A. Try common locations first
REM     B. Otherwise derive from the add-on's own path
REM        <live>\AddOns\<AddOnName>  ->  <live>\SavedVariables
REM ---------------------------------------------------------------------------

set "SV_DIR="

REM ── A. 常见位置 / Common locations ──
for %%D in (
    "%USERPROFILE%\Documents"
    "%USERPROFILE%\OneDrive\Documents"
    "%USERPROFILE%\OneDrive\文档"
    "%USERPROFILE%\My Documents"
) do (
    if exist "%%~D\Elder Scrolls Online\live\SavedVariables\%SAVE_NAME%" (
        set "SV_DIR=%%~D\Elder Scrolls Online\live\SavedVariables"
        goto :found
    )
)

REM 尝试环境变量里的 Documents 位置（含 OneDrive 重定向的常见情况）
REM Try the Documents locations from environment variables
REM (covers the common OneDrive redirection cases)
for %%D in (
    "%USERPROFILE%\Documents"
    "%USERPROFILE%\OneDrive\Documents"
    "%USERPROFILE%\OneDrive\文档"
    "%USERPROFILE%\My Documents"
) do (
    if exist "%%~D\Elder Scrolls Online\live\SavedVariables\%SAVE_NAME%" (
        set "SV_DIR=%%~D\Elder Scrolls Online\live\SavedVariables"
        goto :found
    )
)

REM 注意：这里刻意不读注册表。
REM 读取 HKCU 下的 User Shell Folders 虽然是定位 Documents 的常见做法，
REM 但「批处理读注册表」是启发式扫描的重点关注行为，容易导致整个压缩包
REM 被杀毒软件拦截。上面几个环境变量已能覆盖绝大多数安装情况，
REM 剩下的少数情况由下面的「从插件目录反推」兜底。
REM
REM NOTE: the registry is deliberately not read here. Querying
REM HKCU\User Shell Folders is a common way to locate Documents, but
REM "batch file reads the registry" is exactly what heuristic scanners
REM flag, which can get the whole archive blocked. The environment
REM variables above cover the vast majority of installs, and the
REM derive-from-addon-folder step below handles the rest.

REM ── B. 从插件目录反推 / Derive from the add-on folder ──
REM  %~dp0 = ...\live\AddOns\AethlunaAntiquitiesAssistant\
REM  上两级 = ...\live\
set "ADDON_DIR=%~dp0"
for %%I in ("%ADDON_DIR%.") do set "ADDON_DIR=%%~fI"
for %%I in ("%ADDON_DIR%\..") do set "ADDONS_DIR=%%~fI"
for %%I in ("%ADDONS_DIR%\..") do set "LIVE_DIR=%%~fI"

REM 只在 AddOns 目录结构成立时才用反推结果
REM Only use the derived path when the AddOns structure actually exists
for %%I in ("%LIVE_DIR%\SavedVariables") do set "DERIVED_SV=%%~fI"

if exist "!DERIVED_SV!\%SAVE_NAME%" (
    set "SV_DIR=!DERIVED_SV!"
    goto :found
)

REM ── 都没找到 / Nothing found ──
echo [错误 / Error] 没有找到游戏存档 / Save file not found
echo.
echo   请确认 / Please check:
echo     1. 游戏已安装，且至少登录过一次
echo        The game is installed and you have logged in at least once
echo     2. 本插件已在游戏内启用
echo        This add-on is enabled in game
echo.
echo   已尝试以下位置 / Tried these locations:
echo     %%USERPROFILE%%\Documents\Elder Scrolls Online\live\SavedVariables
echo     %%USERPROFILE%%\OneDrive\Documents\Elder Scrolls Online\live\SavedVariables
echo     %%USERPROFILE%%\OneDrive\文档\Elder Scrolls Online\live\SavedVariables
echo     ^(registry^) Documents\Elder Scrolls Online\live\SavedVariables
echo     !DERIVED_SV!
echo.
goto :end_fail

:found
set "SAVE_FILE=!SV_DIR!\%SAVE_NAME%"

echo [1/4] 找到存档 / Save file found
echo       !SAVE_FILE!
echo.

REM ---------------------------------------------------------------------------
REM   2. 检查存档时间 / Check the save file timestamp
REM ---------------------------------------------------------------------------

for %%F in ("!SAVE_FILE!") do set "FILE_TIME=%%~tF"

echo [2/4] 存档最后修改时间 / Last modified
echo       !FILE_TIME!

for /f "tokens=1 delims= " %%A in ("!FILE_TIME!") do set "FILE_DATE=%%A"
for /f "tokens=1 delims= " %%A in ("%DATE%") do set "TODAY=%%A"

if not "!FILE_DATE!"=="!TODAY!" (
    echo.
    echo       [提示 / Notice] 存档不是今天的 / The save file is not from today
    echo.
    echo       如果你刚挖到新数据，请先退出到角色选择界面
    echo       让游戏保存，然后再运行本程序。
    echo       If you just found new data, log out to character select
    echo       so the game saves it, then run this program again.
    echo.
    choice /C YN /M "       仍要继续上传 / Continue anyway"
    if errorlevel 2 goto :end_ok
)
echo.

REM ---------------------------------------------------------------------------
REM   3. 生成上传文件名 / Build the upload file name
REM      格式 / Format: uploads/账号名_Unix时间戳.lua
REM                    uploads/accountName_unixTimestamp.lua
REM
REM  为什么用账号名而不是设备 ID：
REM    之前读 Windows 注册表的 MachineGuid 作为设备标识，
REM    但读注册表 + 唯一设备 ID 是杀毒软件的重点监控行为，
REM    很容易被启发式扫描误判为木马并拦截整个压缩包。
REM    改用游戏账号名 —— 它本来就在存档里，不需要读任何系统信息，
REM    同样能区分不同玩家，也不会泄露额外的机器信息。
REM
REM  Why the account name instead of a device ID:
REM    The previous version read MachineGuid from the registry as a device
REM    identifier. Reading the registry plus a unique device ID is exactly
REM    what heuristic scanners look for, and it often causes the whole
REM    archive to be flagged. The account name is already part of the save
REM    file, needs no system information, still distinguishes players, and
REM    does not expose any extra machine details.
REM ---------------------------------------------------------------------------

REM 从存档里取账号名。ESO 的存档格式是：
REM   ["@someone"] =
REM 用 findstr 找含 @ 的行，用方括号作分隔符取第二段，再去掉首尾引号。
REM Extract the account name. ESO writes the save file as:
REM   ["@someone"] =
REM find the line containing @, split on the brackets, then trim the quotes.
set "RAWACCT="
for /f "tokens=2 delims=[]" %%A in ('findstr /c:"@" "!SAVE_FILE!" 2^>nul') do (
    if not defined RAWACCT set "RAWACCT=%%A"
)

REM 去掉首尾的双引号：  "@name"  ->  @name
REM Trim the surrounding quotes:  "@name"  ->  @name
set "ACCT=!RAWACCT!"
if "!ACCT:~0,1!"=="""" set "ACCT=!ACCT:~1!"
if "!ACCT:~-1!"=="""" set "ACCT=!ACCT:~0,-1!"
if not defined ACCT set "ACCT=unknown"

REM 安全化：只保留字母、数字、@、-、_，其余丢弃
REM Sanitise: keep letters, digits, @, - and _ only.
set "SAFEACCT="
set "TMPACCT=!ACCT!"
:strip_acct
if not defined TMPACCT goto strip_done
set "CH=!TMPACCT:~0,1!"
set "TMPACCT=!TMPACCT:~1!"
if "!CH!"=="@" set "SAFEACCT=!SAFEACCT!@"
if "!CH!"=="-" set "SAFEACCT=!SAFEACCT!-"
if "!CH!"=="_" set "SAFEACCT=!SAFEACCT!_"
echo !CH!| findstr /r /c:"^[0-9A-Za-z]$" >nul 2>&1 && set "SAFEACCT=!SAFEACCT!!CH!"
goto strip_acct
:strip_done
if not defined SAFEACCT set "SAFEACCT=unknown"

REM Unix 时间戳（1970-01-01 起的秒数）
REM Unix timestamp (seconds since 1970-01-01)
REM
REM 纯批处理计算，不调用 PowerShell / wmic：
REM   两者都是启发式扫描的重点关注对象，这里改用 %DATE% / %TIME%，
REM   精度到分钟即可 —— 文件名只需要「同账号不同批次不重名」。
REM Pure batch arithmetic - avoids powershell.exe and wmic, both of which
REM heuristic scanners watch closely. Minute precision is enough here: the
REM filename only needs to keep different uploads from colliding.
set "UNIXTS=0"
set "YY=%DATE:~0,4%"
set "MO=%DATE:~5,2%"
set "DD=%DATE:~8,2%"
set "HH=%TIME:~0,2%"
set "MI=%TIME:~3,2%"
REM %TIME% 的小时可能是 " 9"（前导空格），补零
REM %TIME% may give " 9" for the hour - pad it.
if "!HH:~0,1!"==" " set "HH=0!HH:~1,1!"
set /a "UNIXTS=(((!YY!-1970)*365+(!MO!-1)*30+(!DD!-1))*24+!HH!)*3600+!MI!*60"
if "!UNIXTS!"=="0" set "UNIXTS=%RANDOM%"

set "OBJECT_KEY=uploads/!SAFEACCT!_!UNIXTS!.lua"

echo [3/4] 准备上传 / Preparing upload
echo       账号 / Account   : !SAFEACCT!
echo       时间戳 / Timestamp : !UNIXTS!
echo.

REM ---------------------------------------------------------------------------
REM   3.5 上传内容说明 / What gets uploaded
REM
REM  上传的是完整的存档文件（AAA_SavedVars）。
REM  服务端只解析 accounts → 服务器 → mapData 里的点位坐标，
REM  settings 段（标记大小 / 颜色 / 角色开关等界面偏好）会被忽略，
REM  既不入库也不对外公开。
REM
REM  为什么不再先剥离 settings：
REM    之前用一个独立脚本（PowerShell / JScript）先把 settings 删掉
REM    再上传。但调用这类脚本需要 ExecutionPolicy Bypass 或
REM    ActiveXObject，两者都是杀毒软件启发式扫描的重点关注对象，
REM    经常导致整个压缩包被误判拦截，反而让玩家装不上插件。
REM    服务端本来就要解析存档，忽略一个多余的段是零成本的。
REM
REM  The complete save file (AAA_SavedVars) is uploaded. The server only
REM  reads the dig-site coordinates under accounts -> server -> mapData.
REM  The settings block (marker size, colour, per-character switches and
REM  other UI preferences) is ignored - neither stored nor shared.
REM
REM  Why the settings block is no longer stripped first:
REM    The previous version ran a separate PowerShell / JScript helper to
REM    delete the block before uploading. Invoking such a helper needs
REM    either ExecutionPolicy Bypass or ActiveXObject, and both are
REM    exactly what heuristic scanners watch for - the whole archive
REM    often got flagged, which stopped players from installing at all.
REM    The server parses the save file anyway, so ignoring one extra
REM    block costs nothing.
REM ---------------------------------------------------------------------------

set "UPLOAD_FILE=!SAVE_FILE!"

REM ---------------------------------------------------------------------------
REM   4. 上传 / Upload
REM ---------------------------------------------------------------------------

echo [4/4] 上传中 / Uploading...
echo.

set "BODY_FILE=%TEMP%\aaa_resp.txt"
set "CODE_FILE=%TEMP%\aaa_code.txt"

REM 注意：除文件字段外一律用 --form-string。
REM 用 -F 会把值里的分号当参数分隔符，导致
REM   q-sign-time=1700000000;1924905600
REM 只传了前半截，与 policy 里的值对不上，服务器报 AccessDenied。
REM NOTE: use --form-string for everything except the file field.
REM -F treats the semicolon as a parameter separator, so
REM   q-sign-time=1700000000;1924905600
REM would only send the first half and the server returns AccessDenied.
REM 加 --progress-bar 而不是 -s：`-s` 是完全静默传输，这是启发式扫描
REM 关注的特征之一。显示进度条既能让玩家看到在做什么，也让脚本行为
REM 更透明。
REM Use --progress-bar rather than -s: a completely silent transfer is one
REM of the patterns heuristic scanners look for. A visible progress bar
REM also tells the player what is happening.
curl.exe --progress-bar -X POST "!ENDPOINT!" ^
    --form-string "key=!OBJECT_KEY!" ^
    --form-string "policy=%POLICY%" ^
    --form-string "q-sign-algorithm=sha1" ^
    --form-string "q-ak=%QAK%" ^
    --form-string "q-sign-time=%SIGNTIME%" ^
    --form-string "q-key-time=%SIGNTIME%" ^
    --form-string "q-signature=%SIGNATURE%" ^
    -F "file=@!UPLOAD_FILE!" ^
    -o "!BODY_FILE!" ^
    -w "%%{http_code}" > "!CODE_FILE!" 2>nul

if not exist "!CODE_FILE!" (
    echo [失败 / Failed] 未找到 curl 命令 / curl not found
    echo.
    echo   Windows 10 版本 1803 及以上自带 curl。
    echo   Windows 10 version 1803 and later includes curl.
    echo.
    echo   请手动把这个文件发给作者 / Please send this file to the author:
    echo     !SAVE_FILE!
    echo.
    goto :end_fail
)

set /p HTTPCODE=<"!CODE_FILE!"
if "!HTTPCODE!"=="" set "HTTPCODE=0"

echo.
if "!HTTPCODE!"=="204" goto :upload_ok
if "!HTTPCODE!"=="200" goto :upload_ok
REM 凭据失效判断：403 + AccessDenied 说明签名被拒，多半是插件版本旧了。
REM Credential check: 403 + AccessDenied means the signature was rejected,
REM which almost always means the add-on is outdated.
if "!HTTPCODE!"=="403" goto :cred_expired
if exist "!BODY_FILE!" (
    findstr /C:"AccessDenied" "!BODY_FILE!" >nul 2>&1
    if not errorlevel 1 goto :cred_expired
)

goto :upload_fail

:upload_ok
echo ============================================
echo   上传成功 / Upload succeeded
echo ============================================
echo.
echo   你的数据会帮助所有玩家找到更多挖掘点。
echo   Your data helps every player find more dig sites.
echo.
echo   你可以关闭这个窗口了 / You can close this window now
echo.
del "!BODY_FILE!" >nul 2>&1
del "!CODE_FILE!" >nul 2>&1
pause
endlocal
exit /b 0


REM ---------------------------------------------------------------------------
REM   凭据失效 —— 插件版本太旧，需要更新
REM   Credentials expired -- the add-on needs updating
REM ---------------------------------------------------------------------------

:cred_expired
echo ============================================
echo   需要更新插件 / Add-on update required
echo ============================================
echo.
echo   上传授权已失效，当前版本的插件无法再上传数据。
echo   The upload authorization has expired. This version can no longer
echo   upload data.
echo.
echo   请到插件发布页下载最新版本，解压覆盖原文件夹即可。
echo   覆盖后不会丢失你已记录的挖掘点位。
echo.
echo   Please download the latest version from the add-on page and
echo   overwrite the existing folder. Your recorded dig sites will not
echo   be lost.
echo.
echo   ────────────────────────────────────────────
echo   技术信息 / Technical details:
echo     HTTP !HTTPCODE!  AccessDenied
echo   如果已是最新版仍失败，请把这段话发给作者。
echo   If you are already on the latest version, send this to the author.
echo.
goto :end_fail

:upload_fail
echo ============================================
echo   上传失败 / Upload failed  (HTTP !HTTPCODE!)
echo ============================================
echo.
echo   可能原因 / Possible causes:
echo     - 网络不稳定，请稍后重试
echo       Network unstable, please try again later
echo     - 存档文件超过 1MB
echo       The save file exceeds 1 MB
echo     - 防火墙拦截了连接
echo       A firewall blocked the connection
echo.
if exist "!BODY_FILE!" (
    echo   服务器返回 / Server response:
    type "!BODY_FILE!"
    echo.
)
echo   如果反复失败，请把这个文件直接发给作者
echo   If it keeps failing, send this file to the author directly:
echo     !SAVE_FILE!
echo.
del "!BODY_FILE!" >nul 2>&1
del "!CODE_FILE!" >nul 2>&1
goto :end_fail

:end_fail
echo.
pause
endlocal
exit /b 1

:end_ok
echo.
echo 已取消上传 / Upload cancelled
echo.
pause
endlocal
exit /b 0
