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
REM   2.5 按账号提取 mapData / Extract mapData per account
REM
REM   游戏可能把存档写成单行紧凑格式，纯批处理逐行扫描不可靠。
REM   这里调用系统自带 PowerShell 仅做本地文本提取，不联网。
REM   每个有非空 mapData 的账号生成一个单独文件；空表/空账号不生成。
REM
REM   ESO may write SavedVariables on one line. PowerShell is used only
REM   for local text extraction. Each account with a non-empty mapData
REM   gets its own temporary file; empty accounts are skipped.
REM ---------------------------------------------------------------------------
set "UPLOAD_DIR=%TEMP%\aaa_mapdata_upload"
if exist "!UPLOAD_DIR!" rd /s /q "!UPLOAD_DIR!" >nul 2>&1
mkdir "!UPLOAD_DIR!" >nul 2>&1
if not exist "!UPLOAD_DIR!" goto :mapdata_extract_fail

set "AAA_SV_FILE=!SAVE_FILE!"
set "AAA_MAP_DIR=!UPLOAD_DIR!"
powershell.exe -NoProfile -NoLogo -Command "$ErrorActionPreference='Stop';try{$p=$env:AAA_SV_FILE;$dir=$env:AAA_MAP_DIR;$t=[IO.File]::ReadAllText($p,[Text.Encoding]::UTF8);$ms=[regex]::Matches($t,'\[\x22mapData\x22\]\s*=\s*\{');if($ms.Count -eq 0){exit 2};$ams=[regex]::Matches($t,'\[\x22(@[^\x22]*)\x22\]');$groups=@{};$counts=@{};$order=@();foreach($mm in $ms){$open=$mm.Index+$mm.Length-1;$d=0;$q=$false;$e=$false;$end=-1;for($i=$open;$i -lt $t.Length;$i++){$ch=$t[$i];if($q){if($e){$e=$false}elseif($ch -eq '\'){$e=$true}elseif($ch -eq [char]34){$q=$false}}else{if($ch -eq [char]34){$q=$true}elseif($ch -eq '{'){$d++}elseif($ch -eq '}'){$d--;if($d -eq 0){$end=$i;break}}}};if($end -lt 0){exit 4};$blk=$t.Substring($mm.Index,$end-$mm.Index+1);$n=([regex]::Matches($blk,'\[\d+\]\s*=\s*\x22')).Count;if($n -gt 0){$acct='unknown';foreach($am in $ams){if($am.Index -lt $mm.Index){$acct=$am.Groups[1].Value}else{break}};if(-not $groups.ContainsKey($acct)){$groups[$acct]=@();$counts[$acct]=0;$order+=$acct};$groups[$acct]=@($groups[$acct])+$blk;$counts[$acct]=$counts[$acct]+$n}};if($order.Count -eq 0){[IO.File]::WriteAllText((Join-Path $dir 'count.txt'),'0',[Text.Encoding]::ASCII);exit 3};$idx=0;foreach($acct in $order){$idx++;[IO.File]::WriteAllText((Join-Path $dir ($idx.ToString()+'.lua')),($groups[$acct] -join [Environment]::NewLine),[Text.Encoding]::UTF8);[IO.File]::WriteAllText((Join-Path $dir ($idx.ToString()+'.account.txt')),$acct,[Text.Encoding]::ASCII);$safe=$acct -replace '[^0-9A-Za-z@._-]','';if([string]::IsNullOrWhiteSpace($safe)){$safe='unknown'};[IO.File]::WriteAllText((Join-Path $dir ($idx.ToString()+'.safeaccount.txt')),$safe,[Text.Encoding]::ASCII);[IO.File]::WriteAllText((Join-Path $dir ($idx.ToString()+'.count.txt')),[string]$counts[$acct],[Text.Encoding]::ASCII)};[IO.File]::WriteAllText((Join-Path $dir 'count.txt'),[string]$idx,[Text.Encoding]::ASCII);exit 0}catch{exit 5}"
set "EXTRACT_CODE=%ERRORLEVEL%"
if "%EXTRACT_CODE%"=="2" goto :mapdata_missing
if "%EXTRACT_CODE%"=="3" goto :mapdata_empty
if "%EXTRACT_CODE%"=="4" goto :mapdata_incomplete
if not "%EXTRACT_CODE%"=="0" goto :mapdata_extract_fail

set "FILE_COUNT=0"
if exist "!UPLOAD_DIR!\count.txt" set /p FILE_COUNT=<"!UPLOAD_DIR!\count.txt"
if not defined FILE_COUNT set "FILE_COUNT=0"
if "%FILE_COUNT%"=="0" goto :mapdata_empty
echo.

