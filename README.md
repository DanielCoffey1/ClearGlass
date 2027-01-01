# Clear Glass

[![Latest release](https://img.shields.io/github/v/release/DanielCoffey1/ClearGlass?color=126dcc)](https://github.com/DanielCoffey1/ClearGlass/releases/latest)
[![Total release asset downloads](https://img.shields.io/github/downloads/DanielCoffey1/ClearGlass/total?label=asset%20downloads&color=34536f)](https://github.com/DanielCoffey1/ClearGlass/releases)

Customize the Windows desktop, choose which apps to keep, and run cleanup tools from one window. For the dark desktop and transparent taskbar alone, choose **Clear Glass Theme**. It skips system optimization and app removal.

**[Download ClearGlass for Windows x64](https://github.com/DanielCoffey1/ClearGlass/releases/latest/download/ClearGlassSetup.exe)** · [SHA-256 checksum](https://github.com/DanielCoffey1/ClearGlass/releases/latest/download/ClearGlassSetup.exe.sha256) · [v2.1.6 release notes](https://github.com/DanielCoffey1/ClearGlass/releases/tag/v2.1.6)

<p align="center">
  <a href="Images/screenshots/home.png"><img src="Images/screenshots/home.png" width="380" alt="Clear Glass home with five desktop switches, the theme and optimization buttons, and full-run options"></a>
  <a href="Images/screenshots/keep-apps.png"><img src="Images/screenshots/keep-apps.png" width="380" alt="Keep Apps filtered by Windows, with Calculator, Notepad, Photos and Terminal selected"></a>
</p>

*Home and Keep Apps in v2.1.6. The app lists use sample entries. Select a screenshot to enlarge it.*

## What’s new in 2.1.6

- **A refreshed interface.** The dark glass panels, switches, buttons and dialogs share the same spacing and blue accents. Keep Apps and Uninstaller preserve selections as you search.
- **Automatic accent color and a smaller Start menu.** Both **Clear Glass Theme** and **Run Clear Glass** set the accent color to **Automatic**. They also select **Small** on Windows 11 builds that support Start menu sizing. Both changes apply even if dark mode is already on.
- **More reliable TranslucentTB setup.** A slow Windows theme notification could freeze ClearGlass after the wallpaper changed. ClearGlass now waits up to three seconds per notification, logs a warning and continues.

## Getting started

Run `ClearGlassSetup.exe` on 64-bit Windows 10 or 11, then open **Clear Glass** from the Start menu and approve the administrator prompt. The installer includes the .NET runtime. Downloads and update checks need internet access. Keep WinGet available for installing apps from the Microsoft Store.

| What you want to do | Choose on Home |
| --- | --- |
| Change taskbar alignment, Task View, Search, desktop icons or light/dark mode | Use the five switches at the top. Each change takes effect independently. |
| Apply the wallpaper, dark theme and transparent taskbar | **Clear Glass Theme** |
| Pick individual cleanup tasks or combine them | **Windows Optimization** |
| Protect Store apps during cleanup | **Keep Apps** → select apps → **Apply Changes** |
| Remove specific installed programs | **Uninstaller** → select apps → **Uninstall Selected** |
| Apply Windows settings, remove apps, clear Start pins and apply the theme | **Run Clear Glass** starts a [10-second countdown](Images/screenshots/countdown.png). |

> [!WARNING]
> **Before using Run Clear Glass**, review **Set UAC to Never notify**. It is checked by default. This reduces security by suppressing approval prompts for administrators across the PC. Uncheck it to keep your current [User Account Control settings](https://support.microsoft.com/en-us/windows/security/user-account-control-settings).
>
> The full run also attempts to remove OneDrive, Edge, Office, McAfee, Norton, Windows AI components and unprotected Store apps. It clears Start pins for **all users**. Back up important files and review the scope below before starting.

## Clear Glass Theme

The preset turns on dark mode, applies the bundled wallpaper, aligns the taskbar to the left, and hides Task View, Search and desktop icons. It applies the accent color and Start menu size to the current user. The **Theme** switch alone leaves those two preferences unchanged.

After Explorer settles, ClearGlass installs [TranslucentTB](https://apps.microsoft.com/detail/9PF4KZ2VN4W9) through WinGet if needed, sets the taskbar appearance to **Clear** and starts the app. It disables appearance overrides and saves the first existing configuration as `settings.json.before-clearglass.bak` beside [settings.json](https://translucenttb.github.io/config).

## Windows Optimization and the full run

**Optimize Settings**, **Run Optimization** and **Run Clear Glass** all uninstall OneDrive and disable sync. Finish syncing and [download any online-only files you need](https://support.microsoft.com/en-us/onedrive/save-disk-space-with-onedrive-files-on-demand-for-windows) first.

### Windows Optimization

Opening the panel lets you choose an action. Each action has its own confirmation.

| Button | What it does |
| --- | --- |
| **Optimize Settings** | Removes OneDrive, limits telemetry and app permissions, and changes Explorer, mouse, accessibility, power and Windows Update settings. |
| **Remove Bloatware** | Runs app cleanup, including the separate Office, McAfee and Norton removal routines. Prompts for Edge removal and clearing Start pins. |
| **Remove AI Components** | Targets Copilot, Recall and related Windows AI components. |
| **Run Optimization** | Combines settings optimization, AI removal and app cleanup. Keeps the prompts for Edge and Start. |

### Run Clear Glass

After the countdown, the full run proceeds without separate ClearGlass confirmations for Edge removal or Start cleanup. Choose **Cancel** or press **Esc** during the countdown to stop before changes begin.

1. ClearGlass attempts a restore point if selected, then applies Windows settings and removes OneDrive.
2. It runs AI and app cleanup, attempts Edge removal, and clears Start pins for all users.
3. It checks Xbox Game Bar and tries to install it if missing.
4. It applies the Clear Glass theme and finishes with TranslucentTB.

<p align="center">
  <a href="Images/screenshots/optimization.png"><img src="Images/screenshots/optimization.png" width="380" alt="Windows Optimization with the UAC notice, Optimize Settings and Remove Bloatware actions"></a>
  <a href="Images/screenshots/countdown.png"><img src="Images/screenshots/countdown.png" width="380" alt="Run Clear Glass countdown showing the removal notice and Cancel button"></a>
</p>

**Create a restore point** and **Run Disk Cleanup** start checked each time ClearGlass opens. The UAC checkbox on Home, Windows Optimization and Tweaks controls the same full-run setting.

**Uninstall ClearGlass when finished** starts unchecked and requires a copy installed through ClearGlass Setup. Minor warnings can still allow uninstallation. ClearGlass stays installed if you cancel, a step fails or a timeout stops the run. Removing ClearGlass leaves your Windows changes, restore points, wallpaper and TranslucentTB in place.

## App management and other tools

- **Keep Apps** protects the selected packages during general Store app cleanup for the current session. Restarting ClearGlass restores the default list. Separate removal steps, including OneDrive, Office and Edge, still run when selected or included in a full run.
- **Uninstaller** lists programs with their package IDs and versions. Clear the search box to review all selections before confirming. Steam games use the Steam client.
- **Recommended Addons** installs or updates LibreWolf, Brave and Revo Uninstaller Pro. **Download Bundle** lets you choose one or both browsers alongside Revo.
- **Tweaks** includes individual actions for privacy, search suggestions, File Explorer, the classic context menu, taskbar **End Task**, Xbox Game Bar and Windows tools.
- **Auto Login** opens Microsoft’s Autologon tool after confirmation.

<details>
<summary>See Uninstaller, Recommended Addons and Tweaks</summary>

<p align="center">
  <a href="Images/screenshots/uninstaller.png"><img src="Images/screenshots/uninstaller.png" width="260" alt="Uninstaller showing sample package IDs, versions and selected apps"></a>
  <a href="Images/screenshots/addons.png"><img src="Images/screenshots/addons.png" width="260" alt="Recommended Addons with browser downloads and the Download Bundle button"></a>
  <a href="Images/screenshots/tweaks.png"><img src="Images/screenshots/tweaks.png" width="260" alt="Windows Tweaks with individual OneDrive and User Accounts actions"></a>
</p>

</details>

## Updates and troubleshooting

- **Updates** — ClearGlass checks GitHub Releases at startup and asks before installing an update.
- **Run warnings** — Hover over the status on Home for details. Check `%LOCALAPPDATA%\ClearGlass\Logs` and `Optimization.log` in that folder. If a script times out, later steps stop while a system operation may still be running.
- **Taskbar transparency after sign-in** — Check that TranslucentTB is enabled in **Settings → Apps → Startup**.
- **Changes still pending** — Restart Windows after optimization to finish applying desktop changes.

## Build from source

ClearGlass uses C#, WPF and PowerShell. On Windows, install the .NET 6 SDK. The [release workflow](.github/workflows/publish-216.yml) uses SDK 6.0.428 and Inno Setup 6.

```powershell
git clone https://github.com/DanielCoffey1/ClearGlass.git
Set-Location ClearGlass
dotnet publish ClearGlass.csproj -c Release -r win-x64 --self-contained true
```

Find the app in `bin\Release\net6.0-windows\win-x64\publish`. To build the installer, compile [ClearGlassInstaller.iss](ClearGlassInstaller.iss) with Inno Setup after publishing.

To preview the Windows settings script from the repository without applying changes, run the following command. Add `-SkipDiskCleanup` to omit temporary file removal and Disk Cleanup from the preview.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Scripts\OptimizeWindows.ps1 -Preview
```

## Support and license

[Report an issue](https://github.com/DanielCoffey1/ClearGlass/issues) · [Contribute](CONTRIBUTING.md) · [Support development on Ko-fi](https://ko-fi.com/daniel1017)

ClearGlass is distributed under the [Custom Non-Commercial License](LICENSE).

[![License](https://img.shields.io/badge/license-non--commercial-34536f)](LICENSE)
