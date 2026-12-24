<#
.SYNOPSIS
Checks focus-follows-mouse, and pane dimming in the quick terminal.
.DESCRIPTION
Starts a dedicated Ghostty, moves the real pointer with SendInput and reads
which pane has keyboard focus. Covers the option off and on, a pointer at
rest during a keyboard focus change, the search bar, a background window and
the quick terminal. The pointer is moved for about half a minute and put back
afterwards; do not touch the mouse or keyboard meanwhile. Clicks a test pane
only when Windows refuses to bring its window to the front. Does not use the
clipboard. Saves a JSON result under
zig-out/logs.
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
$dimClass = $brand.window_class_prefix + 'SplitDim'
$name = 'focus-follows-mouse-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$state = Join-Path $root "zig-out/test-fixtures/$name"
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $state, $logs
if (-not ('GhosttyFocusMouseNative' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttyFocusMouseNative {
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
    [StructLayout(LayoutKind.Sequential)] public struct MI { public int X,Y; public uint Data,Flags,Time; public UIntPtr Extra; }
    [StructLayout(LayoutKind.Sequential)] public struct INPUT { public uint Type; public MI Mouse; }
    [StructLayout(LayoutKind.Sequential)] public struct GUI { public int Size; public uint Flags; public IntPtr Active,Focus,Capture,Menu,MoveSize,Caret; public RECT CaretRect; }
    [DllImport("user32.dll",SetLastError=true)] static extern uint SendInput(uint n, INPUT[] inputs, int size);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] static extern bool GetGUIThreadInfo(uint thread, ref GUI g);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int t,uint f);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    static string Class(IntPtr h) { var s=new StringBuilder(256); GetClassNameW(h,s,256); return s.ToString(); }
    public static string Rect(IntPtr h) { RECT r; GetWindowRect(h,out r); return r.L+","+r.T+","+r.R+","+r.B; }
    public static IntPtr Focus(IntPtr window) { uint p; var g=new GUI(); g.Size=Marshal.SizeOf(typeof(GUI)); return GetGUIThreadInfo(GetWindowThreadProcessId(window,out p),ref g)?g.Focus:IntPtr.Zero; }
    public static IntPtr[] Find(uint pid,string cls,IntPtr parent) { var a=new List<IntPtr>(); EnumProc cb=(h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); if(id==pid && Class(h)==cls && IsWindowVisible(h)) a.Add(h); return true; }; if(parent==IntPtr.Zero) EnumWindows(cb,IntPtr.Zero); else EnumChildWindows(parent,cb,IntPtr.Zero); return a.ToArray(); }
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
    // SendInput uses physical buttons; press the logical left one.
    public static void Click() { bool swap=GetSystemMetrics(23)!=0; var a=new[]{new INPUT { Mouse=new MI { Flags=swap?8u:2u } },new INPUT { Mouse=new MI { Flags=swap?16u:4u } }}; if(SendInput(2,a,Marshal.SizeOf(typeof(INPUT)))!=2) throw new Exception("SendInput failed"); }
    // Relative motion, which Windows reports as real input.
    public static void Nudge(int dx) { var a=new[]{new INPUT { Mouse=new MI { X=dx, Flags=1 } }}; if(SendInput(1,a,Marshal.SizeOf(typeof(INPUT)))!=1) throw new Exception("SendInput failed"); }
}
'@
}
$null = [GhosttyFocusMouseNative]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$native = [GhosttyFocusMouseNative]
$zero = [IntPtr]::Zero
$checks = [ordered]@{}
$clicks = 0

