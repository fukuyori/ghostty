<#
.SYNOPSIS
Checks resize-overlay, resize-overlay-position and resize-overlay-duration.
.DESCRIPTION
Starts a dedicated Ghostty, resizes its window and compares the label over
each pane: its text, position, time on screen and pixels, with splits, tabs,
the search bar and a window move. A second start checks `always`. The test
window stays on top for about fifteen seconds. Saves PNGs and a JSON result
under zig-out/logs. Sends no mouse input and does not use the clipboard.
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
$name = 'resize-overlay-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$state = Join-Path $root "zig-out/test-fixtures/$name"
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $state, $logs
Add-Type -AssemblyName System.Drawing
if (-not ('GhosttyResizeOverlayNative' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttyResizeOverlayNative {
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int t,uint f);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    public static int[] Rect(IntPtr h) { RECT r; GetWindowRect(h,out r); return new[]{r.L,r.T,r.R,r.B}; }
    public static string Text(IntPtr h) { var s=new StringBuilder(64); GetWindowTextW(h,s,64); return s.ToString(); }
    public static IntPtr[] Find(uint pid,string cls,IntPtr parent) { var a=new List<IntPtr>(); EnumProc cb=(h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); var s=new StringBuilder(256); GetClassNameW(h,s,256); if(id==pid && s.ToString()==cls && IsWindowVisible(h)) a.Add(h); return true; }; if(parent==IntPtr.Zero) EnumWindows(cb,IntPtr.Zero); else EnumChildWindows(parent,cb,IntPtr.Zero); return a.ToArray(); }
}
"@
}
# Screen coordinates must be physical pixels on every monitor.
$null = [GhosttyResizeOverlayNative]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$native = [GhosttyResizeOverlayNative]
$zero = [IntPtr]::Zero
$checks = [ordered]@{}

