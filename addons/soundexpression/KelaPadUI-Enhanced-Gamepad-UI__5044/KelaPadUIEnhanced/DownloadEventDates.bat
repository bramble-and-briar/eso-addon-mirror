@echo off
rem Downloads the newest seasonal event dates for KelaPadUI Enhanced (Windows 10 and later).
rem Double-click it. Nothing is uploaded, and only kpui_data\kpui_event_schedule.lua is replaced.

setlocal DisableDelayedExpansion
set "URL=https://raw.githubusercontent.com/delli007/KelaPadUIEnhanced/master/kpui_data/kpui_event_schedule.lua"
set "TARGET=%~dp0kpui_data\kpui_event_schedule.lua"
set "DOWNLOAD=%TARGET%.tmp"
set "CURL=%SystemRoot%\System32\curl.exe"
set "FIND=%SystemRoot%\System32\findstr.exe"

if not exist "%TARGET%" (
    set "PROBLEM=Keep this script in the KelaPadUIEnhanced add-on folder."
    goto fail
)
if not exist "%CURL%" (
    set "PROBLEM=curl was not found. It comes with Windows 10 version 1803 and later."
    goto fail
)

echo Downloading the newest event dates...
"%CURL%" --fail --silent --show-error --location --proto "=https" --max-time 60 --output "%DOWNLOAD%" "%URL%"
if errorlevel 1 (
    set "PROBLEM=The download failed. Check your internet connection and try again."
    goto fail
)

rem An interrupted download or an error page must not replace the working file.
set "PROBLEM=The downloaded file is not a complete event schedule."
"%FIND%" /b /l /c:"-- KelaPadUI event schedule" "%DOWNLOAD%" >nul || goto fail
"%FIND%" /b /l /c:"-- End of event schedule" "%DOWNLOAD%" >nul || goto fail

"%SystemRoot%\System32\fc.exe" /b "%DOWNLOAD%" "%TARGET%" >nul 2>&1
if not errorlevel 1 (
    del "%DOWNLOAD%"
    echo You already have the newest event dates.
    goto done
)

set "PROBLEM=The event dates file could not be replaced."
move /y "%DOWNLOAD%" "%TARGET%" >nul || goto fail
echo Done. If the game is running, type /reloadui in chat.

:done
pause
exit /b 0

:fail
if exist "%DOWNLOAD%" del "%DOWNLOAD%"
echo ERROR: %PROBLEM%
echo Your event dates were not changed.
pause
exit /b 1