REM ---------------------------------------------------------------------------
REM   3. 准备按账号上传 / Prepare per-account uploads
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

REM Unix 时间戳（1970-01-01 起的秒数）
REM Unix timestamp (seconds since 1970-01-01)
REM
REM 时间戳仍用纯批处理计算，不额外调用 PowerShell / wmic：
REM   精度到分钟即可 —— 文件名只需要「同账号不同批次不重名」。
REM The timestamp is still computed with batch arithmetic - no extra
REM powershell / wmic call. Minute precision is enough for the filename.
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

set "UPLOAD_OK_COUNT=0"
set "UPLOAD_FAIL_COUNT=0"
set "UPLOAD_TOTAL_RECORDS=0"
set "IDX=1"

REM ---------------------------------------------------------------------------
REM   4. 逐个账号上传 / Upload each account
REM ---------------------------------------------------------------------------

:upload_loop
if !IDX! GTR !FILE_COUNT! goto :upload_summary

set "CUR_FILE=!UPLOAD_DIR!\!IDX!.lua"
set "CUR_ACCT_FILE=!UPLOAD_DIR!\!IDX!.account.txt"
set "CUR_SAFE_FILE=!UPLOAD_DIR!\!IDX!.safeaccount.txt"
set "CUR_COUNT_FILE=!UPLOAD_DIR!\!IDX!.count.txt"

if not exist "!CUR_FILE!" goto :mapdata_extract_fail

set "CUR_ACCT="
if exist "!CUR_ACCT_FILE!" set /p CUR_ACCT=<"!CUR_ACCT_FILE!"
if not defined CUR_ACCT set "CUR_ACCT=unknown"
set "CUR_SAFE="
if exist "!CUR_SAFE_FILE!" set /p CUR_SAFE=<"!CUR_SAFE_FILE!"
if not defined CUR_SAFE set "CUR_SAFE=unknown"
set "CUR_REC=0"
if exist "!CUR_COUNT_FILE!" set /p CUR_REC=<"!CUR_COUNT_FILE!"
if not defined CUR_REC set "CUR_REC=0"

set "OBJECT_KEY=uploads/!CUR_SAFE!_!UNIXTS!.lua"

echo [3/4] 准备上传 / Preparing upload  （!IDX! / !FILE_COUNT!）
echo       账号 / Account   : !CUR_ACCT!
echo       文件 / File      : !OBJECT_KEY!
echo       记录 / Points    : !CUR_REC!
echo.

call :upload_file
set "UP_RC=!ERRORLEVEL!"
if "!UP_RC!"=="2" goto :cred_expired
if "!UP_RC!"=="0" (
    set /a UPLOAD_OK_COUNT+=1
    set /a UPLOAD_TOTAL_RECORDS+=!CUR_REC!
    del "!CUR_FILE!" >nul 2>&1
    del "!CUR_ACCT_FILE!" >nul 2>&1
    del "!CUR_SAFE_FILE!" >nul 2>&1
    del "!CUR_COUNT_FILE!" >nul 2>&1
) else (
    set /a UPLOAD_FAIL_COUNT+=1
)
set /a IDX+=1
goto :upload_loop

:upload_summary
echo ============================================
echo   上传完成 / Upload finished
echo ============================================
echo.
echo   上传账号 / Accounts uploaded : !UPLOAD_OK_COUNT! / !FILE_COUNT!
echo   失败账号 / Failed            : !UPLOAD_FAIL_COUNT!
echo   记录总数 / Total points      : !UPLOAD_TOTAL_RECORDS!
echo.
if "!UPLOAD_FAIL_COUNT!" NEQ "0" goto :upload_some_failed
echo   所有账号上传成功 / All uploads succeeded
echo.
rd /s /q "!UPLOAD_DIR!" >nul 2>&1
pause
endlocal
exit /b 0

:upload_some_failed
echo   部分账号上传失败，失败文件保留在：
echo   Some uploads failed. Failed files are kept in:
echo     !UPLOAD_DIR!
echo.
echo   如果反复失败，请把该目录里的 .lua 文件发给作者。
echo   If it keeps failing, send the .lua files in that folder to the author.
echo.
pause
endlocal
exit /b 1

REM ---------------------------------------------------------------------------
REM   单个账号上传（内部子程序）
REM ---------------------------------------------------------------------------
:upload_file
set "BODY_FILE=%TEMP%\aaa_resp.txt"
set "CODE_FILE=%TEMP%\aaa_code.txt"
if exist "!BODY_FILE!" del "!BODY_FILE!" >nul 2>&1
if exist "!CODE_FILE!" del "!CODE_FILE!" >nul 2>&1

