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
    $cfg = Join-Path $work 'Configuration.cfg'
    if (Test-Path -LiteralPath (Join-Path $GameFolder 'Configuration.cfg')) {
        Copy-Item -LiteralPath (Join-Path $GameFolder 'Configuration.cfg') -Destination $cfg
    } else { [IO.File]::WriteAllText($cfg,'custom') }
    $episodePath = Join-Path $work 'epexe.dat'
    if (Test-Path -LiteralPath (Join-Path $GameFolder 'epexe.dat')) {
        Copy-Item -LiteralPath (Join-Path $GameFolder 'epexe.dat') -Destination $episodePath
        $epHash = Get-Digest $episodePath
    }
    $cfgHash = Get-Digest $cfg
    $factory = $cfgHash -in '07AF0A81E1F8353FCA8F21746C44CFB964BBA76D5B8FE8C34A128BE938999C04','1F79540D93AA72EC4259501DBEBD7CBEA4092430F9ACDA96A8D853C1E155D07E'
    [Fix]::Apply($work,$false)
    if ($factory -and ![IO.File]::ReadAllText($cfg).Contains('JR_CfgOptMouse ( 1 )')) { throw 'Mouse setting' }
    if (!$factory -and (Get-Digest $cfg) -ne $cfgHash) { throw 'Custom config changed' }
    'PASS input config'
    $flows = [IO.Directory]::CreateDirectory("$work\data\game")
    foreach ($n in 1..12) {
        $flow = 'ep{0:00}.flo' -f $n
        $file = Join-Path $flows.FullName $flow
        [IO.File]::WriteAllText($file,'test')
        $start = [Fix]::Episode($work,$n)
        if ($start.Arguments -ne "/flow:$flow /dev:hal" -or $start.WorkingDirectory -ne $work) { throw 'Wrong episode' }
        [IO.File]::Delete($file)
    }
    [IO.Directory]::Delete($flows.FullName)
    [IO.Directory]::Delete("$work\data")
    'PASS 12 episode arguments'
    if ((Get-Digest $launcher) -notin 'CC1321B097DD987245C646D6F5036A94AB3608497514955993DEB6DCA59653D9','B9B8F107E984F3E33101604A0EE31E3933065C43860C1611EA76E1117AF9FAE7') { throw 'Launcher mismatch' }
    if ($epHash -and (Get-Digest $episodePath) -ne '2A9E00CC30A516EB89A3D35BB0818A70CA2065A8D2DC320E5974D7A256B5C5AE') { throw 'Wrong episode executable' }
    'PASS install'
    $blocked = $false
    try { [Fix]::Apply($work,$false) } catch { $blocked = $true }
    if (!$blocked) { throw 'Duplicate install accepted' }
    'PASS duplicate prevented'
    [Fix]::Apply($work,$true)
    if ((Get-Digest $launcher) -ne $original -or (Test-Path -LiteralPath "$work\HS")) { throw 'Undo failed' }
    if ((Get-Digest $cfg) -ne $cfgHash) { throw 'Config not restored' }
    if ($epHash -and (Get-Digest $episodePath) -ne $epHash) { throw 'Episode override not restored' }
    'PASS rollback'
    if ([IO.File]::ReadAllText($save) -ne 'sentinel') { throw 'Save changed' }
    'PASS save preserved'
    [IO.File]::WriteAllText($launcher,'unsupported')
    $blocked = $false
    try { [Fix]::Apply($work,$false) } catch { $blocked = $true }
    if (!$blocked -or [IO.File]::ReadAllText($launcher) -ne 'unsupported') { throw 'Unexpected write' }
    'PASS unknown launcher rejected'
} finally {
    foreach ($name in 'HSLauncher.exe','Halcyon Sun.exe','save.txt','Configuration.cfg','epexe.dat') {
        [IO.File]::Delete((Join-Path $work $name))
    }
    if (![IO.Directory]::GetFileSystemEntries($work).Length) { [IO.Directory]::Delete($work) }
}
