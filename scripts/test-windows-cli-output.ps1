<#
.SYNOPSIS
Checks command line actions with their output connected to pipes and files.

.DESCRIPTION
Runs +validate-config and +explain-config with standard output and standard
error redirected to pipes, then to files, and checks the exit codes and the
output. It opens no window.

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

function Invoke-Pipe([string[]]$Arguments) {
    $info = [Diagnostics.ProcessStartInfo]::new($exe)
    foreach ($argument in $Arguments) { $info.ArgumentList.Add($argument) }
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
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
if ($failed) { throw "$failed checks failed; see $directory" }
"All $($cases.Count * 2) checks passed."
