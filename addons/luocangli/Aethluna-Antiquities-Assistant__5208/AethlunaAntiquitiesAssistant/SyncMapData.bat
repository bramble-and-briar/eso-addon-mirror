@echo off
chcp 936 >nul 2>&1
setlocal EnableDelayedExpansion

REM ============================================================================
REM   Aethluna Antiquities Assistant -- 同步挖掘数据 / Sync Dig Site Data
REM
REM   从服务器下载最新的 MergedMapData.lua，与本地比较生成时间，
REM   服务器上的更新才覆盖本地。
REM
REM   Downloads the latest MergedMapData.lua, compares its generation time
REM   with the local copy, and only overwrites when the remote one is newer.
REM
REM   用法 / Usage: 双击本文件 / double-click this file
REM
REM   下载地址直接写在下面。
REM   URL 含 & 和 ; 等特殊字符，但用在 set "..." 和 "!URL!" 里是安全的：
REM     单引号包裹的 set 让 cmd 不解析内容；
REM     延迟展开 !URL! 在解析之后才替换，也不会重新解析。
REM   The URL contains & and ; but is safe inside set "..." and "!...!"
REM ============================================================================

set "ADDON_DIR=%~dp0"
for %%I in ("%ADDON_DIR%.") do set "ADDON_DIR=%%~fI"

set "LOCAL_FILE=!ADDON_DIR!\Data\MergedMapData.lua"
set "REMOTE_URL=https://eso-aaa-1551891983.cos.ap-shanghai.myqcloud.com/downloads/MergedMapData.lua?q-sign-algorithm=sha1&q-ak=AKIDMaZJo6PXQ4TcVAZidJk7F7k8GCtMaYHk&q-sign-time=1700000000;1924905600&q-key-time=1700000000;1924905600&q-header-list=host&q-url-param-list=&q-signature=c53fec5867380821d66fad59931812f7bea3a2ab"
set "TEMP_FILE=%TEMP%\aaa_merged_download.lua"
set "CODE_FILE=%TEMP%\aaa_code.txt"

echo.
echo ============================================
echo   同步挖掘数据 / Sync Dig Site Data
echo ============================================
echo.

REM ---------------------------------------------------------------------------
REM   1. 下载 / Download
REM ---------------------------------------------------------------------------

echo [1/3] 下载中 / Downloading...

if exist "!TEMP_FILE!" del "!TEMP_FILE!" >nul 2>&1
if exist "!CODE_FILE!" del "!CODE_FILE!" >nul 2>&1

REM -f 让 curl 在 HTTP 4xx/5xx 时返回非零退出码
REM -f makes curl return a non-zero exit code on HTTP 4xx/5xx
REM 用 --progress-bar 而不是 -sS：完全静默的传输是启发式扫描关注的特征，
REM 显示进度条也让玩家看到脚本确实在下载数据。
REM Use --progress-bar instead of -sS: a completely silent transfer is one
REM of the patterns heuristic scanners look for, and a visible progress bar
REM shows the player that the script really is downloading the data.
curl.exe --progress-bar -f -L -o "!TEMP_FILE!" -w "%%{http_code}" "!REMOTE_URL!" > "!CODE_FILE!"

set "HTTPCODE=0"
if exist "!CODE_FILE!" (
    set /p HTTPCODE=<"!CODE_FILE!"
    del "!CODE_FILE!" >nul 2>&1
)
if "!HTTPCODE!"=="" set "HTTPCODE=0"

REM 凭据失效判断：下载地址用预签名 URL，签名过期或被吊销会返回 403。
REM Credential check: the download uses a pre-signed URL; an expired or
REM revoked signature returns 403.
if "!HTTPCODE!"=="403" goto :cred_expired

if not exist "!TEMP_FILE!" goto :download_fail
for %%F in ("!TEMP_FILE!") do if %%~zF EQU 0 goto :download_fail

REM 格式校验：文件里必须含期望的表名，防止把错误页面当数据。
REM 数据文件现在用 AethlunaAA.MergedMapData（见 Data/MergedMapData.lua），
REM 同时兼容旧版的 AethlunaAntiquitiesAssistant_MergedMapData。
REM Sanity check: the file must contain the expected table name.
REM The data file now uses AethlunaAA.MergedMapData; the old
REM AethlunaAntiquitiesAssistant_MergedMapData name is still accepted.
findstr /C:"AethlunaAA.MergedMapData" "!TEMP_FILE!" >nul 2>&1
if not errorlevel 1 goto :sanity_ok
findstr /C:"AethlunaAntiquitiesAssistant_MergedMapData" "!TEMP_FILE!" >nul 2>&1
if errorlevel 1 goto :bad_file
:sanity_ok

echo       下载完成 / Download complete  ^(HTTP !HTTPCODE!^)
echo.

REM ---------------------------------------------------------------------------
REM   2. 比较生成时间 / Compare generation timestamps
REM
REM   两边都从 Lua 文件里读 generatedAt = <数字>
REM   Both sides read the "generatedAt = <number>" line from the Lua file.
REM ---------------------------------------------------------------------------

