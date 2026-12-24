<#
.SYNOPSIS
Checks set_window_title, copy_title_to_clipboard and the minimum window size.
.DESCRIPTION
Starts a dedicated Ghostty twice. The first run compares the caption, the name
of the pane and the clipboard after each title action. The second run shrinks
the window to one pixel and compares the size of every pane with the smallest
terminal, with splits, tabs and a larger font. Windows appear for about ten
seconds and take the foreground. Sends no mouse input. The clipboard is used
and its previous content is put back. Saves a JSON result under zig-out/logs.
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
$name = 'title-size-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $logs
Add-Type -AssemblyName System.Windows.Forms
if (-not ('GhosttyTitleSizeNative' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class GhosttyTitleSizeNative {
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h,StringBuilder s,int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr SendMessageTimeoutW(IntPtr h,uint m,UIntPtr w,StringBuilder l,uint f,uint t,out UIntPtr r);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int hh,uint f);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h,uint m,UIntPtr w,IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    [DllImport("user32.dll")] public static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll")] static extern IntPtr GetOpenClipboardWindow();
    public static uint ClipboardUser() { uint p=0; var h=GetOpenClipboardWindow(); if(h!=IntPtr.Zero) GetWindowThreadProcessId(h,out p); return p; }
    public static int[] Size(IntPtr h) { RECT r; GetWindowRect(h,out r); return new[]{ r.R-r.L, r.B-r.T }; }
    public static void Resize(IntPtr h,int w,int hh) { SetWindowPos(h,IntPtr.Zero,0,0,w,hh,0x16); }
    public static string Text(IntPtr h) { var s=new StringBuilder(1024); UIntPtr r; SendMessageTimeoutW(h,0xD,(UIntPtr)1024,s,2,2000,out r); return s.ToString(); }
    public static IntPtr[] Find(uint pid,string cls,IntPtr parent) { var a=new List<IntPtr>(); EnumProc cb=(h,p)=>{ uint id; GetWindowThreadProcessId(h,out id); var s=new StringBuilder(256); GetClassNameW(h,s,256); if(id==pid && s.ToString()==cls && IsWindowVisible(h)) a.Add(h); return true; }; if(parent==IntPtr.Zero) EnumWindows(cb,IntPtr.Zero); else EnumChildWindows(parent,cb,IntPtr.Zero); return a.ToArray(); }
}
'@
}
$null = [GhosttyTitleSizeNative]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
$native = [GhosttyTitleSizeNative]
$zero = [IntPtr]::Zero
$checks = [ordered]@{}
$starts = 0

function Wait-State([Diagnostics.Process]$Process, [string]$Description, [scriptblock]$Check, [scriptblock]$Actual = { '' }) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Check) { return }
        if ($Process.HasExited) { throw "Process exited: $Description" }
        Start-Sleep -Milliseconds 40
    } while ($timer.Elapsed.TotalSeconds -lt 10)
    throw "Timed out: $Description; last state: $(& $Actual)"
}
function Start-Case([string[]]$Options, [scriptblock]$Body) {
    $script:starts++
    $process = Start-Process -FilePath $exe -PassThru -ArgumentList (@(
        '--config-default-files=false'
        '--confirm-close-surface=false'
        '--window-save-state=never'
    ) + $Options) `
        -RedirectStandardOutput (Join-Path $logs "$name-$starts.stdout.log") `
        -RedirectStandardError (Join-Path $logs "$name-$starts.stderr.log")
    try {
        Wait-State $process 'window' { @($native::Find($process.Id, $windowClass, $zero)).Count -eq 1 }
        Start-Sleep -Milliseconds 300
        $window = $native::Find($process.Id, $windowClass, $zero)[0]
        & $Body $process $window
        $null = $native::PostMessageW($window, 0x10, [UIntPtr]::Zero, $zero)
        if (-not $process.WaitForExit(10000)) { throw 'The window did not close' }
        if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
    } finally {
        if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    }
}
function Get-Panes($Process, [IntPtr]$Window) { , @($native::Find($Process.Id, $windowClass, $Window)) }
# F1 is virtual key 0x70. The bindings work from any pane of the window.
function Send-FunctionKey([IntPtr]$Pane, [int]$Number) {
    $key = [UIntPtr]::new(0x6F + $Number)
    $null = $native::PostMessageW($Pane, 0x100, $key, [IntPtr]::new(1))
    $null = $native::PostMessageW($Pane, 0x101, $key, [IntPtr]::new(0xC0000001L))
}

