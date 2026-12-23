#requires -Version 5.1
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'Test-DisplayTrial.ps1')

$script:checks = 0
function Assert-TrialCheck([bool]$Condition, [string]$Label) {
    if (-not $Condition) { throw "FAIL $Label" }
    $script:checks++
    Write-Host "PASS $Label"
}
function Assert-Refused([scriptblock]$Action, [string]$Pattern, [string]$Label) {
    $reason = ''
    try { $null = & $Action } catch { $reason = $_.Exception.Message }
    Assert-TrialCheck ($reason -like $Pattern) $Label
}

$latin = [Text.Encoding]::GetEncoding(28591)
# Mixed line endings, a high byte, trailing spaces and a commented decoy.
$text = "; fixture $([char]233)`r`n[General]`nFullScreenMode = false`r`n[GeneralExt]`nWindowedAttributes =   `r`n[DirectX]`n; AppControlledScreenMode = true`r`nAppControlledScreenMode = true  `n[DirectXExt]`r`nOther = true"
$bytes = $latin.GetBytes($text)
foreach ($variant in 'Baseline', 'Windowed', 'Borderless') {
    $expected = $text
    if ($variant -ne 'Baseline') { $expected = $expected.Replace("`nAppControlledScreenMode = true", "`nAppControlledScreenMode = false") }
    if ($variant -eq 'Borderless') { $expected = $expected.Replace('WindowedAttributes =   ', 'WindowedAttributes = borderless,fullscreensize  ') }
    $actual = ConvertTo-DisplayTrialConfig -Bytes $bytes -Variant $variant
    Assert-TrialCheck ($actual -is [byte[]] -and [Convert]::ToBase64String($actual) -ceq [Convert]::ToBase64String($latin.GetBytes($expected))) "$variant/config exact bytes"
}
Assert-Refused { ConvertTo-DisplayTrialConfig $bytes 'Anything' } '*Variant*' 'Invalid variant/config refused'
foreach ($bad in @(
    $text.Replace('[DirectX]', '[Other]'),
    $text.Replace('FullScreenMode = false', 'FullScreenMode = true'),
    $text.Replace('WindowedAttributes =   ', 'WindowedAttributes = fullscreen'),
    $text.Replace('AppControlledScreenMode = true  ', "AppControlledScreenMode = true`nAppControlledScreenMode=false"),
    $text.Replace('WindowedAttributes =   ', '; missing'),
    $text.Replace('[GeneralExt]', "[General]`r`n[GeneralExt]"),
    $text.Replace('Other = true', 'AppControlledScreenMode = true')
)) {
    Assert-Refused { ConvertTo-DisplayTrialConfig ($latin.GetBytes($bad)) Windowed } 'Windowed/config:*' 'Windowed/config malformed baseline refused'
}
# Real file I/O in a generated workspace; no real install or wrapper archive is needed.
$workspace = Join-Path $PSScriptRoot ('.trial-check-' + [guid]::NewGuid().ToString('N'))
try {
    $source = Join-Path $workspace 'source'
    $null = [IO.Directory]::CreateDirectory((Join-Path $source 'data\game'))
    foreach ($leaf in 'HSLauncher.exe', 'Halcyon Sun.exe', 'data\game\ep01.flo') {
        [IO.File]::WriteAllText((Join-Path $source $leaf), 'fixture')
    }
    $trial = New-DisplayTrialCopy -Source $source -Workspace $workspace
    $hs = Join-Path $trial.GameRoot 'HS'
    $null = [IO.Directory]::CreateDirectory($hs)
    [IO.File]::WriteAllText((Join-Path $hs 'Game.exe'), 'fixture')
    $config = Join-Path $hs 'dgVoodoo.conf'
    [IO.File]::WriteAllBytes($config, $bytes)
    Assert-Refused { Invoke-DisplayTrial $trial.TrialRoot Borderless { throw 'must not run' } } 'Borderless/prepare:*baseline*' 'Borderless/prepare refuses non-pinned installed bytes'
    Assert-Refused { Invoke-DisplayTrial $source Baseline { throw 'must not run' } } 'Baseline/prepare:*dedicated*' 'Baseline/prepare refuses source root'
    # Exercise the same transaction with a generated baseline fingerprint.
    $fixtureHash = Get-DisplayTrialHash $bytes
    Assert-Refused {
        Invoke-DisplayTrialTransaction $trial.TrialRoot Borderless {
            param($gameRoot)
            $during = [IO.File]::ReadAllBytes((Join-Path $gameRoot 'HS\dgVoodoo.conf'))
            Assert-TrialCheck ($latin.GetString($during).Contains('borderless,fullscreensize')) 'Borderless/active uses variant bytes'
            throw 'fixture callback failed'
        } $fixtureHash
    } '*fixture callback failed*' 'Borderless/active relays callback failure after finally'
    $backup = Join-Path $trial.TrialRoot 'baseline.conf'
    Assert-TrialCheck ((Get-DisplayTrialHash ([IO.File]::ReadAllBytes($config))) -ceq $fixtureHash) 'Borderless/restore exact after callback failure'
    Assert-TrialCheck ((Get-DisplayTrialHash ([IO.File]::ReadAllBytes($backup))) -ceq $fixtureHash) 'Borderless/backup exact outside game tree'
    Assert-Refused { Invoke-DisplayTrialTransaction $trial.TrialRoot Baseline {} $fixtureHash } 'Baseline/prepare:*already used*' 'Baseline/prepare refuses reused copy'
    [IO.File]::WriteAllBytes($config, (ConvertTo-DisplayTrialConfig $bytes Windowed))
    [IO.File]::WriteAllText($backup, 'bad backup')
    Assert-Refused { Restore-DisplayTrialBytes $trial.TrialRoot Windowed $fixtureHash } 'Windowed/restore:*backup*' 'Windowed/restore refuses corrupted backup'
    Assert-TrialCheck ((Get-DisplayTrialHash ([IO.File]::ReadAllBytes($config))) -cne $fixtureHash) 'Windowed/restore leaves variant unchanged on refusal'
    [IO.File]::WriteAllBytes($backup, $bytes)
    Restore-DisplayTrialBytes $trial.TrialRoot Windowed $fixtureHash
    Assert-TrialCheck ((Get-DisplayTrialHash ([IO.File]::ReadAllBytes($config))) -ceq $fixtureHash) 'Windowed/restore explicit recovery restores exact bytes'
    Assert-TrialCheck (-not (Test-Path -LiteralPath (Join-Path $source 'HS'))) 'Borderless/restore source remains untouched'
} finally {
    if (Test-Path -LiteralPath $workspace) { Remove-Item -LiteralPath $workspace -Recurse -Force }
}
function New-FixtureSnapshot($phase, $width = 1920, $hzN = 60000, $hzD = 1001, $left = 10, $show = 1) {
    [pscustomobject]@{
        Variant = 'Windowed'; Phase = $phase; Issues = @()
        Outputs = [ordered]@{ 'Output-1' = [pscustomobject]@{ Width = $width; Height = 1080; RefreshNumerator = $hzN; RefreshDenominator = $hzD } }
        Windows = [ordered]@{ 'Sentinel-A' = [pscustomobject]@{ Normal = @($left,20,330,240); Bounds = @($left,20,330,240); Show = $show; Visible = $true } }
    }
}
$before = New-FixtureSnapshot BeforeLaunch
$identical = Compare-DisplayTrialSnapshot $before (New-FixtureSnapshot FirstMission 1920 120000 2002)
Assert-TrialCheck ($identical.Unchanged -and $identical.Findings.Count -eq 0) 'Windowed/FirstMission identical placement and equivalent rational refresh'
$changed = Compare-DisplayTrialSnapshot $before (New-FixtureSnapshot AltTabOut 800 60 1 11 3)
Assert-TrialCheck (-not $changed.Unchanged) 'Windowed/AltTabOut changed snapshot fails comparison'
foreach ($part in 'Output-1*Width', 'Output-1*Refresh', 'Sentinel-A*Normal', 'Sentinel-A*Bounds', 'Sentinel-A*Show') {
    Assert-TrialCheck ([bool]($changed.Findings -like "Windowed/AltTabOut*$part*")) "Windowed/AltTabOut detects $part"
}
$missing = New-FixtureSnapshot AfterExit
$missing.Outputs.Clear()
$missing.Windows.Clear()
$missing.Issues = @('Display: acquisition failed (fixture).')
$comparison = Compare-DisplayTrialSnapshot $before $missing
Assert-TrialCheck (-not $comparison.Unchanged -and [bool]($comparison.Findings -like '*Output-1*missing*')) 'Windowed/AfterExit missing output fails'
Assert-TrialCheck ([bool]($comparison.Findings -like '*Sentinel-A*missing*')) 'Windowed/AfterExit missing window fails'
Assert-TrialCheck ([bool]($comparison.Findings -like '*acquisition failed*')) 'Windowed/AfterExit acquisition failure is explicit'
Assert-TrialCheck (-not (Compare-DisplayTrialSnapshot $before $null).Unchanged) 'Windowed/no-sample missing snapshot fails'
$badSample = New-FixtureSnapshot FirstMission 1920 60 0
Assert-TrialCheck (-not (Compare-DisplayTrialSnapshot $before $badSample).Unchanged) 'Windowed/FirstMission invalid refresh fails'
Write-Host "$script:checks display-trial assertions passed."
