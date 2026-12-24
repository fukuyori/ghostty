<#
.SYNOPSIS
Checks window-position-x and window-position-y.
.DESCRIPTION
Starts a dedicated Ghostty for each case and compares the window rectangle
with the configured position: inside the work area, outside every screen,
with one value only, on every monitor, for a second window, and after leaving
a maximized start. Windows appear for about ten seconds and take the
foreground. Sends no mouse input and does not use the clipboard. Saves a JSON
result under zig-out/logs.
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
$overlayClass = $brand.window_class_prefix + 'ResizeOverlay'
$name = 'window-position-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $logs
if (-not ('GhosttyPositionNative' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttyPositionNative {
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    public delegate bool MonitorProc(IntPtr m, IntPtr dc, IntPtr r, IntPtr p);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [StructLayout(LayoutKind.Sequential)] public struct INFO { public int Size; public RECT Monitor,Work; public uint Flags; }
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr dc, IntPtr clip, MonitorProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool GetMonitorInfoW(IntPtr m, ref INFO i);
    [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr m, int type, out uint x, out uint y);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int n);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int t,uint f);
    public static string Text(IntPtr h) { var s=new StringBuilder(256); GetWindowTextW(h,s,256); return s.ToString(); }
    public static RECT Rect(IntPtr h) { RECT r; GetWindowRect(h,out r); return r; }
    public static IntPtr[] Find(uint pid,string cls,IntPtr parent) { var a=new List<IntPtr>(); EnumProc cb=(h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); var s=new StringBuilder(256); GetClassNameW(h,s,256); if(id==pid && s.ToString()==cls && IsWindowVisible(h)) a.Add(h); return true; }; if(parent==IntPtr.Zero) EnumWindows(cb,IntPtr.Zero); else EnumChildWindows(parent,cb,IntPtr.Zero); return a.ToArray(); }
    public class Screen { public RECT Work; public bool Primary; public uint Dpi; }
    public static Screen[] Screens() { var a=new List<Screen>(); MonitorProc cb=(m,d,r,p)=>{ var i=new INFO(); i.Size=Marshal.SizeOf(typeof(INFO)); GetMonitorInfoW(m,ref i); uint x,y; GetDpiForMonitor(m,0,out x,out y); a.Add(new Screen { Work=i.Work, Primary=(i.Flags&1)!=0, Dpi=x }); return true; }; EnumDisplayMonitors(IntPtr.Zero,IntPtr.Zero,cb,IntPtr.Zero); return a.ToArray(); }
}
'@
}
$null = [GhosttyPositionNative]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$native = [GhosttyPositionNative]
$zero = [IntPtr]::Zero
$screens = $native::Screens()
$work = ($screens | Where-Object Primary).Work

function Wait-State([Diagnostics.Process]$Process, [string]$Description, [scriptblock]$Check) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Check) { return }
        if ($Process.HasExited) { throw "Process exited: $Description" }
        Start-Sleep -Milliseconds 40
    } while ($timer.Elapsed.TotalSeconds -lt 10)
    throw "Timed out: $Description"
}
$checks = [ordered]@{}
$starts = 0
function Test-Start([string]$Label, [string[]]$Options, [scriptblock]$Check) {
    $script:starts++
    $process = Start-Process -FilePath $exe -PassThru -ArgumentList (@(
        '--config-default-files=false'
        '--command=direct:cmd.exe'
        '--window-width=60'
        '--window-height=15'
        '--confirm-close-surface=false'
        '--window-save-state=never'
        '--keybind=f7=new_window'
        '--keybind=f8=reset_window_size'
        '--resize-overlay-duration=3s'
    ) + $Options) `
        -RedirectStandardOutput (Join-Path $logs "$name-$starts.stdout.log") `
        -RedirectStandardError (Join-Path $logs "$name-$starts.stderr.log")
    try {
        Wait-State $process "$Label window" { @($native::Find($process.Id, $windowClass, $zero)).Count -eq 1 }
        Start-Sleep -Milliseconds 300
        $window = $native::Find($process.Id, $windowClass, $zero)[0]
        $found = & $Check $process $window
        $checks[$Label] = "$found"
        foreach ($h in $native::Find($process.Id, $windowClass, $zero)) {
            $null = $native::PostMessageW($h, 0x10, [UIntPtr]::Zero, $zero)
        }
        if (-not $process.WaitForExit(10000)) { throw "$Label did not exit" }
        if ($process.ExitCode -ne 0) { throw "$Label exit code $($process.ExitCode)" }
    } finally {
        if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    }
}
function Assert-Position([IntPtr]$Window, [int]$X, [int]$Y) {
    $r = $native::Rect($Window)
    if ($r.L -ne $X -or $r.T -ne $Y) { throw "Expected $X,$Y but the window is at $($r.L),$($r.T)" }
    "$($r.L),$($r.T) $($r.R - $r.L)x$($r.B - $r.T)"
}

