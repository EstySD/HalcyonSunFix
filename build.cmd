@echo off
cd /d "%~dp0"
setlocal
set "csc=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
set "opts=/nologo /codepage:65001 /target:winexe /optimize+ /r:System.IO.Compression.dll"
"%csc%" %opts% /out:HalcyonSunFix.exe Fix.cs || exit /b 1
if not exist dgVoodoo2_87_8.zip (
  echo Online build ready. Place dgVoodoo2_87_8.zip beside build.cmd for offline build.
  exit /b 0
)
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $hash=[Security.Cryptography.SHA256]::Create().ComputeHash([IO.File]::ReadAllBytes('dgVoodoo2_87_8.zip')); if ([BitConverter]::ToString($hash).Replace('-','') -ne '8F711A0CADD8D9B74A5092C2CC2805A07C5ACE9940D5ACD5E2EAF8007C979B9F') {throw 'Wrong dgVoodoo archive'}" || exit /b 1
"%csc%" %opts% /define:OFFLINE /resource:dgVoodoo2_87_8.zip,dgVoodoo.zip /out:HalcyonSunFix-Offline.exe Fix.cs
exit /b %errorlevel%