function Wait-State([string]$Description, [scriptblock]$Check) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Check) { return }
        if ($process.HasExited) { throw "Process exited: $Description" }
        Start-Sleep -Milliseconds 40
    } while ($timer.Elapsed.TotalSeconds -lt 10)
    throw "Timed out: $Description"
}
function Send-Key([IntPtr]$Handle, [int]$Code) {
    $null = $native::PostMessageW($Handle, 0x100, [UIntPtr]::new($Code), [IntPtr]::new(1))
    $null = $native::PostMessageW($Handle, 0x101, [UIntPtr]::new($Code), [IntPtr]::new(0xC0000001L))
}
function Get-Windows { , @($native::Find($process.Id, $windowClass, $zero)) }
function Get-Panes([IntPtr]$Window) { , @($native::Find($process.Id, $windowClass, $Window)) }
function Move-Over([IntPtr]$Pane) {
    $r = $native::Rect($Pane) -split ',' | ForEach-Object { [int]$_ }
    $point = [GhosttyFocusMouseNative+POINT]::new()
    $point.X = [int](($r[0] + $r[2]) / 2)
    $point.Y = [int](($r[1] + $r[3]) / 2)
    $null = $native::SetCursorPos($point.X, $point.Y)
    foreach ($step in 1..6) {
        $native::Nudge($(if ($step % 2) { 3 } else { -2 }))
        Start-Sleep -Milliseconds 30
    }
    if ($native::WindowFromPoint($point) -ne $Pane) { throw 'The pane is covered by another window.' }
}
function Check-Focus([string]$Label, [IntPtr]$Window, [IntPtr]$Expected) {
    Wait-State $Label { $native::Focus($Window) -eq $Expected }
    $checks[$Label] = 'pass'
}
# A focus change that must not happen needs time to show up.
function Check-Keeps([string]$Label, [IntPtr]$Window, [IntPtr]$Expected) {
    Start-Sleep -Milliseconds 400
    $actual = $native::Focus($Window)
    if ($actual -ne $Expected) { throw "Focus moved from $Expected to ${actual}: $Label" }
    $checks[$Label] = 'pass'
}
# Windows refuses SetForegroundWindow while the user works in another window.
# Then click the pane, as a user would; Move-Over has checked that the pointer
# is over it and nothing else.
function Set-Foreground([IntPtr]$Window, [IntPtr]$Pane) {
    $null = $native::SetForegroundWindow($Window)
    Start-Sleep -Milliseconds 300
    if ($native::GetForegroundWindow() -ne $Window) {
        Move-Over $Pane
        $native::Click()
        $script:clicks++
    }
    Wait-State 'foreground window' { $native::GetForegroundWindow() -eq $Window }
}
$config = Join-Path $state 'config'
function Set-Config([string]$Follow, [string]$Interactivity) {
    [IO.File]::WriteAllText($config, (@(
        'command = direct:cmd.exe /D /Q'
        'window-width = 80'
        'window-height = 20'
        'window-show-tab-bar = always'
        'confirm-close-surface = false'
        "focus-follows-mouse = $Follow"
        "quick-terminal-keyboard-interactivity = $Interactivity"
        'quick-terminal-autohide = false'
        'quick-terminal-animation-duration = 0'
        'keybind = f2=goto_split:next'
        'keybind = f3=start_search'
        'keybind = f5=new_split:right'
        'keybind = f6=reload_config'
        'keybind = f7=new_window'
        'keybind = f8=toggle_quick_terminal'
    ) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
}
Set-Config 'false' 'on-demand'
$process = $null
$pointer = [GhosttyFocusMouseNative+POINT]::new()
$null = $native::GetCursorPos([ref]$pointer)
try {
    $process = Start-Process -FilePath $exe -PassThru `
        -ArgumentList @('--config-default-files=false', "--config-file=`"$config`"") `
        -RedirectStandardOutput (Join-Path $logs "$name.stdout.log") `
        -RedirectStandardError (Join-Path $logs "$name.stderr.log")
    Wait-State 'test window' { (Get-Windows).Count -eq 1 }
    $window = (Get-Windows)[0]
    $null = $native::SetWindowPos($window, [IntPtr]::new(-1), 0, 0, 0, 0, 0x13)
    Wait-State 'terminal pane' { (Get-Panes $window).Count -eq 1 }
    $left = (Get-Panes $window)[0]
    Send-Key $left 0x74
    Wait-State 'second pane' { (Get-Panes $window).Count -eq 2 }
    $right = @((Get-Panes $window) | Where-Object { $_ -ne $left })[0]
    Set-Foreground $window $right
    Check-Focus 'split focuses the new pane' $window $right

    Move-Over $left
    Check-Keeps 'off: hover does not move focus' $window $right

    Set-Config 'true' 'on-demand'
    Send-Key $right 0x75
    Start-Sleep -Milliseconds 700
    Check-Keeps 'reload does not move focus' $window $right
    Move-Over $left
    Check-Focus 'on: hover the dimmed left pane' $window $left
    Move-Over $right
    Check-Focus 'on: hover the dimmed right pane' $window $right

    # The pointer rests on the right pane while a key moves the focus.
    Send-Key $right 0x71
    Check-Focus 'key moves focus' $window $left
    Check-Keeps 'pointer at rest does not take it back' $window $left
    # The first move after the pointer was away is only recorded, and Windows
    # may merge moves, so count the positions it takes. Two are expected.
    $before = [GhosttyFocusMouseNative+POINT]::new()
    $after = [GhosttyFocusMouseNative+POINT]::new()
    $null = $native::GetCursorPos([ref]$before)
    $moves = 0
    while ($native::Focus($window) -ne $right -and $moves -lt 5) {
        $null = $native::SetCursorPos(($before.X + $moves + 1), $before.Y)
        $moves++
        Start-Sleep -Milliseconds 100
    }
    $null = $native::GetCursorPos([ref]$after)
    if ($native::Focus($window) -ne $right) {
        if ($native::WindowFromPoint($after) -ne $right) {
            throw "The pointer left the pane during the check (now at $($after.X),$($after.Y)). Run it again without touching the mouse."
        }
        throw "No focus after $moves moves from $($before.X),$($before.Y) to $($after.X),$($after.Y)"
    }
    $checks['moving the pointer again takes focus'] = 'pass'

    # Typing in the search bar goes on while the pointer moves in its pane.
    Send-Key $right 0x72
    Wait-State 'search focus' { $native::Focus($window) -notin @($left, $right, $zero) }
    $edit = $native::Focus($window)
    Move-Over $right
    Check-Keeps 'search bar keeps focus in its own pane' $window $edit
    Move-Over $left
    Check-Focus 'hover leaves the search bar for another pane' $window $left

    # Another window is in front: its focus stays, and so does the order.
    Send-Key $left 0x76
    Wait-State 'second window' { (Get-Windows).Count -eq 2 }
    $second = @((Get-Windows) | Where-Object { $_ -ne $window })[0]
    Wait-State 'pane of the second window' { (Get-Panes $second).Count -eq 1 }
    $other = (Get-Panes $second)[0]
    $r = $native::Rect($window) -split ',' | ForEach-Object { [int]$_ }
    # Below the first window, so that its panes stay uncovered.
    $null = $native::SetWindowPos($second, $zero, $r[0], ($r[3] - 40), 0, 0, 0x15)
    Set-Foreground $second $other
    Move-Over $left
    Check-Keeps 'background window: left pane' $second $other
    Move-Over $right
    Check-Keeps 'background window: right pane' $second $other
    if ($native::GetForegroundWindow() -ne $second) { throw 'The foreground window changed.' }
    $null = $native::PostMessageW($second, 0x10, [UIntPtr]::Zero, $zero)
    Wait-State 'second window closed' { (Get-Windows).Count -eq 1 }
    Set-Foreground $window $left

    Send-Key $left 0x77
    Wait-State 'quick terminal' { (Get-Windows).Count -eq 2 }
    $quick = @((Get-Windows) | Where-Object { $_ -ne $window })[0]
    Wait-State 'quick pane' { (Get-Panes $quick).Count -eq 1 }
    $quickLeft = (Get-Panes $quick)[0]
    Wait-State 'quick focus' { $native::Focus($quick) -eq $quickLeft }
    Send-Key $quickLeft 0x74
    Wait-State 'quick split' { (Get-Panes $quick).Count -eq 2 }
    $quickRight = @((Get-Panes $quick) | Where-Object { $_ -ne $quickLeft })[0]
    Check-Focus 'quick terminal split' $quick $quickRight
    Move-Over $quickLeft
    Check-Focus 'quick terminal: hover the left pane' $quick $quickLeft
    Wait-State 'quick terminal dimming' {
        $quickPane = $native::Rect($quickRight)
        @($native::Find($process.Id, $dimClass, $zero) | Where-Object { $native::Rect($_) -eq $quickPane }).Count -eq 1
    }
    $checks['quick terminal: the other pane is dimmed'] = 'pass'
    Move-Over $quickRight
    Check-Focus 'quick terminal: hover the right pane' $quick $quickRight

    Set-Config 'true' 'none'
    Send-Key $quickRight 0x75
    # Focus returns to the window that was in front before; wait until it
    # has arrived there, not only left the quick terminal.
    Wait-State 'quick terminal gives up focus' {
        $native::GetForegroundWindow() -eq $window -and $native::Focus($window) -in @($left, $right)
    }
    $kept = $native::Focus($window)
    Move-Over $quickLeft
    Check-Keeps 'quick terminal without keyboard: hover keeps focus' $window $kept

    foreach ($h in (Get-Windows)) { $null = $native::PostMessageW($h, 0x10, [UIntPtr]::Zero, $zero) }
    if (-not $process.WaitForExit(15000)) { throw 'Clean exit timed out' }
    if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
    $checks['clean exit'] = 'pass'
    $result = [ordered]@{
        Executable = $exe
        Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
        Passed = $checks.Count
        ClicksToActivate = $clicks
        MovesToRefocus = $moves
        Checks = $checks
    }
    $result | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logs "$name.json") -Encoding utf8
    $result | ConvertTo-Json
} catch {
    Write-Warning "Passed before the failure: $($checks.Keys -join ', ')"
    Write-Warning "Failure: $($_.Exception.Message)"
    if ($process -and -not $process.HasExited) {
        Write-Warning "Foreground: $($native::GetForegroundWindow())"
        foreach ($h in (Get-Windows)) {
            Write-Warning "Window $h rect=$($native::Rect($h)) focus=$($native::Focus($h)) panes=$(((Get-Panes $h) | ForEach-Object { "$_ [$($native::Rect($_))]" }) -join ' ')"
        }
    }
    throw
} finally {
    $null = $native::SetCursorPos($pointer.X, $pointer.Y)
    if ($process -and -not $process.HasExited) {
        foreach ($h in (Get-Windows)) { $null = $native::PostMessageW($h, 0x10, [UIntPtr]::Zero, $zero) }
        if (-not $process.WaitForExit(5000)) { $process.Kill(); $process.WaitForExit() }
    }
}
