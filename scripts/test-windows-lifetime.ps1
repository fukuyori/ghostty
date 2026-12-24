<#
.SYNOPSIS
Checks initial-window and quit-after-last-window-closed-delay.
.DESCRIPTION
Starts dedicated Ghostty processes and compares their windows, lifetime and
exit code. Global keybindings on F20 to F23 are pressed with synthetic keys.
-Part Hidden opens no window. -Part Visible opens windows, one configuration
message and a quick terminal for about twenty seconds. Uses neither the mouse
nor the clipboard. Saves a JSON result under zig-out/logs.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Executable,
    [ValidateSet('All', 'Hidden', 'Visible')][string]$Part = 'All'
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
$name = 'lifetime-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$state = Join-Path $root "zig-out/test-fixtures/$name"
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $state, $logs
if (-not ('GhosttyLifetimeNative' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttyLifetimeNative {
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk,byte scan,uint flags,UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    public static void Press(byte vk) { keybd_event(vk,0,0,UIntPtr.Zero); keybd_event(vk,0,2,UIntPtr.Zero); }
    // Every visible top-level window of the process, or those of one class.
    public static IntPtr[] Find(uint pid,string cls) { var a=new List<IntPtr>(); EnumWindows((h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); if(id!=pid || !IsWindowVisible(h)) return true; var s=new StringBuilder(256); GetClassNameW(h,s,256); if(cls=="" || s.ToString()==cls) a.Add(h); return true; },IntPtr.Zero); return a.ToArray(); }
}
"@
}
$native = [GhosttyLifetimeNative]
$zero = [IntPtr]::Zero
$checks = [ordered]@{}
$starts = 0
$process = $null
$config = $null

function Write-Config([string[]]$Lines) {
    [IO.File]::WriteAllText($config, ((@(
        'command = direct:cmd.exe /D /Q'
        'window-width = 60'
        'window-height = 15'
        'window-save-state = never'
        'confirm-close-surface = false'
    ) + $Lines) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
}
function Wait-State([string]$Description, [scriptblock]$Check, [double]$Seconds = 10) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Check) { return }
        if ($process.HasExited) { throw "Process exited with $($process.ExitCode): $Description" }
        Start-Sleep -Milliseconds 20
    } while ($timer.Elapsed.TotalSeconds -lt $Seconds)
    throw "Timed out: $Description"
}
function Get-Windows([string]$Class = '') { , @($native::Find($process.Id, $Class)) }
function Send-GlobalKey([int]$Number) { $native::Press([byte](0x6F + $Number)) }
function Close-Window([IntPtr]$Handle) { $null = $native::PostMessageW($Handle, 0x10, [UIntPtr]::Zero, $zero) }
# The log line says when the keybindings are registered and init is over.
function Wait-Started {
    Wait-State 'startup' {
        try {
            $stream = [IO.File]::Open("$log.stderr.log", 'Open', 'Read', 'ReadWrite')
            try { [IO.StreamReader]::new($stream).ReadToEnd().Contains('starting Win32 event loop') } finally { $stream.Dispose() }
        } catch [IO.IOException] { $false }
    }
}
function Assert-Stays([int]$Milliseconds, [int]$Windows) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while ($timer.ElapsedMilliseconds -lt $Milliseconds) {
        if ($process.HasExited) { throw "The process exited after $($timer.ElapsedMilliseconds) ms" }
        $found = (Get-Windows).Count
        if ($found -ne $Windows) { throw "Expected $Windows visible windows but found $found" }
        Start-Sleep -Milliseconds 30
    }
}
function Assert-Exit([int]$Minimum, [int]$Maximum) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    if (-not $process.WaitForExit($Maximum + 3000)) { throw 'The process did not exit' }
    $elapsed = $timer.ElapsedMilliseconds
    if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
    if ($elapsed -lt $Minimum -or $elapsed -gt $Maximum) { throw "Exited after $elapsed ms instead of $Minimum to $Maximum ms" }
    "$elapsed ms"
}
function Test-Case([string]$Label, [string[]]$Lines, [scriptblock]$Body, [string[]]$Arguments = @()) {
    $script:starts++
    $script:config = Join-Path $state "config-$starts"
    $script:log = Join-Path $logs "$name-$starts"
    Write-Config $Lines
    $script:process = Start-Process -FilePath $exe -PassThru `
        -ArgumentList (@('--config-default-files=false', "--config-file=`"$config`"") + $Arguments) `
        -RedirectStandardOutput "$log.stdout.log" -RedirectStandardError "$log.stderr.log"
    # Without the handle, Windows forgets the exit code.
    $null = $process.Handle
    try {
        Wait-Started
        $checks[$Label] = "$(& $Body)"
    } catch {
        throw "$Label`: $($_.Exception.Message)"
    } finally {
        if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    }
}
$keys = @('keybind = global:f20=new_window', 'keybind = global:f21=quit', 'keybind = global:f22=toggle_quick_terminal', 'keybind = global:f23=reload_config')

