# Halcyon Sun Fix

**Windows compatibility patch for Halcyon Sun · Raumschiff Halcyon Sun · Солнце Халкиона**

[![Download offline installer](https://img.shields.io/badge/Download-Windows_Offline-166534?style=for-the-badge&logo=github)](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix-Offline.exe)

[English](#english) · [Deutsch](#deutsch) · [Русский](#русский) · [Releases](https://github.com/EstySD/HalcyonSunFix/releases) · [Report a problem](https://github.com/EstySD/HalcyonSunFix/issues/new)

| Tested edition | Launcher | First mission |
| --- | --- | --- |
| 🇬🇧 Halcyon Sun · Brightstar Games (2002) | Original HSLauncher | Flight and cannon fire |
| 🇩🇪 Raumschiff Halcyon Sun · Singularity Software (2002) | Original HSLauncher + epexe.dat | Flight and cannon fire |
| 🇷🇺 Солнце Халкиона · Новый Диск (2004) | Original HSLauncher | Flight and cannon fire in 1.0 |

## English

Fixes startup issues including **DirectDraw crashes at 0x0043107B**, missing **default.flo** when starting without an episode, and **Unable to detect joystick** on stock EN/DE settings. The utility supports the three builds listed above. It checks executable hashes before patching.

1. Close the game and launcher. Download **[HalcyonSunFix-Offline.exe](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix-Offline.exe)** (9.1 MiB). No Python, command line or internet connection needed after download.
2. Run the utility. Click **Browse** and choose the installed **HSLauncher.exe**. Placing the utility beside it enables automatic detection.
3. Click **Install fix**, then **Open launcher**. Start the game from **HSLauncher.exe** in the future.

**Returning players:** Use the launcher to resume. If hardware detection hangs, close the launcher and use **Start episode** in the utility to start a selected episode from the beginning. This can replace the current checkpoint. Back up save.txt and game_state.dat first if needed.

**Updating from 1.0:** Keep the existing Russian installation. Use the new utility for language selection and episode launch. **Remove fix** restores the original launcher. Keep the HS folder until removal.

## Deutsch

Für die deutsche Ausgabe **Raumschiff Halcyon Sun** von Singularity Software. Die Oberfläche des Tools ist auf Englisch und Russisch verfügbar. Die Sprache des Spiels bleibt erhalten.

1. Spiel und Launcher schließen. [Offline-Version herunterladen](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix-Offline.exe).
2. Über **Browse** die Datei **HSLauncher.exe** im Spielordner auswählen und **Install fix** anklicken.
3. **Open launcher** → **Halcyon Sun spielen**. Das Tool korrigiert auch den Startpfad in der originalen epexe.dat.

**Start episode** startet die gewählte Episode von vorn und kann den letzten Speicherpunkt überschreiben. Zum Fortsetzen den Launcher verwenden. **Remove fix** stellt den ursprünglichen Launcher wieder her.

## Русский

Исправление запуска «Солнца Халкиона» для Windows. Интерфейс выбирается по языку Windows. Язык можно поменять в правом верхнем углу.

1. Закройте игру и лаунчер. Скачайте **[HalcyonSunFix-Offline.exe](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix-Offline.exe)**. После скачивания интернет не нужен.
2. Нажмите **Обзор** и выберите **HSLauncher.exe** в папке игры. Если утилита лежит рядом, она найдёт лаунчер сама.
3. Нажмите **Установить исправление** → **Запустить лаунчер**. В дальнейшем открывайте **HSLauncher.exe**.

Для продолжения игры используйте лаунчер. Если проверка оборудования зависла, закройте лаунчер и выберите **Начать эпизод** в утилите. Эпизод начнётся заново, игра может заменить точку продолжения. При необходимости сохраните копии save.txt и game_state.dat.

**Обновление с 1.0.** Русскую версию повторно патчить не нужно. Скачайте новую утилиту и выберите установленный лаунчер. Для отката нажмите **Удалить исправление**. До удаления храните папку HS вместе с игрой.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Cannot open default.flo | Use HSLauncher.exe or Start episode. Do not start the root Halcyon Sun.exe directly. |
| Unsupported launcher | Restore the original HSLauncher.exe for your edition. Third-party replacement launchers are not supported. |
| Graphics initialization failed | Try Primary Hardware Display Driver, 800×600, 16-bit. Move older wrapper DLLs out of the game root before installing. |
| Unable to detect joystick | The fix enables mouse input on known factory EN/DE configurations. For custom settings, back up Configuration.cfg and set JR_CfgOptMouse ( 1 ). |
| devio_init failed (setup.cpp line 100) | DirectInput failed in a restricted test folder. Retry from a normal writable game installation. The fix does not change Windows permissions. |
| Black screen after switching apps | Bring the game window back to the foreground. |

Requires a writable game folder, .NET Framework 4.5+ and a compatible graphics driver. The executables are unsigned. [SHA-256 checksums](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/SHA256SUMS.txt) are included with each release. The smaller [online installer](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix.exe) downloads dgVoodoo2 from its upstream release with a fallback to the pinned v1.0.0 mirror.

## How it works

The hardware profiler uses system DirectDraw. The game runs from HS\Game.exe with the local x86 DDraw.dll and D3DImm.dll from dgVoodoo2, keeping those libraries away from MProfile.exe. The installer stores the original launcher in HS\HSLauncher.original and changes three executable paths in HSLauncher.exe. The root game executable stays untouched.

On supported international editions, the installer also updates the stock epexe.dat override when present and enables mouse input for the exact factory configurations. Removal reverses these edits when the files still match. Custom settings are preserved. No game files are distributed.

## Build and verification

Run `build.cmd` on Windows with the .NET Framework 4.x compiler. For the offline build place the original [dgVoodoo2_87_8.zip](https://github.com/dege-diosg/dgVoodoo2/releases/download/v2.87.8/dgVoodoo2_87_8.zip) beside the script. The build verifies its SHA-256.

Run each test in a fresh Windows PowerShell process against an original game folder. The tests use temporary copies.

```powershell
powershell -NoProfile -File .\Test-Fix.ps1 -GameFolder "D:\Games\HalcyonSun"
powershell -NoProfile -File .\Test-Fix.ps1 -GameFolder "D:\Games\HalcyonSun" -Installer .\HalcyonSunFix.exe
```

All 12 episode arguments were tested with fixtures. Gameplay verification covers the first mission only. For support, include the edition, Windows version, GPU and exact error in [Issues](https://github.com/EstySD/HalcyonSunFix/issues). Please do not upload game files.

Unofficial community project. Thanks to Dege for [dgVoodoo2](https://github.com/dege-diosg/dgVoodoo2). The unmodified archive is provided under the author's [redistribution terms](https://dgvoodoo2.dege.freeweb.hu/dgVoodoo2/ReadmeGeneral_page/). Game rights remain with their respective owners.
