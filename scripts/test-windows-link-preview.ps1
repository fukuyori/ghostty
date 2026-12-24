<#
.SYNOPSIS
Checks link-previews: the target of the link under the pointer.
.DESCRIPTION
Starts a dedicated Ghostty that prints links, holds Ctrl, moves the real
pointer over them and compares the label: its text, position and pixels. The
test window stays on top for about fifteen seconds; do not use the mouse or
the keyboard meanwhile. The pointer returns to its place. Does not click and
does not use the clipboard. Saves PNGs and a JSON result under zig-out/logs.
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
$labelClass = $brand.window_class_prefix + 'LinkPreview'
$name = 'link-preview-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$state = Join-Path $root "zig-out/test-fixtures/$name"
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $state, $logs
Add-Type -AssemblyName System.Drawing
if (-not ('GhosttyLinkPreviewNative' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttyLinkPreviewNative {
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk,byte scan,uint flags,UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int t,uint f);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
    // The right Ctrl key: keyboard tools often take the left one.
    public static bool Ctrl(bool down) { keybd_event(0xA3,0x1D,down?1u:3u,UIntPtr.Zero); System.Threading.Thread.Sleep(60); return GetAsyncKeyState(0x11)<0==down; }
    public static int[] Pointer() { POINT p; GetCursorPos(out p); return new[]{p.X,p.Y}; }
    public static int[] Rect(IntPtr h) { RECT r; GetWindowRect(h,out r); return new[]{r.L,r.T,r.R,r.B}; }
    public static string Text(IntPtr h) { var s=new StringBuilder(2048); GetWindowTextW(h,s,2048); return s.ToString(); }
    public static IntPtr[] Find(uint pid,string cls,IntPtr parent) { var a=new List<IntPtr>(); EnumProc cb=(h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); var s=new StringBuilder(256); GetClassNameW(h,s,256); if(id==pid && s.ToString()==cls && IsWindowVisible(h)) a.Add(h); return true; }; if(parent==IntPtr.Zero) EnumWindows(cb,IntPtr.Zero); else EnumChildWindows(parent,cb,IntPtr.Zero); return a.ToArray(); }
}
"@
}
# Screen coordinates must be physical pixels on every monitor.
$null = [GhosttyLinkPreviewNative]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$native = [GhosttyLinkPreviewNative]
$zero = [IntPtr]::Zero
$checks = [ordered]@{}
$columns = 90
$rows = 24

