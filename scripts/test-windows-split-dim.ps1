<#
.SYNOPSIS
Checks the split divider color and the dimming of unfocused panes.
.DESCRIPTION
Starts a dedicated Ghostty with split-divider-color, unfocused-split-fill and
unfocused-split-opacity set, then checks the covers of the unfocused panes
after a split, a focus change, zoom, a tab change, a window move, minimize and
restore, and configuration reloads. Pixels are read from the screen, so the
test window stays on top for about half a minute. Saves PNGs and a JSON
result under zig-out/logs. Sends no mouse input and does not use the
clipboard.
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
$dividerClass = $brand.window_class_prefix + 'SplitDivider'
$name = 'split-dim-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$state = Join-Path $root "zig-out/test-fixtures/$name"
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $state, $logs
Add-Type -AssemblyName System.Drawing
if (-not ('GhosttySplitDimNative' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttySplitDimNative {
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int n);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int t,uint f);
    [DllImport("user32.dll")] static extern bool GetLayeredWindowAttributes(IntPtr h,out uint key,out byte alpha,out uint flags);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    static string Class(IntPtr h) { var s=new StringBuilder(256); GetClassNameW(h,s,256); return s.ToString(); }
    public static string Rect(IntPtr h) { RECT r; GetWindowRect(h,out r); return r.L+","+r.T+","+r.R+","+r.B; }
    public static int Alpha(IntPtr h) { uint k,f; byte a; return GetLayeredWindowAttributes(h,out k,out a,out f)?a:-1; }
    public static IntPtr[] Find(uint pid,string cls,IntPtr parent) { var a=new List<IntPtr>(); EnumProc cb=(h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); if(id==pid && Class(h)==cls && IsWindowVisible(h)) a.Add(h); return true; }; if(parent==IntPtr.Zero) EnumWindows(cb,IntPtr.Zero); else EnumChildWindows(parent,cb,IntPtr.Zero); return a.ToArray(); }
}
'@
}
# Screen coordinates must be physical pixels on every monitor.
$null = [GhosttySplitDimNative]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$native = [GhosttySplitDimNative]
$zero = [IntPtr]::Zero

