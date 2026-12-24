<#
.SYNOPSIS
Checks native window and shell behavior of Ghostty on Windows.

.DESCRIPTION
Starts a dedicated Ghostty process, validates its shell-visible styles and
large and small class icons, creates a split, checks tab-bar and divider layout
across every monitor, then performs a maximize, minimize, restore, and graceful
close sequence using Win32 APIs. Existing Ghostty processes and windows are
not modified.

.PARAMETER Executable
Ghostty executable to test. Relative paths are resolved from the repository
root. The default is zig-out/release/bin/ghostty.exe.

.PARAMETER TimeoutSeconds
Maximum time to wait for each state transition. The default is 10 seconds.

.PARAMETER KeepOpenOnFailure
Leave the dedicated test process open when a check fails. By default, the
script first requests a graceful close and then terminates only the process it
started if that close does not finish within the timeout.

.PARAMETER TestGpuRecovery
Enable the private test hook, recreate the D3D11 device and all renderer GPU
resources, then verify that the existing terminal session can still execute a
command. This tests controlled recovery without forcing a physical GPU fault.

.PARAMETER GpuRecoveryIterations
Number of consecutive GPU resource rebuilds to perform in the same terminal
session when TestGpuRecovery is enabled. The default is 1.

.PARAMETER GpuRecoveryFailures
Number of controlled failures to inject for each newly created surface before
recovery can succeed. This requires TestGpuRecovery and is used to verify
bounded renderer retry logic.

.PARAMETER TestPowerResume
Send a controlled Windows suspend and automatic-resume message pair to the
dedicated test window, then verify renderer recovery and terminal continuity.
This does not suspend the computer.

.PARAMETER TestRendererWakeup
Emit 70 spaced PTY output batches (about 40 seconds), then split, change
focus, and close the new pane. This catches copied IOCP notifications that
leave the renderer asleep until its 64-message mailbox fills. Saves a PNG
of the dedicated test window for visual inspection.

.PARAMETER TestCommandPalette
Open the command palette, verify that native controls contain commands, save a
PNG, dismiss it, verify terminal focus returns, suppress an IME process Enter,
reload config while a second palette is open, then close its owning window and
verify that the original window survives.

.PARAMETER TestOverlayScrollbar
Produce scrollback, reveal the overlay scrollbar, capture it, check that it
hides, verify `never` removes it and `system` restores it on config reload,
then check key, wheel, and search position updates, split-pane independence,
alternate-screen transitions, exact drag positioning, output and pane closure
during drag, empty and reached-limit history, and resize tracking.

.EXAMPLE
./scripts/test-windows-window-state.ps1

.EXAMPLE
./scripts/test-windows-window-state.ps1 `
    -Executable zig-out/version-check-script/bin/ghostty.exe

.EXAMPLE
./scripts/test-windows-window-state.ps1 `
    -TestGpuRecovery `
    -GpuRecoveryIterations 20
#>
[CmdletBinding()]
param(
    [string]$Executable = "",
    [ValidateRange(1, 60)]
    [int]$TimeoutSeconds = 10,
    [switch]$TestGpuRecovery,
    [ValidateRange(1, 100)]
    [int]$GpuRecoveryIterations = 1,
    [ValidateRange(0, 10)]
    [int]$GpuRecoveryFailures = 0,
    [switch]$TestPowerResume,
    [switch]$TestRendererWakeup,
    [switch]$TestCommandPalette,
    [switch]$TestOverlayScrollbar,
    [switch]$KeepOpenOnFailure
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ([System.Environment]::OSVersion.Platform -ne [System.PlatformID]::Win32NT) {
    throw "This script tests the native Windows Ghostty executable."
}
if (-not $TestGpuRecovery -and $PSBoundParameters.ContainsKey("GpuRecoveryIterations")) {
    throw "GpuRecoveryIterations requires TestGpuRecovery."
}
if (-not $TestGpuRecovery -and $PSBoundParameters.ContainsKey("GpuRecoveryFailures")) {
    throw "GpuRecoveryFailures requires TestGpuRecovery."
}

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
. (Join-Path $PSScriptRoot "windows-brand.ps1")
if ([string]::IsNullOrWhiteSpace($Executable)) {
    $defaultPrefix = Join-Path $repositoryRoot "zig-out\release"
    $executablePath = Get-GhosttyBrandExecutable -Prefix $defaultPrefix -Brand (
        Get-GhosttyBrandForPrefix -Prefix $defaultPrefix -RepositoryRoot $repositoryRoot
    )
} elseif ([System.IO.Path]::IsPathRooted($Executable)) {
    $executablePath = [System.IO.Path]::GetFullPath($Executable)
} else {
    $executablePath = [System.IO.Path]::GetFullPath(
        (Join-Path $repositoryRoot $Executable)
    )
}

if (-not (Test-Path -LiteralPath $executablePath -PathType Leaf)) {
    throw "Ghostty executable not found: $executablePath"
}

$brand = Get-GhosttyBrandForExecutable -Executable $executablePath -RepositoryRoot $repositoryRoot
$surfaceClass = $brand.window_class_prefix + "Window"
$tabBarClass = $brand.window_class_prefix + "TabBar"
$splitDividerClass = $brand.window_class_prefix + "SplitDivider"
$scrollbarClass = $brand.window_class_prefix + "OverlayScrollbar"
$logVariable = $brand.env_prefix + "LOG"
$recoveryVariable = $brand.env_prefix + "TEST_DEVICE_RECOVERY"
$recoveryFailuresVariable = $brand.env_prefix + "TEST_DEVICE_RECOVERY_FAILURES"

$logDirectory = Join-Path $repositoryRoot "zig-out\logs"
[System.IO.Directory]::CreateDirectory($logDirectory) | Out-Null
$sessionName = "window-state-{0}-{1}" -f `
    (Get-Date -Format "yyyyMMdd-HHmmss-fff"), `
    ([System.Guid]::NewGuid().ToString("N").Substring(0, 8))
$stdoutPath = Join-Path $logDirectory "$sessionName.stdout.log"
$stderrPath = Join-Path $logDirectory "$sessionName.stderr.log"
$testStateRoot = Join-Path $repositoryRoot "zig-out\test-state"
$sessionDirectory = Join-Path $testStateRoot $sessionName
$configPath = Join-Path $sessionDirectory $brand.config_file_name
$inputMarkerPath = Join-Path $sessionDirectory "terminal-input.txt"
$imeMarkerPath = Join-Path $sessionDirectory "ime-process-key.txt"
$gridMarkerPath = Join-Path $sessionDirectory "grid-at-start.txt"
$gridResizedMarkerPath = Join-Path $sessionDirectory "grid-after-resize.txt"
$gpuRecoveryMarkerPath = Join-Path $sessionDirectory "gpu-recovery.txt"
$powerResumeMarkerPath = Join-Path $sessionDirectory "power-resume.txt"
$overlayMarkerPath = Join-Path $sessionDirectory "overlay-output.txt"
$originalMarkerPath = Join-Path $sessionDirectory "original-split-output.txt"
$splitMarkerPath = Join-Path $sessionDirectory "split-output.txt"
$rendererOutputScript = Join-Path $sessionDirectory "renderer-output.ps1"
$rendererOutputMarker = Join-Path $sessionDirectory "renderer-output.txt"
$rendererScreenshot = Join-Path $logDirectory "$sessionName.renderer.png"
$scrollbarScreenshot = Join-Path $logDirectory "$sessionName.scrollbar.png"
$splitScrollbarScreenshot = Join-Path $logDirectory "$sessionName.scrollbar-split.png"

if (-not ("GhosttyWindowStateNative" -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class GhosttyWindowStateNative
{
    // Set from brand.json before the first lookup.
    public static string SurfaceClass;

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT
    {
        public int X;
        public int Y;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct GUITHREADINFO
    {
        public int cbSize;
        public uint flags;
        public IntPtr hwndActive;
        public IntPtr hwndFocus;
        public IntPtr hwndCapture;
        public IntPtr hwndMenuOwner;
        public IntPtr hwndMoveSize;
        public IntPtr hwndCaret;
        public RECT rcCaret;
    }

    private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool IsWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool IsZoomed(IntPtr hWnd);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool GetClientRect(IntPtr hWnd, out RECT rect);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool ClientToScreen(IntPtr hWnd, ref POINT point);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetWindowPos(
        IntPtr hWnd,
        IntPtr insertAfter,
        int x,
        int y,
        int width,
        int height,
        uint flags
    );

    [DllImport("user32.dll")]
    public static extern uint GetDpiForWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr value);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool EnumWindows(EnumWindowsProc callback, IntPtr lParam);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool EnumChildWindows(
        IntPtr parent,
        EnumWindowsProc callback,
        IntPtr lParam
    );

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetClassNameW(
        IntPtr hWnd,
        StringBuilder className,
        int classNameLength
    );

    [DllImport("user32.dll")]
    public static extern IntPtr GetDlgItem(IntPtr hWnd, int id);

    public static bool IsGhosttySurface(IntPtr hWnd)
    {
        StringBuilder className = new StringBuilder(256);
        if (GetClassNameW(hWnd, className, className.Capacity) == 0)
            return false;
        return String.Equals(className.ToString(), SurfaceClass, StringComparison.Ordinal);
    }

    // Direct child surfaces of a window. EnumChildWindows instead of a
    // GetWindow loop: Microsoft documents it as the reliable way, and a
    // loop can revisit or skip a pane while a split reorders the children.
    public static IntPtr[] ChildSurfaces(IntPtr parent)
    {
        List<IntPtr> results = new List<IntPtr>();
        HashSet<IntPtr> seen = new HashSet<IntPtr>();
        EnumChildWindows(parent, delegate (IntPtr hWnd, IntPtr lParam)
        {
            if (GetAncestor(hWnd, 1) == parent && IsGhosttySurface(hWnd) && seen.Add(hWnd))
                results.Add(hWnd);
            return true;
        }, IntPtr.Zero);
        return results.ToArray();
    }

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(
        IntPtr hWnd,
        out uint processId
    );

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetGUIThreadInfo(
        uint threadId,
        ref GUITHREADINFO info
    );

    public static IntPtr FindWindow(uint processId, string expectedClassName)
    {
        IntPtr result = IntPtr.Zero;
        EnumWindows(delegate (IntPtr hWnd, IntPtr lParam)
        {
            uint candidateProcessId;
            GetWindowThreadProcessId(hWnd, out candidateProcessId);
            if (candidateProcessId != processId)
                return true;

            StringBuilder className = new StringBuilder(256);
            if (GetClassNameW(hWnd, className, className.Capacity) == 0)
                return true;
            if (!String.Equals(
                className.ToString(),
                expectedClassName,
                StringComparison.Ordinal
            ))
                return true;

            result = hWnd;
            return false;
        }, IntPtr.Zero);
        return result;
    }

    public static IntPtr[] FindWindows(uint processId, string expectedClassName)
    {
        List<IntPtr> results = new List<IntPtr>();
        EnumWindows(delegate (IntPtr hWnd, IntPtr lParam)
        {
            uint candidateProcessId;
            GetWindowThreadProcessId(hWnd, out candidateProcessId);
            if (candidateProcessId != processId)
                return true;

            StringBuilder className = new StringBuilder(256);
            if (GetClassNameW(hWnd, className, className.Capacity) == 0)
                return true;
            if (!String.Equals(
                className.ToString(),
                expectedClassName,
                StringComparison.Ordinal
            ))
                return true;

            results.Add(hWnd);
            return true;
        }, IntPtr.Zero);
        return results.ToArray();
    }

    // The focused child itself, which is where real keystrokes go. This is
    // only non-zero while the owning thread holds keyboard focus, so callers
    // bring the window to the foreground first.
    public static IntPtr GetFocusedWindow(IntPtr hWnd)
    {
        uint processId;
        uint threadId = GetWindowThreadProcessId(hWnd, out processId);
        GUITHREADINFO info = new GUITHREADINFO();
        info.cbSize = Marshal.SizeOf(typeof(GUITHREADINFO));
        if (threadId == 0 || !GetGUIThreadInfo(threadId, ref info))
            return IntPtr.Zero;
        return info.hwndFocus;
    }

    public static IntPtr GetCaptureWindow(IntPtr hWnd)
    {
        uint processId;
        uint threadId = GetWindowThreadProcessId(hWnd, out processId);
        GUITHREADINFO info = new GUITHREADINFO();
        info.cbSize = Marshal.SizeOf(typeof(GUITHREADINFO));
        if (threadId == 0 || !GetGUIThreadInfo(threadId, ref info))
            return IntPtr.Zero;
        return info.hwndCapture;
    }

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll", EntryPoint = "GetAsyncKeyState")]
    private static extern short ReadAsyncKeyState(int virtualKey);

    [DllImport("user32.dll", EntryPoint = "WindowFromPoint")]
    private static extern IntPtr ReadWindowFromPoint(POINT point);

    [DllImport("user32.dll", EntryPoint = "GetForegroundWindow")]
    private static extern IntPtr ReadForegroundWindow();

    /// The modifier keys that are physically held, such as "Shift+Ctrl".
    public static string HeldModifiers()
    {
        string held = "";
        if (ReadAsyncKeyState(0x10) < 0) held += "Shift+";
        if (ReadAsyncKeyState(0x11) < 0) held += "Ctrl+";
        if (ReadAsyncKeyState(0x12) < 0) held += "Alt+";
        if (ReadAsyncKeyState(0x5B) < 0 || ReadAsyncKeyState(0x5C) < 0) held += "Win+";
        return held.TrimEnd('+');
    }

    public static uint WindowProcess(IntPtr window)
    {
        uint processId;
        GetWindowThreadProcessId(window, out processId);
        return processId;
    }

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    private static extern IntPtr ReadWindowLong(IntPtr window, int index);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "GetClassNameW")]
    private static extern int ReadClassName(IntPtr window, System.Text.StringBuilder text, int size);

    /// A window's class, handle, process and whether it is topmost.
    public static string DescribeWindow(IntPtr window)
    {
        var name = new System.Text.StringBuilder(128);
        ReadClassName(window, name, name.Capacity);
        return name + " " + window + " of process " + WindowProcess(window) +
            (IsTopmost(window) ? " (topmost)" : " (not topmost)");
    }

    public static bool IsTopmost(IntPtr window)
    {
        return (ReadWindowLong(window, -20).ToInt64() & 8) != 0;
    }

    public static string DescribeWindowAtPoint(int x, int y)
    {
        return DescribeWindow(ReadWindowFromPoint(new POINT { X = x, Y = y }));
    }
    public static uint ForegroundProcess()
    {
        uint processId;
        GetWindowThreadProcessId(ReadForegroundWindow(), out processId);
        return processId;
    }

    public static IntPtr GetFocusedRootWindow(IntPtr hWnd)
    {
        uint processId;
        uint threadId = GetWindowThreadProcessId(hWnd, out processId);
        GUITHREADINFO info = new GUITHREADINFO();
        info.cbSize = Marshal.SizeOf(typeof(GUITHREADINFO));
        if (threadId == 0 || !GetGUIThreadInfo(threadId, ref info))
            return IntPtr.Zero;

        IntPtr focused = info.hwndFocus != IntPtr.Zero
            ? info.hwndFocus
            : info.hwndActive;
        return focused == IntPtr.Zero
            ? IntPtr.Zero
            : GetAncestor(focused, 2);
    }

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    private static extern IntPtr GetWindowLongPtr64(IntPtr hWnd, int index);

    [DllImport("user32.dll", EntryPoint = "GetWindowLongW")]
    private static extern int GetWindowLong32(IntPtr hWnd, int index);

    [DllImport("user32.dll", EntryPoint = "GetClassLongPtrW")]
    private static extern IntPtr GetClassLongPtr64(IntPtr hWnd, int index);

    [DllImport("user32.dll", EntryPoint = "GetClassLongW")]
    private static extern uint GetClassLong32(IntPtr hWnd, int index);

    public static long GetWindowLongValue(IntPtr hWnd, int index)
    {
        return IntPtr.Size == 8
            ? GetWindowLongPtr64(hWnd, index).ToInt64()
            : GetWindowLong32(hWnd, index);
    }

    public static IntPtr GetClassLongPtrValue(IntPtr hWnd, int index)
    {
        return IntPtr.Size == 8
            ? GetClassLongPtr64(hWnd, index)
            : new IntPtr(unchecked((long)GetClassLong32(hWnd, index)));
    }

    [DllImport("user32.dll")]
    public static extern IntPtr GetWindow(IntPtr hWnd, uint command);

    [DllImport("user32.dll")]
    public static extern IntPtr GetAncestor(IntPtr hWnd, uint flags);

    [DllImport("dwmapi.dll")]
    public static extern int DwmGetWindowAttribute(
        IntPtr hWnd,
        uint attribute,
        out int value,
        int valueSize
    );

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool PostMessageW(
        IntPtr hWnd,
        uint message,
        UIntPtr wParam,
        IntPtr lParam
    );

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr SendMessageW(
        IntPtr hWnd,
        uint message,
        UIntPtr wParam,
        IntPtr lParam
    );
}
"@
}
[GhosttyWindowStateNative]::SurfaceClass = $surfaceClass

# PowerShell itself may be DPI unaware. Without a per-monitor-aware thread,
# USER32 virtualizes rectangles returned for windows on scaled monitors and a
# physical 40-pixel tab bar at 125% appears to this test as 32 pixels.
$dpiAwarenessPerMonitorV2 = [IntPtr]::new(-4)
$previousDpiAwareness = `
    [GhosttyWindowStateNative]::SetThreadDpiAwarenessContext(
        $dpiAwarenessPerMonitorV2
    )
