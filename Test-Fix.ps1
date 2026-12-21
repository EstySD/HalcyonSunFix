# Run in a fresh Windows PowerShell process for each build.
param(
    [Parameter(Mandatory=$true)][string]$GameFolder,
    [string]$Installer = "$PSScriptRoot\HalcyonSunFix-Offline.exe"
)
$ErrorActionPreference = 'Stop'
function Get-Digest($File) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($File))).Replace('-','') }
    finally { $sha.Dispose() }
}
$work = Join-Path ([IO.Path]::GetTempPath()) ('HS-check-' + [guid]::NewGuid())
[void][IO.Directory]::CreateDirectory($work)
try {
    foreach ($name in 'HSLauncher.exe','Halcyon Sun.exe') {
        Copy-Item -LiteralPath (Join-Path $GameFolder $name) -Destination $work
    }
    [void][Reflection.Assembly]::LoadFrom((Resolve-Path -LiteralPath $Installer).Path)
    $launcher = Join-Path $work 'HSLauncher.exe'
    $original = Get-Digest $launcher
    $save = Join-Path $work 'save.txt'
    [IO.File]::WriteAllText($save,'sentinel')
    [Fix]::Apply($work,$false)
    if ((Get-Digest $launcher) -ne 'B9B8F107E984F3E33101604A0EE31E3933065C43860C1611EA76E1117AF9FAE7') { throw 'Launcher mismatch' }
    'PASS install'
    $blocked = $false
    try { [Fix]::Apply($work,$false) } catch { $blocked = $true }
    if (!$blocked) { throw 'Duplicate install accepted' }
    'PASS duplicate prevented'
    [Fix]::Apply($work,$true)
    if ((Get-Digest $launcher) -ne $original -or (Test-Path -LiteralPath "$work\HS")) { throw 'Undo failed' }
    'PASS rollback'
    if ([IO.File]::ReadAllText($save) -ne 'sentinel') { throw 'Save changed' }
    'PASS save preserved'
    [IO.File]::WriteAllText($launcher,'unsupported')
    $blocked = $false
    try { [Fix]::Apply($work,$false) } catch { $blocked = $true }
    if (!$blocked -or [IO.File]::ReadAllText($launcher) -ne 'unsupported') { throw 'Unexpected write' }
    'PASS unknown launcher rejected'
} finally {
    foreach ($name in 'HSLauncher.exe','Halcyon Sun.exe','save.txt') {
        [IO.File]::Delete((Join-Path $work $name))
    }
    if (![IO.Directory]::GetFileSystemEntries($work).Length) { [IO.Directory]::Delete($work) }
}
