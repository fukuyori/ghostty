<#
.SYNOPSIS
Checks the discrete and precision values of mouse-scroll-multiplier.
.DESCRIPTION
Starts a dedicated Ghostty whose program asks for mouse reports. The program
receives one report for each scrolled row, so counting them measures the
multiplier. The wheel of a mouse is synthetic. With -Touchpad, a person
scrolls down twice with two fingers on a precision touchpad when the window
says so; Windows has no way to inject that. Requires a Debug build, whose log
names the source of each wheel message. The window stays on top and the
pointer returns to its place. Saves a JSON result under zig-out/logs.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Executable,
    [switch]$Touchpad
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
$name = 'scroll-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$state = Join-Path $root "zig-out/test-fixtures/$name"
$logs = Join-Path $root 'zig-out/logs'
$log = Join-Path $logs $name
$null = New-Item -ItemType Directory -Force -Path $state, $logs
if (-not ('GhosttyScrollNative' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class GhosttyScrollNative {
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] static extern void mouse_event(uint flags,int x,int y,int data,UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int t,uint f);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    public static int[] Pointer() { POINT p; GetCursorPos(out p); return new[]{p.X,p.Y}; }
    public static int[] Rect(IntPtr h) { RECT r; GetWindowRect(h,out r); return new[]{r.L,r.T,r.R,r.B}; }
    public static void Wheel(bool vertical,int delta) { mouse_event(vertical?0x800u:0x1000u,0,0,delta,UIntPtr.Zero); }
    public static IntPtr Find(uint pid,string cls) { var found=IntPtr.Zero; EnumWindows((h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); var s=new StringBuilder(256); GetClassNameW(h,s,256); if(id==pid && s.ToString()==cls && IsWindowVisible(h)) found=h; return true; },IntPtr.Zero); return found; }
}
"@
}
$null = [GhosttyScrollNative]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$native = [GhosttyScrollNative]
$checks = [ordered]@{}