$x = $work.L + 137
$y = $work.T + 91
Test-Start 'inside the work area' @("--window-position-x=$x", "--window-position-y=$y") {
    param($process, $window) Assert-Position $window $x $y
}
Test-Start 'second window' @("--window-position-x=$x", "--window-position-y=$y") {
    param($process, $window)
    $pane = $native::Find($process.Id, $windowClass, $window)[0]
    $null = $native::PostMessageW($pane, 0x100, [UIntPtr]::new(0x76), [IntPtr]::new(1))
    $null = $native::PostMessageW($pane, 0x101, [UIntPtr]::new(0x76), [IntPtr]::new(0xC0000001L))
    Wait-State $process 'second window' { @($native::Find($process.Id, $windowClass, $zero)).Count -eq 2 }
    Start-Sleep -Milliseconds 300
    $second = @($native::Find($process.Id, $windowClass, $zero) | Where-Object { $_ -ne $window })[0]
    Assert-Position $second $x $y
}
Test-Start 'x only is ignored' @("--window-position-x=$x") {
    param($process, $window)
    $r = $native::Rect($window)
    if ($r.L -eq $x) { throw "The window is at the configured x $x" }
    "$($r.L),$($r.T)"
}
Test-Start 'maximized, then restored' @("--window-position-x=$x", "--window-position-y=$y", '--maximize=true') {
    param($process, $window)
    if (-not $native::IsZoomed($window)) { throw 'The window is not maximized' }
    $null = $native::ShowWindow($window, 9)
    Wait-State $process 'restore' { -not $native::IsZoomed($window) }
    Start-Sleep -Milliseconds 300
    Assert-Position $window $x $y
}
# Far outside every screen: the window ends up inside one work area.
foreach ($far in @(@(30000, 30000), @(-30000, -30000))) {
    Test-Start "far away $($far -join ',')" @("--window-position-x=$($far[0])", "--window-position-y=$($far[1])") {
        param($process, $window)
        $r = $native::Rect($window)
        $inside = @($screens | Where-Object {
            $r.L -ge $_.Work.L -and $r.T -ge $_.Work.T -and $r.R -le $_.Work.R -and $r.B -le $_.Work.B
        })
        if ($inside.Count -ne 1) { throw "The window is not inside a work area: $($r.L),$($r.T),$($r.R),$($r.B)" }
        "$($r.L),$($r.T)"
    }
}
# The bottom edge of every monitor, where the window must move up.
foreach ($screen in $screens) {
    $sy = $screen.Work.B - 60
    $area = $screen.Work
    Test-Start "bottom edge of the monitor at $($area.L),$($area.T) ($($screen.Dpi) DPI)" @(
        "--window-position-x=$($area.L + 50)", "--window-position-y=$sy") {
        param($process, $window)
        $r = $native::Rect($window)
        if ($r.L -ne $area.L + 50 -or $r.B -ne $area.B) {
            throw "Unexpected rectangle $($r.L),$($r.T),$($r.R),$($r.B) for the work area $($area.L),$($area.T),$($area.R),$($area.B)"
        }
        # The window starts with 60 x 15 cells of its monitor: after a resize,
        # reset_window_size names that grid and gives the same size again.
        $size = "$($r.R - $r.L)x$($r.B - $r.T)"
        $null = $native::SetWindowPos($window, $zero, 0, 0, $r.R - $r.L + 200, $r.B - $r.T - 80, 0x16)
        Start-Sleep -Milliseconds 300
        $pane = $native::Find($process.Id, $windowClass, $window)[0]
        $null = $native::PostMessageW($pane, 0x100, [UIntPtr]::new(0x77), [IntPtr]::new(1))
        $null = $native::PostMessageW($pane, 0x101, [UIntPtr]::new(0x77), [IntPtr]::new(0xC0000001L))
        $timer = [Diagnostics.Stopwatch]::StartNew()
        do {
            Start-Sleep -Milliseconds 40
            $r2 = $native::Rect($window)
            $now = "$($r2.R - $r2.L)x$($r2.B - $r2.T)"
            $grid = (@($native::Find($process.Id, $overlayClass, $zero)) | ForEach-Object { $native::Text($_) }) -join ','
        } while (($grid -ne '60 x 15' -or $now -ne $size) -and $timer.Elapsed.TotalSeconds -lt 3)
        if ($grid -ne '60 x 15' -or $now -ne $size) { throw "Started with $size; reset_window_size gave $now and the grid '$grid'" }
        "$($r.L),$($r.T) $size, $grid"
    }
}
$result = [ordered]@{
    Executable = $exe
    Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    Passed = $checks.Count
    Checks = $checks
}
$result | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logs "$name.json") -Encoding utf8
$result | ConvertTo-Json
