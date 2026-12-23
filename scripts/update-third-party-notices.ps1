<#
.SYNOPSIS
Writes dist/windows/THIRD-PARTY-NOTICES.md from the license files of the
dependencies.

.DESCRIPTION
The notices ship in the installer and the portable ZIP. License texts are
copied from the packages Zig fetched, so run this after a build, and again
whenever upstream changes a dependency. Texts that a package does not carry
are kept in dist/windows/licenses.

The script fails when a package it does not know is present, so that a new
dependency cannot be missed.

.PARAMETER PackageDirectory
The directory with the fetched packages (ZIG_LOCAL_PKG_DIR, or zig-pkg).

.PARAMETER ZigDirectory
The directory of the Zig toolchain, for its license.

.PARAMETER Check
Compare with the committed file instead of writing it.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PackageDirectory,
    [Parameter(Mandatory)][string]$ZigDirectory,
    [switch]$Check
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$output = Join-Path $root 'dist/windows/THIRD-PARTY-NOTICES.md'

# The hash of every package that build.zig.zon files name, by URL.
$hashes = @{}
foreach ($zon in @(Get-Item (Join-Path $root 'build.zig.zon')) + @(Get-ChildItem (Join-Path $root 'pkg/*/build.zig.zon'))) {
    $url = $null
    foreach ($line in [IO.File]::ReadAllLines($zon.FullName)) {
        if ($line -match '^\s*\.url = "([^"]+)"') { $url = $Matches[1] }
        elseif ($line -match '^\s*\.hash = "([^"]+)"') { $hashes[$Matches[1]] = $url }
    }
}
$used = [Collections.Generic.HashSet[string]]::new()

function Get-PackagePath([string]$UrlPattern) {
    $found = @($hashes.Keys | Where-Object {
        $hashes[$_] -match $UrlPattern -and (Test-Path -LiteralPath (Join-Path $PackageDirectory $_))
    })
    if ($found.Count -ne 1) { throw "Expected one fetched package matching '$UrlPattern', found $($found.Count)." }
    $null = $used.Add($found[0])
    Join-Path $PackageDirectory $found[0]
}

# Reads a text, or the part from the line matching From to the line matching To.
function Read-Text([string]$Path, [string]$From, [string]$To) {
    $lines = @([IO.File]::ReadAllLines($Path))
    if ($From) {
        $start = [Array]::FindIndex($lines, [Predicate[string]]{ param($l) $l -cmatch $From })
        if ($start -lt 0) { throw "'$From' not found in $Path" }
        $end = [Array]::FindIndex($lines, $start, [Predicate[string]]{ param($l) $l -cmatch $To })
        if ($end -lt 0) { throw "'$To' not found in $Path" }
        $lines = $lines[$start..$end]
    }
    (($lines | ForEach-Object { $_.TrimEnd() }) -join "`n").Trim("`n", "`f")
}

$out = [Text.StringBuilder]::new()
function Add-Line([string]$Text = '') { $null = $out.Append($Text).Append("`n") }
function Add-Component([string]$Name, [string]$Url, [string]$License, [string[]]$Texts, [string]$Note) {
    Add-Line "## $Name"
    Add-Line
    Add-Line "- Source: <$Url>"
    Add-Line "- License: $License"
    if ($Note) { Add-Line; Add-Line $Note }
    foreach ($text in $Texts) {
        Add-Line; Add-Line '````text'; Add-Line $text; Add-Line '````'
    }
    Add-Line
}
function Own([string]$Name) { Read-Text (Join-Path $root "dist/windows/licenses/$Name.txt") }

Add-Line '# Third-party notices'
Add-Line
Add-Line 'This application is based on Ghostty, whose license is in `LICENSE` at the'
Add-Line 'root of the repository. It redistributes the third-party components below.'
Add-Line
Add-Line '<!-- Written by scripts/update-third-party-notices.ps1. Do not edit. -->'
Add-Line
Add-Line '# Separate files'
Add-Line

Add-Component 'ConPTY host (`conpty.dll`, `OpenConsole.exe`)' 'https://github.com/microsoft/terminal' 'MIT' @(Own 'conpty') @"
Published by Microsoft as the ``Microsoft.Windows.Console.ConPTY`` NuGet
package.
"@
Add-Component 'Kitty shell integration (`bash` and `zsh` scripts)' 'https://github.com/kovidgoyal/kitty' 'GPL-3.0-or-later' @(
    Read-Text (Join-Path $root 'src/shell-integration/zsh/.zshenv') '^# This program is free software' 'gnu.org/licenses'
) @"
The shell integration scripts for ``bash`` and ``zsh`` are based on Kitty's and
are distributed under the GPL. The scripts are installed in source form, and
their history is at <https://github.com/fukuyori/ghostty>. They are separate
programs that run in the shell. The text of the GPL version 3 is in the
section "GNU General Public License version 3" at the end.
"@
Add-Component 'bash-preexec (`bash` script)' 'https://github.com/rcaloras/bash-preexec' 'MIT' @(Own 'bash-preexec')

