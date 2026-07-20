# restart\_explorer.bat

> **Windows Explorer Auto-Restart on Login via Task Scheduler**

![Platform](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-0078D4?style=flat-square&logo=windows)
![Shell](https://img.shields.io/badge/shell-Batch%20%28CMD%29-4D4D4D?style=flat-square)
![Privilege](https://img.shields.io/badge/privilege-Administrator%20Required-red?style=flat-square)
![Trigger](https://img.shields.io/badge/trigger-On%20Logon-green?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-blue?style=flat-square)

---

## Background

After a Windows update, the Start Menu search stopped responding correctly — a known symptom caused by `explorer.exe` not initializing cleanly during the login sequence. A full system restart fixed it temporarily, but the issue returned after every login.

The root cause identified: Windows Explorer needed to be killed and restarted once after login for the shell to enter a healthy state. This script automates that fix permanently by registering itself as a scheduled task that runs on every logon with elevated privileges.

---

## What This Script Does

| Mode | Trigger | Action |
|------|---------|--------|
| **Setup Mode** | Manually run as Administrator (first time only) | Registers the scheduled task, then performs an immediate Explorer restart |
| **Auto-Run Mode** | Called by Task Scheduler on every login with `/run` flag | Kills all `explorer.exe` processes, waits 2 seconds, restarts Explorer |

The script self-registers — no external tools, no Group Policy, no third-party software required.

---

## Visual Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        WINDOWS SYSTEM                           │
│                                                                 │
│   ┌─────────────────────┐         ┌─────────────────────────┐  │
│   │   Task Scheduler    │         │    Windows Explorer      │  │
│   │                     │         │    (explorer.exe)        │  │
│   │  Task:              │         │                          │  │
│   │  RestartExplorer    │────────►│  KILL → WAIT → RESTART   │  │
│   │  OnLogin            │         │                          │  │
│   │                     │         └─────────────────────────┘  │
│   │  Trigger: On Logon  │                                       │
│   │  Privilege: Highest │                                       │
│   │  Arg: /run          │                                       │
│   └──────────┬──────────┘                                       │
│              │                                                  │
│              │ Registered by                                    │
│              │                                                  │
│   ┌──────────▼──────────┐                                       │
│   │  restart_explorer   │                                       │
│   │       .bat          │◄──── Stored permanently on disk       │
│   │                     │      (e.g. C:\Scripts\)               │
│   └─────────────────────┘                                       │
└─────────────────────────────────────────────────────────────────┘
```

---

## Execution Flow

```
                    ┌─────────────────────────┐
                    │  Script is launched      │
                    └────────────┬────────────┘
                                 │
                    ┌────────────▼────────────┐
                    │  Argument check          │
                    │  Is "%~1" == "/run" ?    │
                    └──────┬──────────┬────────┘
                           │ YES      │ NO
                           │          │
              ┌────────────▼──┐   ┌───▼─────────────────────┐
              │  SCHEDULER    │   │  FIRST-RUN (Setup Mode)  │
              │  AUTO-RUN     │   │                          │
              │  MODE         │   │  Query Task Scheduler:   │
              │               │   │  Does task exist?        │
              └───────┬───────┘   └───────┬─────────┬────────┘
                      │                   │ YES      │ NO
                      │          ┌────────▼──┐  ┌───▼──────────────┐
                      │          │  Skip     │  │  Register task   │
                      │          │  (no dup) │  │  schtasks /create│
                      │          └────────┬──┘  │  /sc onlogon     │
                      │                   │     │  /rl highest     │
                      │                   │     └───────┬──────────┘
                      │                   │             │
                      │          ┌─────────▼─────────────▼──────────┐
                      │          │         goto :restart_explorer    │
                      │          └───────────────────────────────────┘
                      │                            │
                      └──────────┬─────────────────┘
                                 │
                    ┌────────────▼────────────────────┐
                    │       :restart_explorer          │
                    │                                  │
                    │  taskkill /f /im explorer.exe    │
                    │  timeout /t 2 /nobreak           │
                    │  start explorer.exe              │
                    └────────────┬─────────────────────┘
                                 │
                    ┌────────────▼────────────────────┐
                    │  Called with /run?               │
                    │  YES → exit silently             │
                    │  NO  → pause (show output)       │
                    └─────────────────────────────────┘
```

---

## Script Breakdown

### Header and Variable Initialization

```bat
@echo off
setlocal

set "TASK_NAME=RestartExplorerOnLogin"
set "SCRIPT_PATH=%~f0"
```

- `@echo off` — Suppresses command echo for clean output.
- `setlocal` — Scopes all variables to this script session.
- `%~f0` — Resolves the fully qualified path of the script itself at runtime, so the task is registered with the correct absolute path regardless of where the script is located when first run.

---

### Mode Switch: Setup vs. Auto-Run

```bat
if /i "%~1"=="/run" goto :restart_explorer
```

- The Task Scheduler calls the script with the `/run` argument.
- Manual execution has no arguments.
- This single check cleanly separates the two modes without any external flag files or registry keys.

---

### Duplicate Task Prevention

```bat
schtasks /query /tn "%TASK_NAME%" >nul 2>&1
if %errorlevel%==0 (
    echo Task already registered. Skipping registration.
    goto :restart_explorer
)
```

- Queries Task Scheduler before attempting to create anything.
- If the task already exists, registration is skipped entirely.
- Running the script again manually will not create duplicates.

---

### Task Registration

```bat
schtasks /create ^
    /tn "%TASK_NAME%" ^
    /tr "\"%SCRIPT_PATH%\" /run" ^
    /sc onlogon ^
    /rl highest ^
    /f >nul
```

| Flag | Value | Purpose |
|------|-------|---------|
| `/tn` | `RestartExplorerOnLogin` | Task name (used for query and delete) |
| `/tr` | `"<script path>" /run` | Command to run; `/run` flag activates auto-run mode |
| `/sc` | `onlogon` | Trigger: fires once per user login |
| `/rl` | `highest` | Runs with highest available privilege level |
| `/f` | *(none)* | Force-creates without prompting for confirmation |

---

### Explorer Restart Block

```bat
:restart_explorer
taskkill /f /im explorer.exe >nul 2>&1
timeout /t 2 /nobreak >nul
start "" "%SystemRoot%\explorer.exe"
```

- `taskkill /f /im explorer.exe` — Force-kills all running Explorer instances.  
- `timeout /t 2 /nobreak` — Waits 2 seconds to allow Explorer processes to fully terminate before restarting.  
- `start "" "%SystemRoot%\explorer.exe"` — Launches Explorer using the system root variable, ensuring the correct binary is used regardless of PATH configuration.
- All output is suppressed (`>nul 2>&1`) for silent background operation.

---

### Conditional Pause

```bat
if /i not "%~1"=="/run" (
    echo.
    pause
)
```

- When run manually (setup mode), a `pause` keeps the window open so the user can read the output.
- When triggered by Task Scheduler (`/run` flag), the window closes immediately without user interaction.

---

## Requirements

- Windows 10 or Windows 11
- Administrator privileges (first run only)
- No additional software or dependencies

---

## Setup Instructions

### Step 1 — Place the Script in a Permanent Location

Move the file to a location it will not be accidentally deleted or moved:

```
C:\Scripts\restart_explorer.bat
```

> **Important:** Do not move or rename the file after running Step 2. The Task Scheduler entry stores the absolute path captured at registration time. If the file is relocated, the task will fail silently on login.

---

### Step 2 — Run as Administrator (One Time Only)

1. Right-click `restart_explorer.bat`
2. Select **Run as administrator**
3. The script will:
   - Check if the task is already registered
   - Register `RestartExplorerOnLogin` in Task Scheduler
   - Immediately restart Explorer so the fix is applied without rebooting

Expected output:

```
Checking Task Scheduler for existing task...
Registering task in Task Scheduler...

 SUCCESS: Task "RestartExplorerOnLogin" registered.
 Explorer will be restarted automatically on every login.

Restarting Windows Explorer...
Explorer restarted successfully.

Press any key to continue . . .
```

---

### Step 3 — Verify the Task (Optional)

Open Task Scheduler (`taskschd.msc`) and confirm:

| Field | Value |
|-------|-------|
| Name | `RestartExplorerOnLogin` |
| Trigger | At log on |
| Action | Run `restart_explorer.bat /run` |
| Run As | Current user |
| Run with highest privileges | Yes |

Alternatively, verify via Command Prompt:

```cmd
schtasks /query /tn "RestartExplorerOnLogin" /fo LIST /v
```

---

## After First Run — Do I Need to Keep the File?

**Yes. The file must remain in place after registration.**

The Task Scheduler stores the absolute path to the `.bat` file at the time of registration. On every login, it calls that path directly.

| Action | Result |
|--------|--------|
| File stays in original location | Task runs correctly on every login |
| File is deleted | Task triggers but fails silently; Explorer is not restarted |
| File is moved without re-registering | Task triggers but fails silently |
| File is moved, then script re-run as Admin | Task is updated with the new path and works correctly |

**Recommended permanent location:** `C:\Scripts\restart_explorer.bat`

---

## Removing the Task

To unregister the scheduled task, run the following in an elevated Command Prompt:

```cmd
schtasks /delete /tn "RestartExplorerOnLogin" /f
```

After this, Explorer will no longer be restarted on login. The `.bat` file itself is not deleted and can be removed manually.

---

## File Structure

```
C:\Scripts\
└── restart_explorer.bat    ← The only file required
```

No configuration files, no logs, no registry modifications, no dependencies.

---

## Tags

`windows` `batch` `cmd` `task-scheduler` `explorer` `shell` `windows-explorer` `schtasks` `onlogon` `startup` `system-administration` `windows-fix` `start-menu` `it-support` `windows11` `windows10` `sysadmin` `no-dependencies` `self-registering`

---

## License

MIT License — free to use, modify, and distribute.
