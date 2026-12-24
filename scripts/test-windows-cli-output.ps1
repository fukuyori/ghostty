<#
.SYNOPSIS
Checks command line actions with their output connected to pipes and files.

.DESCRIPTION
Runs +validate-config and +explain-config with standard output and standard
error redirected to pipes, then to files, and checks the exit codes and the
output. Then runs +edit-config with stand-in editors on a temporary
configuration directory; the batch file ones open a console window briefly.
Last, appends the output of the actions to files with >> and 2>> from a batch
file and checks that the text already in them stays.

.PARAMETER Executable
The executable to test.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Executable)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$exe = (Resolve-Path -LiteralPath $Executable).Path
$root = Split-Path -Parent $PSScriptRoot
$directory = Join-Path $root "zig-out/logs/cli-output-$(Get-Date -Format yyyyMMdd-HHmmss-fff)"
$null = New-Item -ItemType Directory -Path $directory
$good = Join-Path $directory 'good.conf'
$bad = Join-Path $directory 'bad.conf'
[IO.File]::WriteAllText($good, "font-size = 12`n")
[IO.File]::WriteAllText($bad, "font-size = abc`nno-such-option = 1`n")

function Invoke-Pipe([string[]]$Arguments, [hashtable]$Environment = @{}) {
    $info = [Diagnostics.ProcessStartInfo]::new($exe)
    foreach ($argument in $Arguments) { $info.ArgumentList.Add($argument) }
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    foreach ($name in $Environment.Keys) { $info.Environment[$name] = $Environment[$name] }
    $process = [Diagnostics.Process]::Start($info)
    $stderr = $process.StandardError.ReadToEndAsync()
    $stdout = $process.StandardOutput.ReadToEndAsync()
    if (-not $process.WaitForExit(20000)) { $process.Kill(); throw "Timed out: $Arguments" }
    [pscustomobject]@{ Exit = $process.ExitCode; Out = $stdout.Result; Err = $stderr.Result }
}