Add-Line '# Fonts in the executable'
Add-Line
$jetbrains = Get-PackagePath '/JetBrainsMono-'
Add-Component 'JetBrains Mono' 'https://github.com/JetBrains/JetBrainsMono' 'OFL-1.1' @(Read-Text "$jetbrains/OFL.txt")
Add-Component 'Noto Color Emoji and Noto Emoji' 'https://github.com/googlefonts/noto-emoji' 'OFL-1.1' @(
    "Copyright 2013 Google LLC`n`n" + (Read-Text (Join-Path $root 'src/font/res/OFL.txt'))
)
$nerd = Get-PackagePath '/NerdFontsSymbolsOnly-'
Add-Component 'Symbols Nerd Font' 'https://github.com/ryanoasis/nerd-fonts' 'MIT' @(Read-Text "$nerd/LICENSE")

$imgui = Get-PackagePath 'N-V-__8AAEbOfQBnvcFcCX2W5z7tDaN8vaNZGamEQtNOe0UI'
$proggy = (Read-Text "$imgui/imgui_draw.cpp" '^// Copyright \(c\) 2004, 2005 Tristan Grimmer' 'Tristan Grimmer') -replace '^// ', ''
Add-Component 'ProggyClean (in Dear ImGui)' 'http://www.proggyfonts.net' 'MIT' @(
    "$proggy`n`n" + (Read-Text "$imgui/LICENSE.txt" '^Permission is hereby granted' '^SOFTWARE\.$')
)