echo [2/3] 比较版本 / Comparing versions...

set "REMOTE_TS="
for /f "tokens=2 delims== " %%A in ('findstr /C:"generatedAt" "!TEMP_FILE!" 2^>nul') do set "REMOTE_TS=%%A"

set "LOCAL_TS=0"
if exist "!LOCAL_FILE!" (
    for /f "tokens=2 delims== " %%A in ('findstr /C:"generatedAt" "!LOCAL_FILE!" 2^>nul') do set "LOCAL_TS=%%A"
)

REM 去掉行尾可能带的逗号
REM Strip a trailing comma if present
set "REMOTE_TS=!REMOTE_TS:,=!"
set "LOCAL_TS=!LOCAL_TS:,=!"

if "!REMOTE_TS!"=="" (
    echo       无法读取服务器文件的生成时间 / Cannot read the remote timestamp
    goto :end_fail
)
if "!LOCAL_TS!"=="" set "LOCAL_TS=0"

echo       服务器 / Remote : !REMOTE_TS!
echo       本地   / Local  : !LOCAL_TS!
echo.

if !REMOTE_TS! GTR !LOCAL_TS! goto :update
goto :up_to_date

REM ---------------------------------------------------------------------------
REM   3a. 服务器更新 -> 替换 / Remote is newer -> replace
REM ---------------------------------------------------------------------------

:update
echo [3/3] 更新本地文件 / Updating local file...

if not exist "!ADDON_DIR!\Data" mkdir "!ADDON_DIR!\Data" >nul 2>&1

REM 先备份旧的，替换失败时能回滚
REM Back up the old file first so a failed replace can be rolled back
if exist "!LOCAL_FILE!" (
    copy /Y "!LOCAL_FILE!" "!LOCAL_FILE!.bak" >nul 2>&1
)

copy /Y "!TEMP_FILE!" "!LOCAL_FILE!" >nul 2>&1
if errorlevel 1 (
    echo.
    echo       [失败 / Failed] 无法写入本地文件 / Cannot write the local file
    echo       请确认游戏已关闭，且没有其他程序占用该文件。
    echo       Make sure the game is closed and the file is not in use.
    echo       !LOCAL_FILE!
    goto :end_fail
)

del "!TEMP_FILE!" >nul 2>&1

echo.
echo ============================================
echo   已更新 / Updated
echo ============================================
echo.
echo   点位数据已同步到最新版本。
echo   Dig site data has been synced to the latest version.
echo.
echo   回游戏执行 /reloadui 生效。
echo   Back in game, run /reloadui to apply.
echo.
goto :end_ok

REM ---------------------------------------------------------------------------
REM   3b. 已是最新 / Already up to date
REM ---------------------------------------------------------------------------

:up_to_date
del "!TEMP_FILE!" >nul 2>&1

echo [3/3] 已是最新 / Already up to date
echo.
echo ============================================
echo   无需更新 / No update needed
echo ============================================
echo.
echo   本地数据已是最新版本。
echo   Your local data is already the latest version.
echo.
goto :end_ok

REM ---------------------------------------------------------------------------
REM   错误处理 / Error handling
REM ---------------------------------------------------------------------------

REM ---------------------------------------------------------------------------
REM   凭据失效 —— 插件版本太旧，需要更新
REM   Credentials expired -- the add-on needs updating
REM ---------------------------------------------------------------------------

:cred_expired
echo.
echo ============================================
echo   需要更新插件 / Add-on update required
echo ============================================
echo.
echo   下载授权已失效，当前版本的插件无法再获取新数据。
echo   The download authorization has expired. This version can no longer
echo   fetch new data.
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
if exist "!TEMP_FILE!" del "!TEMP_FILE!" >nul 2>&1
goto :end_fail

:download_fail
echo.
echo [失败 / Failed] 下载失败 / Download failed
echo.
echo   可能原因 / Possible causes:
echo     - 网络不可用，或防火墙拦截
echo       Network unavailable or blocked by a firewall
echo     - 服务器上还没有可下载的数据包
echo       No data package has been published yet
echo     - HTTP 状态码 / HTTP status: !HTTPCODE!
echo.
echo   请稍后再试。如果一直失败，请联系作者。
echo   Please try again later. If it keeps failing, contact the author.
echo.
if exist "!TEMP_FILE!" del "!TEMP_FILE!" >nul 2>&1
goto :end_fail

:bad_file
echo.
echo [失败 / Failed] 下载内容不是有效的数据文件
echo                 Downloaded content is not a valid data file
echo.
echo   可能是服务器上的文件已损坏，或网络返回了错误页面。
echo   The remote file may be corrupted, or the network returned an error page.
echo.
if exist "!TEMP_FILE!" del "!TEMP_FILE!" >nul 2>&1
goto :end_fail

:end_fail
echo.
pause
endlocal
exit /b 1

:end_ok
echo.
pause
endlocal
exit /b 0
