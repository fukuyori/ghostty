<#
.SYNOPSIS
Checks that an idle window without focus recovers from a lost GPU device.
.DESCRIPTION
Requires a build with -Dwin32-test-hooks=true, whose hook empties a pane and
reports its device as lost until the renderer recreates it. The test window
stays without focus in front of a magenta window, so that nothing makes it
render. First the hook withholds the notification of the loss, which shows
that the pane then stays empty; after that the notification must bring it back
without input. No real GPU reset takes place. Clicks the magenta window and
puts the pointer back.
Saves PNGs and a JSON result under zig-out/logs.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Executable)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'windows-brand.ps1')
$exe = if ([IO.Path]::IsPathRooted($Executable)) {
    (Resolve-Path $Executable).Path
} else {
    (Resolve-Path (Join-Path $root $Executable)).Path
}
$brand = Get-GhosttyBrandForExecutable -Executable $exe -RepositoryRoot $root
$windowClass = $brand.window_class_prefix + 'Window'
$name = 'device-loss-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$state = Join-Path $root "zig-out/test-fixtures/$name"
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $state, $logs
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
if (-not ('GhosttyDeviceLossNative' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttyDeviceLossNative {
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] public static extern IntPtr SendMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] static extern void mouse_event(uint f,int x,int y,int d,UIntPtr e);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int t,uint f);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    public static bool Click(IntPtr h,int x,int y) { SetCursorPos(x,y); if(WindowFromPoint(new POINT{X=x,Y=y})!=h) return false; mouse_event(2,0,0,0,UIntPtr.Zero); mouse_event(4,0,0,0,UIntPtr.Zero); return true; }
    static string Class(IntPtr h) { var s=new StringBuilder(256); GetClassNameW(h,s,256); return s.ToString(); }
    public static int[] Rect(IntPtr h) { RECT r; GetWindowRect(h,out r); return new[]{r.L,r.T,r.R,r.B}; }
    public static IntPtr[] Find(uint pid,string cls,IntPtr parent) { var a=new List<IntPtr>(); EnumProc cb=(h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); if(id==pid && Class(h)==cls && IsWindowVisible(h)) a.Add(h); return true; }; if(parent==IntPtr.Zero) EnumWindows(cb,IntPtr.Zero); else EnumChildWindows(parent,cb,IntPtr.Zero); return a.ToArray(); }
}
"@
}
$null = [GhosttyDeviceLossNative]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$native = [GhosttyDeviceLossNative]
$zero = [IntPtr]::Zero
$wmHook = 0x403
$wmStatus = 0x404
$background = @(32, 64, 96)
$behind = @(255, 0, 255)
$checks = [ordered]@{}
$process = $null
$window = $zero