if ($previousDpiAwareness -eq [IntPtr]::Zero) {
    throw "SetThreadDpiAwarenessContext(PER_MONITOR_AWARE_V2) failed."
}

$swMaximize = 3
$swMinimize = 6
$swRestore = 9
$wmClose = 0x0010
$wmKeyDown = 0x0100
$wmKeyUp = 0x0101
$wmChar = 0x0102
$wmMouseWheel = 0x020A
$wmPowerBroadcast = 0x0218
$wmTestRecoverRenderer = 0x0403
$wmTestRecoveryStatus = 0x0404
$pbtApmSuspend = 4
$pbtApmResumeAutomatic = 18
$vkF5 = 0x74
$vkF6 = 0x75
$vkF7 = 0x76
$vkF8 = 0x77
$vkF9 = 0x78
$vkF10 = 0x79
$vkF12 = 0x7B
$vkF1 = 0x70
$vkF2 = 0x71
$vkF3 = 0x72
$vkF4 = 0x73
$vkF13 = 0x7C
$vkF14 = 0x7D
$vkReturn = 0x0D
$vkUp = 0x26
$vkDown = 0x28
$wmCommand = 0x0111
$lbGetCount = 0x018B
$lbGetCurSel = 0x0188
# Windows substitutes VK_PROCESSKEY for keys an active IME consumes and keeps
# the physical scan code, which is what makes those messages dangerous to
# dispatch.
$vkProcessKey = 0xE5
$wmLButtonDown = 0x0201
$wmLButtonUp = 0x0202
$scanReturn = 0x1C
$scanBackspace = 0x0E
$gwlStyle = -16
$gwlExStyle = -20
$gclpHIcon = -14
$gclpHIconSm = -34
$gwOwner = 4
$gaRoot = 2
$dwmwaCloaked = 14
$wsCaption = 0x00C00000
$wsSysMenu = 0x00080000
$wsThickFrame = 0x00040000
$wsMinimizeBox = 0x00020000
$wsMaximizeBox = 0x00010000
$wsExToolWindow = 0x00000080
$swpNoZOrder = 0x0004
$swpNoActivate = 0x0010
$swpNoSize = 0x0001
$swpNoMove = 0x0002
$hwndTopmost = [IntPtr]::new(-1)
$timeoutMilliseconds = $TimeoutSeconds * 1000

function Get-ChildWindowHandles {
    param(
        [Parameter(Mandatory = $true)]
        [IntPtr]$ParentHandle
    )

    return [GhosttyWindowStateNative]::ChildSurfaces($ParentHandle)
}

# A top-level window exists before its surface child is created. Indexing
# the child list right away fails under strict mode with an empty list, so
# wait for the first surface and report a missing one with $Message.
function Wait-ForChildSurface {
    param(
        [Parameter(Mandatory = $true)]
        [IntPtr]$ParentHandle,
        [Parameter(Mandatory = $true)]
        [string]$Message
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($stopwatch.ElapsedMilliseconds -lt $timeoutMilliseconds) {
        $surfaces = @(Get-ChildWindowHandles -ParentHandle $ParentHandle)
        if ($surfaces.Count -gt 0) {
            return $surfaces[0]
        }
        Start-Sleep -Milliseconds 50
    }
    throw $Message
}

# Several checks read screen pixels. Keep every test window above the windows
# of other applications, without activating it, so that those checks do not
# read another window while the desktop is in use. The window opened last goes
# above the earlier test windows. A window that is still starting can undo
# this, or create its overlay scrollbar below itself, so repeat the call with
# the window and its scrollbar, in that order, once the scrollbar exists.
function Set-TestWindowTopmost {
    param(
        [Parameter(Mandatory)]
        [IntPtr[]]$Handle
    )

    foreach ($window in $Handle) {
        if (-not [GhosttyWindowStateNative]::SetWindowPos(
            $window,
            $hwndTopmost,
            0,
            0,
            0,
            0,
            $swpNoMove -bor $swpNoSize -bor $swpNoActivate
        )) {
            throw "SetWindowPos failed while keeping the test window on top."
        }
    }
    foreach ($window in $Handle) {
        if (-not [GhosttyWindowStateNative]::IsTopmost($window)) {
            throw "The test window did not stay on top: $([GhosttyWindowStateNative]::DescribeWindow($window))."
        }
    }
}

# A posted key or click is combined with the modifier keys that are physically
# held, even when the test window is in the background. Wait until whoever is
# using the keyboard releases them, and note the ones that stay held.
function Wait-ForReleasedModifiers {
    param(
        [Parameter(Mandatory)]
        [string]$Description
    )

    $deadline = [DateTime]::UtcNow.AddSeconds(5)
    while ($held = [GhosttyWindowStateNative]::HeldModifiers()) {
        if ([DateTime]::UtcNow -ge $deadline) {
            $sentWithModifiers.Add("$Description ($held)")
            return
        }
        Start-Sleep -Milliseconds 20
    }
}

# What the user or another application was doing, for a failure message.
$sentWithModifiers = [System.Collections.Generic.List[string]]::new()
function Get-DesktopState {
    $foreground = [GhosttyWindowStateNative]::ForegroundProcess()
    $name = (Get-Process -Id $foreground -ErrorAction SilentlyContinue).ProcessName
    "[foreground=$name($foreground), held='$([GhosttyWindowStateNative]::HeldModifiers())', " +
        "sent while modifiers were held: $($sentWithModifiers -join '; ')]"
}

function Wait-ForCondition {
    param(
        [Parameter(Mandatory)]
        [scriptblock]$Condition,
        [Parameter(Mandatory)]
        [string]$Description
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($stopwatch.ElapsedMilliseconds -lt $timeoutMilliseconds) {
        if (& $Condition) {
            return
        }
        Start-Sleep -Milliseconds 50
    }

    throw "Timed out waiting for $Description. $(Get-DesktopState)"
}

function Set-TestConfig {
    param(
        [Parameter(Mandatory)]
        [string]$Path,
        [Parameter(Mandatory)]
        [ValidateSet("always", "never")]
        [string]$TabBarMode,
        [ValidateSet("system", "never")]
        [string]$ScrollbarMode = "system"
    )

    $lines = @(
        "window-show-tab-bar = $TabBarMode"
        "scrollbar = $ScrollbarMode"
        "command = direct:cmd.exe /D /Q"
        # An explicit initial size makes the core request initial_size while
        # it is still initializing, which is the path that once left the
        # terminal grid at the placeholder size until the first resize.
        "window-width = 120"
        "window-height = 45"
    )
    $content = ($lines -join [System.Environment]::NewLine) + `
        [System.Environment]::NewLine
    [System.IO.File]::WriteAllText(
        $Path,
        $content,
        [System.Text.UTF8Encoding]::new($false)
    )
}

function Get-TerminalRows {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$Handle,
        [Parameter(Mandatory)]
        [string]$MarkerPath,
        [Parameter(Mandatory)]
        [string]$Description
    )

    if ([System.IO.File]::Exists($MarkerPath)) {
        [System.IO.File]::Delete($MarkerPath)
    }
    Send-TestText -Handle $Handle -Text "mode con > `"$MarkerPath`""
    Send-TestKey -Handle $Handle -VirtualKey $vkReturn -Description "$Description Enter"
    Wait-ForCondition -Description $Description -Condition {
        if (-not [System.IO.File]::Exists($MarkerPath)) {
            return $false
        }
        # cmd.exe still holds the redirected file open while it writes.
        try {
            $current = [System.IO.File]::ReadAllText($MarkerPath)
        } catch [System.IO.IOException] {
            return $false
        }
        return [bool]($current -match '(?m):\s*\d+\s*$')
    }
    # `mode con` reports the console size as "label: number" lines; the first
    # one is the row count in every locale, which avoids depending on the
    # OEM code page of the label text.
    $text = [System.IO.File]::ReadAllText($MarkerPath)
    $match = [regex]::Match($text, '(?m):\s*(\d+)\s*$')
    if (-not $match.Success) {
        throw "Unable to read the terminal row count for $Description."
    }
    return [int]$match.Groups[1].Value
}

function Test-InitialGrid {
    $gridConfigPath = Join-Path $sessionDirectory "grid-config.ghostty"
    $lines = @(
        "window-show-tab-bar = never"
        "command = direct:cmd.exe /D /Q"
        "window-width = 120"
        "window-height = 45"
    )
    [System.IO.File]::WriteAllText(
        $gridConfigPath,
        (($lines -join [System.Environment]::NewLine) + [System.Environment]::NewLine),
        [System.Text.UTF8Encoding]::new($false)
    )

    $gridProcess = $null
    try {
        $gridProcess = Start-Process `
            -FilePath $executablePath `
            -WindowStyle Hidden `
            -ArgumentList @(
                "--config-default-files=false"
                "--config-file=`"$gridConfigPath`""
                "--maximize=false"
                "--fullscreen=false"
                "--confirm-close-surface=false"
                "--quit-after-last-window-closed=true"
                "--title=Ghostty-window-state-grid-test"
            ) `
            -RedirectStandardOutput (Join-Path $logDirectory "$sessionName.grid.stdout.log") `
            -RedirectStandardError (Join-Path $logDirectory "$sessionName.grid.stderr.log") `
            -PassThru
        Wait-ForCondition -Description "grid test window creation" -Condition {
            [GhosttyWindowStateNative]::FindWindow($gridProcess.Id, $surfaceClass) -ne [IntPtr]::Zero
        }
        $gridWindow = [GhosttyWindowStateNative]::FindWindow($gridProcess.Id, $surfaceClass)
        $null = [GhosttyWindowStateNative]::ShowWindow($gridWindow, $swRestore)
        $gridWindow = Wait-ForMainWindow -Process $gridProcess
        $gridSurface = Wait-ForChildSurface `
            -ParentHandle $gridWindow `
            -Message "Ghostty surface child window was not found for the grid test."

        # The ConPTY is created with the placeholder grid and resized once
        # the core has synced the initial size; the IO thread applies that on
        # a coalescing timer. Let startup settle so the first measurement
        # reflects the steady state rather than that brief window.
        Start-Sleep -Milliseconds 1500

        # Row counts before and after a 1px resize must match: the startup
        # grid has to reflect window-width/window-height already.
        $rowsAtStart = Get-TerminalRows `
            -Handle $gridSurface `
            -MarkerPath $gridMarkerPath `
            -Description "terminal rows at start"
        $startRectangle = Get-WindowRectangle -Handle $gridWindow
        if (-not [GhosttyWindowStateNative]::SetWindowPos(
            $gridWindow,
            [IntPtr]::Zero,
            $startRectangle.X,
            $startRectangle.Y,
            $startRectangle.Width + 1,
            $startRectangle.Height + 1,
            $swpNoZOrder -bor $swpNoActivate
        )) {
            throw "SetWindowPos failed while nudging the grid test window."
        }
        # The IO thread coalesces resizes on a timer before ConPTY is resized.
        Start-Sleep -Milliseconds 500
        $rowsAfterResize = Get-TerminalRows `
            -Handle $gridSurface `
            -MarkerPath $gridResizedMarkerPath `
            -Description "terminal rows after resize"
        # window-height=45 sizes the window to exactly 45 rows, so the very
        # first measurement must already report 45; a smaller value means the
        # startup size never reached the terminal. (This needs a work area
        # tall enough for 45 rows, roughly 1100px at 96 DPI.)
        if ($rowsAtStart -ne 45) {
            throw "The terminal reported $rowsAtStart rows right after start but window-height=45 was configured; the initial window size was not applied to the terminal (after a resize it reports $rowsAfterResize)."
        }
        if ($rowsAtStart -ne $rowsAfterResize) {
            throw "The terminal grid at start ($rowsAtStart rows) does not match the grid after a 1px resize ($rowsAfterResize rows)."
        }

        if (-not [GhosttyWindowStateNative]::PostMessageW(
            $gridWindow,
            $wmClose,
            [UIntPtr]::Zero,
            [IntPtr]::Zero
        )) {
            throw "Failed to close the grid test window."
        }
        if (-not $gridProcess.WaitForExit($timeoutMilliseconds)) {
            throw "The grid test process did not exit after WM_CLOSE."
        }
        if ($gridProcess.ExitCode -ne 0) {
            throw "The grid test process exited with code $($gridProcess.ExitCode)."
        }
        Write-Verbose "Validated the initial terminal grid ($rowsAtStart rows)."
        return [pscustomobject]@{
            RowsAtStart = $rowsAtStart
            RowsAfterResize = $rowsAfterResize
            Consistent = $true
            ExitCode = $gridProcess.ExitCode
        }
    } catch {
        # Preserve grid-process evidence before removing its temporary inputs.
        # A startup timeout must not be reduced to the parent process's log.
        try {
            foreach ($path in @($gridConfigPath, $gridMarkerPath, $gridResizedMarkerPath)) {
                if ([System.IO.File]::Exists($path)) {
                    Copy-Item -LiteralPath $path -Destination (
                        Join-Path $logDirectory "$sessionName.$([IO.Path]::GetFileName($path))"
                    )
                }
            }
            if ($gridProcess -and -not $gridProcess.HasExited -and
                (Get-Variable gridWindow -ErrorAction SilentlyContinue)) {
                Add-Type -AssemblyName System.Drawing
                $captureRect = Get-WindowRectangle -Handle $gridWindow
                $bitmap = [System.Drawing.Bitmap]::new($captureRect.Width, $captureRect.Height)
                try {
                    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
                    try {
                        $graphics.CopyFromScreen($captureRect.X, $captureRect.Y, 0, 0, $bitmap.Size)
                    } finally { $graphics.Dispose() }
                    $bitmap.Save((Join-Path $logDirectory "$sessionName.grid-failure.png"), [System.Drawing.Imaging.ImageFormat]::Png)
                } finally { $bitmap.Dispose() }
            }
        } catch { Write-Warning "Could not capture grid failure evidence: $_" }
        throw
    } finally {
        if ($null -ne $gridProcess -and -not $gridProcess.HasExited) {
            $gridProcess.Kill()
            $null = $gridProcess.WaitForExit($timeoutMilliseconds)
        }
        foreach ($path in @($gridConfigPath, $gridMarkerPath, $gridResizedMarkerPath)) {
            if ([System.IO.File]::Exists($path)) {
                [System.IO.File]::Delete($path)
            }
        }
    }
}

function Send-TestText {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$Handle,
        [Parameter(Mandatory)]
        [string]$Text
    )

    foreach ($unit in $Text.ToCharArray()) {
        if (-not [GhosttyWindowStateNative]::PostMessageW(
            $Handle,
            $wmChar,
            [UIntPtr]::new([uint16]$unit),
            [IntPtr]::Zero
        )) {
            throw "Failed to send terminal text to Ghostty."
        }
    }
}

# cmd.exe keeps a redirected file open while it writes, so a read between the
# file's creation and the shell's write fails with a sharing violation. Treat
# that as "not ready yet" rather than letting it fail the run.
function Test-MarkerContent {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$Expected
    )

    if (-not [System.IO.File]::Exists($Path)) {
        return $false
    }
    try {
        return [bool]([System.IO.File]::ReadAllText($Path).Trim() -eq $Expected)
    } catch [System.IO.IOException] {
        return $false
    }
}

function Send-TestClick {
    param(
        [Parameter(Mandatory = $true)]
        [IntPtr]$Handle,
        [Parameter(Mandatory = $true)]
        [string]$Description
    )

    Wait-ForReleasedModifiers -Description $Description
    $rect = [GhosttyWindowStateNative+RECT]::new()
    if (-not [GhosttyWindowStateNative]::GetClientRect($Handle, [ref]$rect)) {
        throw "GetClientRect failed for the $Description click target."
    }
    $x = [int](($rect.Right - $rect.Left) / 2)
    $y = [int](($rect.Bottom - $rect.Top) / 2)
    $lparam = [IntPtr]::new(($y -shl 16) -bor $x)
    if (-not [GhosttyWindowStateNative]::PostMessageW(
            $Handle,
            $wmLButtonDown,
            [UIntPtr]::new(1),
            $lparam
        ) -or -not [GhosttyWindowStateNative]::PostMessageW(
            $Handle,
            $wmLButtonUp,
            [UIntPtr]::Zero,
            $lparam
        )) {
        throw "Failed to click the $Description."
    }
}

function Send-TestProcessKey {
    param(
        [Parameter(Mandatory = $true)]
        [IntPtr]$Handle,
        [Parameter(Mandatory = $true)]
        [int]$ScanCode,
        [Parameter(Mandatory = $true)]
        [string]$Description
    )

    $lparam = [IntPtr]::new([int64]$ScanCode -shl 16)
    if (-not [GhosttyWindowStateNative]::PostMessageW(
            $Handle,
            $wmKeyDown,
            [UIntPtr]::new($vkProcessKey),
            $lparam
        ) -or -not [GhosttyWindowStateNative]::PostMessageW(
            $Handle,
            $wmKeyUp,
            [UIntPtr]::new($vkProcessKey),
            $lparam
        )) {
        throw "Failed to send the $Description IME process key to Ghostty."
    }
}

function Send-TestKey {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$Handle,
        [Parameter(Mandatory)]
        [uint32]$VirtualKey,
        [Parameter(Mandatory)]
        [string]$Description
    )

    Wait-ForReleasedModifiers -Description $Description
    if (-not [GhosttyWindowStateNative]::PostMessageW(
        $Handle,
        $wmKeyDown,
        [UIntPtr]::new($VirtualKey),
        [IntPtr]::Zero
    ) -or -not [GhosttyWindowStateNative]::PostMessageW(
        $Handle,
        $wmKeyUp,
        [UIntPtr]::new($VirtualKey),
        [IntPtr]::Zero
    )) {
        throw "Failed to send the $Description key to Ghostty."
    }
}

function Wait-ForMainWindow {
    param(
        [Parameter(Mandatory)]
        [System.Diagnostics.Process]$Process
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($stopwatch.ElapsedMilliseconds -lt $timeoutMilliseconds) {
        $Process.Refresh()
        if ($Process.HasExited) {
            throw "Ghostty exited before creating a top-level window."
        }

        $handle = $Process.MainWindowHandle
        if ($handle -ne [IntPtr]::Zero -and
            [GhosttyWindowStateNative]::IsWindowVisible($handle)) {
            Set-TestWindowTopmost -Handle $handle
            return $handle
        }
        Start-Sleep -Milliseconds 50
    }

    throw "Timed out waiting for the Ghostty top-level window."
}

function Get-ProcessTopLevelWindows {
    param(
        [Parameter(Mandatory)]
        [uint32]$ProcessId
    )

    @(
        [GhosttyWindowStateNative]::FindWindows(
            $ProcessId,
            $surfaceClass
        )
    )
}

function Get-WindowRectangle {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$Handle
    )

    $rect = [GhosttyWindowStateNative+RECT]::new()
    if (-not [GhosttyWindowStateNative]::GetWindowRect($Handle, [ref]$rect)) {
        throw "GetWindowRect failed for handle $Handle."
    }

    [pscustomobject]@{
        X = $rect.Left
        Y = $rect.Top
        Width = $rect.Right - $rect.Left
        Height = $rect.Bottom - $rect.Top
    }
}

function Wait-ForProcessWindow {
    param(
        [Parameter(Mandatory)]
        [uint32]$ProcessId,
        [Parameter(Mandatory)]
        [string]$ClassName
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($stopwatch.ElapsedMilliseconds -lt $timeoutMilliseconds) {
        $handle = [GhosttyWindowStateNative]::FindWindow($ProcessId, $ClassName)
        if ($handle -ne [IntPtr]::Zero -and
            [GhosttyWindowStateNative]::IsWindowVisible($handle)) {
            return $handle
        }
        Start-Sleep -Milliseconds 50
    }

    throw "Timed out waiting for the $ClassName window."
}

function Wait-ForOwnedProcessWindow {
    param(
        [Parameter(Mandatory)]
        [uint32]$ProcessId,
        [Parameter(Mandatory)]
        [string]$ClassName,
        [Parameter(Mandatory)]
        [IntPtr]$OwnerHandle
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($stopwatch.ElapsedMilliseconds -lt $timeoutMilliseconds) {
        $handle = @(
            [GhosttyWindowStateNative]::FindWindows($ProcessId, $ClassName) |
                Where-Object {
                    [GhosttyWindowStateNative]::GetWindow($_, $gwOwner) -eq `
                        $OwnerHandle
                }
        ) | Select-Object -First 1
        if ($handle -and
            [GhosttyWindowStateNative]::IsWindowVisible($handle)) {
            return [IntPtr]$handle
        }
        Start-Sleep -Milliseconds 50
    }

    throw "Timed out waiting for the $ClassName window owned by $OwnerHandle."
}

