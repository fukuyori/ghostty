<#
.SYNOPSIS
Checks drag-handle: panes of a tab are rearranged by dragging their handle.
.DESCRIPTION
Starts a dedicated Ghostty, moves the real pointer with SendInput and compares
the places of the panes. Covers when the handle is shown, the marked half of
the target, moves to each side, nested splits, drops that change nothing,
Escape, a zoomed pane, a pane that closes during its drag, and the values
always and never. Takes about half a minute and puts the pointer back
afterwards; do not touch the mouse or keyboard meanwhile. Does not use the
clipboard. Saves a JSON result and two captures under zig-out/logs.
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
$handleClass = $brand.window_class_prefix + 'PaneDragHandle'
$targetClass = $brand.window_class_prefix + 'PaneDropTarget'
$name = 'pane-drag-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$state = Join-Path $root "zig-out/test-fixtures/$name"
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $state, $logs
if (-not ('GhosttyPaneDragNative' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttyPaneDragNative {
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
    public static void Button(bool down) { bool swap=GetSystemMetrics(23)!=0; uint f=down?(swap?8u:2u):(swap?16u:4u); var a=new[]{new INPUT { Mouse=new MI { Flags=f } }}; if(SendInput(1,a,Marshal.SizeOf(typeof(INPUT)))!=1) throw new Exception("SendInput failed"); }
    [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
    // Relative motion, which Windows reports as real input.
    public static void Nudge(int dx) { var a=new[]{new INPUT { Mouse=new MI { X=dx, Flags=1 } }}; if(SendInput(1,a,Marshal.SizeOf(typeof(INPUT)))!=1) throw new Exception("SendInput failed"); }
}
'@
}
$null = [GhosttyPaneDragNative]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$native = [GhosttyPaneDragNative]
$zero = [IntPtr]::Zero
$checks = [ordered]@{}

function Wait-State([string]$Description, [scriptblock]$Check, [double]$Seconds = 5) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Check) { return }
        if ($process.HasExited) { throw "Process exited with $($process.ExitCode): $Description" }
        Start-Sleep -Milliseconds 30
    } while ($timer.Elapsed.TotalSeconds -lt $Seconds)
    throw "Timed out: $Description"
}
function Send-Key([IntPtr]$Handle, [int]$Code) {
    $null = $native::PostMessageW($Handle, 0x100, [UIntPtr]::new($Code), [IntPtr]::new(1))
    $null = $native::PostMessageW($Handle, 0x101, [UIntPtr]::new($Code), [IntPtr]::new(0xC0000001L))
}
function Find-All([string]$Class) { , @($native::Find($process.Id, $Class, $zero)) }
function Get-Panes { , @($native::Find($process.Id, $windowClass, $window)) }
function Get-Rect([IntPtr]$Handle) { , @($native::Rect($Handle) -split ',' | ForEach-Object { [int]$_ }) }
# The position of a pane as fractions of the area that all panes fill.
function Get-Place([IntPtr]$Pane) {
    $r = Get-Rect $Pane
    (0..3 | ForEach-Object { [Math]::Round(($r[$_] - $area[$_ % 2]) / $area[2 + $_ % 2] * 20) / 20 }) -join ' '
}
function Test-Layout([hashtable]$Expected) {
    foreach ($pane in $Expected.Keys) { if ((Get-Place $pane) -ne $Expected[$pane]) { return $false } }
    $true
}
function Get-Layout { ((Get-Panes) | ForEach-Object { "$_=[$(Get-Place $_)]" }) -join ' ' }
function Move-To([int]$X, [int]$Y) {
    $null = $native::SetCursorPos($X, $Y)
    foreach ($step in 1, -1) { $native::Nudge($step); Start-Sleep -Milliseconds 25 }
}
# A point given as fractions of a pane.
function Move-In([IntPtr]$Pane, [double]$X, [double]$Y) {
    $r = Get-Rect $Pane
    Move-To ([int]($r[0] + ($r[2] - $r[0]) * $X)) ([int]($r[1] + ($r[3] - $r[1]) * $Y))
}
function Assert-NoHandle([string]$Label) {
    Start-Sleep -Milliseconds 250
    if ((Find-All $handleClass).Count) { throw "A handle is visible: $Label" }
    $checks[$Label] = 'pass'
}
function Show-Handle([IntPtr]$Pane) {
    Move-In $Pane 0.5 0.12
    Wait-State 'handle' { (Find-All $handleClass).Count -eq 1 }
    $handle = (Find-All $handleClass)[0]
    $h = Get-Rect $handle
    $p = Get-Rect $Pane
    $scale = $native::GetDpiForWindow($window) / 96
    if ($h[1] -ne $p[1] -or [Math]::Abs(($h[0] + $h[2]) - ($p[0] + $p[2])) -gt 2 -or
        [Math]::Abs(($h[2] - $h[0]) - 80 * $scale) -gt 1 -or [Math]::Abs(($h[3] - $h[1]) - 12 * $scale) -gt 1) {
        throw "The handle [$h] is not centered at the top of [$p]"
    }
    $handle
}
function Start-Drag([IntPtr]$Pane) {
    $h = Get-Rect (Show-Handle $Pane)
    Move-To ([int](($h[0] + $h[2]) / 2)) ([int](($h[1] + $h[3]) / 2))
    $native::Button($true)
    $script:down = $true
    Start-Sleep -Milliseconds 60
}
function Stop-Drag {
    $native::Button($false)
    $script:down = $false
    Wait-State 'target mark removed' { (Find-All $targetClass).Count -eq 0 }
}
function Assert-Target([IntPtr]$Pane, [string]$Edge) {
    $p = Get-Rect $Pane
    $x = $p[0] + [Math]::Floor(($p[2] - $p[0]) / 2)
    $y = $p[1] + [Math]::Floor(($p[3] - $p[1]) / 2)
    switch ($Edge) { 'left' { $p[2] = $x } 'right' { $p[0] = $x } 'up' { $p[3] = $y } 'down' { $p[1] = $y } }
    $script:expected = $p -join ','
    Wait-State "mark on the $Edge half" {
        $marks = Find-All $targetClass
        $marks.Count -eq 1 -and $native::Rect($marks[0]) -eq $script:expected
    }
}
$spots = @{ left = @(0.1, 0.5); right = @(0.9, 0.5); up = @(0.5, 0.15); down = @(0.5, 0.9) }
function Move-Pane([string]$Label, [IntPtr]$Pane, [IntPtr]$Target, [string]$Edge, [hashtable]$Expected, [string]$Capture = '') {
    Start-Drag $Pane
    Move-In $Target $spots[$Edge][0] $spots[$Edge][1]
    Assert-Target $Target $Edge
    if ($Capture) { Save-Capture $Capture }
    Stop-Drag
    try { Wait-State $Label { Test-Layout $Expected } } catch { throw "$($_.Exception.Message): $(Get-Layout)" }
    Wait-State "$Label`: focus" { $native::Focus($window) -eq $Pane }
    $checks[$Label] = 'pass'
}
function Assert-Unchanged([string]$Label, [string]$Before) {
    Start-Sleep -Milliseconds 250
    if ((Get-Layout) -ne $Before) { throw "The layout changed: $Label" }
    $checks[$Label] = 'pass'
}
Add-Type -AssemblyName System.Drawing
function Save-Capture([string]$Suffix) {
    $r = Get-Rect $window
    $bitmap = [Drawing.Bitmap]::new($r[2] - $r[0], $r[3] - $r[1])
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    try {
        Start-Sleep -Milliseconds 100
        $graphics.CopyFromScreen($r[0], $r[1], 0, 0, $bitmap.Size)
        $bitmap.Save((Join-Path $logs "$name-$Suffix.png"))
    } finally { $graphics.Dispose(); $bitmap.Dispose() }
}
$config = Join-Path $state 'config'
function Set-Config([string]$Handle) {
    [IO.File]::WriteAllText($config, (@(
        'command = direct:cmd.exe /D /Q'
        'window-width = 90'
        'window-height = 26'
        'window-save-state = never'
        'window-show-tab-bar = always'
        'confirm-close-surface = false'
        "drag-handle = $Handle"
        'keybind = f3=toggle_split_zoom'
        'keybind = f4=close_surface'
        'keybind = f5=new_split:right'
        'keybind = f6=reload_config'
    ) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
}
Set-Config 'auto'
$process = $null
$down = $false
$pointer = [GhosttyPaneDragNative+POINT]::new()
$null = $native::GetCursorPos([ref]$pointer)
try {
    $process = Start-Process -FilePath $exe -PassThru `
        -ArgumentList @('--config-default-files=false', "--config-file=`"$config`"") `
        -RedirectStandardOutput (Join-Path $logs "$name.stdout.log") `
        -RedirectStandardError (Join-Path $logs "$name.stderr.log")
    $null = $process.Handle
    Wait-State 'test window' { (Find-All $windowClass).Count -eq 1 } 15
    $window = (Find-All $windowClass)[0]
    $null = $native::SetWindowPos($window, [IntPtr]::new(-1), 0, 0, 0, 0, 0x13)
    Wait-State 'terminal pane' { (Get-Panes).Count -eq 1 }
    $a = (Get-Panes)[0]
    $r = Get-Rect $a
    $area = @($r[0], $r[1], ($r[2] - $r[0]), ($r[3] - $r[1]))
    Move-In $a 0.5 0.6
    $native::Click()
    Wait-State 'foreground window' { $native::GetForegroundWindow() -eq $window }
    Move-In $a 0.5 0.05
    Assert-NoHandle 'auto: no handle with one pane'

    Send-Key $a 0x74
    Wait-State 'second pane' { (Get-Panes).Count -eq 2 }
    $b = @((Get-Panes) | Where-Object { $_ -ne $a })[0]
    Wait-State 'side by side' { Test-Layout @{ $a = '0 0 0.5 1'; $b = '0.5 0 1 1' } }
    Move-In $a 0.5 0.6
    Assert-NoHandle 'auto: no handle away from the top'
    $null = Show-Handle $a
    $null = Show-Handle $b
    $checks['auto: handle at the top of the pane under the pointer'] = 'pass'

    Move-Pane 'swap: left pane to the right side' $a $b 'right' @{ $b = '0 0 0.5 1'; $a = '0.5 0 1 1' } 'drag'
    Move-Pane 'below the other pane' $b $a 'down' @{ $a = '0 0 1 0.5'; $b = '0 0.5 1 1' }
    Move-Pane 'above the other pane' $b $a 'up' @{ $b = '0 0 1 0.5'; $a = '0 0.5 1 1' }
    Move-Pane 'left of the other pane' $a $b 'left' @{ $a = '0 0 0.5 1'; $b = '0.5 0 1 1' }

    Send-Key $b 0x74
    Wait-State 'third pane' { (Get-Panes).Count -eq 3 }
    $c = @((Get-Panes) | Where-Object { $_ -notin $a, $b })[0]
    Wait-State 'three columns' { Test-Layout @{ $a = '0 0 0.5 1'; $b = '0.5 0 0.75 1'; $c = '0.75 0 1 1' } }
    Move-Pane 'nested: into the first column' $c $a 'down' @{ $a = '0 0 0.5 0.5'; $c = '0 0.5 0.5 1'; $b = '0.5 0 1 1' }
    Move-Pane 'nested: across the tree' $a $b 'up' @{ $c = '0 0 0.5 1'; $a = '0.5 0 1 0.5'; $b = '0.5 0.5 1 1' }

    # Dimming follows the panes: all but the moved one are covered.
    Wait-State 'dimmed panes' {
        $dims = @((Find-All $dimClass) | ForEach-Object { $native::Rect($_) } | Sort-Object)
        ($dims -join ' ') -eq ((@($b, $c | ForEach-Object { $native::Rect($_) }) | Sort-Object) -join ' ')
    }
    $checks['the other panes are dimmed'] = 'pass'

    # Press, move and release faster than the messages are handled.
    foreach ($round in 1..3) {
        foreach ($edge in 'down', 'up') {
            $h = Get-Rect (Show-Handle $a)
            Move-To ([int](($h[0] + $h[2]) / 2)) ([int](($h[1] + $h[3]) / 2))
            $r = Get-Rect $b
            $native::Button($true)
            $script:down = $true
            $null = $native::SetCursorPos([int](($r[0] + $r[2]) / 2), [int]($r[1] + ($r[3] - $r[1]) * $spots[$edge][1]))
            $native::Button($false)
            $script:down = $false
            $order = if ($edge -eq 'down') { $b, $a } else { $a, $b }
            Wait-State "flick $edge" { Test-Layout @{ $c = '0 0 0.5 1'; $order[0] = '0.5 0 1 0.5'; $order[1] = '0.5 0.5 1 1' } }
        }
    }
    $checks['a flick moves the pane'] = 'pass'

    $before = Get-Layout
    Start-Drag $a
    Move-In $a 0.5 0.7
    if ((Find-All $targetClass).Count) { throw 'The dragged pane is marked as a target.' }
    Stop-Drag
    Assert-Unchanged 'drop on the pane itself changes nothing' $before
    Start-Drag $a
    Move-In $b 0.9 0.5
    Assert-Target $b 'right'
    $w = Get-Rect $window
    Move-To ([int](($w[0] + $w[2]) / 2)) ($w[1] + 12)
    Wait-State 'mark removed over the title bar' { (Find-All $targetClass).Count -eq 0 }
    Stop-Drag
    Assert-Unchanged 'drop outside the panes changes nothing' $before
    Start-Drag $a
    Move-In $b 0.9 0.5
    Assert-Target $b 'right'
    Send-Key $a 0x1B
    Wait-State 'mark removed by Escape' { (Find-All $targetClass).Count -eq 0 }
    Stop-Drag
    Assert-Unchanged 'Escape cancels the drag' $before
    # A click without a drag only focuses the pane.
    $h = Get-Rect (Show-Handle $c)
    Move-To ([int](($h[0] + $h[2]) / 2)) ([int](($h[1] + $h[3]) / 2))
    $native::Click()
    Wait-State 'click focuses the pane' { $native::Focus($window) -eq $c }
    Assert-Unchanged 'a click on the handle focuses its pane' $before

    Send-Key $c 0x72
    Wait-State 'zoomed' { Test-Layout @{ $c = '0 0 1 1' } }
    Move-In $c 0.5 0.05
    Assert-NoHandle 'auto: no handle while a pane is zoomed'
    Send-Key $c 0x72
    Wait-State 'zoom ended' { (Get-Layout) -eq $before }

    Set-Config 'never'
    Send-Key $c 0x75
    Start-Sleep -Milliseconds 500
    Move-In $c 0.5 0.1
    Assert-NoHandle 'never: no handle'

    Set-Config 'always'
    Move-In $c 0.5 0.7
    Send-Key $c 0x75
    Wait-State 'always: a handle on each pane' { (Find-All $handleClass).Count -eq 3 }
    $checks['always: a handle on each pane'] = 'pass'
    Save-Capture 'always'

    # The pane under the pointer closes while it is dragged.
    Set-Config 'auto'
    Send-Key $c 0x75
    Wait-State 'auto again' { (Find-All $handleClass).Count -eq 0 }
    Start-Drag $a
    Move-In $c 0.1 0.5
    Assert-Target $c 'left'
    Send-Key $a 0x73
    Wait-State 'dragged pane closed' { (Get-Panes).Count -eq 2 -and (Find-All $targetClass).Count -eq 0 }
    Stop-Drag
    Wait-State 'remaining panes' { Test-Layout @{ $c = '0 0 0.5 1'; $b = '0.5 0 1 1' } }
    $checks['closing the dragged pane ends the drag'] = 'pass'
    Move-Pane 'drag again after that' $b $c 'left' @{ $b = '0 0 0.5 1'; $c = '0.5 0 1 1' }

    $null = $native::PostMessageW($window, 0x10, [UIntPtr]::Zero, $zero)
    if (-not $process.WaitForExit(15000)) { throw 'Clean exit timed out' }
    if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
    $checks['clean exit'] = 'pass'
    $result = [ordered]@{
        Executable = $exe
        Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
        Passed = $checks.Count
        Checks = $checks
    }
    $result | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logs "$name.json") -Encoding utf8
    $result | ConvertTo-Json
} catch {
    Write-Warning "Passed before the failure: $($checks.Keys -join ', ')"
    if ($process -and -not $process.HasExited) { Write-Warning "Layout: $(Get-Layout)"
        $at = [GhosttyPaneDragNative+POINT]::new()
        $null = $native::GetCursorPos([ref]$at)
        Write-Warning "Pointer: $($at.X),$($at.Y) over $($native::WindowFromPoint($at)); foreground $($native::GetForegroundWindow()) of $window; button held $down"
        foreach ($class in $handleClass, $targetClass) {
            Write-Warning "${class}: $(((Find-All $class) | ForEach-Object { "$_ [$($native::Rect($_))]" }) -join ' ')"
        }
        Save-Capture 'failure'
    }
    throw
} finally {
    if ($down) { $native::Button($false) }
    $null = $native::SetCursorPos($pointer.X, $pointer.Y)
    if ($process -and -not $process.HasExited) {
        foreach ($h in (Find-All $windowClass)) { $null = $native::PostMessageW($h, 0x10, [UIntPtr]::Zero, $zero) }
        if (-not $process.WaitForExit(5000)) { $process.Kill(); $process.WaitForExit() }
    }
}
