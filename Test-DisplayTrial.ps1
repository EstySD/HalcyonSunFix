#requires -Version 5.1
# Dot-source this file. No files or display settings are changed on import.

function ConvertTo-DisplayTrialConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][byte[]]$Bytes,
        [Parameter(Mandatory)][ValidateSet('Baseline','Windowed','Borderless')][string]$Variant
    )
    $latin = [Text.Encoding]::GetEncoding(28591)
    $lines = [regex]::Split($latin.GetString($Bytes), '(\r\n|\n|\r)')
    # dgVoodoo 2.87.8 defines this key in DirectX, not DirectXExt.
    $sections = @{ FullScreenMode = 'General'; WindowedAttributes = 'GeneralExt'; AppControlledScreenMode = 'DirectX' }
    $defaults = @{ FullScreenMode = 'false'; WindowedAttributes = ''; AppControlledScreenMode = 'true' }
    $seen = @{}
    $seenSections = @{}
    $section = ''
    for ($i = 0; $i -lt $lines.Length; $i += 2) {
        $line = $lines[$i]
        if ($line -match '^[ \t]*(?:;|#|$)') { continue }
        if ($line -match '^[ \t]*\[([^\[\]]+)\][ \t]*$') {
            $section = $Matches[1]
            if ($seenSections.ContainsKey($section)) { throw "$Variant/config: duplicate section." }
            $seenSections[$section] = $true
            continue
        }
        if ($line -notmatch '^([ \t]*([a-zA-Z0-9_]+)[ \t]*=)(.*)$') { throw "$Variant/config: malformed config line." }
        $prefix, $key, $field = $Matches[1], $Matches[2], $Matches[3]
        if (-not $sections.ContainsKey($key)) { continue }
        if ($section -ne $sections[$key] -or $seen.ContainsKey($key) -or $field.Trim(' ', "`t") -cne $defaults[$key]) {
            throw "$Variant/config: unexpected baseline for [$($sections[$key])] $key."
        }
        $seen[$key] = $true
        if ($Variant -ne 'Baseline' -and $key -eq 'AppControlledScreenMode') {
            $lines[$i] = $prefix + $field.Replace('true', 'false')
        }
        if ($Variant -eq 'Borderless' -and $key -eq 'WindowedAttributes') {
            # Keep all blank-value whitespace; insert after the first separator space, if any.
            $offset = [Math]::Min(1, $field.Length)
            $lines[$i] = $prefix + $field.Insert($offset, 'borderless,fullscreensize')
        }
    }
    foreach ($key in $sections.Keys) {
        if (-not $seen.ContainsKey($key)) { throw "$Variant/config: missing [$($sections[$key])] $key." }
    }
    return ,($latin.GetBytes(($lines -join '')))
}

function Get-DisplayTrialHash([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash($Bytes)).Replace('-', '') } finally { $sha.Dispose() }
}

function Get-DisplayTrialPinnedHash {
    # Fix.Config's Latin-1 copy of the pinned zip entry with stock fixes and final CRLF.
    '01420E3E783893970A8F9E1C4833D58AC52FD53ABEAFB3B26028AC8A57FB76F8'
}

function Assert-DisplayTrialPath([string]$Path, [bool]$Directory, [string]$Context) {
    # Only ordinary absolute drive paths, no alternate streams, UNC, aliases or relative segments.
    if ($Path -notmatch '^[A-Za-z]:\\' -or $Path.Substring(2) -match '[:*?"<>|/]|[. ](?:\\|$)' -or
        [IO.Path]::GetFullPath($Path) -ne $Path) { throw "${Context}: noncanonical local path." }
    $cursor = $Path
    $wantDirectory = $Directory
    while ($cursor) {
        try { $item = Get-Item -LiteralPath $cursor -Force -ErrorAction Stop }
        catch { throw "${Context}: required path is unavailable." }
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint -or $item.PSIsContainer -ne $wantDirectory) {
            throw "${Context}: wrong path type or reparse point."
        }
        $cursor = [IO.Path]::GetDirectoryName($cursor)
        $wantDirectory = $true
    }
}