function Wait-State([string]$Description, [scriptblock]$Check, [double]$Seconds = 5) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Check) { return }
        if ($process.HasExited) { throw "Process exited: $Description" }
        Start-Sleep -Milliseconds 15
    } while ($timer.Elapsed.TotalSeconds -lt $Seconds)
    throw "Timed out: $Description"
}
function Get-Panes { , @($native::Find($process.Id, $windowClass, $window)) }
function Get-Overlays { , @($native::Find($process.Id, $overlayClass, $zero)) }
function Send-FunctionKey([IntPtr]$Pane, [int]$Number) {
    $key = [UIntPtr]::new(0x6F + $Number)
    $null = $native::PostMessageW($Pane, 0x100, $key, [IntPtr]::new(1))
    $null = $native::PostMessageW($Pane, 0x101, $key, [IntPtr]::new(0xC0000001L))
}
function Resize-Window([int]$Width, [int]$Height) {
    $null = $native::SetWindowPos($window, $zero, 0, 0, $Width, $Height, 0x16)
}
function Assert-None([string]$Label, [int]$Milliseconds = 400) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while ($timer.ElapsedMilliseconds -lt $Milliseconds) {
        $shown = Get-Overlays
        if ($shown.Count) { throw "$Label`: unexpected label '$($native::Text($shown[0]))' after $($timer.ElapsedMilliseconds) ms" }
        Start-Sleep -Milliseconds 15
    }
    $checks[$Label] = 'none'
}
function Wait-Gone { Wait-State 'the label disappears' { (Get-Overlays).Count -eq 0 } }
function Save-Capture([string]$Suffix) {
    $r = $native::Rect($window)
    $bitmap = [Drawing.Bitmap]::new(($r[2] - $r[0]), ($r[3] - $r[1]))
    try {
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try { $graphics.CopyFromScreen($r[0], $r[1], 0, 0, $bitmap.Size) } finally { $graphics.Dispose() }
        $bitmap.Save((Join-Path $logs "$name-$Suffix.png"), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $bitmap.Dispose() }
}
# A point of the label left of its text shows the terminal background.
function Test-LabelPixel([IntPtr]$Overlay) {
    $r = $native::Rect($Overlay)
    $bitmap = [Drawing.Bitmap]::new(1, 1)
    try {
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try { $graphics.CopyFromScreen($r[0] + 5, [int](($r[1] + $r[3]) / 2), 0, 0, $bitmap.Size) } finally { $graphics.Dispose() }
        $pixel = $bitmap.GetPixel(0, 0)
        [math]::Abs($pixel.R - 32) -le 3 -and [math]::Abs($pixel.G - 64) -le 3 -and [math]::Abs($pixel.B - 96) -le 3
    } finally { $bitmap.Dispose() }
}
function Test-Placement([IntPtr]$Overlay, [IntPtr]$Pane, [string]$Position) {
    $o = $native::Rect($Overlay)
    $p = $native::Rect($Pane)
    $near = 24
    $middleX = [math]::Abs(($o[0] + $o[2]) - ($p[0] + $p[2])) -le 2
    $middleY = [math]::Abs(($o[1] + $o[3]) - ($p[1] + $p[3])) -le 2
    $left = $o[0] -ge $p[0] -and $o[0] -le $p[0] + $near
    $top = $o[1] -ge $p[1] -and $o[1] -le $p[1] + $near
    $right = $o[2] -le $p[2] -and $o[2] -ge $p[2] - $near
    $bottom = $o[3] -le $p[3] -and $o[3] -ge $p[3] - $near
    switch ($Position) {
        'center' { $middleX -and $middleY }
        'top-left' { $top -and $left }
        'top-center' { $top -and $middleX }
        'top-right' { $top -and $right }
        'bottom-left' { $bottom -and $left }
        'bottom-center' { $bottom -and $middleX }
        'bottom-right' { $bottom -and $right }
    }
}
$config = Join-Path $state 'config'
function Set-Config([string]$Mode, [string]$Position, [string]$Duration) {
    [IO.File]::WriteAllText($config, (@(
        'command = direct:cmd.exe /D /Q'
        'background = #204060'
        'foreground = #ffffff'
        'unfocused-split-fill = #ffffff'
        'unfocused-split-opacity = 0.4'
        'window-width = 90'
        'window-height = 24'
        'window-show-tab-bar = always'
        'window-save-state = never'
        'confirm-close-surface = false'
        "resize-overlay = $Mode"
        "resize-overlay-position = $Position"
        "resize-overlay-duration = $Duration"
        'keybind = f1=reset_window_size'
        'keybind = f2=new_split:right'
        'keybind = f3=start_search'
        'keybind = f4=new_tab'
        'keybind = f5=reload_config'
    ) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
}
function Update-Config([string]$Mode, [string]$Position, [string]$Duration) {
    Set-Config $Mode $Position $Duration
    Send-FunctionKey (Get-Panes)[0] 5
    Start-Sleep -Milliseconds 250
}
function Start-Window([string]$Suffix) {
    $script:process = Start-Process -FilePath $exe -PassThru `
        -ArgumentList @('--config-default-files=false', "--config-file=`"$config`"") `
        -RedirectStandardOutput (Join-Path $logs "$name-$Suffix.stdout.log") `
        -RedirectStandardError (Join-Path $logs "$name-$Suffix.stderr.log")
    Wait-State 'test window' { @($native::Find($process.Id, $windowClass, $zero)).Count -eq 1 } 10
    $script:window = $native::Find($process.Id, $windowClass, $zero)[0]
}
function Close-Window {
    $null = $native::PostMessageW($window, 0x10, [UIntPtr]::Zero, $zero)
    if (-not $process.WaitForExit(10000)) { throw 'Clean exit timed out' }
    if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
}

$process = $null
$window = $zero
try {
    Set-Config 'after-first' 'center' '500ms'
    Start-Window 'first'
    Assert-None 'after-first: no label at startup' 700
    $null = $native::SetWindowPos($window, [IntPtr]::new(-1), 0, 0, 0, 0, 0x13)
    $null = $native::SetForegroundWindow($window)
    $foreground = $native::GetForegroundWindow()
    $first = (Get-Panes)[0]

    Resize-Window 1100 700
    Wait-State 'label after a resize' { (Get-Overlays).Count -eq 1 }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    Wait-State 'label pixels' { Test-LabelPixel (Get-Overlays)[0] } 0.4
    Save-Capture 'resize'
    Wait-Gone
    $elapsed = $timer.ElapsedMilliseconds
    if ($elapsed -lt 350 -or $elapsed -gt 1500) { throw "The label stayed for $elapsed ms instead of 500 ms" }
    $checks['duration 500ms'] = "$elapsed ms"
    if ($native::GetForegroundWindow() -ne $foreground) { throw 'The label changed the foreground window' }
    $checks['the label takes no focus'] = 'pass'

    Send-FunctionKey $first 1
    Wait-State 'label with the configured grid' {
        $shown = Get-Overlays
        $shown.Count -eq 1 -and $native::Text($shown[0]) -eq '90 x 24'
    }
    $checks['grid size'] = '90 x 24'

    # Hold the label long enough to look at it without racing the timer.
    $width = 1000
    foreach ($position in 'center', 'top-left', 'top-center', 'top-right', 'bottom-left', 'bottom-center', 'bottom-right') {
        Update-Config 'after-first' $position '10s'
        $width += 20
        Resize-Window $width 640
        Wait-State "position $position" {
            $shown = Get-Overlays
            $shown.Count -eq 1 -and (Test-Placement $shown[0] $first $position)
        }
        $checks["position $position"] = $native::Text((Get-Overlays)[0])
    }

    $r = $native::Rect($window)
    $null = $native::SetWindowPos($window, $zero, $r[0] + 60, $r[1] + 40, 0, 0, 0x15)
    Wait-State 'the label follows a move' { Test-Placement (Get-Overlays)[0] $first 'bottom-right' }
    $checks['the label follows a move'] = 'pass'

    Send-FunctionKey $first 4
    Wait-State 'new tab' { (Get-Panes).Count -eq 1 -and (Get-Panes)[0] -ne $first }
    Wait-State 'the label leaves with its tab' { (Get-Overlays).Count -eq 0 }
    $checks['the label leaves with its tab'] = 'pass'
    Assert-None 'after-first: no label in a new tab'

    # The left pane is resized and dimmed; the new pane is only created.
    Update-Config 'after-first' 'center' '10s'
    $left = (Get-Panes)[0]
    Send-FunctionKey $left 2
    Wait-State 'split' { (Get-Panes).Count -eq 2 }
    Wait-State 'label over the resized pane' {
        $shown = Get-Overlays
        $shown.Count -eq 1 -and (Test-Placement $shown[0] $left 'center')
    }
    Wait-State 'the label is not dimmed' { Test-LabelPixel (Get-Overlays)[0] }
    $checks['split: label over the resized pane only, not dimmed'] = $native::Text((Get-Overlays)[0])
    Save-Capture 'split'
    Start-Sleep -Milliseconds 300
    Resize-Window 1200 760
    Wait-State 'a label for each pane' {
        $shown = Get-Overlays
        $shown.Count -eq 2 -and @($shown | Where-Object { Test-LabelPixel $_ }).Count -eq 2
    }
    $checks['a label for each resized pane'] = ((Get-Overlays) | ForEach-Object { $native::Text($_) }) -join ', '
    Save-Capture 'panes'

    # A long label must not outlive the setting that removes it.
    Update-Config 'never' 'center' '100ms'
    Resize-Window 1000 600
    Wait-Gone
    Resize-Window 1040 620
    Assert-None 'never'
    Update-Config 'after-first' 'center' '10s'
    Send-FunctionKey (Get-Panes)[0] 3
    Assert-None 'the search bar is not a resize'
    Resize-Window 1100 660
    Wait-State 'labels before the exit' { (Get-Overlays).Count -eq 2 }
    Close-Window
    $checks['clean exit with labels shown'] = 'pass'

    Set-Config 'always' 'center' '10s'
    Start-Window 'always'
    Wait-State 'always: label at startup' {
        $shown = Get-Overlays
        $shown.Count -eq 1 -and $native::Text($shown[0]) -eq '90 x 24'
    }
    $checks['always: label at startup'] = '90 x 24'
    Close-Window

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
    if ($process -and -not $process.HasExited -and $window -ne $zero) {
        Write-Warning ('Labels: ' + (((Get-Overlays) | ForEach-Object { "$($native::Text($_)) at $($native::Rect($_) -join ',')" }) -join '; '))
        Write-Warning ('Panes: ' + (((Get-Panes) | ForEach-Object { $native::Rect($_) -join ',' }) -join '; '))
        Save-Capture 'failure'
    }
    throw
} finally {
    if ($process -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
}