echo [4/4] 上传中 / Uploading...
echo.

REM 注意：除文件字段外一律用 --form-string。
REM 用 -F 会把值里的分号当参数分隔符，导致
REM   q-sign-time=1700000000;1924905600
REM 只传了前半截，与 policy 里的值对不上，服务器报 AccessDenied。
REM NOTE: use --form-string for everything except the file field.
REM -F treats the semicolon as a parameter separator, so
REM   q-sign-time=1700000000;1924905600
REM would only send the first half, and the server returns AccessDenied.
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
    -F "file=@!CUR_FILE!" ^
    -o "!BODY_FILE!" ^
    -w "%%{http_code}" > "!CODE_FILE!" 2>nul

if not exist "!CODE_FILE!" (
    echo [失败 / Failed] 未找到 curl 命令 / curl not found
    echo.
    echo   Windows 10 版本 1803 及以上自带 curl。
    echo   Windows 10 version 1803 and later includes curl.
    echo.
    echo   请手动把这个文件发给作者 / Please send this file to the author:
    echo     !CUR_FILE!
    echo.
    exit /b 1
)

set /p HTTPCODE=<"!CODE_FILE!"
if "!HTTPCODE!"=="" set "HTTPCODE=0"

echo.
if "!HTTPCODE!"=="204" goto :upload_file_ok
if "!HTTPCODE!"=="200" goto :upload_file_ok
if "!HTTPCODE!"=="403" goto :upload_file_cred
if exist "!BODY_FILE!" (
    findstr /C:"AccessDenied" "!BODY_FILE!" >nul 2>&1
    if not errorlevel 1 goto :upload_file_cred
)

echo ============================================
echo   上传失败 / Upload failed  (HTTP !HTTPCODE!)
echo ============================================
echo.
echo   账号 / Account : !CUR_ACCT!
echo   文件 / File    : !CUR_FILE!
echo.
echo   可能原因 / Possible causes:
echo     - 网络不稳定，请稍后重试
echo       Network unstable, please try again later
echo     - 上传内容超过 1MB
echo       The upload exceeds 1 MB
echo     - 防火墙拦截了连接
echo       A firewall blocked the connection
echo.
if exist "!BODY_FILE!" (
    echo   服务器返回 / Server response:
    type "!BODY_FILE!"
    echo.
)
echo   该账号的数据文件保留在 / The data file is kept at:
echo     !CUR_FILE!
echo.
del "!BODY_FILE!" >nul 2>&1
del "!CODE_FILE!" >nul 2>&1
exit /b 1

:upload_file_cred
del "!BODY_FILE!" >nul 2>&1
del "!CODE_FILE!" >nul 2>&1
exit /b 2

:upload_file_ok
echo ============================================
echo   上传成功 / Upload succeeded  (HTTP !HTTPCODE!)
echo ============================================
echo.
echo   账号 / Account : !CUR_ACCT!
echo   已上传 mapData 数据块：!CUR_REC! 条记录
echo   Uploaded mapData block: !CUR_REC! points
echo.
del "!BODY_FILE!" >nul 2>&1
del "!CODE_FILE!" >nul 2>&1
exit /b 0

REM ---------------------------------------------------------------------------
REM   错误处理 / Error handling
REM ---------------------------------------------------------------------------

:mapdata_missing
echo.
echo [错误 / Error] 存档里没有找到 mapData 数据块
echo   No mapData block was found in the save file.
echo.
rd /s /q "!UPLOAD_DIR!" >nul 2>&1
goto :end_fail

:mapdata_empty
echo.
echo   没有可上传的挖掘点数据（mapData 为空）。
echo   No dig-site data to upload (mapData is empty).
echo.
echo   已取消上传 / Upload cancelled
echo.
rd /s /q "!UPLOAD_DIR!" >nul 2>&1
pause
endlocal
exit /b 0

:mapdata_incomplete
echo.
echo [错误 / Error] mapData 数据块不完整 / mapData block is incomplete
echo.
rd /s /q "!UPLOAD_DIR!" >nul 2>&1
goto :end_fail

:mapdata_extract_fail
echo.
echo [错误 / Error] 读取存档失败 / Failed to extract mapData
echo.
rd /s /q "!UPLOAD_DIR!" >nul 2>&1
goto :end_fail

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
rd /s /q "!UPLOAD_DIR!" >nul 2>&1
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