Add-Line '# Libraries and data in the executable'
Add-Line
Add-Component 'Dear ImGui' 'https://github.com/ocornut/imgui' 'MIT' @(Read-Text "$imgui/LICENSE.txt")
$null = Get-PackagePath '/DearBindings_'
Add-Component 'Dear Bindings' 'https://github.com/dearimgui/dear_bindings' 'MIT' @(Own 'dear_bindings')
$freetype = Get-PackagePath '/freetype-'
Add-Component 'FreeType' 'https://freetype.org' 'FTL' @(
    (Read-Text "$freetype/docs/FTL.TXT"),
    (Read-Text "$freetype/src/bdf/README" '^Copyright 2000 Computing' '^THE USE OR OTHER DEALINGS'),
    (Read-Text "$freetype/src/pcf/README" '^Copyright \(C\) 2000' '^SOFTWARE OR THE USE OR OTHER')
) @"
Portions of this software are copyright The FreeType Project
(<https://freetype.org>). All rights reserved. The second and third texts
cover its BDF and PCF drivers.
"@
Add-Component 'glad' 'https://github.com/Dav1dde/glad' '(WTFPL OR CC0-1.0) AND Apache-2.0' @(
    (Read-Text (Join-Path $root 'vendor/glad/include/KHR/khrplatform.h') 'Copyright \(c\) 2008-2018' 'MATERIALS OR THE USE') -replace '(?m)^\*\* ?', ''
) @"
The generated OpenGL loader. The text covers its ``khrplatform.h``; the Apache
License is part of the glslang section.
"@
$glslang = Get-PackagePath '/glslang-'
Add-Component 'glslang' 'https://github.com/KhronosGroup/glslang' 'BSD-3-Clause AND BSD-2-Clause AND MIT AND Apache-2.0 AND GPL-3.0-or-later WITH Bison-exception-2.2' @(Read-Text "$glslang/LICENSE.txt")
$harfbuzz = Get-PackagePath '/harfbuzz-'
Add-Component 'HarfBuzz' 'https://github.com/harfbuzz/harfbuzz' 'MIT-Modern-Variant' @(Read-Text "$harfbuzz/COPYING")
$highway = Get-PackagePath '/highway-'
Add-Component 'Highway' 'https://github.com/google/highway' 'BSD-3-Clause (chosen from Apache-2.0 OR BSD-3-Clause)' @(Read-Text "$highway/LICENSE-BSD3")
$png = Get-PackagePath '/libpng-'
Add-Component 'libpng' 'http://www.libpng.org/pub/png/libpng.html' 'libpng-2.0' @(Read-Text "$png/LICENSE")
$xev = Get-PackagePath '/libxev-'
Add-Component 'libxev' 'https://github.com/mitchellh/libxev' 'MIT' @(Read-Text "$xev/LICENSE")
$vaxis = Get-PackagePath '/vaxis-0620b34e'
Add-Component 'libvaxis' 'https://github.com/rockorager/libvaxis' 'MIT' @(Read-Text "$vaxis/LICENSE")
$onig = Get-PackagePath '/oniguruma-'
Add-Component 'Oniguruma' 'https://github.com/kkos/oniguruma' 'BSD-2-Clause' @(Read-Text "$onig/COPYING")
Add-Component 'simdutf' 'https://github.com/simdutf/simdutf' 'MIT (chosen from Apache-2.0 OR MIT)' @(Read-Text (Join-Path $root 'pkg/simdutf/vendor/LICENSE-MIT'))
$spirv = Get-PackagePath '/spirv_cross-'
Add-Component 'SPIRV-Cross' 'https://github.com/KhronosGroup/SPIRV-Cross' 'MIT (chosen from Apache-2.0 OR MIT)' @(
    "Copyright 2015-2021 Arm Limited`n`n" + (Read-Text "$spirv/LICENSES/MIT.txt" '^Permission is hereby granted' 'SOFTWARE\.$')
)
Add-Component 'stb_image and stb_image_resize' 'https://github.com/nothings/stb' 'MIT (chosen from MIT OR Unlicense)' @(
    Read-Text (Join-Path $root 'src/stb/stb_image.h') '^Copyright \(c\) 2017 Sean Barrett' '^SOFTWARE\.$'
)
$uucode = Get-PackagePath '/uucode-1fb73433'
Add-Component 'uucode' 'https://github.com/jacobsandlund/uucode' 'MIT AND Unicode-3.0' @(
    (Read-Text "$uucode/LICENSE.md" '^MIT License' '^SOFTWARE\.$'), (Own 'uucode-hoehrmann'), (Own 'uucode-unicode')
)
$wuffs = Get-PackagePath '/wuffs-'
Add-Component 'Wuffs' 'https://github.com/google/wuffs' 'MIT (chosen from Apache-2.0 OR MIT)' @(Read-Text "$wuffs/LICENSE-MIT")
Add-Component 'X11 color names (`rgb.txt`)' 'https://gitlab.freedesktop.org/xorg/app/rgb' 'MIT' @(Own 'xorg-rgb')
$z2d = Get-PackagePath '/z2d-'
$z2dCommit = [regex]::Match($hashes[(Split-Path -Leaf $z2d)], '[0-9a-f]{40}').Value
if (-not $z2dCommit) { throw 'The z2d URL has no commit.' }
Add-Component 'z2d' 'https://github.com/vancluever/z2d' 'MPL-2.0' @(Read-Text "$z2d/COPYING") @"
Used without changes. The source code form is available under the MPL 2.0 at
<https://github.com/vancluever/z2d/tree/$z2dCommit>.
"@
$zf = Get-PackagePath '/zf-'
Add-Component 'zf' 'https://github.com/natecraddock/zf' 'MIT' @(Read-Text "$zf/LICENSE")
Add-Component 'Zig standard library and compiler runtime' 'https://ziglang.org' 'MIT' @(Read-Text (Join-Path $ZigDirectory 'LICENSE'))
$zigimg = Get-PackagePath '/zigimg-734fa919'
Add-Component 'zigimg' 'https://github.com/zigimg/zigimg' 'MIT' @(Read-Text "$zigimg/LICENSE")
$translate = Get-PackagePath '/translate_c-'
Add-Component 'translate-c' 'https://codeberg.org/ziglang/translate-c' 'MIT' @(Read-Text "$translate/LICENSE")
$win32 = Get-PackagePath 'marlersoft/zigwin32'
Add-Component 'zigwin32' 'https://github.com/marlersoft/zigwin32' 'MIT' @(Read-Text "$win32/LICENSE")
$zlib = Get-PackagePath '/zlib-'
Add-Component 'zlib' 'https://zlib.net' 'Zlib' @(Read-Text "$zlib/LICENSE")

Add-Line '# GNU General Public License version 3'
Add-Line
Add-Line 'This is the license of the `bash` and `zsh` integration scripts above.'
Add-Line
Add-Line '````text'
# glslang's copy; its Bison exception follows and does not apply here.
Add-Line (Read-Text "$glslang/LICENSE.txt" '^\s+GNU GENERAL PUBLIC LICENSE' '^copy of the Program in return for a fee\.')
Add-Line '````'

# aro only runs during the build, as part of translate-c.
$buildOnly = @('^aro-')
$unknown = @(Get-ChildItem -LiteralPath $PackageDirectory -Directory | ForEach-Object Name | Where-Object {
    $name = $_
    -not $used.Contains($name) -and -not @($buildOnly | Where-Object { $name -match $_ })
})
if ($unknown) { throw "Packages without a notice: $($unknown -join ', ')" }

$text = $out.ToString() -replace "`r", ''
if ($Check) {
    if (([IO.File]::ReadAllText($output) -replace "`r", '') -cne $text) { throw 'THIRD-PARTY-NOTICES.md is out of date.' }
    'THIRD-PARTY-NOTICES.md is up to date.'
} else {
    [IO.File]::WriteAllText($output, $text)
    "Wrote $output"
}