function Get-TabBarLayout {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$ParentHandle,
        [Parameter(Mandatory)]
        [IntPtr]$TabBarHandle
    )

    $client = [GhosttyWindowStateNative+RECT]::new()
    if (-not [GhosttyWindowStateNative]::GetClientRect(
        $ParentHandle,
        [ref]$client
    )) {
        throw "GetClientRect failed for handle $ParentHandle."
    }
    $origin = [GhosttyWindowStateNative+POINT]::new()
    if (-not [GhosttyWindowStateNative]::ClientToScreen(
        $ParentHandle,
        [ref]$origin
    )) {
        throw "ClientToScreen failed for handle $ParentHandle."
    }

    $tabBar = Get-WindowRectangle -Handle $TabBarHandle
    $tabBarOwner = [GhosttyWindowStateNative]::GetWindow($TabBarHandle, $gwOwner)
    $clientWidth = $client.Right - $client.Left
    $parentDpi = [GhosttyWindowStateNative]::GetDpiForWindow($ParentHandle)
    $tabBarDpi = [GhosttyWindowStateNative]::GetDpiForWindow($TabBarHandle)
    $expectedHeight = [Math]::Truncate((32 * $parentDpi + 48) / 96)

    if ($tabBar.X -ne $origin.X -or $tabBar.Y -ne $origin.Y) {
        throw "Tab bar origin does not match the parent client origin."
    }
    if ($tabBar.Width -ne $clientWidth) {
        throw "Tab bar width does not match the parent client width."
    }
    if ($tabBar.Height -ne $expectedHeight) {
        throw "Tab bar height $($tabBar.Height) does not match expected height $expectedHeight (parent DPI $parentDpi, tab bar DPI $tabBarDpi)."
    }
    if ($tabBarDpi -ne $parentDpi) {
        throw "Tab bar DPI $tabBarDpi does not match parent DPI $parentDpi."
    }
    if ($tabBarOwner -ne $ParentHandle) {
        throw "Tab bar owner $tabBarOwner does not match parent $ParentHandle."
    }

    [pscustomobject]@{
        ParentDpi = $parentDpi
        TabBarDpi = $tabBarDpi
        Owner = $tabBarOwner.ToInt64()
        X = $tabBar.X
        Y = $tabBar.Y
        Width = $tabBar.Width
        Height = $tabBar.Height
    }
}

function Wait-ForTabBarLayout {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$ParentHandle,
        [Parameter(Mandatory)]
        [IntPtr]$TabBarHandle
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $lastError = $null
    while ($stopwatch.ElapsedMilliseconds -lt $timeoutMilliseconds) {
        try {
            return Get-TabBarLayout `
                -ParentHandle $ParentHandle `
                -TabBarHandle $TabBarHandle
        } catch {
            $lastError = $_.Exception.Message
        }
        Start-Sleep -Milliseconds 50
    }

    throw "Timed out waiting for the tab bar layout: $lastError"
}

function Get-SplitDividerLayout {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$ParentHandle,
        [Parameter(Mandatory)]
        [IntPtr]$TabBarHandle,
        [Parameter(Mandatory)]
        [IntPtr]$DividerHandle
    )

    $client = [GhosttyWindowStateNative+RECT]::new()
    if (-not [GhosttyWindowStateNative]::GetClientRect(
        $ParentHandle,
        [ref]$client
    )) {
        throw "GetClientRect failed for handle $ParentHandle."
    }
    $origin = [GhosttyWindowStateNative+POINT]::new()
    if (-not [GhosttyWindowStateNative]::ClientToScreen(
        $ParentHandle,
        [ref]$origin
    )) {
        throw "ClientToScreen failed for handle $ParentHandle."
    }

    $tabBar = Get-WindowRectangle -Handle $TabBarHandle
    $divider = Get-WindowRectangle -Handle $DividerHandle
    $parentDpi = [GhosttyWindowStateNative]::GetDpiForWindow($ParentHandle)
    $dividerDpi = [GhosttyWindowStateNative]::GetDpiForWindow($DividerHandle)
    $dividerOwner = [GhosttyWindowStateNative]::GetWindow($DividerHandle, $gwOwner)
    $clientWidth = $client.Right - $client.Left
    $clientHeight = $client.Bottom - $client.Top
    $contentTop = $origin.Y + $tabBar.Height
    $contentBottom = $origin.Y + $clientHeight
    $maximumDividerWidth = [Math]::Max(
        2,
        [Math]::Truncate((2 * $parentDpi + 48) / 96)
    )

    if ($dividerOwner -ne $ParentHandle) {
        throw "Split divider owner $dividerOwner does not match parent $ParentHandle."
    }
    if ($dividerDpi -ne $parentDpi) {
        throw "Split divider DPI $dividerDpi does not match parent DPI $parentDpi."
    }
    if ($divider.Width -lt 1 -or $divider.Width -gt $maximumDividerWidth) {
        throw "Vertical split divider width $($divider.Width) is outside the expected range."
    }
    if ($divider.Height -le $divider.Width) {
        throw "Expected a vertical split divider, got $($divider.Width)x$($divider.Height)."
    }
    if ($divider.X -lt $origin.X -or
        $divider.X + $divider.Width -gt $origin.X + $clientWidth) {
        throw "Split divider is outside the parent client width."
    }
    if ($divider.Y -ne $contentTop -or
        $divider.Y + $divider.Height -ne $contentBottom) {
        throw "Split divider does not span the terminal content height."
    }

    [pscustomobject]@{
        ParentDpi = $parentDpi
        DividerDpi = $dividerDpi
        Owner = $dividerOwner.ToInt64()
        X = $divider.X
        Y = $divider.Y
        Width = $divider.Width
        Height = $divider.Height
    }
}