# Keep whatever can be read back, not only the text.
function Save-Clipboard {
    $saved = [Windows.Forms.DataObject]::new()
    $current = [Windows.Forms.Clipboard]::GetDataObject()
    if ($null -ne $current) {
        foreach ($format in $current.GetFormats($false)) {
            try { $data = $current.GetData($format, $false) } catch { $data = $null }
            if ($null -ne $data) { $saved.SetData($format, $false, $data) }
        }
    }
    $saved
}
function Restore-Clipboard($Saved) {
    if (@($Saved.GetFormats($false)).Count -eq 0) { [Windows.Forms.Clipboard]::Clear() }
    else { [Windows.Forms.Clipboard]::SetDataObject($Saved, $true, 10, 100) }
}
# Another program, such as the clipboard history, can hold the clipboard open.
function Use-Clipboard([string]$Description, [scriptblock]$Action) {
    $users = [Collections.Generic.List[string]]::new()
    for ($try = 1; ; $try++) {
        try { return & $Action } catch {
            $id = $native::ClipboardUser()
            $program = if ($id -ne 0) { (Get-Process -Id $id -ErrorAction SilentlyContinue).Name } else { 'none' }
            $users.Add("$program ($id)")
            if ($try -eq 50) {
                throw "$Description failed: $($_.Exception.Message) Clipboard opened by: $(($users | Group-Object | ForEach-Object { "$($_.Name) x$($_.Count)" }) -join ', ')"
            }
            Start-Sleep -Milliseconds 100
        }
    }
}
function Set-ClipboardText([string]$Text) {
    Use-Clipboard 'Writing the clipboard' { [Windows.Forms.Clipboard]::SetDataObject($Text, $true, 1, 0) }
}
function Get-ClipboardText {
    Use-Clipboard 'Reading the clipboard' { [Windows.Forms.Clipboard]::GetText() }
}
$clipboard = Save-Clipboard
try {
    Start-Case @(
        '"--command=direct:cmd.exe /k title Shell A"'
        '--window-width=60'
        '--window-height=15'
        '"--keybind=f1=set_window_title:Fixed 題名"'
        '"--keybind=f2=set_surface_title:Shell B"'
        '--keybind=f3=copy_title_to_clipboard'
        '"--keybind=f4=set_tab_title:Tab name"'
        '--keybind=f5=set_window_title:'
        '--keybind=f6=new_tab'
        '--keybind=f7=set_surface_title:'
        '--keybind=f8=previous_tab'
    ) {
        param($process, $window)
        $pane = (Get-Panes $process $window)[0]
        function Wait-Titles([string]$Label, [string]$Caption, [string]$PaneName) {
            $actual = { "caption '$($native::Text($window))', pane '$($native::Text($pane))'" }
            Wait-State $process $Label {
                $native::Text($window) -like $Caption -and $native::Text($pane) -like $PaneName
            } $actual
            $checks[$Label] = & $actual
        }
        function Wait-Copied([string]$Label, [string]$Expected) {
            Set-ClipboardText 'before the copy'
            Start-Sleep -Milliseconds 300
            # The number changes without this script opening the clipboard,
            # which could make the write fail.
            $sequence = $native::GetClipboardSequenceNumber()
            Send-FunctionKey $pane 3
            Wait-State $process $Label { $native::GetClipboardSequenceNumber() -ne $sequence }
            Start-Sleep -Milliseconds 200
            $text = Get-ClipboardText
            if ($text -cne $Expected) { throw "$Label`: expected '$Expected' but the clipboard has '$text'" }
            $checks[$Label] = $text
        }
        Wait-Titles 'title from the shell' '*Shell A*' '*Shell A*'
        Wait-Copied 'copy the title from the shell' $native::Text($pane)
        Send-FunctionKey $pane 1
        Wait-Titles 'set the window title' 'Fixed 題名' '*Shell A*'
        Send-FunctionKey $pane 2
        Wait-Titles 'a new terminal title leaves the window title' 'Fixed 題名' 'Shell B'
        Wait-Copied 'copy ignores the window title' 'Shell B'
        Send-FunctionKey $pane 4
        Wait-Titles 'a tab title leaves the window title' 'Fixed 題名' 'Tab name'
        Wait-Copied 'copy ignores the tab title' 'Shell B'

        Send-FunctionKey $pane 6
        Wait-State $process 'new tab' {
            $visible = Get-Panes $process $window
            $visible.Count -eq 1 -and $visible[0] -ne $pane
        }
        $first = $pane
        $pane = (Get-Panes $process $window)[0]
        Wait-Titles 'a new tab keeps the window title' 'Fixed 題名' '*Shell A*'
        Send-FunctionKey $pane 5
        Wait-Titles 'an empty title returns to the tab' '*Shell A*' '*Shell A*'
        Send-FunctionKey $pane 8
        Wait-State $process 'previous tab' { (Get-Panes $process $window)[0] -eq $first }
        $pane = $first
        Wait-Titles 'the other tab shows its own title' 'Tab name' 'Tab name'

        Send-FunctionKey $pane 7
        Start-Sleep -Milliseconds 300
        Set-ClipboardText 'before the copy'
        Send-FunctionKey $pane 3
        Start-Sleep -Milliseconds 500
        $text = Get-ClipboardText
        if ($text -cne 'before the copy') { throw "An empty title changed the clipboard to '$text'" }
        $checks['an empty title is not copied'] = $text
    }
} finally {
    Restore-Clipboard $clipboard
}