function Assert-DisplayTrialIdle([string]$Context, [string]$GameRoot) {
    $prefix = $GameRoot.TrimEnd('\') + '\'
    foreach ($name in 'Game','HSLauncher','Halcyon Sun') {
        foreach ($process in [Diagnostics.Process]::GetProcessesByName($name)) {
            try {
                try { $image = $process.MainModule.FileName }
                catch {
                    if ($process.HasExited) { continue }
                    throw "${Context}: cannot verify a candidate process is outside this copy."
                }
                if (!$image -or $image.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
                    throw "${Context}: close the game and launcher in this copy before retrying."
                }
            } finally { $process.Dispose() }
        }
    }
}

function New-DisplayTrialCopy {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)][string]$Workspace)
    $context = 'Copy/prepare'
    Assert-DisplayTrialPath $Source $true $context
    Assert-DisplayTrialPath $Workspace $true $context
    if (($Workspace.TrimEnd('\') + '\').StartsWith(($Source.TrimEnd('\') + '\'), [StringComparison]::OrdinalIgnoreCase)) {
        throw "${context}: workspace must be outside the source."
    }
    Assert-DisplayTrialIdle $context $Source
    foreach ($leaf in 'HSLauncher.exe','Halcyon Sun.exe','data\game\ep01.flo') {
        Assert-DisplayTrialPath (Join-Path $Source $leaf) $false $context
    }
    if (Get-Item -LiteralPath (Join-Path $Source 'HS') -Force -ErrorAction SilentlyContinue) {
        throw "${context}: copy a clean source with no HS entry."
    }
    $id = [guid]::NewGuid().ToString('N')
    $root = Join-Path $Workspace "HalcyonDisplayTrial-$id"
    $game = Join-Path $root 'game'
    if (Test-Path -LiteralPath $root) { throw "${context}: dedicated copy already exists." }
    try {
        $null = [IO.Directory]::CreateDirectory($game)
        $pending = New-Object 'System.Collections.Generic.Queue[object]'
        $pending.Enqueue(@($Source, $game))
        while ($pending.Count) {
            $from, $to = $pending.Dequeue()
            foreach ($item in Get-ChildItem -LiteralPath $from -Force -ErrorAction Stop) {
                Assert-DisplayTrialPath $item.FullName $item.PSIsContainer $context
                $dest = Join-Path $to $item.Name
                if ($item.PSIsContainer) {
                    $null = [IO.Directory]::CreateDirectory($dest)
                    $pending.Enqueue(@($item.FullName, $dest))
                } else { [IO.File]::Copy($item.FullName, $dest, $false) }
            }
        }
        [IO.File]::WriteAllText((Join-Path $root 'trial.id'), $id)
    } catch {
        if ($_.Exception.Message.StartsWith("${context}:")) { throw }
        throw "${context}: copy failed; discard the incomplete trial directory."
    }
    [pscustomobject]@{ TrialRoot = $root; GameRoot = $game }
}

function Get-DisplayTrialPaths([string]$TrialRoot, [string]$Context) {
    Assert-DisplayTrialPath $TrialRoot $true $Context
    if ([IO.Path]::GetFileName($TrialRoot) -cnotmatch '^HalcyonDisplayTrial-([0-9a-f]{32})$') {
        throw "${Context}: use a dedicated trial root from New-DisplayTrialCopy."
    }
    $id = $Matches[1]
    $marker = Join-Path $TrialRoot 'trial.id'
    Assert-DisplayTrialPath $marker $false $Context
    if ([IO.File]::ReadAllText($marker) -cne $id) { throw "${Context}: invalid dedicated trial marker." }
    $game = Join-Path $TrialRoot 'game'
    $config = Join-Path $game 'HS\dgVoodoo.conf'
    foreach ($file in $config, (Join-Path $game 'HS\Game.exe'), (Join-Path $game 'HSLauncher.exe')) {
        Assert-DisplayTrialPath $file $false $Context
    }
    [pscustomobject]@{ Game = $game; Config = $config; Backup = (Join-Path $TrialRoot 'baseline.conf') }
}

function Write-DisplayTrialBytes([string]$Path, [byte[]]$Bytes, [bool]$Replace, [string]$Context) {
    $parent = [IO.Path]::GetDirectoryName($Path)
    Assert-DisplayTrialPath $parent $true $Context
    $temp = Join-Path $parent ('.stage-' + [guid]::NewGuid().ToString('N'))
    try {
        $file = [IO.File]::Open($temp, 'CreateNew', 'Write', 'None')
        try { $file.Write($Bytes, 0, $Bytes.Length); $file.Flush($true) } finally { $file.Dispose() }
        if ($Replace) {
            Assert-DisplayTrialPath $Path $false $Context
            # Replace the directory entry; never overwrite bytes through a hard link.
            [IO.File]::Replace($temp, $Path, [NullString]::Value)
        } else { [IO.File]::Move($temp, $Path) }
    } catch { throw "${Context}: could not publish config bytes." }
    finally { [IO.File]::Delete($temp) }
}

function Use-DisplayTrialLock([string]$Context, [scriptblock]$Action) {
    $mutex = New-Object Threading.Mutex($false, 'Local\HalcyonSunDisplayTrial')
    $held = $false
    try {
        try { $held = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $held = $true }
        if (-not $held) { throw "${Context}: another display trial or recovery is active." }
        & $Action
    } finally {
        if ($held) { $mutex.ReleaseMutex() }
        $mutex.Dispose()
    }
}

function Restore-DisplayTrialBytes([string]$TrialRoot, [string]$Variant, [string]$BaselineHash) {
    $context = "$Variant/restore"
    $paths = Get-DisplayTrialPaths $TrialRoot $context
    Assert-DisplayTrialIdle $context $paths.Game
    Assert-DisplayTrialPath $paths.Backup $false $context
    $backup = [IO.File]::ReadAllBytes($paths.Backup)
    if ((Get-DisplayTrialHash $backup) -cne $BaselineHash) { throw "${context}: backup does not match the baseline." }
    Assert-DisplayTrialPath $paths.Config $false $context
    if ((Get-DisplayTrialHash ([IO.File]::ReadAllBytes($paths.Config))) -cne $BaselineHash) {
        Assert-DisplayTrialIdle $context $paths.Game
        Write-DisplayTrialBytes $paths.Config $backup $true $context
    }
    if ((Get-DisplayTrialHash ([IO.File]::ReadAllBytes($paths.Config))) -cne $BaselineHash) { throw "${context}: config did not restore exactly." }
}

function Restore-DisplayTrial {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$TrialRoot,
          [Parameter(Mandatory)][ValidateSet('Baseline','Windowed','Borderless')][string]$Variant)
    Use-DisplayTrialLock "$Variant/restore" { Restore-DisplayTrialBytes $TrialRoot $Variant (Get-DisplayTrialPinnedHash) }
    Write-Information "$Variant/restore: exact baseline verified." -InformationAction Continue
}