function Wait-State([string]$Description, [scriptblock]$Check) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Check) { return }
        if ($process.HasExited) { throw "Process exited: $Description" }
        Start-Sleep -Milliseconds 50
    } while ($timer.Elapsed.TotalSeconds -lt 10)
    throw "Timed out: $Description"
}
function Send-Key([IntPtr]$Handle, [int]$Code) {
    $null = $native::PostMessageW($Handle, 0x100, [UIntPtr]::new($Code), [IntPtr]::new(1))
    $null = $native::PostMessageW($Handle, 0x101, [UIntPtr]::new($Code), [IntPtr]::new(0xC0000001L))
}
function Get-Panes { , @($native::Find($process.Id, $windowClass, $window)) }
function Get-Covers { , @($native::Find($process.Id, $dimClass, $zero)) }
function Get-Pixel([int]$X, [int]$Y) {
    $bitmap = [Drawing.Bitmap]::new(1, 1)
    try {
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try { $graphics.CopyFromScreen($X, $Y, 0, 0, $bitmap.Size) } finally { $graphics.Dispose() }
        $bitmap.GetPixel(0, 0)
    } finally { $bitmap.Dispose() }
}
function Test-Color($Pixel, [int[]]$Expected) {
    [math]::Abs($Pixel.R - $Expected[0]) -le 3 -and
    [math]::Abs($Pixel.G - $Expected[1]) -le 3 -and
    [math]::Abs($Pixel.B - $Expected[2]) -le 3
}
# The lower middle of a pane holds no text.
function Get-PanePixel([IntPtr]$Pane) {
    $r = $native::Rect($Pane) -split ',' | ForEach-Object { [int]$_ }
    Get-Pixel ([int](($r[0] + $r[2]) / 2)) ([int]($r[1] + ($r[3] - $r[1]) * 0.75))
}
function Save-Capture([string]$Suffix) {
    $r = $native::Rect($window) -split ',' | ForEach-Object { [int]$_ }
    $bitmap = [Drawing.Bitmap]::new(($r[2] - $r[0]), ($r[3] - $r[1]))
    try {
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try { $graphics.CopyFromScreen($r[0], $r[1], 0, 0, $bitmap.Size) } finally { $graphics.Dispose() }
        $bitmap.Save((Join-Path $logs "$name-$Suffix.png"), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $bitmap.Dispose() }
}
$checks = [ordered]@{}
# Exactly the unfocused pane is covered, with the expected color on screen.
function Check-Dimmed([string]$Label, [IntPtr]$Dimmed, [IntPtr]$Focused, [int]$Alpha, [int[]]$Color) {
    Wait-State "$Label cover" {
        $covers = Get-Covers
        $covers.Count -eq 1 -and $native::Rect($covers[0]) -eq $native::Rect($Dimmed) -and
            $native::Alpha($covers[0]) -eq $Alpha
    }
    Wait-State "$Label pixels" {
        (Test-Color (Get-PanePixel $Dimmed) $Color) -and (Test-Color (Get-PanePixel $Focused) @(0, 0, 0))
    }
    $checks[$Label] = 'pass'
}
function Check-Undimmed([string]$Label, [IntPtr]$Pane) {
    Wait-State "$Label has no cover" { (Get-Covers).Count -eq 0 }
    Wait-State "$Label pixels" { Test-Color (Get-PanePixel $Pane) @(0, 0, 0) }
    $checks[$Label] = 'pass'
}
function Check-Divider([string]$Label, [int[]]$Color) {
    Wait-State "$Label color" {
        $dividers = @($native::Find($process.Id, $dividerClass, $zero))
        if ($dividers.Count -ne 1) { return $false }
        $r = $native::Rect($dividers[0]) -split ',' | ForEach-Object { [int]$_ }
        Test-Color (Get-Pixel $r[0] ([int](($r[1] + $r[3]) / 2))) $Color
    }
    $checks[$Label] = 'pass'
}
$config = Join-Path $state 'config'
function Set-Config([string]$Opacity, [string]$Fill, [string]$Divider) {
    [IO.File]::WriteAllText($config, (@(
        'command = direct:cmd.exe /D /Q'
        'background = #000000'
        'foreground = #ffffff'
        'window-width = 90'
        'window-height = 24'
        'window-show-tab-bar = always'
        'confirm-close-surface = false'
        "unfocused-split-opacity = $Opacity"
        "unfocused-split-fill = $Fill"
        "split-divider-color = $Divider"
        'keybind = f2=goto_split:next'
        'keybind = f3=toggle_split_zoom'
        'keybind = f4=new_tab'
        'keybind = f5=new_split:right'
        'keybind = f6=reload_config'
        'keybind = f7=previous_tab'
    ) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
}
Set-Config '0.6' '#ffffff' '#ff8000'
$process = $null
$window = $zero
try {
    $process = Start-Process -FilePath $exe -PassThru `
        -ArgumentList @('--config-default-files=false', "--config-file=`"$config`"") `
        -RedirectStandardOutput (Join-Path $logs "$name.stdout.log") `
        -RedirectStandardError (Join-Path $logs "$name.stderr.log")
    Wait-State 'test window' { @($native::Find($process.Id, $windowClass, $zero)).Count -eq 1 }
    $window = $native::Find($process.Id, $windowClass, $zero)[0]
    $null = $native::SetWindowPos($window, [IntPtr]::new(-1), 0, 0, 0, 0, 0x13)
    $null = $native::SetForegroundWindow($window)
    Wait-State 'terminal pane' { (Get-Panes).Count -eq 1 }
    $left = (Get-Panes)[0]
    Check-Undimmed 'single pane' $left

    Send-Key $left 0x74
    Wait-State 'second pane' { (Get-Panes).Count -eq 2 }
    $right = @((Get-Panes) | Where-Object { $_ -ne $left })[0]
    Check-Dimmed 'after split' $left $right 102 @(102, 102, 102)
    Check-Divider 'divider' @(255, 128, 0)
    Save-Capture 'split'

    Send-Key $right 0x71
    Check-Dimmed 'after focus change' $right $left 102 @(102, 102, 102)
    Save-Capture 'focus'

    Send-Key $left 0x72
    Wait-State 'zoomed pane' { (Get-Panes).Count -eq 1 }
    Check-Undimmed 'zoomed' $left
    Send-Key $left 0x72
    Wait-State 'unzoomed panes' { (Get-Panes).Count -eq 2 }
    Check-Dimmed 'after zoom' $right $left 102 @(102, 102, 102)

    Send-Key $left 0x73
    Wait-State 'new tab' { (Get-Panes).Count -eq 1 -and (Get-Panes)[0] -notin @($left, $right) }
    $tab = (Get-Panes)[0]
    Check-Undimmed 'other tab' $tab
    Send-Key $tab 0x76
    Wait-State 'split tab' { (Get-Panes).Count -eq 2 }
    Check-Dimmed 'back to the split tab' $right $left 102 @(102, 102, 102)

    $before = $native::Rect($window) -split ',' | ForEach-Object { [int]$_ }
    $null = $native::SetWindowPos($window, $zero, ($before[0] + 40), ($before[1] + 30), 0, 0, 0x15)
    Check-Dimmed 'after move' $right $left 102 @(102, 102, 102)

    $null = $native::ShowWindow($window, 6)
    Wait-State 'covers hidden while minimized' { (Get-Covers).Count -eq 0 }
    $checks['minimized'] = 'pass'
    $null = $native::ShowWindow($window, 9)
    Check-Dimmed 'after restore' $right $left 102 @(102, 102, 102)

    Set-Config '0.8' '#0000ff' '#00ff00'
    Send-Key $left 0x75
    Check-Dimmed 'reloaded fill and opacity' $right $left 51 @(0, 0, 51)
    Check-Divider 'reloaded divider' @(0, 255, 0)
    Save-Capture 'reload'

    Set-Config '1' '#0000ff' '#00ff00'
    Send-Key $left 0x75
    Check-Undimmed 'opacity 1' $right

    $null = $native::PostMessageW($window, 0x10, [UIntPtr]::Zero, $zero)
    if (-not $process.WaitForExit(15000)) { throw 'Clean exit timed out' }
    if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
    $checks['clean exit'] = 'pass'
    $result = [ordered]@{
        Executable = $exe
        Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
        Passed = $checks.Count
        Checks = $checks
        ScreenshotPrefix = (Join-Path $logs $name)
    }
    $result | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logs "$name.json") -Encoding utf8
    [pscustomobject]$result
} catch {
    Write-Warning "Passed before the failure: $($checks.Keys -join ', ')"
    if ($process -and -not $process.HasExited -and $window -ne $zero) {
        Write-Warning ("Covers: " + (((Get-Covers) | ForEach-Object { "$($native::Rect($_)) alpha=$($native::Alpha($_))" }) -join '; '))
        Write-Warning ("Panes: " + (((Get-Panes) | ForEach-Object { "$($native::Rect($_)) pixel=$(Get-PanePixel $_)" }) -join '; '))
        Save-Capture 'failure'
    }
    throw
} finally {
    if ($process -and -not $process.HasExited) {
        foreach ($h in $native::Find($process.Id, $windowClass, $zero)) {
            $null = $native::PostMessageW($h, 0x10, [UIntPtr]::Zero, $zero)
        }
        if (-not $process.WaitForExit(5000)) { $process.Kill(); $process.WaitForExit() }
    }
}