Start-Case @(
    '--command=direct:cmd.exe'
    # The core's minimum, so the window starts at the size it must keep.
    '--window-width=10'
    '--window-height=4'
    # Wider than the smallest caption that Windows itself allows.
    '--font-size=24'
    '--window-show-tab-bar=auto'
    '--keybind=f1=new_split:right'
    '--keybind=f2=new_split:down'
    '--keybind=f3=increase_font_size:6'
    '--keybind=f4=new_tab'
) {
    param($process, $window)
    $smallestWindow = $native::Size($window)
    $smallestPane = $native::Size((Get-Panes $process $window)[0])
    # Shrinks the window and returns its size once every pane is large enough.
    function Assert-Shrunk([string]$Label, [int]$Panes, [int[]]$PaneSize) {
        $native::Resize($window, 1600, 1000)
        Start-Sleep -Milliseconds 300
        $native::Resize($window, 1, 1)
        Start-Sleep -Milliseconds 300
        $size = $native::Size($window)
        $sizes = @(foreach ($pane in (Get-Panes $process $window)) { , $native::Size($pane) })
        $text = "window $($size -join 'x'), panes $(($sizes | ForEach-Object { $_ -join 'x' }) -join ' ')"
        if ($sizes.Count -ne $Panes) { throw "$Label`: expected $Panes panes; $text" }
        foreach ($pane in $sizes) {
            if ($pane[0] -lt $PaneSize[0] -or $pane[1] -lt $PaneSize[1]) {
                throw "$Label`: a pane is smaller than $($PaneSize -join 'x'); $text"
            }
        }
        if ($size[0] -ge 1500 -or $size[1] -ge 900) { throw "$Label`: the window did not shrink; $text" }
        $checks[$Label] = $text
        , $size
    }
    $size = Assert-Shrunk 'one pane' 1 $smallestPane
    if (($size -join 'x') -ne ($smallestWindow -join 'x')) {
        throw "The minimum $($size -join 'x') is not the size of a 10x4 window, $($smallestWindow -join 'x')"
    }
    $native::Resize($window, 900, 600)
    Start-Sleep -Milliseconds 200
    $larger = $native::Size($window)
    if ($larger[0] -ne 900 -or $larger[1] -ne 600) { throw "The window did not grow: $($larger -join 'x')" }
    $checks['the window can still grow'] = $larger -join 'x'

    Send-FunctionKey (Get-Panes $process $window)[0] 1
    Wait-State $process 'split right' { (Get-Panes $process $window).Count -eq 2 }
    $columns = Assert-Shrunk 'two columns' 2 $smallestPane
    Send-FunctionKey (Get-Panes $process $window)[0] 2
    Wait-State $process 'split down' { (Get-Panes $process $window).Count -eq 3 }
    $rows = Assert-Shrunk 'two columns and two rows' 3 $smallestPane
    if ($rows[0] -ne $columns[0] -or $rows[1] -le $columns[1]) {
        throw "A row changed the minimum from $($columns -join 'x') to $($rows -join 'x')"
    }
    Send-FunctionKey (Get-Panes $process $window)[0] 4
    Wait-State $process 'new tab' { (Get-Panes $process $window).Count -eq 1 }
    $tab = Assert-Shrunk 'one pane under the tab bar' 1 $smallestPane
    if ($tab[1] -le $smallestWindow[1]) { throw "The tab bar is not part of the minimum: $($tab -join 'x')" }
    Send-FunctionKey (Get-Panes $process $window)[0] 3
    Start-Sleep -Milliseconds 500
    $font = Assert-Shrunk 'larger font' 1 @(($smallestPane[0] + 10), ($smallestPane[1] + 10))
    if ($font[0] -le $tab[0] -or $font[1] -le $tab[1]) { throw "The font did not raise the minimum: $($font -join 'x')" }
}

$result = [ordered]@{
    Executable = $exe
    Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    Passed = $checks.Count
    Checks = $checks
}
$result | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logs "$name.json") -Encoding utf8
$result | ConvertTo-Json