function Invoke-DisplayTrialTransaction([string]$TrialRoot, [string]$Variant, [scriptblock]$Trial, [string]$BaselineHash) {
    $context = "$Variant/prepare"
    Use-DisplayTrialLock $context {
        $paths = Get-DisplayTrialPaths $TrialRoot $context
        Assert-DisplayTrialIdle $context $paths.Game
        if (Get-Item -LiteralPath $paths.Backup -Force -ErrorAction SilentlyContinue) { throw "${context}: trial copy already used; recover or prepare a fresh copy." }
        $bytes = [IO.File]::ReadAllBytes($paths.Config)
        if ((Get-DisplayTrialHash $bytes) -cne $BaselineHash) { throw "${context}: installed bytes do not match the pinned baseline." }
        $changed = ConvertTo-DisplayTrialConfig $bytes $Variant
        Write-DisplayTrialBytes $paths.Backup $bytes $false $context
        try {
            if ($Variant -ne 'Baseline') {
                Assert-DisplayTrialIdle $context $paths.Game
                Write-DisplayTrialBytes $paths.Config $changed $true $context
                if ((Get-DisplayTrialHash ([IO.File]::ReadAllBytes($paths.Config))) -cne (Get-DisplayTrialHash $changed)) {
                    throw "${context}: variant read-back did not match."
                }
            }
            & $Trial $paths.Game $Variant
        } finally {
            try {
                Restore-DisplayTrialBytes $TrialRoot $Variant $BaselineHash
                Write-Information "$Variant/restore: exact baseline verified." -InformationAction Continue
            } catch {
                Write-Warning "$Variant/restore: recovery required. Close game and launcher, then use Restore-DisplayTrial before normal removal."
                throw
            }
        }
    }
}