function Wait-State([string]$Description, [scriptblock]$Check, [int]$Seconds = 10) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        [Windows.Forms.Application]::DoEvents()
        if (& $Check) { return }
        if ($process.HasExited) { throw "Process exited: $Description" }
        Start-Sleep -Milliseconds 30
    } while ($timer.Elapsed.TotalSeconds -lt $Seconds)
    throw "Timed out: $Description"
}
function Send-Key([IntPtr]$Handle, [int]$Code) {
    $null = $native::PostMessageW($Handle, 0x100, [UIntPtr]::new($Code), [IntPtr]::new(1))
    $null = $native::PostMessageW($Handle, 0x101, [UIntPtr]::new($Code), [IntPtr]::new(0xC0000001L))
}
function Get-Panes { , @($native::Find($process.Id, $windowClass, $window)) }
function Get-Recoveries([IntPtr]$Pane) {
    $native::SendMessageW($Pane, $wmStatus, [UIntPtr]::Zero, $zero).ToInt64()
}
# The lower middle of a pane holds no text.
function Test-PaneColor([IntPtr]$Pane, [int[]]$Color) {
    $r = $native::Rect($Pane)
    $bitmap = [Drawing.Bitmap]::new(1, 1)
    try {
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try {
            $graphics.CopyFromScreen([int](($r[0] + $r[2]) / 2), [int]($r[1] + ($r[3] - $r[1]) * 0.75), 0, 0, $bitmap.Size)
        } finally { $graphics.Dispose() }
        $p = $bitmap.GetPixel(0, 0)
    } finally { $bitmap.Dispose() }
    [math]::Abs($p.R - $Color[0]) -le 3 -and [math]::Abs($p.G - $Color[1]) -le 3 -and [math]::Abs($p.B - $Color[2]) -le 3
}
function Save-Capture([string]$Suffix) {
    $r = $native::Rect($window)
    $bitmap = [Drawing.Bitmap]::new(($r[2] - $r[0]), ($r[3] - $r[1]))
    try {
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try { $graphics.CopyFromScreen($r[0], $r[1], 0, 0, $bitmap.Size) } finally { $graphics.Dispose() }
        $bitmap.Save((Join-Path $logs "$name-$Suffix.png"), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $bitmap.Dispose() }
}
function Assert-Unfocused {
    if ($native::GetForegroundWindow() -ne $backdrop.Handle) { throw 'Another window took the focus.' }
}
function Send-Loss([IntPtr[]]$Panes, [int]$Kind) {
    foreach ($pane in $Panes) { $null = $native::PostMessageW($pane, $wmHook, [UIntPtr]::new($Kind), $zero) }
}
function Test-ReportedLoss([string]$Label, [IntPtr[]]$Panes) {
    Assert-Unfocused
    $before = @($Panes | ForEach-Object { Get-Recoveries $_ })
    $timer = [Diagnostics.Stopwatch]::StartNew()
    Send-Loss $Panes 1
    Wait-State "$Label`: recovered and drawn" {
        for ($i = 0; $i -lt $Panes.Count; $i++) {
            if ((Get-Recoveries $Panes[$i]) -le $before[$i]) { return $false }
            if (-not (Test-PaneColor $Panes[$i] $background)) { return $false }
        }
        $true
    } 5
    Assert-Unfocused
    $checks[$Label] = "$($timer.ElapsedMilliseconds) ms"
}
function Start-Test([int]$Failures) {
    $variables = @{
        ($brand.env_prefix + 'TEST_DEVICE_RECOVERY') = '1'
        ($brand.env_prefix + 'TEST_DEVICE_RECOVERY_FAILURES') = "$Failures"
    }
    try {
        foreach ($key in $variables.Keys) { [Environment]::SetEnvironmentVariable($key, $variables[$key]) }
        $script:process = Start-Process -FilePath $exe -PassThru `
            -ArgumentList @('--config-default-files=false', "--config-file=`"$config`"") `
            -RedirectStandardOutput (Join-Path $logs "$name-$Failures.stdout.log") `
            -RedirectStandardError (Join-Path $logs "$name-$Failures.stderr.log")
    } finally {
        foreach ($key in $variables.Keys) { [Environment]::SetEnvironmentVariable($key, $null) }
    }
    Wait-State 'test window' { @($native::Find($process.Id, $windowClass, $zero)).Count -eq 1 }
    $script:window = $native::Find($process.Id, $windowClass, $zero)[0]
    $r = $native::Rect($backdrop.Handle)
    $null = $native::SetWindowPos($window, [IntPtr]::new(-1), ($r[0] + 60), ($r[1] + 60), 0, 0, 0x11)
    Wait-State 'terminal pane' { (Get-Panes).Count -eq 1 }
    if ($native::SendMessageW((Get-Panes)[0], $wmStatus, [UIntPtr]::new(1), $zero).ToInt64() -ne 1) {
        throw 'The executable has no test hooks. Build it with -Dwin32-test-hooks=true.'
    }
}
function Enter-Backdrop {
    # Windows refuses SetForegroundWindow here, so click the backdrop.
    if ($native::GetForegroundWindow() -ne $backdrop.Handle -and
        -not $native::Click($backdrop.Handle, $area.X + 20, $area.Y + $backdrop.Height - 20)) {
        throw 'Another window covers the backdrop.'
    }
    Wait-State 'the backdrop has the focus' { $native::GetForegroundWindow() -eq $backdrop.Handle }
    # The click raised the backdrop above the test window.
    $null = $native::SetWindowPos($window, [IntPtr]::new(-1), 0, 0, 0, 0, 0x13)
    # Let the last frames after the focus change finish.
    Start-Sleep -Milliseconds 800
}
function Stop-Test {
    $null = $native::PostMessageW($window, 0x10, [UIntPtr]::Zero, $zero)
    if (-not $process.WaitForExit(15000)) { throw 'Clean exit timed out' }
    if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
}

$config = Join-Path $state 'config'
[IO.File]::WriteAllText($config, (@(
    'command = direct:cmd.exe /D /Q'
    'background = #204060'
    'foreground = #ffffff'
    'window-width = 90'
    'window-height = 24'
    'window-show-tab-bar = always'
    'confirm-close-surface = false'
    'unfocused-split-opacity = 1'
    'keybind = f4=new_tab'
    'keybind = f5=new_split:right'
    'keybind = f7=previous_tab'
) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))

$pointer = [GhosttyDeviceLossNative+POINT]::new()
$null = $native::GetCursorPos([ref]$pointer)
$backdrop = [Windows.Forms.Form]::new()
$backdrop.Text = 'Device loss test: please do not touch'
$backdrop.BackColor = [Drawing.Color]::FromArgb($behind[0], $behind[1], $behind[2])
$backdrop.StartPosition = 'Manual'
$area = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$backdrop.Bounds = [Drawing.Rectangle]::new($area.X, $area.Y, [Math]::Min(1400, $area.Width), [Math]::Min(900, $area.Height))
try {
    $backdrop.Show()
    $backdrop.TopMost = $true
    Start-Test 0
    $left = (Get-Panes)[0]
    Send-Key $left 0x74
    Wait-State 'second pane' { (Get-Panes).Count -eq 2 }
    $panes = Get-Panes
    Enter-Backdrop
    Wait-State 'first frames' { (Test-PaneColor $panes[0] $background) -and (Test-PaneColor $panes[1] $background) }

    # Late output of the shell renders once and finds the loss; try again then.
    $empty = $false
    for ($attempt = 1; $attempt -le 3 -and -not $empty; $attempt++) {
        Send-Loss $panes 2
        Start-Sleep -Milliseconds 2500
        Assert-Unfocused
        $empty = (Test-PaneColor $panes[0] $behind) -and (Test-PaneColor $panes[1] $behind)
    }
    if (-not $empty) { throw 'The panes were drawn three times without the notification.' }
    $checks['without the notification the panes stay empty'] = 'pass'
    Save-Capture 'unreported'

    Test-ReportedLoss 'reported loss' $panes
    Save-Capture 'recovered'
    Test-ReportedLoss 'second reported loss' $panes

    # A GPU reset restarts the composition of Windows, which loses frames.
    Enter-Backdrop
    Send-Loss $panes 3
    Wait-State 'lost frame' { (Test-PaneColor $panes[0] $behind) -and (Test-PaneColor $panes[1] $behind) }
    $null = $native::PostMessageW($window, 0x31E, [UIntPtr]::Zero, $zero)
    Wait-State 'composition restarted: drawn again' {
        (Test-PaneColor $panes[0] $background) -and (Test-PaneColor $panes[1] $background)
    } 3
    Send-Loss $panes 3
    Wait-State 'frame lost after the message: drawn again' {
        (Test-PaneColor $panes[0] $background) -and (Test-PaneColor $panes[1] $background)
    } 3
    Assert-Unfocused
    $checks['composition restarted: drawn again'] = 'pass'

    Send-Key $left 0x73
    Wait-State 'new tab' { (Get-Panes).Count -eq 1 -and (Get-Panes)[0] -notin $panes }
    $tab = (Get-Panes)[0]
    Enter-Backdrop
    Send-Loss $panes 1
    Start-Sleep -Milliseconds 500
    Send-Key $tab 0x76
    Wait-State 'loss in a hidden tab: drawn when shown' {
        (Get-Panes).Count -eq 2 -and (Test-PaneColor $panes[0] $background) -and (Test-PaneColor $panes[1] $background)
    }
    $checks['loss in a hidden tab: drawn when shown'] = 'pass'
    Stop-Test

    Start-Test 2
    $panes = Get-Panes
    Enter-Backdrop
    Wait-State 'first frame of the second run' { Test-PaneColor $panes[0] $background }
    Test-ReportedLoss 'recovery after two failed attempts' $panes
    Stop-Test
    $checks['clean exits'] = 'pass'

    $result = [ordered]@{
        Executable = $exe
        Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
        Passed = $checks.Count
        Checks = $checks
        ScreenshotPrefix = (Join-Path $logs $name)
    }
    $result | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logs "$name.json") -Encoding utf8
    $result | ConvertTo-Json
} catch {
    Write-Warning "Passed before the failure: $($checks.Keys -join ', ')"
    if ($process -and -not $process.HasExited -and $window -ne $zero) { Save-Capture 'failure' }
    throw
} finally {
    if ($process -and -not $process.HasExited) {
        foreach ($h in $native::Find($process.Id, $windowClass, $zero)) {
            $null = $native::PostMessageW($h, 0x10, [UIntPtr]::Zero, $zero)
        }
        if (-not $process.WaitForExit(5000)) { $process.Kill(); $process.WaitForExit() }
    }
    $backdrop.Close()
    $backdrop.Dispose()
    $null = $native::SetCursorPos($pointer.X, $pointer.Y)
}