# The program under test writes every byte it receives to a file.
$child = Join-Path $state 'reports.ps1'
$received = Join-Path $state 'received'
$message = Join-Path $state 'message'
[IO.File]::WriteAllText($child, @"
Add-Type -Name Con -Namespace Scroll -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n); [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h,uint m);'
`$null = [Scroll.Con]::SetConsoleMode([Scroll.Con]::GetStdHandle(-10), 0x200)
`$out = [IO.File]::Open('$received', 'Create', 'Write', 'ReadWrite')
`$in = [Console]::OpenStandardInput()
`$e = [char]27
[Console]::Write("`$e[2J`$e[H`$e[?1000h`$e[?1006hScroll test")
`$buffer = [byte[]]::new(4096)
`$read = `$in.ReadAsync(`$buffer, 0, 4096)
`$last = ''
New-Item -ItemType File -Force -Path '$state\ready' | Out-Null
while (`$true) {
    if (`$read.Wait(50)) {
        `$out.Write(`$buffer, 0, `$read.Result); `$out.Flush()
        `$read = `$in.ReadAsync(`$buffer, 0, 4096)
    }
    `$text = if (Test-Path '$message') { try { [IO.File]::ReadAllText('$message') } catch { `$last } } else { '' }
    if (`$text -ne `$last) { [Console]::Write("`$e[2J`$e[H`$text"); `$last = `$text }
}
"@)
$config = Join-Path $state 'config'
function Set-Config([string]$Multiplier) {
    [IO.File]::WriteAllText($config, (@(
        "command = direct:powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File $child"
        'window-width = 80'
        'window-height = 24'
        'window-save-state = never'
        'confirm-close-surface = false'
        "mouse-scroll-multiplier = $Multiplier"
    ) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
}
function Read-Shared([string]$Path) {
    $stream = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite')
    try { [IO.StreamReader]::new($stream).ReadToEnd() } finally { $stream.Dispose() }
}
# Reports of the wheel buttons: 64 up, 65 down, 66 and 67 horizontal.
function Get-Reports([int]$Button) { [regex]::Matches((Read-Shared $received), "\x1b\[<$Button;\d+;\d+M").Count }
function Get-Wheel { , @([regex]::Matches((Read-Shared "$log-$run.stderr.log"), 'wheel vertical=(\w+) delta=(-?\d+) touchpad=(\w+)')) }
function Wait-State([string]$Description, [scriptblock]$Check, [double]$Seconds = 8) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Check) { return }
        if ($process.HasExited) { throw "Process exited: $Description" }
        Start-Sleep -Milliseconds 30
    } while ($timer.Elapsed.TotalSeconds -lt $Seconds)
    throw "Timed out: $Description"
}
$run = 0
$process = $null
$pointer = $native::Pointer()
function Test-Window([string]$Setting, [scriptblock]$Body) {
    $script:run++
    Remove-Item -LiteralPath $received, $message, (Join-Path $state 'ready') -ErrorAction SilentlyContinue
    Set-Config $Setting
    $script:process = Start-Process -FilePath $exe -PassThru `
        -ArgumentList @('--config-default-files=false', "--config-file=`"$config`"") `
        -RedirectStandardOutput "$log-$run.stdout.log" -RedirectStandardError "$log-$run.stderr.log"
    $null = $process.Handle
    try {
        Wait-State 'program' { Test-Path (Join-Path $state 'ready') } 15
        $script:window = $native::Find($process.Id, $windowClass)
        $null = $native::SetWindowPos($window, [IntPtr]::new(-1), 0, 0, 0, 0, 0x13)
        $null = $native::SetForegroundWindow($window)
        $r = $native::Rect($window)
        $null = $native::SetCursorPos([int](($r[0] + $r[2]) / 2), [int](($r[1] + $r[3]) / 2))
        Start-Sleep -Milliseconds 400
        & $Body
        $null = $native::PostMessageW($window, 0x10, [UIntPtr]::Zero, [IntPtr]::Zero)
        if (-not $process.WaitForExit(10000)) { throw 'Clean exit timed out' }
        if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
    } finally {
        if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    }
}
# Windows can reverse the wheel, so the logged direction names the button. A
# Release build logs nothing; there the reports name it, and the two directions
# must differ.
$buttons = @{}
function Test-Wheel([string]$Label, [bool]$Vertical, [int[]]$Deltas, [int]$Expected) {
    $before = @{}; foreach ($button in 64..67) { $before[$button] = Get-Reports $button }
    foreach ($delta in $Deltas) { $native::Wheel($Vertical, $delta); Start-Sleep -Milliseconds 40 }
    Start-Sleep -Milliseconds 300
    $wheel = Get-Wheel
    $positive = if ($wheel.Count) { [int]$wheel[-1].Groups[2].Value -gt 0 } else { (Get-Reports 64) -gt $before[64] }
    $button = if ($Vertical) { if ($positive) { 64 } else { 65 } } else { 0 }
    $all = 0; $rows = 0
    foreach ($candidate in 64..67) {
        $count = (Get-Reports $candidate) - $before[$candidate]
        $all += $count
        if ($candidate -eq $button -or (-not $Vertical -and $candidate -ge 66)) { $rows += $count }
    }
    if ($rows -ne $Expected -or $all -ne $Expected) { throw "$Label`: $rows reports ($all in all directions) instead of $Expected" }
    if ($Vertical) {
        $sign = [Math]::Sign($Deltas[0])
        $buttons[$sign] = $button
        if ($buttons[-$sign] -eq $button) { throw "$Label`: both directions sent button $button" }
    }
    $checks[$Label] = "$rows reports"
}
try {
    if (-not $Touchpad) {
        Test-Window 'precision:9,discrete:3' {
            Test-Wheel 'mouse wheel, discrete:3, down' $true @(-120) 3
            Test-Wheel 'mouse wheel, discrete:3, up' $true @(120) 3
            Test-Wheel 'high-resolution wheel, discrete:3' $true @(-40, -40, -40) 3
            Test-Wheel 'horizontal wheel' $false @(120) 1
            if (@((Get-Wheel) | Where-Object { $_.Groups[3].Value -eq 'true' }).Count) { throw 'The mouse was taken for a touchpad' }
        }
        Test-Window 'precision:9,discrete:1' {
            Test-Wheel 'mouse wheel, discrete:1' $true @(-120) 1
        }
    } else {
        foreach ($multiplier in 1, 4) {
            Test-Window "precision:$multiplier,discrete:9" {
                [IO.File]::WriteAllText($message, "Scroll DOWN slowly with TWO FINGERS on the touchpad ($run/2)")
                # Enough movement, then a pause that includes the inertia.
                $seen = 0; $quiet = [Diagnostics.Stopwatch]::StartNew(); $limit = [Diagnostics.Stopwatch]::StartNew()
                while ($true) {
                    if ($process.HasExited) { throw 'The window was closed' }
                    if ($limit.Elapsed.TotalSeconds -gt 90) { throw 'No scrolling within 90 seconds' }
                    $count = (Get-Wheel).Count
                    if ($count -ne $seen) { $seen = $count; $quiet.Restart() }
                    $sum = 0; foreach ($event in (Get-Wheel)) { if ($event.Groups[1].Value -eq 'true') { $sum += [math]::Abs([int]$event.Groups[2].Value) } }
                    if ($sum -ge 480 -and $quiet.Elapsed.TotalSeconds -gt 1.5) { break }
                    Start-Sleep -Milliseconds 100
                }
                $events = Get-Wheel
                $touch = @($events | Where-Object { $_.Groups[3].Value -eq 'true' }).Count
                $vertical = 0; foreach ($event in $events) { if ($event.Groups[1].Value -eq 'true') { $vertical += [int]$event.Groups[2].Value } }
                $rows = (Get-Reports 64) - (Get-Reports 65)
                $expected = $vertical / 120 * 3 * $multiplier
                $summary = "$($events.Count) messages, $touch from a touchpad, delta $vertical, $rows rows, expected $([math]::Round($expected, 1))"
                Write-Host "precision:$multiplier`: $summary"
                if ($touch -ne $events.Count) { throw "Not every message came from a precision touchpad: $summary" }
                if ([math]::Abs($rows - $expected) -gt 2) { throw "Wrong distance: $summary" }
                $checks["touchpad, precision:$multiplier"] = $summary
            }
        }
    }
    $result = [ordered]@{
        Executable = $exe
        Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
        Passed = $checks.Count
        Checks = $checks
    }
    $result | ConvertTo-Json | Set-Content -LiteralPath "$log.json" -Encoding utf8
    $result | ConvertTo-Json
} finally {
    $null = $native::SetCursorPos($pointer[0], $pointer[1])
}