function Invoke-DisplayTrial {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$TrialRoot,
          [Parameter(Mandatory)][ValidateSet('Baseline','Windowed','Borderless')][string]$Variant,
          [Parameter(Mandatory)][scriptblock]$Trial)
    # Callback may launch the game, but must wait for game and launcher to exit before returning.
    Invoke-DisplayTrialTransaction $TrialRoot $Variant $Trial (Get-DisplayTrialPinnedHash)
}

function Compare-DisplayTrialSnapshot {
    [CmdletBinding()]
    param([Parameter(Position=0)][AllowNull()][object]$Before,
          [Parameter(Position=1)][AllowNull()][object]$After)
    $findings = New-Object 'System.Collections.Generic.List[string]'
    foreach ($sample in @($Before, $After)) {
        if ($null -eq $sample) { continue }
        foreach ($issue in $sample.Issues) { $findings.Add("$($sample.Variant)/$($sample.Phase): $issue") }
        if (-not $sample.Outputs.Count) { $findings.Add("$($sample.Variant)/$($sample.Phase): no active output measurements.") }
        if (-not $sample.Windows.Count) { $findings.Add("$($sample.Variant)/$($sample.Phase): no selected window measurements.") }
    }
    if ($null -eq $Before -or $null -eq $After) {
        $variant = if ($null -ne $Before) { $Before.Variant } elseif ($null -ne $After) { $After.Variant } else { 'UnknownVariant' }
        $findings.Add("$variant/no-sample: missing reference or comparison snapshot.")
    } else {
        $context = "$($After.Variant)/$($After.Phase) vs $($Before.Phase)"
        if ($Before.Variant -ne $After.Variant) { $findings.Add("${context}: variants differ.") }
        foreach ($group in 'Outputs','Windows') {
            $a, $b = $Before.$group, $After.$group
            foreach ($label in @($a.Keys) + @($b.Keys) | Sort-Object -Unique) {
                if (-not $b.Contains($label)) { $findings.Add("${context}: $label missing."); continue }
                if (-not $a.Contains($label)) { $findings.Add("${context}: $label absent from reference."); continue }
                $old, $new = $a[$label], $b[$label]
                $fields = if ($group -eq 'Outputs') { 'Width','Height','SignalWidth','SignalHeight' } else { 'Normal','Bounds','Show','Visible' }
                foreach ($field in $fields) {
                    $prev, $next = $old.PSObject.Properties[$field], $new.PSObject.Properties[$field]
                    if ($field -in 'SignalWidth','SignalHeight' -and !$prev -and !$next) { continue }
                    if (!$prev -or !$next -or $null -eq $prev.Value -or $null -eq $next.Value) {
                        $findings.Add("${context}: $label $field missing measurement.")
                    } elseif (($prev.Value -join ',') -cne ($next.Value -join ',')) {
                        $findings.Add("${context}: $label $field changed ($($prev.Value -join ',') -> $($next.Value -join ',')).")
                    }
                }
                if ($group -eq 'Outputs') {
                    $valid = $true
                    foreach ($mode in $old, $new) {
                        foreach ($key in 'Width','Height','RefreshNumerator','RefreshDenominator') {
                            $p = $mode.PSObject.Properties[$key]
                            if (!$p -or $p.Value -le 0) { $valid = $false }
                        }
                    }
                    if (!$valid) { $findings.Add("${context}: $label invalid resolution or Refresh measurement.") }
                    elseif ([decimal]$old.RefreshNumerator * $new.RefreshDenominator -ne [decimal]$new.RefreshNumerator * $old.RefreshDenominator) {
                        $findings.Add("${context}: $label Refresh changed ($($old.RefreshNumerator)/$($old.RefreshDenominator) -> $($new.RefreshNumerator)/$($new.RefreshDenominator)).")
                    }
                }
            }
        }
    }
    [pscustomobject]@{ Unchanged = ($findings.Count -eq 0); Findings = $findings.ToArray() }
}