if ($Part -ne 'Visible') {
    Test-Case 'without a window: stays until quit' (@('initial-window = false') + $keys) {
        Assert-Stays 2000 0
        Send-GlobalKey 21
        Assert-Exit 0 2000
    }
    Test-Case 'without a window: quits after the delay' (@('initial-window = false', 'quit-after-last-window-closed = true', 'quit-after-last-window-closed-delay = 2s') + $keys) {
        Assert-Exit 1400 2600
    }
    Test-Case 'a short delay lasts one second' (@('initial-window = false', 'quit-after-last-window-closed = true', 'quit-after-last-window-closed-delay = 10ms') + $keys) {
        Assert-Exit 500 1600
    }
    Test-Case 'without a delay: waits for the first window' (@('initial-window = false', 'quit-after-last-window-closed = true') + $keys) {
        Assert-Stays 1800 0
        Send-GlobalKey 21
        Assert-Exit 0 2000
    }
    Test-Case 'a reload can cancel the delay' (@('initial-window = false', 'quit-after-last-window-closed = true', 'quit-after-last-window-closed-delay = 2s') + $keys) {
        Write-Config (@('initial-window = false') + $keys)
        Send-GlobalKey 23
        Assert-Stays 3000 0
        Send-GlobalKey 21
        Assert-Exit 0 2000
    }
    Test-Case 'a reload without keybindings quits' (@('initial-window = false') + $keys) {
        Write-Config @('initial-window = false')
        Send-GlobalKey 23
        Assert-Exit 0 2000
    }
}
if ($Part -ne 'Hidden') {
    Test-Case 'a window stops the delay, closing it starts it again' (@('initial-window = false', 'quit-after-last-window-closed = true', 'quit-after-last-window-closed-delay = 1500ms') + $keys) {
        Send-GlobalKey 20
        Wait-State 'first window' { (Get-Windows $windowClass).Count -eq 1 }
        Assert-Stays 2200 1
        Close-Window (Get-Windows $windowClass)[0]
        Wait-State 'the window closes' { (Get-Windows).Count -eq 0 }
        Send-GlobalKey 20
        Wait-State 'window during the delay' { (Get-Windows $windowClass).Count -eq 1 }
        Assert-Stays 2200 1
        Close-Window (Get-Windows $windowClass)[0]
        Assert-Exit 1200 2600
    }
    Test-Case 'quick terminal without another window' (@('initial-window = false') + $keys) {
        Send-GlobalKey 22
        Wait-State 'quick terminal' { (Get-Windows $windowClass).Count -eq 1 }
        Start-Sleep -Milliseconds 300
        Send-GlobalKey 22
        Wait-State 'hidden quick terminal' { (Get-Windows).Count -eq 0 }
        Assert-Stays 700 0
        Send-GlobalKey 21
        Assert-Exit 0 3000
    }
    Test-Case 'no global keybinding: window and message' @('initial-window = false') {
        Wait-State 'window' { (Get-Windows $windowClass).Count -eq 1 }
        Wait-State 'message' { (Get-Windows '#32770').Count -eq 1 }
        Close-Window (Get-Windows '#32770')[0]
        Wait-State 'message closed' { (Get-Windows '#32770').Count -eq 0 }
        Close-Window (Get-Windows $windowClass)[0]
        Assert-Exit 0 2000
    }
    Test-Case 'a directory on the command line opens a window' (@('initial-window = false') + $keys) {
        Wait-State 'window' { (Get-Windows $windowClass).Count -eq 1 }
        Assert-Stays 500 1
        Send-GlobalKey 21
        Assert-Exit 0 3000
    } @("--working-directory=`"$state`"")
    Test-Case 'default: quits when the last window closes' @() {
        Wait-State 'window' { (Get-Windows $windowClass).Count -eq 1 }
        Close-Window (Get-Windows $windowClass)[0]
        Assert-Exit 0 1500
    }
}

$result = [ordered]@{
    Executable = $exe
    Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    Part = $Part
    Passed = $checks.Count
    Checks = $checks
}
$result | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logs "$name.json") -Encoding utf8
$result | ConvertTo-Json
