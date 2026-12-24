<#
.SYNOPSIS
Checks bell-features = audio, bell-audio-path and bell-audio-volume.
.DESCRIPTION
Starts one dedicated Ghostty window for about thirty seconds and plays short,
quiet tones. The peak meter of the process's own audio session shows whether a
sound was played, so a muted speaker does not matter. A playback device is
required. Compressed files are made with ffmpeg and skipped without it. The
configuration is reloaded with a synthetic F23. Uses neither the mouse nor the
clipboard. Saves a JSON result under zig-out/logs.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Executable,
    [string]$Ffmpeg = 'ffmpeg'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$exe = if ([IO.Path]::IsPathRooted($Executable)) {
    (Resolve-Path $Executable).Path
} else {
    (Resolve-Path (Join-Path $root $Executable)).Path
}
$name = 'bell-audio-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
$state = Join-Path $root "zig-out/test-fixtures/$name"
$logs = Join-Path $root 'zig-out/logs'
$null = New-Item -ItemType Directory -Force -Path $state, $logs
$config = Join-Path $state 'config'
$log = Join-Path $logs $name

if (-not ('GhosttyBellNative' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class GhosttyBellNative {
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Enumerator { }
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator { void EnumAudioEndpoints(); [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice device); }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice { [PreserveSig] int Activate(ref Guid iid, int context, IntPtr parameters, [MarshalAs(UnmanagedType.IUnknown)] out object result); }
    [ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionManager2 { void GetAudioSessionControl(); void GetSimpleAudioVolume(); [PreserveSig] int GetSessionEnumerator(out IAudioSessionEnumerator sessions); }
    [ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionEnumerator { [PreserveSig] int GetCount(out int count); [PreserveSig] int GetSession(int index, [MarshalAs(UnmanagedType.IUnknown)] out object session); }
    [ComImport, Guid("BFB7FF88-7239-4FC9-8FA2-07C950BE9C6D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionControl2 { void a(); void b(); void c(); void d(); void e(); void f(); void g(); void h(); void i(); void j(); void k(); [PreserveSig] int GetProcessId(out uint id); }
    [ComImport, Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioMeterInformation { [PreserveSig] int GetPeakValue(out float peak); }
    [ComImport, Guid("87CE5498-68D6-44E5-9215-6DA47EF883D8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface ISimpleAudioVolume { void SetMasterVolume(); [PreserveSig] int GetMasterVolume(out float level); }
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    public static void Press(byte vk) { keybd_event(vk, 0, 0, UIntPtr.Zero); keybd_event(vk, 0, 2, UIntPtr.Zero); }
    // Peak and session volume of the process, or -1 without a session, and the
    // peak of the playback device. Only the last includes the stream volume.
    public static float[] Read(uint pid) {
        var result = new float[] { -1, -1, 0 };
        IMMDevice device;
        Marshal.ThrowExceptionForHR(((IMMDeviceEnumerator)new Enumerator()).GetDefaultAudioEndpoint(0, 0, out device));
        var iid = typeof(IAudioSessionManager2).GUID;
        object manager;
        Marshal.ThrowExceptionForHR(device.Activate(ref iid, 1, IntPtr.Zero, out manager));
        var meter = typeof(IAudioMeterInformation).GUID;
        object output;
        Marshal.ThrowExceptionForHR(device.Activate(ref meter, 1, IntPtr.Zero, out output));
        ((IAudioMeterInformation)output).GetPeakValue(out result[2]);
        IAudioSessionEnumerator sessions;
        Marshal.ThrowExceptionForHR(((IAudioSessionManager2)manager).GetSessionEnumerator(out sessions));
        int count; sessions.GetCount(out count);
        for (int i = 0; i < count; i++) {
            object session; uint id; float peak, level;
            if (sessions.GetSession(i, out session) < 0) continue;
            ((IAudioSessionControl2)session).GetProcessId(out id);
            if (id != pid) continue;
            ((IAudioMeterInformation)session).GetPeakValue(out peak);
            ((ISimpleAudioVolume)session).GetMasterVolume(out level);
            result[0] = Math.Max(result[0], peak); result[1] = level;
        }
        return result;
    }
}
"@
}
$native = [GhosttyBellNative]

# A 0.4 s sine at one tenth of full scale, 16-bit mono.
function Write-Tone([string]$Path) {
    $rate = 44100; $count = [int]($rate * 0.4)
    $stream = [IO.File]::Create($Path)
    $writer = [IO.BinaryWriter]::new($stream)
    try {
        $writer.Write([Text.Encoding]::ASCII.GetBytes('RIFF')); $writer.Write([int](36 + $count * 2))
        $writer.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt ')); $writer.Write([int]16)
        $writer.Write([int16]1); $writer.Write([int16]1); $writer.Write([int]$rate); $writer.Write([int]($rate * 2))
        $writer.Write([int16]2); $writer.Write([int16]16)
        $writer.Write([Text.Encoding]::ASCII.GetBytes('data')); $writer.Write([int]($count * 2))
        for ($i = 0; $i -lt $count; $i++) { $writer.Write([int16](3276 * [Math]::Sin(2 * [Math]::PI * 660 * $i / $rate))) }
    } finally { $writer.Dispose() }
}
$files = [ordered]@{ wav = Join-Path $state 'tone 音.wav' }
Write-Tone $files.wav
$encoder = Get-Command $Ffmpeg -ErrorAction SilentlyContinue
if ($encoder) {
    foreach ($format in 'mp3', 'm4a', 'flac', 'ogg') {
        $path = Join-Path $state "tone.$format"
        $codec = if ($format -eq 'ogg') { @('-c:a', 'libvorbis') } else { @() }
        & $encoder.Source -v error -y -i $files.wav @codec $path
        if ($LASTEXITCODE -eq 0) { $files[$format] = $path }
    }
}

# The child rings once for every file named ring-N.
$child = Join-Path $state 'ring.ps1'
[IO.File]::WriteAllText($child, @"
`$n = 1
while (`$true) {
    if (Test-Path -LiteralPath (Join-Path `$PSScriptRoot "ring-`$n")) { [Console]::Write([char]7); `$n++ }
    Start-Sleep -Milliseconds 10
}
"@)
function Write-Config([string]$Path, [string]$Volume = '1', [string]$Features = 'audio,no-attention,no-title') {
    [IO.File]::WriteAllText($config, (@(
        "command = direct:powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File $child"
        'window-width = 60'
        'window-height = 15'
        'window-save-state = never'
        'confirm-close-surface = false'
        'keybind = global:f23=reload_config'
        'keybind = global:f21=quit'
        "bell-features = $Features"
        "bell-audio-path = $Path"
        "bell-audio-volume = $Volume"
    ) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
}
function Read-Log {
    $stream = [IO.File]::Open("$log.stderr.log", 'Open', 'Read', 'ReadWrite')
    try { [IO.StreamReader]::new($stream).ReadToEnd() } finally { $stream.Dispose() }
}
function Get-Count([string]$Text) { [regex]::Matches((Read-Log), [regex]::Escape($Text)).Count }
function Update-Config {
    $native::Press(0x86)
    Start-Sleep -Milliseconds 400
}
$rings = 0
function Send-Bell { $script:rings++; $null = New-Item -ItemType File -Path (Join-Path $state "ring-$rings") }
# The highest peak within the time given.
function Measure-Peak([int]$Milliseconds = 900, [int]$Meter = 0) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $peak = 0.0
    while ($timer.ElapsedMilliseconds -lt $Milliseconds) {
        if ($process.HasExited) { throw "Process exited with $($process.ExitCode)" }
        $peak = [Math]::Max($peak, $native::Read($process.Id)[$Meter])
        Start-Sleep -Milliseconds 10
    }
    [Math]::Round($peak, 4)
}
$checks = [ordered]@{}
function Assert-Sound([string]$Label, [double]$Peak) {
    if ($Peak -lt 0.005) { throw "$Label`: no sound (peak $Peak)" }
    $checks[$Label] = "peak $Peak"
}
function Assert-Silent([string]$Label, [double]$Peak) {
    if ($Peak -ge 0.001) { throw "$Label`: unexpected sound (peak $Peak)" }
    $checks[$Label] = "peak $Peak"
}

Write-Config $files.wav
$process = Start-Process -FilePath $exe -PassThru `
    -ArgumentList @('--config-default-files=false', "--config-file=`"$config`"") `
    -RedirectStandardOutput "$log.stdout.log" -RedirectStandardError "$log.stderr.log"
$null = $process.Handle
$other = [ordered]@{}
try {
    Start-Sleep -Milliseconds 2500
    Assert-Silent 'no sound before a bell' (Measure-Peak 300)
    Send-Bell
    Assert-Sound 'wav, first bell' (Measure-Peak 1500)
    Send-Bell
    Assert-Sound 'wav, second bell' (Measure-Peak)
    # Two bells close together: the second starts the sound again.
    Send-Bell; Start-Sleep -Milliseconds 250; Send-Bell
    $null = Measure-Peak 250
    Assert-Sound 'a bell during the sound restarts it' (Measure-Peak 150)
    $null = Measure-Peak 700
    if ((Get-Count 'failed: HRESULT') -ne 0) { throw 'A Media Foundation call failed; see the log' }

    # The device meter hears every program, so it has to be silent first.
    $idle = Measure-Peak 500 2
    if ($idle -lt 0.001) {
        Send-Bell
        $full = Measure-Peak 900 2
        Write-Config $files.wav '0.25'; Update-Config; Send-Bell
        $quarter = Measure-Peak 900 2
        Assert-Sound 'volume 0.25 after a reload' $quarter
        if ([Math]::Abs($quarter / $full - 0.25) -gt 0.03) { throw "Volume 0.25 has peak $quarter and volume 1 has $full" }
        Write-Config $files.wav '0'; Update-Config; Send-Bell
        Assert-Silent 'volume 0' (Measure-Peak 900 2)
    } else {
        Write-Warning "Another program is playing (peak $idle): the volume checks are skipped"
    }

    foreach ($format in @($files.Keys)) {
        if ($format -eq 'wav') { continue }
        Write-Config $files[$format]; Update-Config; Send-Bell
        $peak = Measure-Peak 1200
        # FLAC and Ogg depend on the codecs of this Windows installation.
        if ($format -in 'mp3', 'm4a') { Assert-Sound $format $peak } else { $other[$format] = "peak $peak" }
    }

    Write-Config $files.wav '1' 'no-audio,no-attention,no-title'; Update-Config; Send-Bell
    Assert-Silent 'without the audio feature' (Measure-Peak)

    $late = Join-Path $state 'late.wav'
    Write-Config "?$late"; Update-Config; Send-Bell
    Assert-Silent 'missing optional file' (Measure-Peak 500)
    if ((Get-Count 'bell-audio-path does not exist') -ne 0) { throw 'An optional file was reported as missing' }
    Copy-Item -LiteralPath $files.wav -Destination $late; Send-Bell
    Assert-Sound 'the file appears' (Measure-Peak)

    $broken = Join-Path $state 'broken.wav'
    [IO.File]::WriteAllText($broken, 'not a sound')
    Write-Config $broken; Update-Config; Send-Bell
    Assert-Silent 'invalid file' (Measure-Peak)
    if ((Get-Count 'the bell sound cannot be played') -eq 0) { throw 'The invalid file was not logged' }
    Copy-Item -LiteralPath $files.wav -Destination $broken -Force; Send-Bell
    Assert-Sound 'the invalid file is replaced' (Measure-Peak)

    Write-Config (Join-Path $state 'absent.wav'); Update-Config
    Send-Bell; Start-Sleep -Milliseconds 300; Send-Bell
    Assert-Silent 'missing required file' (Measure-Peak 500)
    $reports = Get-Count 'bell-audio-path does not exist'
    if ($reports -ne 1) { throw "The missing file was logged $reports times" }

    $volume = $native::Read($process.Id)[1]
    $native::Press(0x84)
    if (-not $process.WaitForExit(5000)) { throw 'The process did not exit' }
    if ($process.ExitCode -ne 0) { throw "Exit code $($process.ExitCode)" }
    $checks['clean exit'] = 'exit code 0'
} finally {
    if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
}
$result = [ordered]@{
    Executable = $exe
    Sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    Passed = $checks.Count
    Checks = $checks
    OtherFormats = $other
    SessionVolume = $volume
}
$result | ConvertTo-Json | Set-Content -LiteralPath "$log.json" -Encoding utf8
$result | ConvertTo-Json
