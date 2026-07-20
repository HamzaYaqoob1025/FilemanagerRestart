@echo off
setlocal

:: -------------------------------------------------------
:: restart_explorer.bat
:: First run  -> registers itself in Task Scheduler
:: Every boot -> kills and restarts Windows File Explorer
:: -------------------------------------------------------

set "TASK_NAME=RestartExplorerOnLogin"
set "SCRIPT_PATH=%~f0"

:: ── Check if we are being called BY the scheduler ──────
:: The scheduler passes /run as an argument so we skip
:: the registration block and jump straight to the restart.
if /i "%~1"=="/run" goto :restart_explorer

:: ── First-run: register the task ───────────────────────
echo Checking Task Scheduler for existing task...
schtasks /query /tn "%TASK_NAME%" >nul 2>&1
if %errorlevel%==0 (
    echo Task already registered. Skipping registration.
    goto :restart_explorer
)

echo Registering task in Task Scheduler...
schtasks /create ^
    /tn "%TASK_NAME%" ^
    /tr "\"%SCRIPT_PATH%\" /run" ^
    /sc onlogon ^
    /rl highest ^
    /f >nul

if %errorlevel%==0 (
    echo.
    echo  SUCCESS: Task "%TASK_NAME%" registered.
    echo  Explorer will be restarted automatically on every login.
    echo.
) else (
    echo.
    echo  ERROR: Could not register the task.
    echo  Try running this script as Administrator.
    echo.
    pause
    exit /b 1
)

:: ── Restart Explorer now as well ───────────────────────
:restart_explorer
echo Restarting Windows Explorer...

:: Kill all Explorer instances
taskkill /f /im explorer.exe >nul 2>&1

:: Small pause so the process fully exits
timeout /t 2 /nobreak >nul

:: Start Explorer again (uses the system path so it always works)
start "" "%SystemRoot%\explorer.exe"

echo Explorer restarted successfully.

:: Only show the pause prompt on manual/first runs, not scheduler runs
if /i not "%~1"=="/run" (
    echo.
    pause
)

endlocal
exit /b 0