function Wait-ForSplitDividerLayout {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$ParentHandle,
        [Parameter(Mandatory)]
        [IntPtr]$TabBarHandle,
        [Parameter(Mandatory)]
        [IntPtr]$DividerHandle
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $lastError = $null
    while ($stopwatch.ElapsedMilliseconds -lt $timeoutMilliseconds) {
        try {
            return Get-SplitDividerLayout `
                -ParentHandle $ParentHandle `
                -TabBarHandle $TabBarHandle `
                -DividerHandle $DividerHandle
        } catch {
            $lastError = $_.Exception.Message
        }
        Start-Sleep -Milliseconds 50
    }

    throw "Timed out waiting for the split divider layout: $lastError"
}

function Test-ScrollbarHistoryBoundaries {
    $historyConfigPath = Join-Path $sessionDirectory "scrollbar-history-config.ghostty"
    $historyMarkerPath = Join-Path $sessionDirectory "scrollbar-history-complete.txt"
    $historyCommandPath = Join-Path $sessionDirectory "scrollbar-history-output.cmd"
    $historyStdoutPath = Join-Path $logDirectory "$sessionName.scrollbar-history.stdout.log"
    $historyStderrPath = Join-Path $logDirectory "$sessionName.scrollbar-history.stderr.log"
    $historyEvidencePath = Join-Path $logDirectory "$sessionName.scrollbar-history.txt"
    $historyProcess = $null
    $historyForcedTermination = $false
    $historySnapshotDirectory = $null

    $configLines = @(
        "window-show-tab-bar = never"
        "scrollbar = system"
        "scrollback-limit-bytes = unlimited"
        "scrollback-limit-lines = 64"
        "command = direct:cmd.exe /D /Q"
        "window-width = 120"
        "window-height = 45"
    )
    [System.IO.File]::WriteAllText(
        $historyConfigPath,
        ($configLines -join [System.Environment]::NewLine) + [System.Environment]::NewLine,
        [System.Text.UTF8Encoding]::new($false)
    )
    $commandLines = @(
        "@echo off"
        "echo history-boundary-FIRST"
        "for /L %%i in (1,1,2000) do echo history-boundary-row-%%i"
        "echo history-boundary-LAST"
        ">`"$historyMarkerPath`" echo complete"
    )
    [System.IO.File]::WriteAllText(
        $historyCommandPath,
        ($commandLines -join [System.Environment]::NewLine) + [System.Environment]::NewLine,
        [System.Text.ASCIIEncoding]::new()
    )

    try {
        $historyProcess = Start-Process `
            -FilePath $executablePath `
            -ArgumentList @(
                "--config-default-files=false"
                "--config-file=`"$historyConfigPath`""
                "--keybind=f1=write_scrollback_file:paste"
                "--quit-after-last-window-closed=true"
                "--confirm-close-surface=false"
                "--title=Ghostty-scrollbar-history-test"
            ) `
            -RedirectStandardOutput $historyStdoutPath `
            -RedirectStandardError $historyStderrPath `
            -PassThru
        $historyWindow = Wait-ForMainWindow -Process $historyProcess
        $historySurface = Wait-ForChildSurface `
            -ParentHandle $historyWindow `
            -Message "The scrollbar history test surface was not created."
        $historyBar = [GhosttyWindowStateNative]::FindWindow(
            $historyProcess.Id,
            $scrollbarClass
        )
        if ($historyBar -eq [IntPtr]::Zero) {
            throw "The scrollbar history test overlay was not created."
        }
        Set-TestWindowTopmost -Handle $historyWindow, $historyBar

        $emptyClient = [GhosttyWindowStateNative+RECT]::new()
        if (-not [GhosttyWindowStateNative]::GetClientRect($historySurface, [ref]$emptyClient)) {
            throw "Could not read the empty-history surface size."
        }
        $emptyHover = [IntPtr]::new(
            (([int]($emptyClient.Bottom / 2)) -shl 16) -bor ($emptyClient.Right - 3)
        )
        for ($attempt = 0; $attempt -lt 5; $attempt++) {
            $null = [GhosttyWindowStateNative]::PostMessageW(
                $historySurface,
                0x0200,
                [UIntPtr]::Zero,
                $emptyHover
            )
            Start-Sleep -Milliseconds 100
            if ([GhosttyWindowStateNative]::IsWindowVisible($historyBar)) {
                throw "The overlay scrollbar became visible with empty history."
            }
        }

        Send-TestText -Handle $historySurface -Text "`"$historyCommandPath`""
        Send-TestKey -Handle $historySurface -VirtualKey $vkReturn -Description "history-limit output"
        Wait-ForCondition -Description "history-limit output completion" -Condition {
            Test-MarkerContent -Path $historyMarkerPath -Expected "complete"
        }
        # The shell can create the marker before the renderer has consumed the
        # final ConPTY output batch and published its last scrollbar state.
        Start-Sleep -Milliseconds 750
        $historyThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $historySurface `
            -BarHandle $historyBar `
            -Condition {
                param($thumb)
                $thumb.Height -ge 10 -and $thumb.Height -lt $thumb.TrackHeight
            } `
            -Description "the reached-history-limit scrollbar thumb"

        $tempRoot = [System.IO.Path]::GetFullPath(
            [System.IO.Path]::GetTempPath()
        ).TrimEnd([System.IO.Path]::DirectorySeparatorChar)
        $tempDirectoriesBefore = @{}
        foreach ($directory in Get-ChildItem -LiteralPath $tempRoot -Directory) {
            $tempDirectoriesBefore[$directory.FullName] = $true
        }
        Send-TestKey `
            -Handle $historySurface `
            -VirtualKey $vkF1 `
            -Description "paste scrollback snapshot path"
        $historySnapshotPath = $null
        $snapshotWait = [System.Diagnostics.Stopwatch]::StartNew()
        while ($snapshotWait.ElapsedMilliseconds -lt $timeoutMilliseconds -and
            $null -eq $historySnapshotPath) {
            foreach ($directory in Get-ChildItem -LiteralPath $tempRoot -Directory) {
                if ($tempDirectoriesBefore.ContainsKey($directory.FullName)) {
                    continue
                }
                $candidate = Join-Path $directory.FullName "history.txt"
                if ([System.IO.File]::Exists($candidate)) {
                    $historySnapshotDirectory = $directory.FullName
                    $historySnapshotPath = $candidate
                    break
                }
            }
            if ($null -eq $historySnapshotPath) {
                Start-Sleep -Milliseconds 50
            }
        }
        if ($null -eq $historySnapshotPath) {
            throw "Timed out waiting for the exported history-limit scrollback."
        }
        $stableLength = -1L
        $stableSamples = 0
        $stableWait = [System.Diagnostics.Stopwatch]::StartNew()
        while ($stableWait.ElapsedMilliseconds -lt $timeoutMilliseconds -and
            $stableSamples -lt 3) {
            try {
                $currentLength = [System.IO.FileInfo]::new(
                    $historySnapshotPath
                ).Length
                if ($currentLength -gt 0 -and $currentLength -eq $stableLength) {
                    $stableSamples++
                } else {
                    $stableLength = $currentLength
                    $stableSamples = 0
                }
            } catch [System.IO.IOException] {
                $stableSamples = 0
            }
            Start-Sleep -Milliseconds 100
        }
        if ($stableSamples -lt 3) {
            throw "The exported history-limit scrollback did not become stable."
        }
        $historyDump = [System.IO.File]::ReadAllText($historySnapshotPath)
        [System.IO.File]::WriteAllText(
            $historyEvidencePath,
            $historyDump,
            [System.Text.UTF8Encoding]::new($false)
        )
        if ($historyDump.Contains("history-boundary-FIRST")) {
            throw "The oldest history marker remained after exceeding the configured line limit."
        }
        $retainedMatches = [regex]::Matches(
            $historyDump,
            "(?m)^history-boundary-row-(\d+)\s*$"
        )
        $retainedRows = $retainedMatches.Count
        if ($retainedRows -le 0 -or $retainedRows -ge 2000) {
            throw "Expected a trimmed but non-empty history; retained $retainedRows of 2000 rows."
        }
        $retainedNumbers = @(
            $retainedMatches | ForEach-Object {
                [int]$_.Groups[1].Value
            }
        )
        $oldestRetainedRow = ($retainedNumbers | Measure-Object -Minimum).Minimum
        $newestRetainedRow = ($retainedNumbers | Measure-Object -Maximum).Maximum
        if ($oldestRetainedRow -le 1 -or $newestRetainedRow -lt 1900) {
            throw "History trimming retained an unexpected row range: $oldestRetainedRow..$newestRetainedRow."
        }

        $null = [GhosttyWindowStateNative]::PostMessageW(
            $historyWindow,
            $wmClose,
            [UIntPtr]::Zero,
            [IntPtr]::Zero
        )
        if (-not $historyProcess.WaitForExit($timeoutMilliseconds)) {
            throw "The scrollbar history process did not exit."
        }
        if ($historyProcess.ExitCode -ne 0) {
            throw "The scrollbar history process exited with code $($historyProcess.ExitCode)."
        }

        return [pscustomobject]@{
            EmptyHistoryHidden = $true
            ConfiguredLineLimit = 64
            ProducedRows = 2000
            RetainedRows = $retainedRows
            OldestRetainedRow = $oldestRetainedRow
            NewestRetainedRow = $newestRetainedRow
            OldestDiscarded = $true
            RecentHistoryRetained = $true
            Thumb = $historyThumb
            ExitCode = $historyProcess.ExitCode
            ForcedTermination = $historyForcedTermination
            StdoutLog = $historyStdoutPath
            StderrLog = $historyStderrPath
            HistoryEvidence = $historyEvidencePath
        }
    } finally {
        if ($null -ne $historyProcess -and -not $historyProcess.HasExited) {
            $historyProcess.Kill()
            $historyForcedTermination = $true
            $null = $historyProcess.WaitForExit($timeoutMilliseconds)
        }
        foreach ($path in @(
            $historyConfigPath,
            $historyMarkerPath,
            $historyCommandPath
        )) {
            if ([System.IO.File]::Exists($path)) {
                [System.IO.File]::Delete($path)
            }
        }
        if ($null -ne $historySnapshotDirectory -and
            [System.IO.Directory]::Exists($historySnapshotDirectory)) {
            $resolvedSnapshotDirectory = [System.IO.Path]::GetFullPath(
                $historySnapshotDirectory
            ).TrimEnd([System.IO.Path]::DirectorySeparatorChar)
            $resolvedTempRoot = [System.IO.Path]::GetFullPath(
                [System.IO.Path]::GetTempPath()
            ).TrimEnd([System.IO.Path]::DirectorySeparatorChar)
            $snapshotParent = [System.IO.Directory]::GetParent(
                $resolvedSnapshotDirectory
            )
            if ($null -eq $snapshotParent -or
                $snapshotParent.FullName.TrimEnd(
                    [System.IO.Path]::DirectorySeparatorChar
                ) -ne $resolvedTempRoot) {
                throw "Refusing to remove unexpected history snapshot directory: $resolvedSnapshotDirectory"
            }
            [System.IO.Directory]::Delete($resolvedSnapshotDirectory, $true)
        }
    }
}

function Get-OverlayScrollbarLayouts {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$ParentHandle,
        [Parameter(Mandatory)]
        [IntPtr[]]$PaneHandles,
        [Parameter(Mandatory)]
        [IntPtr[]]$BarHandles
    )

    if ($PaneHandles.Count -ne $BarHandles.Count) {
        throw "Expected one overlay scrollbar per pane; found $($PaneHandles.Count) panes and $($BarHandles.Count) bars."
    }

    $remaining = [System.Collections.Generic.List[IntPtr]]::new()
    foreach ($barHandle in $BarHandles) {
        $remaining.Add($barHandle)
    }
    $layouts = @()
    foreach ($paneHandle in $PaneHandles) {
        $pane = Get-WindowRectangle -Handle $paneHandle
        $match = $null
        foreach ($barHandle in @($remaining)) {
            $bar = Get-WindowRectangle -Handle $barHandle
            if ($bar.X + $bar.Width -eq $pane.X + $pane.Width -and
                $bar.Y -eq $pane.Y -and
                $bar.Height -eq $pane.Height) {
                $match = [pscustomobject]@{
                    PaneHandle = $paneHandle
                    BarHandle = $barHandle
                    Pane = $pane
                    Bar = $bar
                }
                break
            }
        }
        if ($null -eq $match) {
            throw "No overlay scrollbar matches pane $paneHandle at $($pane.X),$($pane.Y) $($pane.Width)x$($pane.Height)."
        }

        $owner = [GhosttyWindowStateNative]::GetWindow($match.BarHandle, $gwOwner)
        if ($owner -ne $ParentHandle) {
            throw "Overlay scrollbar owner $owner does not match parent $ParentHandle."
        }
        $dpi = [GhosttyWindowStateNative]::GetDpiForWindow($ParentHandle)
        $expectedWidth = [Math]::Max(1, [Math]::Truncate(14 * $dpi / 96))
        if ($match.Bar.Width -ne $expectedWidth) {
            throw "Overlay scrollbar width $($match.Bar.Width) does not match expected width $expectedWidth at DPI $dpi."
        }
        $layouts += $match
        $null = $remaining.Remove($match.BarHandle)
    }
    return $layouts
}

function Wait-ForOverlayScrollbarLayouts {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$ParentHandle,
        [Parameter(Mandatory)]
        [IntPtr[]]$PaneHandles,
        [Parameter(Mandatory)]
        [IntPtr[]]$BarHandles
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $lastError = $null
    while ($stopwatch.ElapsedMilliseconds -lt $timeoutMilliseconds) {
        try {
            return @(
                Get-OverlayScrollbarLayouts `
                    -ParentHandle $ParentHandle `
                    -PaneHandles $PaneHandles `
                    -BarHandles $BarHandles
            )
        } catch {
            $lastError = $_.Exception.Message
        }
        Start-Sleep -Milliseconds 50
    }

    throw "Timed out waiting for overlay scrollbar layouts: $lastError"
}

function Show-OnlyPaneScrollbar {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$PaneHandle,
        [Parameter(Mandatory)]
        [IntPtr]$BarHandle,
        [Parameter(Mandatory)]
        [IntPtr[]]$OtherBarHandles,
        [Parameter(Mandatory)]
        [string]$Description
    )

    $client = [GhosttyWindowStateNative+RECT]::new()
    if (-not [GhosttyWindowStateNative]::GetClientRect($PaneHandle, [ref]$client)) {
        throw "Could not read the pane size for $Description."
    }
    $x = $client.Right - 3
    $y = [int]($client.Bottom / 2)
    $hoverParam = [IntPtr]::new(($y -shl 16) -bor $x)
    Wait-ForCondition -Description $Description -Condition {
        if (-not [GhosttyWindowStateNative]::PostMessageW(
            $PaneHandle,
            0x0200,
            [UIntPtr]::Zero,
            $hoverParam
        )) {
            throw "Could not hover the pane for $Description."
        }
        if (-not [GhosttyWindowStateNative]::IsWindowVisible($BarHandle)) {
            return $false
        }
        foreach ($other in $OtherBarHandles) {
            if ([GhosttyWindowStateNative]::IsWindowVisible($other)) {
                return $false
            }
        }
        return $true
    }
}

function Get-OverlayScrollbarThumb {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$BarHandle
    )

    $rect = Get-WindowRectangle -Handle $BarHandle
    $bitmap = [System.Drawing.Bitmap]::new($rect.Width, $rect.Height)
    try {
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        try {
            $graphics.CopyFromScreen($rect.X, $rect.Y, 0, 0, $bitmap.Size)
        } finally { $graphics.Dispose() }

        $sampleX = [Math]::Min($rect.Width - 1, [int]($rect.Width / 2))
        $bestTop = -1
        $bestHeight = 0
        $runTop = -1
        for ($y = 0; $y -lt $rect.Height; $y++) {
            $pixel = $bitmap.GetPixel($sampleX, $y)
            $bright = $pixel.R -gt 100 -and $pixel.G -gt 100 -and $pixel.B -gt 100
            if ($bright -and $runTop -lt 0) {
                $runTop = $y
            }
            if ((-not $bright -or $y -eq $rect.Height - 1) -and $runTop -ge 0) {
                $runEnd = if ($bright) { $y + 1 } else { $y }
                $runHeight = $runEnd - $runTop
                if ($runHeight -gt $bestHeight) {
                    $bestTop = $runTop
                    $bestHeight = $runHeight
                }
                $runTop = -1
            }
        }
        if ($bestHeight -lt 10) {
            $visible = [GhosttyWindowStateNative]::DescribeWindowAtPoint(
                $rect.X + $sampleX,
                $rect.Y + [int]($rect.Height / 2)
            )
            throw "Could not locate the overlay scrollbar thumb of $([GhosttyWindowStateNative]::DescribeWindow($BarHandle)); visible there: $visible."
        }        return [pscustomobject]@{
            Top = $bestTop
            Height = $bestHeight
            Bottom = $bestTop + $bestHeight
            TrackHeight = $rect.Height
        }
    } finally { $bitmap.Dispose() }
}

function Wait-ForOverlayScrollbarThumb {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$PaneHandle,
        [Parameter(Mandatory)]
        [IntPtr]$BarHandle,
        [Parameter(Mandatory)]
        [scriptblock]$Condition,
        [Parameter(Mandatory)]
        [string]$Description
    )

    $client = [GhosttyWindowStateNative+RECT]::new()
    if (-not [GhosttyWindowStateNative]::GetClientRect($PaneHandle, [ref]$client)) {
        throw "Could not read the pane size for $Description."
    }
    $hoverParam = [IntPtr]::new(
        (([int]($client.Bottom / 2)) -shl 16) -bor ($client.Right - 3)
    )
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $lastError = $null
    while ($stopwatch.ElapsedMilliseconds -lt $timeoutMilliseconds) {
        $null = [GhosttyWindowStateNative]::PostMessageW(
            $PaneHandle,
            0x0200,
            [UIntPtr]::Zero,
            $hoverParam
        )
        if ([GhosttyWindowStateNative]::IsWindowVisible($BarHandle)) {
            try {
                $thumb = Get-OverlayScrollbarThumb -BarHandle $BarHandle
                if (& $Condition $thumb) {
                    return $thumb
                }
                $lastError = "top=$($thumb.Top), height=$($thumb.Height), bottom=$($thumb.Bottom), track=$($thumb.TrackHeight)"
            } catch {
                $lastError = $_.Exception.Message
            }
        }
        Start-Sleep -Milliseconds 50
    }

    throw "Timed out waiting for $Description. Last measurement error: $lastError"
}