function Initialize-DisplayTrialNative {
    if ('HalcyonTrial.Native' -as [type]) { return }
    Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace HalcyonTrial {
    public static class Native {
        [StructLayout(LayoutKind.Sequential)] struct Luid { public uint Low; public int High; }
        [StructLayout(LayoutKind.Sequential)] struct Rational { public uint N, D; }
        [StructLayout(LayoutKind.Sequential)] struct Source { public Luid Adapter; public uint Id, Mode, Status; }
        [StructLayout(LayoutKind.Sequential)] struct Target {
            public Luid Adapter;
            public uint Id, Mode, Technology, Rotation, Scaling;
            public Rational Refresh;
            public uint Scan, Available, Status;
        }
        [StructLayout(LayoutKind.Sequential)] struct Path { public Source Source; public Target Target; public uint Flags; }
        // DISPLAYCONFIG_MODE_INFO header and its 48-byte union. Only fields read below are named.
        [StructLayout(LayoutKind.Explicit, Size=64)] struct Mode {
            [FieldOffset(0)] public uint Type;
            [FieldOffset(4)] public uint Id;
            [FieldOffset(8)] public Luid Adapter;
            [FieldOffset(16)] public uint SourceWidth;
            [FieldOffset(20)] public uint SourceHeight;
            [FieldOffset(32)] public Rational SignalRefresh;
            [FieldOffset(40)] public uint SignalWidth;
            [FieldOffset(44)] public uint SignalHeight;
        }
        [StructLayout(LayoutKind.Sequential)] struct Point { public int X, Y; }
        [StructLayout(LayoutKind.Sequential)] struct Rect {
            public int L, T, R, B;
            public int[] Tuple() { return new [] {L,T,R,B}; }
        }
        [StructLayout(LayoutKind.Sequential)] struct Placement {
            public uint Length, Flags, Show;
            public Point Min, Max;
            public Rect Normal;
        }
        [DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint flags, out uint paths, out uint modes);
        [DllImport("user32.dll")] static extern int QueryDisplayConfig(uint flags, ref uint nPaths, [Out] Path[] paths, ref uint nModes, [Out] Mode[] modes, IntPtr topology);
        [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
        [DllImport("user32.dll")] static extern bool GetWindowPlacement(IntPtr hwnd, ref Placement placement);
        [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr hwnd, out Rect bounds);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hwnd);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
        [DllImport("user32.dll", EntryPoint="GetWindowLongW", SetLastError=true)] static extern int GetWindowLong(IntPtr hwnd, int index);
        [DllImport("kernel32.dll")] static extern void SetLastError(uint error);

        public sealed class Output {
            public string Label;
            public uint Width, Height, SignalWidth, SignalHeight, RefreshNumerator, RefreshDenominator;
            public string Error;
        }
        public static Output[] ActiveOutputs() {
            const uint Active = 2;
            for (int attempt=0; attempt<4; attempt++) {
                uint p, m;
                int result = GetDisplayConfigBufferSizes(Active, out p, out m);
                if (result != 0) throw new InvalidOperationException("GetDisplayConfigBufferSizes returned " + result);
                var paths = new Path[p]; var modes = new Mode[m];
                result = QueryDisplayConfig(Active, ref p, paths, ref m, modes, IntPtr.Zero);
                if (result == 122) continue; // topology changed between sizing and acquisition
                if (result != 0) throw new InvalidOperationException("QueryDisplayConfig returned " + result);
                var values = new List<Output>();
                for (int i=0; i<p; i++) {
                    Source source = paths[i].Source;
                    Target target = paths[i].Target;
                    var item = new Output { Label = String.Format("Adapter-{0:X8}{1:X8}-Output-{2}", target.Adapter.High, target.Adapter.Low, target.Id) };
                    values.Add(item);
                    if (!MatchMode(source.Mode, 1, source.Id, source.Adapter, modes, m) ||
                        !MatchMode(target.Mode, 2, target.Id, target.Adapter, modes, m)) {
                        item.Error = "source or signal mode unavailable";
                        continue;
                    }
                    Mode desktop = modes[source.Mode], signal = modes[target.Mode];
                    item.Width = desktop.SourceWidth; item.Height = desktop.SourceHeight;
                    item.SignalWidth = signal.SignalWidth; item.SignalHeight = signal.SignalHeight;
                    Rational rate = target.Refresh;
                    if (rate.N == 0 || rate.D == 0) rate = signal.SignalRefresh;
                    item.RefreshNumerator = rate.N; item.RefreshDenominator = rate.D;
                    if (item.Width == 0 || item.Height == 0 || item.SignalWidth == 0 || item.SignalHeight == 0 || rate.N == 0 || rate.D == 0)
                        item.Error = "resolution or refresh unavailable";
                }
                return values.ToArray();
            }
            throw new InvalidOperationException("display topology kept changing during acquisition");
        }
        static bool MatchMode(uint index, uint type, uint id, Luid adapter, Mode[] modes, uint count) {
            return index < count && modes[index].Type == type && modes[index].Id == id &&
                modes[index].Adapter.Low == adapter.Low && modes[index].Adapter.High == adapter.High;
        }
        public static ulong Identity(IntPtr hwnd) {
            uint pid, tid = GetWindowThreadProcessId(hwnd, out pid);
            return tid == 0 ? 0 : ((ulong)pid << 32) | tid;
        }
        public sealed class Window {
            public int[] Normal, Bounds;
            public uint Show, Style, ExStyle;
            public bool Visible;
        }
        static uint Style(IntPtr hwnd, int index) {
            SetLastError(0);
            int style = GetWindowLong(hwnd, index);
            if (style == 0 && Marshal.GetLastWin32Error() != 0) throw new InvalidOperationException("window style unavailable");
            return unchecked((uint)style);
        }
        public static Window ReadWindow(IntPtr hwnd, ulong identity) {
            if (identity == 0 || Identity(hwnd) != identity) throw new InvalidOperationException("window missing or replaced");
            // Per-monitor aware coordinates without changing process DPI settings or any windows.
            IntPtr previous = SetThreadDpiAwarenessContext(new IntPtr(-3));
            if (previous == IntPtr.Zero) throw new InvalidOperationException("DPI context unavailable");
            try {
                Placement p = new Placement { Length = (uint)Marshal.SizeOf(typeof(Placement)) };
                Rect bounds;
                if (!GetWindowPlacement(hwnd, ref p) || !GetWindowRect(hwnd, out bounds))
                    throw new InvalidOperationException("window placement unavailable");
                var window = new Window { Normal = p.Normal.Tuple(), Bounds = bounds.Tuple(), Show = p.Show,
                    Visible = IsWindowVisible(hwnd), Style = Style(hwnd, -16), ExStyle = Style(hwnd, -20) };
                if (Identity(hwnd) != identity) throw new InvalidOperationException("window missing or replaced during acquisition");
                return window;
            } finally { SetThreadDpiAwarenessContext(previous); }
        }
    }
}
'@
}

