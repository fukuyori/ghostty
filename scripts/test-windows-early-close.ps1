<#
.SYNOPSIS
Checks closing a window while its renderer still has work queued.
.DESCRIPTION
Opens a window on each monitor and closes it as soon as it is visible, and
closes a window right after font size changes. Every process must exit with
code 0. On a monitor whose DPI differs from the primary one the font grid is
replaced during startup; a Debug build ends with exit code 3 when the old grid
is not released. Release builds do not have that assertion. Windows appear and
take the foreground. Sends no mouse input and does not use the clipboard.
Saves a JSON result under zig-out/logs.
.PARAMETER Runs
Number of windows for each case.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Executable,
    [ValidateRange(1, 100)][int]$Runs = 10
)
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
$name = 'early-close-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $logs
if (-not ('GhosttyEarlyCloseNative' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttyEarlyCloseNative {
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
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    public static IntPtr[] Find(uint pid,string cls,IntPtr parent) { var a=new List<IntPtr>(); EnumProc cb=(h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); if(id!=pid) return true; var s=new StringBuilder(256); GetClassNameW(h,s,256); if(s.ToString()==cls && IsWindowVisible(h)) a.Add(h); return true; }; if(parent==IntPtr.Zero) EnumWindows(cb,IntPtr.Zero); else EnumChildWindows(parent,cb,IntPtr.Zero); return a.ToArray(); }
    public class Screen { public RECT Work; public bool Primary; public uint Dpi; }
    public static Screen[] Screens() { var a=new List<Screen>(); MonitorProc cb=(m,d,r,p)=>{ var i=new INFO(); i.Size=Marshal.SizeOf(typeof(INFO)); GetMonitorInfoW(m,ref i); uint x,y; GetDpiForMonitor(m,0,out x,out y); a.Add(new Screen { Work=i.Work, Primary=(i.Flags&1)!=0, Dpi=x }); return true; }; EnumDisplayMonitors(IntPtr.Zero,IntPtr.Zero,cb,IntPtr.Zero); return a.ToArray(); }
}
'@
}
$native = [GhosttyEarlyCloseNative]
$zero = [IntPtr]::Zero
$null = $native::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$screens = @($native::Screens())
$primary = $screens | Where-Object Primary
$otherDpi = @($screens | Where-Object { $_.Dpi -ne $primary.Dpi }).Count
if ($otherDpi -eq 0) {
    Write-Warning 'All monitors have the same DPI; the font grid is not replaced during startup.'
}

$checks = [ordered]@{}
$starts = 0
function Test-Close([string]$Label, $Screen, [scriptblock]$BeforeClose) {
    $codes = foreach ($run in 1..$Runs) {
        $script:starts++
        $process = Start-Process -FilePath $exe -PassThru -ArgumentList @(
            '--config-default-files=false'
            '--command=direct:cmd.exe'
            '--window-width=60'
            '--window-height=15'
            '--confirm-close-surface=false'
            '--window-save-state=never'
            '--keybind=f7=increase_font_size:1'
            "--window-position-x=$($Screen.Work.L + 80)"
            "--window-position-y=$($Screen.Work.T + 80)"
        ) -RedirectStandardOutput (Join-Path $logs "$name-$starts.stdout.log") `
            -RedirectStandardError (Join-Path $logs "$name-$starts.stderr.log")
        # Keep the handle so that the exit code stays available.
        $null = $process.Handle
        try {
            $timer = [Diagnostics.Stopwatch]::StartNew()
            while (@($native::Find($process.Id, $windowClass, $zero)).Count -eq 0) {
                if ($process.HasExited) { throw "$Label, run ${run}: exited before a window appeared" }
                if ($timer.Elapsed.TotalSeconds -gt 15) { throw "$Label, run ${run}: no window" }
                Start-Sleep -Milliseconds 5
            }
            $window = $native::Find($process.Id, $windowClass, $zero)[0]
            if ($BeforeClose) { & $BeforeClose $process $window }
            $null = $native::PostMessageW($window, 0x10, [UIntPtr]::Zero, $zero)
            if (-not $process.WaitForExit(15000)) { throw "$Label, run ${run}: did not exit" }
            $process.ExitCode
        } finally {
            if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
        }
    }
    $failed = @($codes | Where-Object { $_ -ne 0 })
    $checks[$Label] = [ordered]@{ Runs = $Runs; Failed = $failed.Count; ExitCodes = @($codes | Sort-Object -Unique) }
}

foreach ($screen in $screens) {
    Test-Close "at once, monitor at $($screen.Work.L),$($screen.Work.T) ($($screen.Dpi) DPI)" $screen $null
}
Test-Close 'after font size changes' $primary {
    param($process, $window)
    Start-Sleep -Milliseconds 300
    $pane = $native::Find($process.Id, $windowClass, $window)[0]
    foreach ($i in 1..5) {
        $null = $native::PostMessageW($pane, 0x100, [UIntPtr]::new(0x76), [IntPtr]::new(1))
        $null = $native::PostMessageW($pane, 0x101, [UIntPtr]::new(0x76), [IntPtr]::new(0xC0000001L))
    }
}
$failures = [int]($checks.Values | ForEach-Object { $_.Failed } | Measure-Object -Sum).Sum
$result = [ordered]@{
    Executable = $exe
    Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    MonitorsWithOtherDpi = $otherDpi
    TotalRuns = $starts
    FailedRuns = $failures
    Checks = $checks
}
$result | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $logs "$name.json") -Encoding utf8
$result | ConvertTo-Json -Depth 4
if ($failures -gt 0) { throw "$failures of $starts runs did not exit with code 0." }