# Prints 180 rows and then creates a marker file.
function Send-ScrollbackOutput {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$PaneHandle,
        [Parameter(Mandatory)]
        [string]$Prefix,
        [Parameter(Mandatory)]
        [string]$MarkerPath
    )

    Send-TestText -Handle $PaneHandle -Text "(for /L %i in (1,1,180) do @echo $Prefix-%i) & echo complete>`"$MarkerPath`""
    Send-TestKey -Handle $PaneHandle -VirtualKey $vkReturn -Description "$Prefix output"
}

# The shell can finish before the terminal has consumed its output. Scrolling
# before that starts from a shorter history, so also wait until the thumb has
# kept its height for half a second.
function Wait-ForScrollbackOutput {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$PaneHandle,
        [Parameter(Mandatory)]
        [IntPtr]$BarHandle,
        [Parameter(Mandatory)]
        [string]$MarkerPath
    )

    Wait-ForCondition -Description "scrollback output completion" -Condition {
        Test-MarkerContent -Path $MarkerPath -Expected "complete"
    }
    $state = @{ Height = -1; Since = [System.Diagnostics.Stopwatch]::StartNew() }
    $null = Wait-ForOverlayScrollbarThumb `
        -PaneHandle $PaneHandle `
        -BarHandle $BarHandle `
        -Condition {
            param($thumb)
            if ($thumb.Height -ne $state.Height) {
                $state.Height = $thumb.Height
                $state.Since.Restart()
            }
            $state.Since.ElapsedMilliseconds -ge 500
        } `
        -Description "a constant scrollbar thumb height after the output"
}

function Start-OverlayScrollbarDrag {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$BarHandle,
        [Parameter(Mandatory)]
        [int]$Y
    )

    $rect = Get-WindowRectangle -Handle $BarHandle
    $x = [int]($rect.Width / 2)
    $mouse = [IntPtr]::new(($Y -shl 16) -bor $x)
    $null = [GhosttyWindowStateNative]::SendMessageW(
        $BarHandle,
        $wmLButtonDown,
        [UIntPtr]::new(1),
        $mouse
    )
}

function Move-OverlayScrollbarDrag {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$BarHandle,
        [Parameter(Mandatory)]
        [int]$Y
    )

    $rect = Get-WindowRectangle -Handle $BarHandle
    $x = [int]($rect.Width / 2)
    $mouse = [IntPtr]::new(($Y -shl 16) -bor $x)
    $null = [GhosttyWindowStateNative]::SendMessageW(
        $BarHandle,
        0x0200,
        [UIntPtr]::new(1),
        $mouse
    )
}

function Stop-OverlayScrollbarDrag {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$BarHandle,
        [Parameter(Mandatory)]
        [int]$Y
    )

    $rect = Get-WindowRectangle -Handle $BarHandle
    $x = [int]($rect.Width / 2)
    $mouse = [IntPtr]::new(($Y -shl 16) -bor $x)
    $null = [GhosttyWindowStateNative]::SendMessageW(
        $BarHandle,
        $wmLButtonUp,
        [UIntPtr]::Zero,
        $mouse
    )
}

function Test-RestoredRectangle {
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Initial,
        [Parameter(Mandatory)]
        [pscustomobject]$Restored
    )

    $tolerance = 2
    foreach ($property in @("X", "Y", "Width", "Height")) {
        $difference = [Math]::Abs($Initial.$property - $Restored.$property)
        if ($difference -gt $tolerance) {
            throw "Restored $property differs by $difference pixels."
        }
    }
}

function Test-ShellEligibility {
    param(
        [Parameter(Mandatory)]
        [IntPtr]$Handle
    )

    $style = [uint64][GhosttyWindowStateNative]::GetWindowLongValue(
        $Handle,
        $gwlStyle
    )
    $extendedStyle = [uint64][GhosttyWindowStateNative]::GetWindowLongValue(
        $Handle,
        $gwlExStyle
    )
    $requiredStyle = [uint64](
        $wsCaption -bor
        $wsSysMenu -bor
        $wsThickFrame -bor
        $wsMinimizeBox -bor
        $wsMaximizeBox
    )
    $missingStyle = $requiredStyle -band (-bnot $style)
    if ($missingStyle -ne 0) {
        throw "Top-level window is missing required style bits 0x$($missingStyle.ToString('X8'))."
    }

    $owner = [GhosttyWindowStateNative]::GetWindow($Handle, $gwOwner)
    if ($owner -ne [IntPtr]::Zero) {
        throw "Top-level window unexpectedly has owner $owner."
    }

    $root = [GhosttyWindowStateNative]::GetAncestor($Handle, $gaRoot)
    if ($root -ne $Handle) {
        throw "MainWindowHandle is not the root top-level window."
    }

    if (($extendedStyle -band $wsExToolWindow) -ne 0) {
        throw "Top-level window is marked as WS_EX_TOOLWINDOW."
    }

    $cloaked = 0
    $dwmResult = [GhosttyWindowStateNative]::DwmGetWindowAttribute(
        $Handle,
        $dwmwaCloaked,
        [ref]$cloaked,
        4
    )
    if ($dwmResult -eq 0 -and $cloaked -ne 0) {
        throw "Top-level window is cloaked by DWM."
    }

    $visible = [GhosttyWindowStateNative]::IsWindowVisible($Handle)
    $largeIcon = [GhosttyWindowStateNative]::GetClassLongPtrValue(
        $Handle,
        $gclpHIcon
    )
    $smallIcon = [GhosttyWindowStateNative]::GetClassLongPtrValue(
        $Handle,
        $gclpHIconSm
    )
    if ($largeIcon -eq [IntPtr]::Zero -or $smallIcon -eq [IntPtr]::Zero) {
        throw "Top-level window class does not provide both large and small icons."
    }
    [pscustomobject]@{
        Style = "0x$($style.ToString('X8'))"
        ExtendedStyle = "0x$($extendedStyle.ToString('X8'))"
        Owner = $owner
        Root = $root
        LargeIcon = $largeIcon.ToInt64()
        SmallIcon = $smallIcon.ToInt64()
        DwmCloaked = if ($dwmResult -eq 0) { [bool]$cloaked } else { $null }
        SnapEligible = [bool](
            ($style -band $wsThickFrame) -and
            ($style -band $wsMaximizeBox)
        )
        AltTabEligible = [bool](
            $visible -and
            $owner -eq [IntPtr]::Zero -and
            ($extendedStyle -band $wsExToolWindow) -eq 0
        )
        TaskbarEligible = [bool](
            $visible -and
            $owner -eq [IntPtr]::Zero -and
            ($extendedStyle -band $wsExToolWindow) -eq 0
        )
    }
}

$process = $null
$windowHandle = [IntPtr]::Zero
$completed = $false
$forcedTermination = $false

try {
    [System.IO.Directory]::CreateDirectory($sessionDirectory) | Out-Null
    Set-TestConfig `
        -Path $configPath `
        -TabBarMode "always"
    $arguments = @(
        "--maximize=false"
        "--fullscreen=false"
        "--confirm-close-surface=false"
        "--quit-after-last-window-closed=true"
        "--title=Ghostty-window-state-test"
        # Ignore the user's %LOCALAPPDATA% configuration so results describe
        # the executable, not this machine's keybinds or window settings.
        "--config-default-files=false"
        "--config-file=`"$configPath`""
        "--keybind=f5=new_split:right"
        "--keybind=f6=reload_config"
        "--keybind=f7=new_window"
        "--keybind=f8=close_all_windows"
        "--keybind=f9=goto_window:next"
        "--keybind=f10=toggle_visibility"
        "--keybind=f11=close_surface"
    )
    if ($TestCommandPalette) {
        $arguments += "--keybind=f12=toggle_command_palette"
    }
    if ($TestOverlayScrollbar) {
        $arguments += @(
            "--keybind=f1=scroll_to_top"
            "--keybind=f2=scroll_to_bottom"
            "--keybind=f3=scroll_page_up"
            "--keybind=f4=search:overlay-row-73"
            "--keybind=f13=end_search"
            "--keybind=f14=navigate_search:previous"
        )
    }
    $previousGhosttyLog = [System.Environment]::GetEnvironmentVariable(
        $logVariable,
        [System.EnvironmentVariableTarget]::Process
    )
    $previousRecoveryTest = [System.Environment]::GetEnvironmentVariable(
        $recoveryVariable,
        [System.EnvironmentVariableTarget]::Process
    )
    $previousRecoveryFailures = [System.Environment]::GetEnvironmentVariable(
        $recoveryFailuresVariable,
        [System.EnvironmentVariableTarget]::Process
    )
    try {
        [System.Environment]::SetEnvironmentVariable(
            $logVariable,
            "stderr=true",
            [System.EnvironmentVariableTarget]::Process
        )
        if ($TestGpuRecovery -or $TestPowerResume) {
            [System.Environment]::SetEnvironmentVariable(
                $recoveryVariable,
                "1",
                [System.EnvironmentVariableTarget]::Process
            )
            [System.Environment]::SetEnvironmentVariable(
                $recoveryFailuresVariable,
                $GpuRecoveryFailures.ToString(),
                [System.EnvironmentVariableTarget]::Process
            )
        }
        $process = Start-Process `
            -FilePath $executablePath `
            -ArgumentList $arguments `
            -RedirectStandardOutput $stdoutPath `
            -RedirectStandardError $stderrPath `
            -PassThru
    } finally {
        [System.Environment]::SetEnvironmentVariable(
            $logVariable,
            $previousGhosttyLog,
            [System.EnvironmentVariableTarget]::Process
        )
        [System.Environment]::SetEnvironmentVariable(
            $recoveryVariable,
            $previousRecoveryTest,
            [System.EnvironmentVariableTarget]::Process
        )
        [System.Environment]::SetEnvironmentVariable(
            $recoveryFailuresVariable,
            $previousRecoveryFailures,
            [System.EnvironmentVariableTarget]::Process
        )
    }

    try {
        $null = $process.WaitForInputIdle($timeoutMilliseconds)
    } catch {
        # MainWindowHandle polling below also covers an early process exit.
    }

    $windowHandle = Wait-ForMainWindow -Process $process
    Write-Verbose "Found top-level window $windowHandle."
    $tabBarHandle = Wait-ForProcessWindow `
        -ProcessId $process.Id `
        -ClassName $tabBarClass
    Write-Verbose "Found tab bar window $tabBarHandle."
    $shellEligibility = Test-ShellEligibility -Handle $windowHandle

    Wait-ForCondition -Description "the initial restored state" -Condition {
        -not [GhosttyWindowStateNative]::IsZoomed($windowHandle) -and
            -not [GhosttyWindowStateNative]::IsIconic($windowHandle)
    }
    $initial = Get-WindowRectangle -Handle $windowHandle
    $initialTabBar = Wait-ForTabBarLayout `
        -ParentHandle $windowHandle `
        -TabBarHandle $tabBarHandle

    Add-Type -AssemblyName System.Windows.Forms
    $surfaceHandle = Wait-ForChildSurface `
        -ParentHandle $windowHandle `
        -Message "Ghostty surface child window was not found."

    if ($TestGpuRecovery -or $TestPowerResume) {
        # Executables built without -Dwin32-test-hooks=true ignore the
        # recovery messages; fail now instead of timing out later.
        $probe = [GhosttyWindowStateNative]::SendMessageW(
            $surfaceHandle,
            $wmTestRecoveryStatus,
            [UIntPtr]::new(1),
            [IntPtr]::Zero
        ).ToInt64()
        if ($probe -ne 1) {
            throw "The executable was built without -Dwin32-test-hooks=true; GPU recovery and power-resume checks need a build with the regression hooks (zig build -Dwin32-test-hooks=true or build-release.ps1 -TestHooks)."
        }
    }

    $markerValue = "ghostty-terminal-input"
    $markerCommand = "echo $markerValue>`"$inputMarkerPath`""
    Send-TestText -Handle $surfaceHandle -Text $markerCommand
    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkReturn `
        -Description "terminal Enter"
    Wait-ForCondition -Description "terminal input marker creation" -Condition {
        Test-MarkerContent -Path $inputMarkerPath -Expected $markerValue
    }
    $terminalInput = [pscustomobject]@{
        TextDelivered = $true
        EnterDelivered = $true
        CommandExecuted = $true
    }
    Write-Verbose "Validated terminal text input and command execution."

    # Keys an IME consumes must not reach the terminal. Type a command, send
    # Enter and Backspace the way Windows reports them during composition,
    # then finish the command for real. The marker content tells which of the
    # two leaked: an empty file means the Enter ran the command early, and
    # "C" means the Backspace deleted an already typed character.
    $imeValue = "CD"
    Send-TestText -Handle $surfaceHandle -Text "echo $imeValue"
    Send-TestProcessKey `
        -Handle $surfaceHandle `
        -ScanCode $scanReturn `
        -Description "composition Enter"
    Send-TestProcessKey `
        -Handle $surfaceHandle `
        -ScanCode $scanBackspace `
        -Description "composition Backspace"
    Send-TestText -Handle $surfaceHandle -Text ">`"$imeMarkerPath`""
    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkReturn `
        -Description "terminal Enter after IME process keys"
    try {
        Wait-ForCondition -Description "IME process key marker creation" -Condition {
            [System.IO.File]::Exists($imeMarkerPath)
        }
    } catch {
        # A leaked Enter runs "echo CD" before the redirect is typed, so the
        # shell never sees a command that would create the marker.
        throw "An Enter consumed by the IME reached the terminal: it ran the command line early, so the redirect never created the marker."
    }
    # The redirect creates the file before the shell writes to it.
    Start-Sleep -Milliseconds 500
    $imeContent = [System.IO.File]::ReadAllText($imeMarkerPath).Trim()
    if ($imeContent -ne $imeValue) {
        throw "A key consumed by the IME reached the terminal: expected '$imeValue' but the shell produced '$imeContent' (a missing last character means Backspace leaked)."
    }
    $imeProcessKeys = [pscustomobject]@{
        EnterSuppressed = $true
        BackspaceSuppressed = $true
        MarkerContent = $imeContent
    }
    Write-Verbose "Validated that IME process keys do not reach the terminal."

    $commandPalette = $null
    if ($TestCommandPalette) {
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF12 -Description "command palette"
        Wait-ForCondition -Description "command palette dialog" -Condition {
            @( [GhosttyWindowStateNative]::FindWindows($process.Id, "#32770") ).Count -gt 0
        }
        $paletteHandle = @( [GhosttyWindowStateNative]::FindWindows($process.Id, "#32770") )[0]
        Wait-ForCondition -Description "command palette controls" -Condition {
            [GhosttyWindowStateNative]::GetDlgItem($paletteHandle, 1201) -ne [IntPtr]::Zero -and
                [GhosttyWindowStateNative]::GetDlgItem($paletteHandle, 1202) -ne [IntPtr]::Zero
        }
        $listHandle = [GhosttyWindowStateNative]::GetDlgItem($paletteHandle, 1202)
        $commandCount = [GhosttyWindowStateNative]::SendMessageW(
            $listHandle, $lbGetCount, [UIntPtr]::Zero, [IntPtr]::Zero
        ).ToInt64()
        if ($commandCount -le 0) {
            throw "Command palette contains no commands."
        }
        $editHandle = [GhosttyWindowStateNative]::GetDlgItem($paletteHandle, 1201)
        if ($editHandle -eq [IntPtr]::Zero -or $commandCount -lt 2) {
            throw "Command palette cannot test keyboard selection."
        }
        $initialSelection = [GhosttyWindowStateNative]::SendMessageW(
            $listHandle, $lbGetCurSel, [UIntPtr]::Zero, [IntPtr]::Zero
        ).ToInt64()
        Send-TestKey -Handle $editHandle -VirtualKey $vkDown -Description "command palette Down"
        Wait-ForCondition -Description "command palette Down selection" -Condition {
            [GhosttyWindowStateNative]::SendMessageW(
                $listHandle, $lbGetCurSel, [UIntPtr]::Zero, [IntPtr]::Zero
            ).ToInt64() -eq ($initialSelection + 1)
        }
        Send-TestKey -Handle $editHandle -VirtualKey $vkUp -Description "command palette Up"
        Wait-ForCondition -Description "command palette Up selection" -Condition {
            [GhosttyWindowStateNative]::SendMessageW(
                $listHandle, $lbGetCurSel, [UIntPtr]::Zero, [IntPtr]::Zero
            ).ToInt64() -eq $initialSelection
        }
        Add-Type -AssemblyName System.Drawing
        Start-Sleep -Milliseconds 200
        $captureRect = Get-WindowRectangle -Handle $paletteHandle
        $paletteScreenshot = Join-Path $logDirectory "$sessionName.palette.png"
        $bitmap = [System.Drawing.Bitmap]::new($captureRect.Width, $captureRect.Height)
        try {
            $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
            try {
                $graphics.CopyFromScreen($captureRect.X, $captureRect.Y, 0, 0, $bitmap.Size)
            } finally { $graphics.Dispose() }
            $bitmap.Save($paletteScreenshot, [System.Drawing.Imaging.ImageFormat]::Png)
        } finally { $bitmap.Dispose() }
        $null = [GhosttyWindowStateNative]::PostMessageW(
            $paletteHandle, $wmCommand, [UIntPtr]::new(2), [IntPtr]::Zero
        )
        Wait-ForCondition -Description "command palette close" -Condition {
            -not [GhosttyWindowStateNative]::IsWindow($paletteHandle)
        }
        Wait-ForCondition -Description "terminal focus after command palette" -Condition {
            [GhosttyWindowStateNative]::GetFocusedWindow($windowHandle) -eq $surfaceHandle
        }
        $commandPalette = [pscustomobject]@{
            Entries = $commandCount
            ArrowSelection = $true
            Closed = $true
            FocusRestored = $true
            ImeProcessEnterSuppressed = $false
            ConfigReloadSafe = $false
            OwnerCloseSafe = $false
            Screenshot = $paletteScreenshot
        }
    }

    $rendererWakeup = $null
    $overlayScrollbar = $null
    if ($TestOverlayScrollbar) {
        $barHandle = [GhosttyWindowStateNative]::FindWindow($process.Id, $scrollbarClass)
        if ($barHandle -eq [IntPtr]::Zero) {
            throw "Overlay scrollbar child was not created."
        }
        Set-TestWindowTopmost -Handle $windowHandle, $barHandle
        Send-ScrollbackOutput -PaneHandle $surfaceHandle -Prefix "overlay-row" -MarkerPath $overlayMarkerPath
        Wait-ForScrollbackOutput -PaneHandle $surfaceHandle -BarHandle $barHandle -MarkerPath $overlayMarkerPath
        $null = [GhosttyWindowStateNative]::SetForegroundWindow($windowHandle)
        $surfaceRect = [GhosttyWindowStateNative+RECT]::new()
        if (-not [GhosttyWindowStateNative]::GetClientRect($surfaceHandle, [ref]$surfaceRect)) {
            throw "Could not read the terminal size for overlay scrollbar hover."
        }
        $x = $surfaceRect.Right - 3
        $y = [int]($surfaceRect.Bottom / 2)
        $hoverParam = [IntPtr]::new(($y -shl 16) -bor $x)
        Wait-ForCondition -Description "overlay scrollbar reveal" -Condition {
            if (-not [GhosttyWindowStateNative]::PostMessageW(
                $surfaceHandle, 0x0200, [UIntPtr]::Zero, $hoverParam
            )) {
                throw "Could not hover the overlay scrollbar."
            }
            [GhosttyWindowStateNative]::IsWindowVisible($barHandle)
        }
        $barRect = Get-WindowRectangle -Handle $barHandle
        Add-Type -AssemblyName System.Drawing
        $captureRect = Get-WindowRectangle -Handle $windowHandle
        $bitmap = [System.Drawing.Bitmap]::new($captureRect.Width, $captureRect.Height)
        $thumbPixels = 0
        try {
            $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
            try {
                $graphics.CopyFromScreen($captureRect.X, $captureRect.Y, 0, 0, $bitmap.Size)
            } finally { $graphics.Dispose() }
            $bitmap.Save($scrollbarScreenshot, [System.Drawing.Imaging.ImageFormat]::Png)
            $sampleX = [int]($barRect.X - $captureRect.X + ($barRect.Width / 2))
            for ($sampleY = [Math]::Max(0, $barRect.Y - $captureRect.Y);
                $sampleY -lt [Math]::Min($bitmap.Height, $barRect.Y - $captureRect.Y + $barRect.Height);
                $sampleY++) {
                $pixel = $bitmap.GetPixel($sampleX, $sampleY)
                if ($pixel.R -gt 100 -and $pixel.G -gt 100 -and $pixel.B -gt 100) {
                    $thumbPixels++
                }
            }
        } finally { $bitmap.Dispose() }
        if ($thumbPixels -lt 10) {
            throw "Overlay scrollbar was visible by HWND state but the captured image has no thumb pixels: $scrollbarScreenshot"
        }
        $bottomThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Bottom -ge $thumb.TrackHeight - 5
            } `
            -Description "the bottom scrollbar position"

        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF1 -Description "scroll to top"
        $topThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Top -le 5 -and $thumb.Top -lt $bottomThumb.Top
            } `
            -Description "the top scrollbar position"

        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF2 -Description "scroll to bottom"
        $null = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Bottom -ge $thumb.TrackHeight - 5
            } `
            -Description "the restored bottom scrollbar position"
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF3 -Description "scroll one page up"
        $pageUpThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Top -gt $topThumb.Top -and $thumb.Top -lt $bottomThumb.Top
            } `
            -Description "the page-up scrollbar position"

        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF2 -Description "scroll to bottom before wheel"
        $null = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Bottom -ge $thumb.TrackHeight - 5
            } `
            -Description "the bottom scrollbar position before wheel"
        $wheelUpWParam = [UIntPtr]::new(([uint64]120) -shl 16)
        if (-not [GhosttyWindowStateNative]::PostMessageW(
            $surfaceHandle,
            $wmMouseWheel,
            $wheelUpWParam,
            [IntPtr]::Zero
        )) {
            throw "Could not send the overlay scrollbar wheel input."
        }
        $wheelThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Top -lt $bottomThumb.Top
            } `
            -Description "the wheel-up scrollbar position"

        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF2 -Description "scroll to bottom before search"
        $null = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Bottom -ge $thumb.TrackHeight - 5
            } `
            -Description "the bottom scrollbar position before search"
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF4 -Description "scrollbar search result"
        Start-Sleep -Milliseconds 500
        Send-TestKey `
            -Handle $surfaceHandle `
            -VirtualKey $vkF14 `
            -Description "previous scrollbar search result"
        $searchThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Top -lt $bottomThumb.Top
            } `
            -Description "the search-result scrollbar position"
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF13 -Description "end scrollbar search"
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF2 -Description "restore bottom after scrollbar position checks"
        $dragBottomThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Bottom -ge $thumb.TrackHeight - 5
            } `
            -Description "the bottom scrollbar position before exact drag"
        $expectedDragTop = $topThumb.Top + [Math]::Truncate(
            ($dragBottomThumb.Top - $topThumb.Top) / 2
        )
        $dragStartY = $dragBottomThumb.Top + [Math]::Truncate($dragBottomThumb.Height / 2)
        $dragTargetY = $expectedDragTop + [Math]::Truncate($dragBottomThumb.Height / 2)
        Start-OverlayScrollbarDrag -BarHandle $barHandle -Y $dragStartY
        Move-OverlayScrollbarDrag -BarHandle $barHandle -Y $dragTargetY
        Stop-OverlayScrollbarDrag -BarHandle $barHandle -Y $dragTargetY
        $dragThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                # Drag input converts pixels to a terminal row and the updated
                # row back to pixels, with integer truncation in both steps.
                [Math]::Abs($thumb.Top - $expectedDragTop) -le 4
            } `
            -Description "the exact post-drag scrollbar position"

        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF2 -Description "scroll to bottom before output-during-drag"
        $outputDragStart = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Bottom -ge $thumb.TrackHeight - 5
            } `
            -Description "the bottom scrollbar position before output-during-drag"
        $outputDragStartY = $outputDragStart.Top + [Math]::Truncate($outputDragStart.Height / 2)
        $outputDragTargetY = $expectedDragTop + [Math]::Truncate($outputDragStart.Height / 2)
        Start-OverlayScrollbarDrag -BarHandle $barHandle -Y $outputDragStartY
        Move-OverlayScrollbarDrag -BarHandle $barHandle -Y $outputDragTargetY
        Send-TestText -Handle $surfaceHandle -Text 'for /L %i in (1,1,40) do @echo drag-output-row-%i'
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkReturn -Description "new output during scrollbar drag"
        Start-Sleep -Milliseconds 500
        if ($process.HasExited -or -not [GhosttyWindowStateNative]::IsWindow($barHandle)) {
            throw "Ghostty or its overlay scrollbar closed during output while dragging."
        }
        Stop-OverlayScrollbarDrag -BarHandle $barHandle -Y $outputDragTargetY
        $outputDragThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Height -ge 10
            } `
            -Description "a valid scrollbar after output during drag"

        $enterAlternateScreen = `
            "powershell.exe -NoLogo -NoProfile -Command `"[Console]::Write([char]27 + '[?1049h')`""
        Send-TestText -Handle $surfaceHandle -Text $enterAlternateScreen
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkReturn -Description "enter alternate screen"
        Wait-ForCondition -Description "the overlay scrollbar to hide in alternate screen" -Condition {
            -not [GhosttyWindowStateNative]::IsWindowVisible($barHandle)
        }
        $client = [GhosttyWindowStateNative+RECT]::new()
        if (-not [GhosttyWindowStateNative]::GetClientRect($surfaceHandle, [ref]$client)) {
            throw "Could not read the terminal size for the alternate-screen scrollbar check."
        }
        $alternateHover = [IntPtr]::new(
            (([int]($client.Bottom / 2)) -shl 16) -bor ($client.Right - 3)
        )
        for ($attempt = 0; $attempt -lt 5; $attempt++) {
            $null = [GhosttyWindowStateNative]::PostMessageW(
                $surfaceHandle,
                0x0200,
                [UIntPtr]::Zero,
                $alternateHover
            )
            Start-Sleep -Milliseconds 100
            if ([GhosttyWindowStateNative]::IsWindowVisible($barHandle)) {
                throw "The overlay scrollbar became visible in alternate screen."
            }
        }

        $leaveAlternateScreen = `
            "powershell.exe -NoLogo -NoProfile -Command `"[Console]::Write([char]27 + '[?1049l')`""
        Send-TestText -Handle $surfaceHandle -Text $leaveAlternateScreen
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkReturn -Description "leave alternate screen"
        $null = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $surfaceHandle `
            -BarHandle $barHandle `
            -Condition {
                param($thumb)
                $thumb.Height -ge 10
            } `
            -Description "the restored normal-screen scrollbar"
        Wait-ForCondition -Description "overlay scrollbar auto-hide" -Condition {
            -not [GhosttyWindowStateNative]::IsWindowVisible($barHandle)
        }
        $overlayScrollbar = [pscustomobject]@{
            Revealed = $true
            HiddenAfterDelay = $true
            ConfigReloadNever = $false
            ConfigReloadRestored = $false
            SplitIndependent = $false
            ResizeTracked = $false
            AlternateScreenHidden = $true
            NormalScreenRestored = $true
            ExactDrag = [pscustomobject]@{
                ExpectedTop = $expectedDragTop
                ActualTop = $dragThumb.Top
                Delta = $dragThumb.Top - $expectedDragTop
                Tolerance = 4
            }
            OutputDuringDrag = [pscustomobject]@{
                Survived = $true
                Thumb = $outputDragThumb
            }
            PaneCloseDuringDrag = $false
            PositionSync = [pscustomobject]@{
                KeyTop = $topThumb
                KeyBottom = $bottomThumb
                KeyPageUp = $pageUpThumb
                WheelUp = $wheelThumb
                Search = $searchThumb
            }
            InitialSplitLayouts = $null
            MaximizedSplitLayouts = $null
            RestoredSplitLayouts = $null
            BarRect = $barRect
            ThumbPixels = $thumbPixels
            Screenshot = $scrollbarScreenshot
            SplitScreenshot = $splitScrollbarScreenshot
        }
    }
    if ($TestRendererWakeup) {
        $outputScript = @'
param([string]$Marker)
for ($batch = 1; $batch -le 70; $batch++) {
    Write-Host "Renderer wakeup batch $batch / 70"
    Start-Sleep -Milliseconds 550
}
Write-Host 'RENDERER WAKEUP COMPLETE'
[System.IO.File]::WriteAllText($Marker, 'complete')
'@
        [System.IO.File]::WriteAllText($rendererOutputScript, $outputScript)
        Send-TestText -Handle $surfaceHandle -Text (
            "powershell.exe -NoLogo -NoProfile -File `"$rendererOutputScript`" -Marker `"$rendererOutputMarker`""
        )
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkReturn -Description "renderer output command"
        $outputWait = [System.Diagnostics.Stopwatch]::StartNew()
        while (-not (Test-MarkerContent -Path $rendererOutputMarker -Expected 'complete')) {
            if ($process.HasExited -or $outputWait.Elapsed.TotalSeconds -gt 60) {
                throw "Renderer wakeup output did not complete."
            }
            Start-Sleep -Milliseconds 100
        }

        # The old IOCP value copies accumulate 64 reset_cursor_blink messages.
        # A focus change then blocks the UI trying to publish message 65.
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkF5 -Description "split after sustained output"
        Wait-ForCondition -Description "two panes after sustained output" -Condition {
            @(Get-ChildWindowHandles -ParentHandle $windowHandle).Count -eq 2
        }
        $outputSplitPane = @(Get-ChildWindowHandles -ParentHandle $windowHandle |
            Where-Object { $_ -ne $surfaceHandle })[0]
        $null = [GhosttyWindowStateNative]::SetForegroundWindow($windowHandle)
        foreach ($targetPane in @($surfaceHandle, $outputSplitPane)) {
            Send-TestClick -Handle $targetPane -Description "renderer wakeup focus"
            Wait-ForCondition -Description "focus after sustained output" -Condition {
                [GhosttyWindowStateNative]::GetFocusedWindow($windowHandle) -eq $targetPane
            }
        }
        Send-TestKey -Handle $outputSplitPane -VirtualKey 0x7A -Description "close renderer test split"
        Wait-ForCondition -Description "closed split after sustained output" -Condition {
            @(Get-ChildWindowHandles -ParentHandle $windowHandle).Count -eq 1 -and
                [GhosttyWindowStateNative]::GetFocusedWindow($windowHandle) -eq $surfaceHandle
        }
        Send-TestText -Handle $surfaceHandle -Text "echo renderer-responsive>`"$inputMarkerPath`""
        Send-TestKey -Handle $surfaceHandle -VirtualKey $vkReturn -Description "input after renderer wakeup"
        Wait-ForCondition -Description "input after sustained output and split close" -Condition {
            Test-MarkerContent -Path $inputMarkerPath -Expected 'renderer-responsive'
        }

        Add-Type -AssemblyName System.Drawing
        Start-Sleep -Milliseconds 250
        $captureRect = Get-WindowRectangle -Handle $windowHandle
        $bitmap = [System.Drawing.Bitmap]::new($captureRect.Width, $captureRect.Height)
        try {
            $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
            try {
                $graphics.CopyFromScreen($captureRect.X, $captureRect.Y, 0, 0, $bitmap.Size)
            } finally { $graphics.Dispose() }
            $bitmap.Save($rendererScreenshot, [System.Drawing.Imaging.ImageFormat]::Png)
        } finally { $bitmap.Dispose() }
        $rendererWakeup = [pscustomobject]@{
            OutputBatches = 70
            SplitFocusAndClose = $true
            InputAfterClose = $true
            Screenshot = $rendererScreenshot
        }
        Write-Verbose "Validated renderer wakeups after 70 spaced output batches."
    }

    $gpuRecovery = $null
    if ($TestGpuRecovery) {
        $completedRecoveries = 0
        for ($recoveryIndex = 1; $recoveryIndex -le $GpuRecoveryIterations; $recoveryIndex++) {
            $initialRecoveryCount = [GhosttyWindowStateNative]::SendMessageW(
                $surfaceHandle,
                $wmTestRecoveryStatus,
                [UIntPtr]::Zero,
                [IntPtr]::Zero
            ).ToInt64()
            if (-not [GhosttyWindowStateNative]::PostMessageW(
                $surfaceHandle,
                $wmTestRecoverRenderer,
                [UIntPtr]::Zero,
                [IntPtr]::Zero
            )) {
                throw "Failed to request controlled GPU recovery $recoveryIndex."
            }
            Wait-ForCondition `
                -Description "controlled GPU resource recovery $recoveryIndex" `
                -Condition {
                    [GhosttyWindowStateNative]::SendMessageW(
                        $surfaceHandle,
                        $wmTestRecoveryStatus,
                        [UIntPtr]::Zero,
                        [IntPtr]::Zero
                    ).ToInt64() -gt $initialRecoveryCount
                }

            $recoveryValue = "ghostty-gpu-recovery-$recoveryIndex"
            $recoveryCommand = "echo $recoveryValue>`"$gpuRecoveryMarkerPath`""
            Send-TestText -Handle $surfaceHandle -Text $recoveryCommand
            Send-TestKey `
                -Handle $surfaceHandle `
                -VirtualKey $vkReturn `
                -Description "terminal Enter after GPU recovery $recoveryIndex"
            Wait-ForCondition `
                -Description "terminal input after GPU recovery $recoveryIndex" `
                -Condition {
                    Test-MarkerContent `
                        -Path $gpuRecoveryMarkerPath `
                        -Expected $recoveryValue
            }
            $completedRecoveries++
            Write-Verbose "Validated controlled GPU resource recovery $recoveryIndex."
        }
        $gpuRecovery = [pscustomobject]@{
            Requested = $true
            IterationsRequested = $GpuRecoveryIterations
            IterationsCompleted = $completedRecoveries
            FailuresInjected = $GpuRecoveryFailures
            ResourcesRecreated = $true
            TerminalSessionPreserved = $true
        }
    }

    $powerResume = $null
    if ($TestPowerResume) {
        $initialRecoveryCount = [GhosttyWindowStateNative]::SendMessageW(
            $surfaceHandle,
            $wmTestRecoveryStatus,
            [UIntPtr]::Zero,
            [IntPtr]::Zero
        ).ToInt64()
        if (-not [GhosttyWindowStateNative]::PostMessageW(
            $windowHandle,
            $wmPowerBroadcast,
            [UIntPtr]::new($pbtApmSuspend),
            [IntPtr]::Zero
        )) {
            throw "Failed to send the controlled Windows suspend notification."
        }
        if (-not [GhosttyWindowStateNative]::PostMessageW(
            $windowHandle,
            $wmPowerBroadcast,
            [UIntPtr]::new($pbtApmResumeAutomatic),
            [IntPtr]::Zero
        )) {
            throw "Failed to send the controlled Windows resume notification."
        }
        Wait-ForCondition -Description "renderer recovery after controlled power resume" -Condition {
            [GhosttyWindowStateNative]::SendMessageW(
                $surfaceHandle,
                $wmTestRecoveryStatus,
                [UIntPtr]::Zero,
                [IntPtr]::Zero
            ).ToInt64() -gt $initialRecoveryCount
        }

        $powerResumeValue = "ghostty-power-resume"
        $powerResumeCommand = "echo $powerResumeValue>`"$powerResumeMarkerPath`""
        Send-TestText -Handle $surfaceHandle -Text $powerResumeCommand
        Send-TestKey `
            -Handle $surfaceHandle `
            -VirtualKey $vkReturn `
            -Description "terminal Enter after controlled power resume"
        Wait-ForCondition -Description "terminal input after controlled power resume" -Condition {
            Test-MarkerContent `
                -Path $powerResumeMarkerPath `
                -Expected $powerResumeValue
        }
        $powerResume = [pscustomobject]@{
            SuspendNotification = $true
            ResumeNotification = $true
            RendererRecovered = $true
            TerminalSessionPreserved = $true
            AllSurfaceCount = 1
            AllRenderersRecovered = $false
            DuplicateResumeSuppressed = $false
        }
        Write-Verbose "Validated controlled Windows power-resume recovery."
    }

    Set-TestConfig `
        -Path $configPath `
        -TabBarMode "never" `
        -ScrollbarMode $(if ($TestOverlayScrollbar) { "never" } else { "system" })
    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF6 `
        -Description "config reload"
    Wait-ForCondition -Description "the tab bar to hide after config reload" -Condition {
        -not [GhosttyWindowStateNative]::IsWindowVisible($tabBarHandle)
    }
    if ($TestOverlayScrollbar) {
        Wait-ForCondition -Description "the overlay scrollbar to be removed after config reload" -Condition {
            [GhosttyWindowStateNative]::FindWindow(
                $process.Id,
                $scrollbarClass
            ) -eq [IntPtr]::Zero
        }
        $overlayScrollbar.ConfigReloadNever = $true
    }

    Set-TestConfig `
        -Path $configPath `
        -TabBarMode "always" `
        -ScrollbarMode "system"
    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF6 `
        -Description "config reload"
    Wait-ForCondition -Description "the tab bar to return after config reload" -Condition {
        [GhosttyWindowStateNative]::IsWindowVisible($tabBarHandle)
    }
    if ($TestOverlayScrollbar) {
        Wait-ForCondition -Description "the overlay scrollbar to return after config reload" -Condition {
            [GhosttyWindowStateNative]::FindWindow(
                $process.Id,
                $scrollbarClass
            ) -ne [IntPtr]::Zero
        }
        $overlayScrollbar.ConfigReloadRestored = $true
    }
    $reloadedTabBar = Wait-ForTabBarLayout `
        -ParentHandle $windowHandle `
        -TabBarHandle $tabBarHandle
    $configReload = [pscustomobject]@{
        Hidden = $true
        Restored = $true
        RestoredLayout = $reloadedTabBar
    }
    Write-Verbose "Validated config reload with tab bar hide and restore."

    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF5 `
        -Description "split test"
    $dividerHandle = Wait-ForProcessWindow `
        -ProcessId $process.Id `
        -ClassName $splitDividerClass
    Write-Verbose "Created split divider window $dividerHandle."
    $initialDivider = Wait-ForSplitDividerLayout `
        -ParentHandle $windowHandle `
        -TabBarHandle $tabBarHandle `
        -DividerHandle $dividerHandle

    # Clicking a pane must move keyboard focus to it. Child windows never take
    # focus on their own, so without that the pane that was not focused by the
    # split looks unresponsive: typing keeps going to the other one.
    $panes = @()
    try {
        Wait-ForCondition -Description "two distinct terminal surfaces after the split" -Condition {
            $script:panes = @(Get-ChildWindowHandles -ParentHandle $windowHandle)
            $script:panes.Count -eq 2 -and $script:panes -contains $surfaceHandle
        }
    } catch {
        throw "Expected two terminal surfaces after the split, one of them the original; found $(@($panes).Count)."
    }
    $splitPane = @($panes | Where-Object { $_ -ne $surfaceHandle })[0]
    $null = [GhosttyWindowStateNative]::SetForegroundWindow($windowHandle)
    foreach ($target in @(
        @{ Handle = $surfaceHandle; Name = "original pane" },
        @{ Handle = $splitPane; Name = "split pane" },
        @{ Handle = $surfaceHandle; Name = "original pane again" }
    )) {
        Send-TestClick -Handle $target.Handle -Description $target.Name
        Wait-ForCondition -Description "keyboard focus on the $($target.Name)" -Condition {
            [GhosttyWindowStateNative]::GetFocusedWindow($windowHandle) -eq $target.Handle
        }
    }
    $splitFocus = [pscustomobject]@{
        PaneCount = $panes.Count
        ClickMovesFocus = $true
    }
    Write-Verbose "Validated that clicking a pane moves keyboard focus."

    $overlayBarHandles = @()
    if ($TestOverlayScrollbar) {
        # The never -> system reload recreates each native scrollbar with an
        # empty state. Produce fresh output in both panes so each recreated
        # bar receives a post-reload scrollbar update from its own terminal.
        Send-TestClick -Handle $surfaceHandle -Description "original pane scrollbar setup"
        Send-ScrollbackOutput -PaneHandle $surfaceHandle -Prefix "original-split-overlay-row" -MarkerPath $originalMarkerPath
        Send-TestClick -Handle $splitPane -Description "split pane scrollbar setup"
        Send-ScrollbackOutput -PaneHandle $splitPane -Prefix "split-overlay-row" -MarkerPath $splitMarkerPath
        Wait-ForCondition -Description "one overlay scrollbar per split pane" -Condition {
            @(
                [GhosttyWindowStateNative]::FindWindows(
                    $process.Id,
                    $scrollbarClass
                )
            ).Count -eq 2
        }
        $overlayBarHandles = @(
            [GhosttyWindowStateNative]::FindWindows(
                $process.Id,
                $scrollbarClass
            )
        )
        $initialOverlayLayouts = @(
            Wait-ForOverlayScrollbarLayouts `
                -ParentHandle $windowHandle `
                -PaneHandles $panes `
                -BarHandles $overlayBarHandles
        )
        $originalOverlay = @(
            $initialOverlayLayouts |
                Where-Object { $_.PaneHandle -eq $surfaceHandle }
        )[0]
        $splitOverlay = @(
            $initialOverlayLayouts |
                Where-Object { $_.PaneHandle -eq $splitPane }
        )[0]
        Wait-ForScrollbackOutput -PaneHandle $surfaceHandle -BarHandle $originalOverlay.BarHandle -MarkerPath $originalMarkerPath
        Wait-ForScrollbackOutput -PaneHandle $splitPane -BarHandle $splitOverlay.BarHandle -MarkerPath $splitMarkerPath

        Show-OnlyPaneScrollbar `
            -PaneHandle $surfaceHandle `
            -BarHandle $originalOverlay.BarHandle `
            -OtherBarHandles @($splitOverlay.BarHandle) `
            -Description "only the original pane overlay scrollbar"
        $splitCaptureRect = Get-WindowRectangle -Handle $windowHandle
        $splitBitmap = [System.Drawing.Bitmap]::new(
            $splitCaptureRect.Width,
            $splitCaptureRect.Height
        )
        try {
            $splitGraphics = [System.Drawing.Graphics]::FromImage($splitBitmap)
            try {
                $splitGraphics.CopyFromScreen(
                    $splitCaptureRect.X,
                    $splitCaptureRect.Y,
                    0,
                    0,
                    $splitBitmap.Size
                )
            } finally { $splitGraphics.Dispose() }
            $splitBitmap.Save(
                $splitScrollbarScreenshot,
                [System.Drawing.Imaging.ImageFormat]::Png
            )
        } finally { $splitBitmap.Dispose() }
        Wait-ForCondition -Description "the original pane overlay scrollbar to hide" -Condition {
            -not [GhosttyWindowStateNative]::IsWindowVisible($originalOverlay.BarHandle)
        }
        Show-OnlyPaneScrollbar `
            -PaneHandle $splitPane `
            -BarHandle $splitOverlay.BarHandle `
            -OtherBarHandles @($originalOverlay.BarHandle) `
            -Description "only the split pane overlay scrollbar"
        Wait-ForCondition -Description "the split pane overlay scrollbar to hide" -Condition {
            -not [GhosttyWindowStateNative]::IsWindowVisible($splitOverlay.BarHandle)
        }

        $overlayScrollbar.SplitIndependent = $true
        $overlayScrollbar.InitialSplitLayouts = $initialOverlayLayouts
        Send-TestClick -Handle $surfaceHandle -Description "original pane after scrollbar split test"
        Write-Verbose "Validated independent overlay scrollbars for both split panes."
    }

    $monitorLayouts = @()
    foreach ($screen in @([System.Windows.Forms.Screen]::AllScreens)) {
        Write-Verbose "Moving test window to $($screen.DeviceName)."
        $workArea = $screen.WorkingArea
        $current = Get-WindowRectangle -Handle $windowHandle
        $targetX = $workArea.Left + [Math]::Max(
            0,
            [Math]::Truncate(($workArea.Width - $current.Width) / 2)
        )
        $targetY = $workArea.Top + [Math]::Max(
            0,
            [Math]::Truncate(($workArea.Height - $current.Height) / 2)
        )
        if (-not [GhosttyWindowStateNative]::SetWindowPos(
            $windowHandle,
            [IntPtr]::Zero,
            $targetX,
            $targetY,
            $current.Width,
            $current.Height,
            $swpNoZOrder -bor $swpNoActivate
        )) {
            throw "SetWindowPos failed for monitor $($screen.DeviceName)."
        }

        Wait-ForCondition -Description "the move to $($screen.DeviceName)" -Condition {
            $moved = Get-WindowRectangle -Handle $windowHandle
            $centerX = $moved.X + [Math]::Truncate($moved.Width / 2)
            $centerY = $moved.Y + [Math]::Truncate($moved.Height / 2)
            $centerX -ge $workArea.Left -and
                $centerX -lt $workArea.Right -and
                $centerY -ge $workArea.Top -and
                $centerY -lt $workArea.Bottom
        }
        $layout = Wait-ForTabBarLayout `
            -ParentHandle $windowHandle `
            -TabBarHandle $tabBarHandle
        $dividerLayout = Wait-ForSplitDividerLayout `
            -ParentHandle $windowHandle `
            -TabBarHandle $tabBarHandle `
            -DividerHandle $dividerHandle
        $monitorLayouts += [pscustomobject]@{
            DeviceName = $screen.DeviceName
            Primary = $screen.Primary
            WorkingArea = "$($workArea.Left),$($workArea.Top) $($workArea.Width)x$($workArea.Height)"
            ParentDpi = $layout.ParentDpi
            TabBarDpi = $layout.TabBarDpi
            TabBar = "$($layout.X),$($layout.Y) $($layout.Width)x$($layout.Height)"
            DividerDpi = $dividerLayout.DividerDpi
            Divider = "$($dividerLayout.X),$($dividerLayout.Y) $($dividerLayout.Width)x$($dividerLayout.Height)"
        }
        Write-Verbose "Validated tab bar and divider on $($screen.DeviceName)."
    }

    # Coming back from a monitor with another DPI, the window scales its size
    # during the first call. The second one sets the size at the final DPI.
    foreach ($attempt in 1, 2) {
        if (-not [GhosttyWindowStateNative]::SetWindowPos(
            $windowHandle,
            [IntPtr]::Zero,
            $initial.X,
            $initial.Y,
            $initial.Width,
            $initial.Height,
            $swpNoZOrder -bor $swpNoActivate
        )) {
            throw "SetWindowPos failed while restoring the initial placement."
        }
    }

    # Initial grid phase. The bug this guards against (the core keeping its
    # placeholder size when initial_size resizes the window during startup)
    # only shows with the tab bar hidden, because a visible tab bar moves
    # the surface after initialization and thereby resyncs the grid. Use a
    # dedicated process with window-show-tab-bar=never so the first
    # `mode con` reflects the untouched startup state.
    $initialGrid = Test-InitialGrid
    $scrollbarHistory = if ($TestOverlayScrollbar) {
        Test-ScrollbarHistoryBoundaries
    } else {
        $null
    }
    $null = Wait-ForTabBarLayout `
        -ParentHandle $windowHandle `
        -TabBarHandle $tabBarHandle
    $null = Wait-ForSplitDividerLayout `
        -ParentHandle $windowHandle `
        -TabBarHandle $tabBarHandle `
        -DividerHandle $dividerHandle
    Write-Verbose "Restored the initial window placement."

    $null = [GhosttyWindowStateNative]::ShowWindow($windowHandle, $swMaximize)
    Wait-ForCondition -Description "the maximized state" -Condition {
        [GhosttyWindowStateNative]::IsZoomed($windowHandle)
    }
    $maximized = Get-WindowRectangle -Handle $windowHandle
    $maximizedDivider = Wait-ForSplitDividerLayout `
        -ParentHandle $windowHandle `
        -TabBarHandle $tabBarHandle `
        -DividerHandle $dividerHandle
    if ($TestOverlayScrollbar) {
        $overlayScrollbar.MaximizedSplitLayouts = @(
            Wait-ForOverlayScrollbarLayouts `
                -ParentHandle $windowHandle `
                -PaneHandles $panes `
                -BarHandles $overlayBarHandles
        )
    }
    Write-Verbose "Validated the maximized layout."

    $null = [GhosttyWindowStateNative]::ShowWindow($windowHandle, $swMinimize)
    Wait-ForCondition -Description "the minimized state" -Condition {
        [GhosttyWindowStateNative]::IsIconic($windowHandle)
    }

    $null = [GhosttyWindowStateNative]::ShowWindow($windowHandle, $swRestore)
    Wait-ForCondition -Description "the restored maximized state" -Condition {
        [GhosttyWindowStateNative]::IsZoomed($windowHandle) -and
            -not [GhosttyWindowStateNative]::IsIconic($windowHandle) -and
            [GhosttyWindowStateNative]::IsWindowVisible($windowHandle)
    }

    # Windows restores a minimized window to its state immediately before
    # minimization. Because that state was maximized, request one more restore
    # to return to the original normal placement.
    $null = [GhosttyWindowStateNative]::ShowWindow($windowHandle, $swRestore)
    Wait-ForCondition -Description "the original normal state" -Condition {
        -not [GhosttyWindowStateNative]::IsZoomed($windowHandle) -and
            -not [GhosttyWindowStateNative]::IsIconic($windowHandle) -and
            [GhosttyWindowStateNative]::IsWindowVisible($windowHandle)
    }
    $restored = Get-WindowRectangle -Handle $windowHandle
    Test-RestoredRectangle -Initial $initial -Restored $restored
    $restoredDivider = Wait-ForSplitDividerLayout `
        -ParentHandle $windowHandle `
        -TabBarHandle $tabBarHandle `
        -DividerHandle $dividerHandle
    if ($TestOverlayScrollbar) {
        $overlayScrollbar.RestoredSplitLayouts = @(
            Wait-ForOverlayScrollbarLayouts `
                -ParentHandle $windowHandle `
                -PaneHandles $panes `
                -BarHandles $overlayBarHandles
        )
        $overlayScrollbar.ResizeTracked = $true
    }
    Write-Verbose "Validated the final restored layout."

    if ($TestOverlayScrollbar) {
        Send-TestKey `
            -Handle $surfaceHandle `
            -VirtualKey $vkF5 `
            -Description "temporary split for close-during-drag"
        Wait-ForCondition -Description "three panes for close-during-drag" -Condition {
            @(Get-ChildWindowHandles -ParentHandle $windowHandle).Count -eq 3
        }
        $threePanes = @(Get-ChildWindowHandles -ParentHandle $windowHandle)
        $temporaryPane = @(
            $threePanes | Where-Object {
                $_ -ne $surfaceHandle -and $_ -ne $splitPane
            }
        )[0]
        Send-TestText -Handle $temporaryPane -Text 'for /L %i in (1,1,180) do @echo close-drag-row-%i'
        Send-TestKey -Handle $temporaryPane -VirtualKey $vkReturn -Description "temporary pane scrollback output"
        Start-Sleep -Milliseconds 750
        Wait-ForCondition -Description "three overlay scrollbars for close-during-drag" -Condition {
            @(
                [GhosttyWindowStateNative]::FindWindows(
                    $process.Id,
                    $scrollbarClass
                )
            ).Count -eq 3
        }
        $threeBars = @(
            [GhosttyWindowStateNative]::FindWindows(
                $process.Id,
                $scrollbarClass
            )
        )
        $threeLayouts = @(
            Wait-ForOverlayScrollbarLayouts `
                -ParentHandle $windowHandle `
                -PaneHandles $threePanes `
                -BarHandles $threeBars
        )
        $temporaryBar = @(
            $threeLayouts | Where-Object { $_.PaneHandle -eq $temporaryPane }
        )[0].BarHandle
        $temporaryThumb = Wait-ForOverlayScrollbarThumb `
            -PaneHandle $temporaryPane `
            -BarHandle $temporaryBar `
            -Condition {
                param($thumb)
                $thumb.Height -ge 10
            } `
            -Description "the temporary pane scrollbar before close-during-drag"
        $temporaryStartY = $temporaryThumb.Top + [Math]::Truncate($temporaryThumb.Height / 2)
        $temporaryTargetY = [Math]::Max(
            [Math]::Truncate($temporaryThumb.Height / 2) + 3,
            [Math]::Truncate($temporaryThumb.TrackHeight / 2)
        )
        Start-OverlayScrollbarDrag -BarHandle $temporaryBar -Y $temporaryStartY
        Move-OverlayScrollbarDrag -BarHandle $temporaryBar -Y $temporaryTargetY
        Send-TestKey `
            -Handle $temporaryPane `
            -VirtualKey 0x7A `
            -Description "close temporary pane during scrollbar drag"
        Wait-ForCondition -Description "temporary pane and scrollbar close during drag" -Condition {
            @(Get-ChildWindowHandles -ParentHandle $windowHandle).Count -eq 2 -and
                -not [GhosttyWindowStateNative]::IsWindow($temporaryPane) -and
                -not [GhosttyWindowStateNative]::IsWindow($temporaryBar)
        }
        if ([GhosttyWindowStateNative]::GetCaptureWindow($windowHandle) -eq $temporaryBar) {
            throw "The destroyed overlay scrollbar retained mouse capture."
        }
        if ($process.HasExited -or -not [GhosttyWindowStateNative]::IsWindow($windowHandle)) {
            throw "Closing a pane during scrollbar drag closed Ghostty or its window."
        }
        $overlayScrollbar.PaneCloseDuringDrag = $true
        Write-Verbose "Validated output and pane closure during overlay scrollbar drag."
    }

    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF7 `
        -Description "new window"
    Wait-ForCondition -Description "a second top-level window" -Condition {
        @(Get-ProcessTopLevelWindows -ProcessId $process.Id).Count -eq 2
    }
    $secondWindowHandle = @(
        Get-ProcessTopLevelWindows -ProcessId $process.Id |
            Where-Object { $_ -ne $windowHandle }
    )[0]
    $secondShellEligibility = Test-ShellEligibility -Handle $secondWindowHandle
    $secondSurfaceHandle = Wait-ForChildSurface `
        -ParentHandle $secondWindowHandle `
        -Message "The second Ghostty surface child window was not found."
    $secondTabBarHandle = Wait-ForOwnedProcessWindow `
        -ProcessId $process.Id `
        -ClassName $tabBarClass `
        -OwnerHandle $secondWindowHandle
    $null = Wait-ForTabBarLayout `
        -ParentHandle $secondWindowHandle `
        -TabBarHandle $secondTabBarHandle

    if ($TestPowerResume) {
        $powerSurfaceHandles = @(
            @(Get-ChildWindowHandles -ParentHandle $windowHandle) +
                @(Get-ChildWindowHandles -ParentHandle $secondWindowHandle)
        )
        if ($powerSurfaceHandles.Count -ne 3) {
            throw "Expected three terminal surfaces for the multi-window power-resume test; found $($powerSurfaceHandles.Count)."
        }

        $initialPowerRecoveryCounts = @{}
        foreach ($handle in $powerSurfaceHandles) {
            $key = $handle.ToInt64().ToString()
            $initialPowerRecoveryCounts[$key] = `
                [GhosttyWindowStateNative]::SendMessageW(
                    $handle,
                    $wmTestRecoveryStatus,
                    [UIntPtr]::Zero,
                    [IntPtr]::Zero
                ).ToInt64()
        }

        foreach ($event in @(
            @{ Handle = $windowHandle; Value = $pbtApmSuspend },
            @{ Handle = $windowHandle; Value = $pbtApmResumeAutomatic },
            @{ Handle = $secondWindowHandle; Value = $pbtApmResumeAutomatic }
        )) {
            if (-not [GhosttyWindowStateNative]::PostMessageW(
                $event.Handle,
                $wmPowerBroadcast,
                [UIntPtr]::new($event.Value),
                [IntPtr]::Zero
            )) {
                throw "Failed to send a multi-window power notification."
            }
        }

        Wait-ForCondition -Description "all renderers after multi-window power resume" -Condition {
            foreach ($handle in $powerSurfaceHandles) {
                $key = $handle.ToInt64().ToString()
                $current = [GhosttyWindowStateNative]::SendMessageW(
                    $handle,
                    $wmTestRecoveryStatus,
                    [UIntPtr]::Zero,
                    [IntPtr]::Zero
                ).ToInt64()
                if ($current -le $initialPowerRecoveryCounts[$key]) {
                    return $false
                }
            }
            return $true
        }

        Start-Sleep -Milliseconds 500
        foreach ($handle in $powerSurfaceHandles) {
            $key = $handle.ToInt64().ToString()
            $current = [GhosttyWindowStateNative]::SendMessageW(
                $handle,
                $wmTestRecoveryStatus,
                [UIntPtr]::Zero,
                [IntPtr]::Zero
            ).ToInt64()
            if ($current -ne $initialPowerRecoveryCounts[$key] + 1) {
                throw "A duplicate power-resume notification scheduled extra renderer recovery."
            }
        }
        $powerResume.AllSurfaceCount = $powerSurfaceHandles.Count
        $powerResume.AllRenderersRecovered = $true
        $powerResume.DuplicateResumeSuppressed = $true
        Write-Verbose "Validated power-resume recovery across all terminal surfaces."
    }

    if ($TestCommandPalette) {
        Send-TestKey `
            -Handle $secondSurfaceHandle `
            -VirtualKey $vkF12 `
            -Description "command palette before config reload"
        Wait-ForCondition -Description "command palette before config reload" -Condition {
            @( [GhosttyWindowStateNative]::FindWindows($process.Id, "#32770") ).Count -gt 0
        }
        $secondPaletteHandle = @(
            [GhosttyWindowStateNative]::FindWindows($process.Id, "#32770")
        )[0]
        Wait-ForCondition -Description "second-window command palette controls" -Condition {
            [GhosttyWindowStateNative]::GetDlgItem($secondPaletteHandle, 1201) -ne [IntPtr]::Zero -and
                [GhosttyWindowStateNative]::GetDlgItem($secondPaletteHandle, 1202) -ne [IntPtr]::Zero
        }
        $secondPaletteList = [GhosttyWindowStateNative]::GetDlgItem(
            $secondPaletteHandle,
            1202
        )
        $secondPaletteEdit = [GhosttyWindowStateNative]::GetDlgItem(
            $secondPaletteHandle,
            1201
        )
        $secondPaletteCount = [GhosttyWindowStateNative]::SendMessageW(
            $secondPaletteList,
            $lbGetCount,
            [UIntPtr]::Zero,
            [IntPtr]::Zero
        ).ToInt64()
        $secondPaletteSelection = [GhosttyWindowStateNative]::SendMessageW(
            $secondPaletteList,
            $lbGetCurSel,
            [UIntPtr]::Zero,
            [IntPtr]::Zero
        ).ToInt64()
        Send-TestProcessKey `
            -Handle $secondPaletteEdit `
            -ScanCode $scanReturn `
            -Description "command palette composition Enter"
        Start-Sleep -Milliseconds 250
        if (-not [GhosttyWindowStateNative]::IsWindow($secondPaletteHandle) -or
            [GhosttyWindowStateNative]::SendMessageW(
                $secondPaletteList,
                $lbGetCurSel,
                [UIntPtr]::Zero,
                [IntPtr]::Zero
            ).ToInt64() -ne $secondPaletteSelection) {
            throw "An Enter consumed by the IME changed or executed the command palette selection."
        }
        $commandPalette.ImeProcessEnterSuppressed = $true
    }

    Set-TestConfig `
        -Path $configPath `
        -TabBarMode "never"
    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF6 `
        -Description "multi-window config reload"
    Wait-ForCondition -Description "both tab bars to hide after config reload" -Condition {
        -not [GhosttyWindowStateNative]::IsWindowVisible($tabBarHandle) -and
            -not [GhosttyWindowStateNative]::IsWindowVisible($secondTabBarHandle)
    }

    Set-TestConfig `
        -Path $configPath `
        -TabBarMode "always"
    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF6 `
        -Description "multi-window config reload"
    Wait-ForCondition -Description "both tab bars to return after config reload" -Condition {
        [GhosttyWindowStateNative]::IsWindowVisible($tabBarHandle) -and
            [GhosttyWindowStateNative]::IsWindowVisible($secondTabBarHandle)
    }
    $null = Wait-ForTabBarLayout `
        -ParentHandle $windowHandle `
        -TabBarHandle $tabBarHandle
    $null = Wait-ForTabBarLayout `
        -ParentHandle $secondWindowHandle `
        -TabBarHandle $secondTabBarHandle
    if ($TestCommandPalette) {
        if (-not [GhosttyWindowStateNative]::IsWindow($secondPaletteHandle)) {
            throw "The command palette closed during config reload."
        }
        $reloadedPaletteCount = [GhosttyWindowStateNative]::SendMessageW(
            $secondPaletteList,
            $lbGetCount,
            [UIntPtr]::Zero,
            [IntPtr]::Zero
        ).ToInt64()
        if ($reloadedPaletteCount -ne $secondPaletteCount) {
            throw "The command palette snapshot changed during config reload."
        }
        $null = [GhosttyWindowStateNative]::PostMessageW(
            $secondPaletteHandle,
            $wmCommand,
            [UIntPtr]::new(2),
            [IntPtr]::Zero
        )
        Wait-ForCondition -Description "command palette close after config reload" -Condition {
            -not [GhosttyWindowStateNative]::IsWindow($secondPaletteHandle)
        }
        $commandPalette.ConfigReloadSafe = $true
    }
    Write-Verbose "Validated config reload across both windows."

    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF9 `
        -Description "next window"
    Wait-ForCondition -Description "focus navigation to the second window" -Condition {
        [GhosttyWindowStateNative]::GetFocusedRootWindow($windowHandle) -eq `
            $secondWindowHandle
    }
    Send-TestKey `
        -Handle $secondSurfaceHandle `
        -VirtualKey $vkF9 `
        -Description "wrapped next window"
    Wait-ForCondition -Description "wrapped focus navigation to the original window" -Condition {
        [GhosttyWindowStateNative]::GetFocusedRootWindow($windowHandle) -eq `
            $windowHandle
    }

    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF10 `
        -Description "hide all windows"
    Wait-ForCondition -Description "both windows to hide" -Condition {
        -not [GhosttyWindowStateNative]::IsWindowVisible($windowHandle) -and
            -not [GhosttyWindowStateNative]::IsWindowVisible($secondWindowHandle)
    }
    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF10 `
        -Description "restore all windows"
    Wait-ForCondition -Description "both windows to return" -Condition {
        [GhosttyWindowStateNative]::IsWindowVisible($windowHandle) -and
            [GhosttyWindowStateNative]::IsWindowVisible($secondWindowHandle)
    }
    Write-Verbose "Validated window navigation and visibility toggle."

    if ($TestCommandPalette) {
        Send-TestKey `
            -Handle $secondSurfaceHandle `
            -VirtualKey $vkF12 `
            -Description "command palette in second window"
        Wait-ForCondition -Description "second-window command palette dialog" -Condition {
            @( [GhosttyWindowStateNative]::FindWindows($process.Id, "#32770") ).Count -gt 0
        }
    }

    if (-not [GhosttyWindowStateNative]::PostMessageW(
        $secondWindowHandle,
        $wmClose,
        [UIntPtr]::Zero,
        [IntPtr]::Zero
    )) {
        throw "Failed to close the second Ghostty window."
    }
    Wait-ForCondition -Description "the individual second-window close" -Condition {
        -not [GhosttyWindowStateNative]::IsWindow($secondWindowHandle)
    }
    $process.Refresh()
    if ($process.HasExited -or
        -not [GhosttyWindowStateNative]::IsWindow($windowHandle)) {
        throw "Closing the second window also closed the original window or process."
    }
    if ($TestCommandPalette) {
        Wait-ForCondition -Description "second-window command palette close" -Condition {
            @( [GhosttyWindowStateNative]::FindWindows($process.Id, "#32770") ).Count -eq 0
        }
        $commandPalette.OwnerCloseSafe = $true
    }

    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF7 `
        -Description "new window"
    Wait-ForCondition -Description "the recreated second top-level window" -Condition {
        @(Get-ProcessTopLevelWindows -ProcessId $process.Id).Count -eq 2
    }
    $recreatedWindowHandle = @(
        Get-ProcessTopLevelWindows -ProcessId $process.Id |
            Where-Object { $_ -ne $windowHandle }
    )[0]
    $multiWindow = [pscustomobject]@{
        Created = $true
        SecondWindowHandle = $secondWindowHandle
        SecondShellEligibility = $secondShellEligibility
        Navigation = $true
        HiddenTogether = $true
        RestoredTogether = $true
        ConfigReloadHidden = $true
        ConfigReloadRestored = $true
        IndividualClose = $true
        OriginalSurvived = $true
        Recreated = $true
        RecreatedWindowHandle = $recreatedWindowHandle
        CloseAll = $false
    }
    Write-Verbose "Validated new-window creation and individual close."

    Send-TestKey `
        -Handle $surfaceHandle `
        -VirtualKey $vkF8 `
        -Description "close all windows"
    if (-not $process.WaitForExit($timeoutMilliseconds)) {
        throw "Ghostty did not exit after close_all_windows."
    }
    if ($process.ExitCode -ne 0) {
        throw "Ghostty exited with code $($process.ExitCode)."
    }
    $multiWindow.CloseAll = $true

    $completed = $true
    [pscustomobject]@{
        Executable = $executablePath
        ProcessId = $process.Id
        WindowHandle = $windowHandle
        TabBarHandle = $tabBarHandle
        DividerHandle = $dividerHandle
        ShellEligibility = $shellEligibility
        MultiWindow = $multiWindow
        TerminalInput = $terminalInput
        ImeProcessKeys = $imeProcessKeys
        InitialGrid = $initialGrid
        SplitFocus = $splitFocus
        CommandPalette = $commandPalette
        OverlayScrollbar = $overlayScrollbar
        ScrollbarHistory = $scrollbarHistory
        RendererWakeup = $rendererWakeup
        GpuRecovery = $gpuRecovery
        PowerResume = $powerResume
        ConfigReload = $configReload
        InitialTabBar = $initialTabBar
        InitialDivider = $initialDivider
        MonitorLayouts = $monitorLayouts
        Initial = $initial
        Maximized = $maximized
        MaximizedDivider = $maximizedDivider
        RestoredFromMinimize = "Maximized"
        Restored = $restored
        RestoredDivider = $restoredDivider
        ExitCode = $process.ExitCode
        ForcedTermination = $forcedTermination
        StdoutLog = $stdoutPath
        StderrLog = $stderrPath
    }
} finally {
    if ($null -ne $process -and -not $process.HasExited) {
        if ($KeepOpenOnFailure -and -not $completed) {
            Write-Warning "Leaving test process $($process.Id) open for inspection."
        } else {
            if ($windowHandle -ne [IntPtr]::Zero) {
                $null = [GhosttyWindowStateNative]::PostMessageW(
                    $windowHandle,
                    $wmClose,
                    [UIntPtr]::Zero,
                    [IntPtr]::Zero
                )
            }
            if (-not $process.WaitForExit($timeoutMilliseconds)) {
                Stop-Process -Id $process.Id -Force
                $forcedTermination = $true
            }
        }
    }
    $null = [GhosttyWindowStateNative]::SetThreadDpiAwarenessContext(
        $previousDpiAwareness
    )
    if ($null -eq $process -or $process.HasExited) {
        foreach ($rendererFile in @($rendererOutputScript, $rendererOutputMarker)) {
            if ([System.IO.File]::Exists($rendererFile)) {
                [System.IO.File]::Delete($rendererFile)
            }
        }
        foreach ($outputMarker in $overlayMarkerPath, $originalMarkerPath, $splitMarkerPath) {
            [System.IO.File]::Delete($outputMarker)
        }
        if ([System.IO.File]::Exists($inputMarkerPath)) {
            [System.IO.File]::Delete($inputMarkerPath)
        }
        if ([System.IO.File]::Exists($imeMarkerPath)) {
            [System.IO.File]::Delete($imeMarkerPath)
        }
        foreach ($gridMarker in @($gridMarkerPath, $gridResizedMarkerPath)) {
            if ([System.IO.File]::Exists($gridMarker)) {
                [System.IO.File]::Delete($gridMarker)
            }
        }
        if ([System.IO.File]::Exists($gpuRecoveryMarkerPath)) {
            [System.IO.File]::Delete($gpuRecoveryMarkerPath)
        }
        if ([System.IO.File]::Exists($powerResumeMarkerPath)) {
            [System.IO.File]::Delete($powerResumeMarkerPath)
        }
        if ([System.IO.File]::Exists($configPath)) {
            [System.IO.File]::Delete($configPath)
        }
        if ([System.IO.Directory]::Exists($sessionDirectory)) {
            [System.IO.Directory]::Delete($sessionDirectory, $false)
        }
    } elseif ($KeepOpenOnFailure) {
        Write-Warning "Keeping test config for the open process: $configPath"
    }
}