function Wait-State([string]$Description, [scriptblock]$Check, [double]$Seconds = 5) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Check) { return }
        if ($process.HasExited) { throw "Process exited: $Description" }
        Start-Sleep -Milliseconds 15
    } while ($timer.Elapsed.TotalSeconds -lt $Seconds)
    throw "Timed out: $Description"
}
function Get-Pane { $native::Find($process.Id, $windowClass, $window)[0] }
function Get-Labels { , @($native::Find($process.Id, $labelClass, $zero)) }
# The centre of a cell, counted from 1.
function Move-ToCell([int]$Row, [int]$Column) {
    $p = $native::Rect((Get-Pane))
    $x = [int]($p[0] + ($Column - 0.5) * ($p[2] - $p[0]) / $columns)
    $y = [int]($p[1] + ($Row - 0.5) * ($p[3] - $p[1]) / $rows)
    $null = $native::SetCursorPos($x, $y - 1)
    Start-Sleep -Milliseconds 30
    $null = $native::SetCursorPos($x, $y)
}
function Send-FunctionKey([int]$Number) {
    $key = [UIntPtr]::new(0x6F + $Number)
    $pane = Get-Pane
    $null = $native::PostMessageW($pane, 0x100, $key, [IntPtr]::new(1))
    $null = $native::PostMessageW($pane, 0x101, $key, [IntPtr]::new(0xC0000001L))
}
function Assert-None([string]$Label, [int]$Milliseconds = 400) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while ($timer.ElapsedMilliseconds -lt $Milliseconds) {
        $shown = Get-Labels
        if ($shown.Count) { throw "$Label`: unexpected label '$($native::Text($shown[0]))'" }
        Start-Sleep -Milliseconds 15
    }
    $checks[$Label] = 'none'
}
function Wait-Gone([string]$Label) {
    Wait-State $Label { (Get-Labels).Count -eq 0 } 1.5
    $checks[$Label] = 'pass'
}
function Test-Corner([IntPtr]$Overlay, [string]$Corner) {
    $o = $native::Rect($Overlay)
    $p = $native::Rect((Get-Pane))
    $near = 12
    $inside = $o[0] -ge $p[0] -and $o[1] -ge $p[1] -and $o[2] -le $p[2] -and $o[3] -le $p[3]
    $inside -and $(switch ($Corner) {
        'bottom-left' { $o[0] -le $p[0] + $near -and $o[3] -ge $p[3] - $near }
        'bottom-right' { $o[2] -ge $p[2] - $near -and $o[3] -ge $p[3] - $near -and $o[0] -gt $p[0] + $near }
        'top-left' { $o[0] -le $p[0] + $near -and $o[1] -le $p[1] + $near }
    })
}
function Assert-Label([string]$Label, [string]$Text, [string]$Corner) {
    Wait-State "$Label ($Corner, '$Text')" {
        $shown = Get-Labels
        $shown.Count -eq 1 -and $native::Text($shown[0]) -ceq $Text -and (Test-Corner $shown[0] $Corner)
    }
    $checks[$Label] = $Corner
}
# A point of the label left of its text shows the terminal background, and
# text is painted somewhere on its middle line.
function Test-Pixels([IntPtr]$Overlay) {
    $r = $native::Rect($Overlay)
    $width = $r[2] - $r[0]
    $bitmap = [Drawing.Bitmap]::new($width, 5)
    try {
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try { $graphics.CopyFromScreen($r[0], [int](($r[1] + $r[3]) / 2) - 2, 0, 0, $bitmap.Size) } finally { $graphics.Dispose() }
        $pixel = $bitmap.GetPixel(5, 2)
        $background = [math]::Abs($pixel.R - 32) -le 3 -and [math]::Abs($pixel.G - 64) -le 3 -and [math]::Abs($pixel.B - 96) -le 3
        $bright = 0
        for ($x = 8; $x -lt $width - 8; $x++) { if ($bitmap.GetPixel($x, 2).R -gt 160) { $bright++ } }
        $background -and $bright -gt 5
    } finally { $bitmap.Dispose() }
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

$plain = 'https://example.com/plain?a=1&b=2'
$target = 'https://example.org/target?a=1&b=2'
$corner = 'https://example.net/corner'
$long = 'https://example.net/' + ('long/' * 80)
$child = Join-Path $state 'links.ps1'
[IO.File]::WriteAllText($child, @"
`$e = [char]27
function Link([string]`$Url, [string]`$Text) { "`$e]8;;`$Url`$e\`$Text`$e]8;;`$e\" }
[Console]::OutputEncoding = [Text.UTF8Encoding]::new(`$false)
[Console]::Write("`$e[2J`$e[3;1H$plain  end")
[Console]::Write("`$e[5;1H" + (Link '$target' 'click here'))
[Console]::Write("`$e[7;1H" + (Link "https://example.org/`$([char]0x202E)moc.live" 'reordered'))
[Console]::Write("`$e[$rows;1H" + (Link '$corner' 'corner') + "`$e[$rows;40H" + (Link '$long' 'long'))
[Console]::Write("`$e[10;1H")
New-Item -ItemType File -Force -Path (Join-Path `$PSScriptRoot 'ready') | Out-Null
Start-Sleep -Seconds 300
"@)
$config = Join-Path $state 'config'
function Set-Config([string]$Previews) {
    [IO.File]::WriteAllText($config, (@(
        "command = direct:powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File $child"
        'background = #204060'
        'foreground = #ffffff'
        "window-width = $columns"
        "window-height = $rows"
        'window-padding-x = 0'
        'window-padding-y = 0'
        'window-show-tab-bar = always'
        'window-save-state = never'
        'confirm-close-surface = false'
        'resize-overlay = never'
        "link-previews = $Previews"
        'keybind = ctrl+f4=new_tab'
        'keybind = f5=reload_config'
    ) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
}
function Set-Ctrl([bool]$Down) {
    if (-not $native::Ctrl($Down)) { throw "The synthetic right Ctrl did not go $(if ($Down) { 'down' } else { 'up' }); another program may filter the keyboard" }
}
function Update-Config([string]$Previews) {
    Set-Ctrl $false
    Move-ToCell 12 60
    Set-Config $Previews
    Send-FunctionKey 5
    Start-Sleep -Milliseconds 400
    Set-Ctrl $true
}

$process = $null
$window = $zero
$pointer = $native::Pointer()
try {
    Set-Config 'true'
    $process = Start-Process -FilePath $exe -PassThru `
        -ArgumentList @('--config-default-files=false', "--config-file=`"$config`"") `
        -RedirectStandardOutput (Join-Path $logs "$name.stdout.log") `
        -RedirectStandardError (Join-Path $logs "$name.stderr.log")
    $null = $process.Handle
    Wait-State 'test window' { @($native::Find($process.Id, $windowClass, $zero)).Count -eq 1 } 10
    $window = $native::Find($process.Id, $windowClass, $zero)[0]
    Wait-State 'links' { Test-Path (Join-Path $state 'ready') } 10
    $null = $native::SetWindowPos($window, [IntPtr]::new(-1), 0, 0, 0, 0, 0x13)
    $null = $native::SetForegroundWindow($window)
    Wait-State 'foreground' { $native::GetForegroundWindow() -eq $window } 3
    Start-Sleep -Milliseconds 300

    Move-ToCell 3 10
    Assert-None 'no label without Ctrl'
    Set-Ctrl $true
    Assert-Label 'plain URL when Ctrl goes down' $plain 'bottom-left'
    Wait-State 'label pixels' { Test-Pixels (Get-Labels)[0] } 1
    $checks['label pixels'] = 'pass'
    Save-Capture 'plain'
    if ($native::GetForegroundWindow() -ne $window) { throw 'The label changed the foreground window' }
    $checks['the label takes no focus'] = 'pass'
    Set-Ctrl $false
    Wait-Gone 'the label leaves when Ctrl goes up'
    Set-Ctrl $true

    Move-ToCell 5 3
    Assert-Label 'target of an OSC 8 link' $target 'bottom-left'
    Move-ToCell 12 60
    Wait-Gone 'the label leaves with the link'
    Move-ToCell 7 3
    Assert-Label 'a reordering character is replaced' "https://example.org/$([char]0xFFFD)moc.live" 'bottom-left'

    Move-ToCell $rows 3
    Assert-Label 'a link under the label' $corner 'bottom-right'
    Save-Capture 'corner'
    Move-ToCell $rows 42
    Assert-Label 'a target wider than the pane' $long 'top-left'
    Save-Capture 'long'

    Move-ToCell 5 3
    Assert-Label 'before a move' $target 'bottom-left'
    $r = $native::Rect($window)
    $null = $native::SetWindowPos($window, $zero, $r[0] + 3, $r[1] + 3, 0, 0, 0x15)
    Start-Sleep -Milliseconds 200
    Assert-Label 'the label follows the window' $target 'bottom-left'
    $null = $native::SetWindowPos($window, $zero, 0, 0, $r[2] - $r[0] + 200, $r[3] - $r[1] + 120, 0x16)
    Start-Sleep -Milliseconds 200
    Assert-Label 'the label follows a resize' $target 'bottom-left'
    $null = $native::SetWindowPos($window, $zero, 0, 0, $r[2] - $r[0], $r[3] - $r[1], 0x16)
    Start-Sleep -Milliseconds 200

    $w = $native::Rect($window)
    Move-ToCell 5 3
    Assert-Label 'before leaving' $target 'bottom-left'
    $null = $native::SetCursorPos($w[0] + 200, $w[1] + 12)
    Wait-Gone 'the label leaves with the pointer'

    Update-Config 'osc8'
    Move-ToCell 3 10
    Assert-None 'osc8: no label for a plain URL'
    Move-ToCell 5 3
    Assert-Label 'osc8: label for an OSC 8 link' $target 'bottom-left'
    Update-Config 'false'
    Move-ToCell 5 3
    Assert-None 'false: no label'
    Update-Config 'true'
    Move-ToCell 5 3
    Assert-Label 'true again after a reload' $target 'bottom-left'

    $first = Get-Pane
    Send-FunctionKey 4
    Wait-State 'new tab' { (Get-Pane) -ne $first }
    Wait-Gone 'the label leaves with its tab'
    Set-Ctrl $false

    $null = $native::PostMessageW($window, 0x10, [UIntPtr]::Zero, $zero)
    if (-not $process.WaitForExit(10000)) { throw 'Clean exit timed out' }
    if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
    $checks['clean exit'] = 'exit code 0'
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
        Write-Warning ('Labels: ' + (((Get-Labels) | ForEach-Object { "$($native::Text($_)) at $($native::Rect($_) -join ',')" }) -join '; '))
        Write-Warning "Pane: $($native::Rect((Get-Pane)) -join ','), pointer: $($native::Pointer() -join ',')"
        Save-Capture 'failure'
    }
    throw
} finally {
    $null = $native::Ctrl($false)
    $null = $native::SetCursorPos($pointer[0], $pointer[1])
    if ($process -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
}