function New-DisplayTrialWindowSelection {
    [CmdletBinding()]
    param([Parameter(Mandatory)][System.Collections.IDictionary]$Handles)
    Initialize-DisplayTrialNative
    if (!$Handles.Count) { throw 'Selection: provide labeled sentinel HWNDs.' }
    $selection = [ordered]@{}
    $used = @{}
    foreach ($label in $Handles.Keys) {
        if ($label -cnotmatch '^Sentinel-[A-Za-z0-9-]{1,24}$') { throw 'Selection: use anonymous Sentinel-* labels.' }
        $hwnd = [IntPtr][long]$Handles[$label]
        if ($used.ContainsKey($hwnd) -or $selection.Contains($label)) { throw "Selection: duplicate window or label ($label)." }
        $identity = [HalcyonTrial.Native]::Identity($hwnd)
        if (!$identity) { throw "Selection: $label window is missing." }
        $used[$hwnd] = $true
        $selection[$label] = [pscustomobject]@{ Handle = $hwnd; Identity = $identity }
    }
    return $selection
}

function Get-DisplayTrialSnapshot {
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateSet('Baseline','Windowed','Borderless')][string]$Variant,
          [Parameter(Mandatory)][ValidatePattern('^[A-Za-z][A-Za-z0-9-]{0,40}$')][string]$Phase,
          [Parameter(Mandatory)][System.Collections.IDictionary]$Selection,
          [ValidateRange(0,120)][int]$DelaySeconds = 0,
          [switch]$ObserveForeground)
    $outputs = [ordered]@{}
    $windows = [ordered]@{}
    $issues = New-Object 'System.Collections.Generic.List[string]'
    $foreground = $null
    $ready = $false
    try { Initialize-DisplayTrialNative; $ready = $true }
    catch { $issues.Add('Native display/window acquisition unavailable.') }
    if ($DelaySeconds) { Start-Sleep -Seconds $DelaySeconds }
    $sampleTime = [DateTime]::UtcNow.ToString('o')
    if ($ready) {
        try {
            foreach ($output in [HalcyonTrial.Native]::ActiveOutputs()) {
                if ($output.Error) { $issues.Add("$($output.Label): $($output.Error).") }
                elseif ($outputs.Contains($output.Label)) { $issues.Add("$($output.Label): duplicate active output.") }
                else {
                    $outputs[$output.Label] = [pscustomobject]@{
                        Width = $output.Width; Height = $output.Height; SignalWidth = $output.SignalWidth; SignalHeight = $output.SignalHeight
                        RefreshNumerator = $output.RefreshNumerator; RefreshDenominator = $output.RefreshDenominator
                    }
                }
            }
        } catch { $issues.Add("Display: $($_.Exception.GetBaseException().Message).") }
        foreach ($label in $Selection.Keys) {
            if ($label -cnotmatch '^Sentinel-[A-Za-z0-9-]{1,24}$') { $issues.Add('Selection: invalid sentinel label.'); continue }
            try {
                $w = [HalcyonTrial.Native]::ReadWindow($Selection[$label].Handle, $Selection[$label].Identity)
                $windows[$label] = [pscustomobject]@{ Normal = $w.Normal; Bounds = $w.Bounds; Show = $w.Show; Visible = $w.Visible }
            } catch { $issues.Add("${label}: window missing or placement/DPI acquisition failed.") }
        }
        if ($ObserveForeground) {
            try {
                $hwnd = [HalcyonTrial.Native]::GetForegroundWindow()
                $w = [HalcyonTrial.Native]::ReadWindow($hwnd, [HalcyonTrial.Native]::Identity($hwnd))
                $foreground = [pscustomobject]@{ Bounds = $w.Bounds; Show = $w.Show; Style = ('0x{0:X8}' -f $w.Style)
                    ExStyle = ('0x{0:X8}' -f $w.ExStyle); HasCaption = (($w.Style -band 0x00C00000) -eq 0x00C00000)
                    HasSizingFrame = [bool]($w.Style -band 0x00040000) }
            } catch { $issues.Add('Foreground: window style/bounds unavailable.') }
        }
    }
    if (!$outputs.Count) { $issues.Add('Display: no active output measurements.') }
    if (!$Selection.Count) { $issues.Add('Selection: no sentinel windows registered.') }
    [pscustomobject]@{ Variant = $Variant; Phase = $Phase; SampleUtc = $sampleTime; Outputs = $outputs; Windows = $windows
        Foreground = $foreground; Issues = $issues.ToArray() }
}