function Invoke-File([string[]]$Arguments) {
    $out = Join-Path $directory 'stdout.txt'
    $err = Join-Path $directory 'stderr.txt'
    $quoted = $Arguments | ForEach-Object { '"' + $_ + '"' }
    $process = Start-Process -FilePath $exe -ArgumentList $quoted -NoNewWindow -PassThru `
        -RedirectStandardOutput $out -RedirectStandardError $err
    $null = $process.Handle
    if (-not $process.WaitForExit(20000)) { $process.Kill(); throw "Timed out: $Arguments" }
    [pscustomobject]@{
        Exit = $process.ExitCode
        Out = [IO.File]::ReadAllText($out)
        Err = [IO.File]::ReadAllText($err)
    }
}

$cases = @(
    @{ Name = 'valid config'; Arguments = @('+validate-config', "--config-file=$good"); Exit = 0; Out = '^$'; Err = '' }
    @{ Name = 'invalid config'; Arguments = @('+validate-config', "--config-file=$bad"); Exit = 1; Out = '(?s)font-size: invalid value "abc".*no-such-option: unknown field'; Err = '' }
    @{ Name = 'explain'; Arguments = @('+explain-config', 'font-size'); Exit = 0; Out = 'Font size in points'; Err = '' }
    @{ Name = 'explain usage'; Arguments = @('+explain-config'); Exit = 1; Out = '^$'; Err = 'Usage: ' }
)
$failed = 0
foreach ($case in $cases) {
    foreach ($kind in 'pipe', 'file') {
        $result = if ($kind -eq 'pipe') { Invoke-Pipe $case.Arguments } else { Invoke-File $case.Arguments }
        # A Debug build may also log to standard error.
        $passed = $result.Exit -eq $case.Exit -and $result.Out -match $case.Out -and
            $result.Err -match $case.Err -and $result.Err -notmatch 'CLI action failed'
        if (-not $passed) { $failed++ }
        "$($case.Name), $($kind): passed=$passed exit=$($result.Exit)"
    }
}

# +edit-config. The editors record the path they get and how long they ran.
$tools = Join-Path $directory 'edit tools'
$config = Join-Path $directory '設定 dir'
$null = New-Item -ItemType Directory -Path $tools, $config
$script = Join-Path $tools 'editor.vbs'
[IO.File]::WriteAllText($script, @"
WScript.Sleep 1000
Set f = CreateObject("Scripting.FileSystemObject").CreateTextFile("$tools\gui.txt", True, True)
f.Write WScript.Arguments(WScript.Arguments.Count - 1)
f.Close
WScript.Quit CLng(WScript.Arguments(0))
"@, [Text.Encoding]::Unicode)
[IO.File]::WriteAllText((Join-Path $tools 'stubedit.cmd'), @"
@powershell -NoProfile -Command "[Console]::IsInputRedirected" > "%~dp0batch.txt"
@if exist "%~2" (echo %1 found>> "%~dp0batch.txt") else (echo %1 missing>> "%~dp0batch.txt")
@exit /b 5
"@)
$path = "$tools;$env:PATH"
$edits = @(
    @{ Name = 'edit, waits for a GUI editor'; Editor = "wscript.exe //B //Nologo `"$script`" 7"; Exit = 7; Err = ''; File = 'gui.txt'; Text = '設定 dir\\[^/]+\\config[^/]*$'; Milliseconds = 1000 }
    @{ Name = 'edit, exit code above 255'; Editor = "wscript.exe //B //Nologo `"$script`" 256"; Exit = 1; Err = '' }
    @{ Name = 'edit, batch file by name'; Editor = 'stubedit --wait'; Exit = 5; Err = ''; File = 'batch.txt'; Text = '(?s)False.*--wait found' }
    @{ Name = 'edit, quoted path without extension'; Editor = "`"$tools\stubedit`" -w"; Exit = 5; Err = ''; File = 'batch.txt'; Text = '(?s)False.*-w found' }
    @{ Name = 'edit, no editor set'; Editor = ''; Exit = 1; Err = '(?s)EDITOR.*config' }
    @{ Name = 'edit, unknown editor'; Editor = 'no-such-editor-here'; Exit = 1; Err = '(?s)FileNotFound.*no-such-editor-here' }
)
foreach ($edit in $edits) {
    if ($edit['File']) { Remove-Item -LiteralPath (Join-Path $tools $edit['File']) -ErrorAction Ignore }
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $result = Invoke-Pipe @('+edit-config') @{ XDG_CONFIG_HOME = $config; VISUAL = ''; EDITOR = $edit.Editor; PATH = $path }
    $passed = $result.Exit -eq $edit.Exit -and $result.Err -match $edit.Err
    if ($edit['File']) {
        $record = Join-Path $tools $edit['File']
        $passed = $passed -and (Test-Path -LiteralPath $record) -and
            [IO.File]::ReadAllText($record) -match $edit['Text']
    }
    if ($edit['Milliseconds']) { $passed = $passed -and $watch.ElapsedMilliseconds -ge $edit['Milliseconds'] }
    if (-not $passed) { $failed++ }
    "$($edit.Name): passed=$passed exit=$($result.Exit)"
}

# Appending. An action that writes from the start of the file, instead of the
# position cmd left it at, replaces the text that is already there.
$marker = "existing text`r`n"
$appends = @(
    @{ Arguments = '+version'; Stream = 1; Text = 'Version' }
    @{ Arguments = '+help'; Stream = 1; Text = 'Usage: ' }
    @{ Arguments = '+version --help'; Stream = 1; Text = '\w' }
    @{ Arguments = '+list-actions'; Stream = 1; Text = 'new_tab' }
    @{ Arguments = '+list-colors'; Stream = 1; Text = 'white' }
    @{ Arguments = '+list-fonts'; Stream = 1; Text = '\w' }
    @{ Arguments = '+list-keybinds --default'; Stream = 1; Text = 'new_tab' }
    @{ Arguments = '+show-config --default'; Stream = 1; Text = 'font-size' }
    @{ Arguments = '+show-face --string=a'; Stream = 1; Text = '\w' }
    @{ Arguments = '+explain-config font-size'; Stream = 1; Text = 'Font size in points' }
    @{ Arguments = "+validate-config `"--config-file=$bad`""; Stream = 1; Text = 'font-size: invalid value' }
    @{ Arguments = '+explain-config'; Stream = 2; Text = 'Usage: ' }
    @{ Arguments = '+list-themes'; Stream = 2; Text = '\w' }
    @{ Arguments = '+edit-config'; Stream = 2; Text = 'EDITOR' }
    @{ Arguments = '+no-such-action'; Stream = 2; Text = 'unknown CLI action' }
)
$batch = Join-Path $directory 'append.cmd'
$target = Join-Path $directory 'append.txt'
function Invoke-Batch([string]$Command) {
    # A batch file waits for a GUI subsystem executable; a prompt does not.
    [IO.File]::WriteAllText($batch, "@$Command`r`n")
    $info = [Diagnostics.ProcessStartInfo]::new($env:ComSpec, "/d /c `"`"$batch`"`"")
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    foreach ($name in 'VISUAL', 'EDITOR') { $info.Environment[$name] = '' }
    $info.Environment['XDG_CONFIG_HOME'] = $config
    $process = [Diagnostics.Process]::Start($info)
    if (-not $process.WaitForExit(30000)) { $process.Kill($true); throw "Timed out: $Command" }
}
foreach ($append in $appends) {
    [IO.File]::WriteAllText($target, $marker)
    $redirect = if ($append.Stream -eq 1) { ">> `"$target`" 2>nul" } else { ">nul 2>> `"$target`"" }
    Invoke-Batch "`"$exe`" $($append.Arguments) $redirect"
    $text = [IO.File]::ReadAllText($target)
    $passed = $text.StartsWith($marker) -and $text.Substring($marker.Length) -match $append.Text
    if (-not $passed) { $failed++ }
    "append, $($append.Arguments -replace '".*', '...'): passed=$passed"
}
# Two commands that share one redirection must not overwrite each other.
Invoke-Batch "(`"$exe`" +version & `"$exe`" +version) > `"$target`" 2>nul"
$count = [regex]::Matches([IO.File]::ReadAllText($target), '(?m)^Version').Count
if ($count -ne 2) { $failed++ }
"one file for two commands: passed=$($count -eq 2)"

if ($failed) { throw "$failed checks failed; see $directory" }
"All $($cases.Count * 2 + $edits.Count + $appends.Count + 1) checks passed."
