# Gooztty Handoff

- Written: 2026-10-25, after `1.3.2-windows.17`
- Updated: 2026-12-05, with the plan started in 2026-12; 2026-12-23, with
  the three synchronizations, the fixed candidate of `1.4.1-windows.2` and
  the work waiting on `windows` (Section 5); 2026-12-24, with the candidate
  of `1.4.1-windows.3` and the remaining release work ("Next step")
- Audience: whoever continues this work, people or coding agents
- Read with: [`AGENTS.md`](../AGENTS.md) (rules and commands), the
  [roadmap](windows-roadmap.md) (status and open work), the
  [port log](windows-port-log.md) (decisions and evidence), and the
  [rebranding plan](windows-rebranding-plan.md) (naming decisions and branch
  rules)

This document summarizes where the project stands, how the work is done, and
what tripped us up. It records the state on the date above; check the
repository and GitHub before relying on any of it.

## 1. Current State

| Item | State on 2026-12-24 |
|---|---|
| Product | Gooztty, a native Windows terminal built from Ghostty. `1.3.2-windows.17` is the first version under this name; `1.3.2-windows.16` and earlier used the name Ghostty. The latest tag is `v1.4.1-windows.2` (`70a82d8b0`); `1.4.1-windows.3` is a fixed candidate without a tag (Section 5) |
| Default branch | `gooztty` |
| `windows` | Windows port in step with upstream; merged into `gooztty` after every change |
| `main` | Mirror of upstream `ghostty-org/ghostty`; advanced on 2026-12-23 from `fbed180a5` (stage C of the 2026-11 plan) to `d898337d1`, stage D3 and the last of the 2026-12 plan (Section 5) |
| Toolchain | Zig 0.17.0 (`minimum_zig_version` in `build.zig.zon`). The migration, #50, closed on 2026-10-31. Builds use `zig-out/toolchains/zig-x86_64-windows-0.17.0\zig.exe`; on 2026-12-23 the `zig` on `PATH` (WinGet `zig.zig`) reported 0.17.1, so put the toolchain directory first on `PATH` |
| Version | `dist/windows/version.txt` holds `1.4.1-windows.3` on `gooztty`; `windows` keeps the value it had at the cutover |
| Themes | Not bundled after `1.4.1-windows.1`, following upstream; the release scripts no longer require a `themes` directory. The [user guide](windows.md#themes) tells users where to put theme files |
| Artifacts | `gooztty-<version>-x64-setup.exe` (Inno Setup) and `gooztty-<version>-x64-portable.zip`, both signed by the owner |
| Rename | Complete; #31 is closed. `windows..gooztty` differs in code only in `src/brand.zig` |

Publication status lives in GitHub Releases, not in these documents.

## 2. How the Work Is Organized

- **Branches.** Changes flow upstream → `main` → `windows` → `gooztty` and
  never back. Port fixes and Windows support for upstream features go to
  `windows` first, even when found on `gooztty`; the rename and
  Gooztty-only features go to `gooztty`. Classify by purpose, not by file.
  `AGENTS.md` differs per branch; keep the `gooztty` text on merge conflicts.
- **Names.** Every product name comes from `src/brand.zig` (and `brand.json`
  for the PowerShell scripts). On `windows` the values are the Ghostty
  names; `gooztty` changes only the values. Do not spell product names in
  code; route new ones through `brand.zig`. Approved exceptions that keep
  `ghostty`: source identifiers shared with upstream, `window-theme =
  ghostty`, upstream URLs and attribution, version history, `libghostty-vt`
  and `ghostty.ico`/`ghostty.rc`/`ghostty.iss` file names.
- **Documentation.** `gooztty` maintains the README and `docs/windows*.md`;
  `windows` edits only `docs/windows-port-log.md`. After a `windows` merge,
  reflect new port-log entries in the roadmap.
- **No pull requests.** Commit directly to the owning branch.
- **Owner decisions.** Commits, pushes, tags and releases happen only when
  the owner asks. For the session of 2026-12-23 and 2026-12-24 the owner allowed a commit
  and push after each verified task; a new session needs that permission
  again. Tags and releases always need their own request. Installers and
  archives are built and signed by the owner, never by an agent. Never post
  issues or pull requests to `ghostty-org/ghostty`; use `gh -R fukuyori/ghostty`.

## 3. Build, Verify, Distribute

All commands run from the repository root in PowerShell.

| Task | Command |
|---|---|
| Debug build | `zig build` → `zig-out\bin\gooztty.exe` |
| Full Zig tests | `zig build test` (about 8 minutes) |
| Win32 tests with hooks | `zig build test -Dtest-filter=Win32 -Dwin32-test-hooks=true` |
| Window regression | `.\scripts\test-windows-window-state.ps1 -Executable <exe>` |
| Release tree | `.\scripts\build-release.ps1` → `zig-out\release` |
| Installer (owner) | `.\scripts\build-installer.ps1 -Sign` → `zig-out\installer` |
| Portable ZIP (owner) | `.\scripts\build-zip.ps1 -Sign` → `zig-out\zip` |

Raising the version follows [`version-update-checklist.md`](version-update-checklist.md):
edit `dist/windows/version.txt`, then the changelog, release notes and
roadmap. Pass `-Executable` to the regression scripts; without it some of
them run an old build (see #69).

## 4. Pitfalls

- **Stale release prefix.** `zig build` adds to an existing prefix. A
  `zig-out\release` once built under the Ghostty name kept `ghostty.exe`,
  `share\ghostty` and the `xterm-ghostty` terminfo files, and the first
  Gooztty installer shipped the terminfo files. `build-release.ps1` now
  empties a prefix it built before and refuses other non-empty directories.
- **Embedded resources not rebuilt.** The resource compiler's cache did not
  follow `ghostty.ico` and `ghostty.manifest`, so an uncommitted icon change
  left the old icon in the executable. The generated version header now
  carries their hash. Check the icon with `ExtractAssociatedIcon` when in
  doubt.
- **Inherited variables in tests.** A shell inside Ghostty passes
  `GHOSTTY_RESOURCES_DIR` and friends to anything it starts; a test build
  then finds the installed resources instead of its own. Remove
  `GHOSTTY_*`/`GOOZTTY_*` from the child environment in checks, and isolate
  `LOCALAPPDATA`, `XDG_CONFIG_HOME` and `USERPROFILE` when testing
  configuration or terminfo so the owner's files are not touched. A renamed
  build removes the old terminal variables itself (#67).
- **win32-input-mode and IME.** PowerShell asks ConPTY for DEC mode 9001.
  Sending the releases of keys the IME took, or committed IME text as
  press-only key records, made PSReadLine repeat doubled characters. IME text
  is sent as plain UTF-8 now; cmd, Windows Terminal and WezTerm were the
  comparison points.
- **SSH.** OpenSSH for Windows cannot set up a ControlMaster, so the
  `+ssh` terminfo install uses a plain connection on Windows (#71). `+ssh`
  run from a shell opens a new console window (#72).
- **Window icons and DPI.** Class icons are sized for the system DPI; windows
  now load their own icons for their DPI (#70).
- **Build cache flakiness.** `ghostty-build-helpers-test` occasionally times
  out ("test runner failed to respond"); a rerun passed each time. The cause
  is unknown.
- **Running the installer.** Do not run an installer to inspect it; it
  installs. Inspect files and signatures instead. ISCC's `/O-` still deletes
  an installer of the same name in the output directory.
- **Killing processes.** Stop only processes you started, by PID. The owner
  usually runs Ghostty or Gooztty while working.
- **WinGet Zig link.** Upgrading `zig.zig` to 0.17.0 on 2026-11-01 reported
  that the `zig` alias was added but left no `WinGet\Links\zig.exe`; it was
  recreated as a symbolic link to the package's `zig.exe`. After a WinGet
  upgrade, check `Get-Command zig -All` and `zig version`. Open a new
  terminal to pick up the change.
- **Soak runs take the foreground.** Every window-state iteration activates
  its test window, so typing on the machine during a soak can reach the test
  and fail it (the first N11 attempt). A second copy of the same build holds
  the IPC pipe (`IPC service unavailable: error.PipeAlreadyOwned`); that is a
  warning, not a failure.
- **Strict mode and empty arrays.** The PowerShell scripts run under
  `Set-StrictMode -Version Latest`: indexing an empty array throws `Index was
  outside the bounds of the array.`, and assigning an `if` statement turns an
  empty array into `$null`. Wrap lists in `@(...)` and wait for windows to
  exist before indexing them (N25).
- **Line endings differ between checkouts.** With `core.autocrlf=true`, a
  checkout can hold a file with LF while another holds it with CRLF. The
  PowerShell shell integration script is installed byte for byte, so a
  release built in the main checkout once differed from the candidate. To
  reproduce a build exactly, compare the share files, and restore a file
  with `git checkout` to rewrite its line endings.
- **Fetching upstream tags.** `git fetch upstream --tags` cannot update the
  local `tip` tag (`would clobber existing tag`) and adds upstream tags such
  as `v1.4.0` locally. Fetch with `git fetch upstream --no-tags` and read tags
  with `git ls-remote --tags upstream`. Never push upstream tags to `origin`.
- **`vt-*` tags are not application releases.** Upstream tags
  `libghostty-vt`, the terminal library, as `vt-1.0.0` and later. Gooztty
  compiles the same sources but does not use the library, so these tags say
  nothing about the application; the application's tags are `vX.Y.Z`.
- **Clipboard filled by a click inside Claude Code.** Claude Code's
  fullscreen rendering captures the mouse and copies the selection when the
  button is released. Locally on Windows it writes with `Set-Clipboard`, not
  OSC 52, so Gooztty's `clipboard-write` cannot block it, and a
  `clipboard-write = ask` test shows no dialog. Turn off "Copy on select" in
  Claude Code's `/config`, or set `CLAUDE_CODE_DISABLE_MOUSE_CLICKS=1`. This
  follows Claude Code's documentation as read on 2026-12-05; the owner's case
  (box-drawing rules copied by a click) was attributed to it but not
  confirmed by a test. Gooztty writes the clipboard on a click only when
  `copy-on-select` is set, and its Windows default is `none`.

## 5. Open Work

State on 2026-12-24. Start with "Next step" below.
The [plan started in 2026-12](windows-plan-2026-12.md) (in
Japanese) sets the scope, phases and order; tque holds it under
`Gooztty > 2026-12` (#1616). The `Next` and `Current` groups from the 2026-11 plan were
deleted by the owner on 2026-12-05. The stage and task added on 2026-12-23
are P2b (#3624) and N68 (#3625).

### Upstream synchronization

Upstream has no new application release (`v1.4.0` is the latest tag), so the
owner fixed the target at the upstream head on 2026-12-05, `980756549`
(2026-12-04), 557 commits after `fbed180a5`. On 2026-12-23 upstream had moved
137 commits further, still without a release tag, and the owner added the
head of that day, `d898337d1` (2026-12-22), as a third stage; D1 and D2 are
unchanged. Upstream changes after D3 belong to the next plan. The target is
merged in three stages:

| Stage | Fixed SHA | Commits | Content conflicts in a trial merge into `origin/windows` |
|---|---|---:|---|
| D1 | `ef85c9cad` (2026-11-28) | 433 | `README.md`, `build.zig`, `src/build/Config.zig`, `src/terminfo/ghostty.zig`, `src/termio/stream_handler.zig`, `include/ghostty/vt/modes.h` |
| D2 | `980756549` (2026-12-04) | 124 | `src/cli/ssh.zig`, `src/os/main.zig` |
| D3 | `d898337d1` (2026-12-22) | 137 | `src/input/key.zig`, `src/input/key_encode.zig`, `src/terminal/modes.zig`, `src/font/discovery.zig` |

D1 ends just before upstream changed how the app and surfaces exchange
messages; D2 needs Win32 changes (`App.tick` lost its argument in
`06fe4639e`). Owner decisions: follow upstream and stop bundling themes on
Windows (`32d1c698b`), and support upstream's `window-close-tab-focus`,
`set_window_theme` and the color glyph decode fix (`6956bc6a0`) in D3D11.

D3 was added because fixes for a D2 change come after D2 (the blocking queue
timeout, `5a4fa5eb3`), as do fixes for crashes during resize (`cc975a401`
and others). It also brought upstream's win32-input-mode encoder
(`b295cbfc5`, `src/input/win32.zig`), which replaced the fork's
(`e31ffe00d`) in N68. Upstream never enables it by itself; on Windows
`Surface.encodeKeyOpts` sets it from mode 9001, as the owner decided, and
the Kitty keyboard protocol takes priority. ConPTY turns the records into VT
sequences for a program that reads VT input.

### Phases and releases

| Phase | Work |
|---|---|
| P0 | Dependencies, licenses and the Zig 0.17.0 build (N48) |
| P1, P2 | D1 and D2 synchronization (N50, N49, N51) |
| P2b | D3 synchronization and the switch to upstream's win32-input-mode encoder (N68) |
| P3 | Upstream features on Windows (N53, N54, N55) |
| R1 | First release, `1.4.1-windows.2` (N56-N59) |
| P4 | Panes: #55 (N31), #61 (N61) |
| P5 | Windows: #56 (N29), part of #25 (N28), #63 (N30), #60 (N63) |
| P6 | Other: #73 (N22), #27 (N27), #51 (N62), #65 (N32), #53 (N33) |
| P7 | #74 (N26), done |
| P8 | #62 (N39), within one tab only, done |
| P9 | Second release, `1.4.1-windows.3` (N64-N67) |
| P10 | Report (N60) |

Open issues outside this plan (#11, #13, #14, #18, #26, #28, #29, #44, #54,
#58, #59, #64, #66, #69, #72, #75) are tracked on GitHub only, not in tque.
The scope decisions for #25, #51, #56, #62, #64, #72 and #75 are recorded as
comments on those issues.

### Next step

Done: P0 to P8 and R1 (N56 to N59). `main` is at `d898337d1` (D3), `windows` at
`fad902850`. The second release candidate, `1.4.1-windows.3`, is fixed at
`5f939c360` (N64); later commits on `gooztty` must not change a source of the
executable before N67, or N64 to N66 start again.

| Candidate build (unsigned, main checkout) | SHA-256 |
|---|---|
| `zig-out\n64-candidate-normal\bin\gooztty.exe` | `A3C9B24A4A8230BAB51DEDF9B47F3199F3F3051F0499E034681A61E383EA0A8E` |
| `zig-out\n64-candidate-hooks\bin\gooztty.exe` | `9BB32FE7177E0778BFD3CBE21FC45F5A4BFA7A318E0812BAD4B90B0276CB153A` |

The [ledger](windows-december-candidate-5f939c3.json) has the rest. Do not
rebuild into these directories. The first candidate, `1.4.1-windows.2`, was
fixed at `391ad3016` ([ledger](windows-december-candidate-391ad30.json)).

A first candidate at `846adb1f7` was dropped because of N75 (window size on
scaled monitors, tque #3839). N76 (tque #3840), a Debug assertion when a window
closes while its font changes, comes after this release.

N65 is complete on this candidate (2026-12-24): 24 of 24 GUI runs, the full,
`lib-vt` and Win32 tests, high contrast, a theme change without a window, and
the owner's physical operation, all recorded in the roadmap. What remains, in
order:

1. **N66 (tque #1654), the 180-minute soak: to be run from the start.** The run
   started at 20:45 on 2026-12-24 was stopped after about two minutes at the
   owner's request, with 18 of 18 runs passed; no process was left. It does not
   count. The owner chooses the time: the screen is in use for three hours, and
   nobody may touch the mouse or keyboard, lock the machine or let it sleep.

   ```powershell
   .\scripts\test-windows-soak.ps1 -Executable zig-out\n64-candidate-normal\bin\gooztty.exe -DurationMinutes 180 -SummaryPath zig-out\logs\n66-soak-5f939c3.json
   ```

   This replaces the summary of the stopped run. Remove `GHOSTTY_*` and
   `GOOZTTY_*` from the environment first. Accept it when no run failed, no
   candidate process is left and the hash above is unchanged. Then record it in
   the ledger, the roadmap, the plan and tque. The first candidate passed 1764
   of 1764 runs (N58).
2. **N67 (tque #1655), acceptance of the signed artifacts.**
   - `zig-out\release` still holds `1.4.1-windows.2`. Before the owner packages,
     rebuild it with `.\scripts\build-release.ps1` and compare it with the
     candidate: 28 files, no difference. The packaging scripts stop on a
     version that does not match `dist\windows\version.txt`.
   - The owner runs `.\scripts\build-installer.ps1 -Sign` and
     `.\scripts\build-zip.ps1 -Sign`.
   - Check the files, hashes, signatures and versions without running the
     installer, and record them as in the
     [N59 ledger](windows-december-n59-artifacts.json).
3. **Tag and release `v1.4.1-windows.3`** only when the owner asks for it.
4. **N76 (tque #3840)**, after the release, on `windows` first.
5. **N60 (tque #1657)**, the report that closes the plan.

R1 is finished: N58 and N59 were done on 2026-12-24, and `1.4.1-windows.2` was
tagged at `70a82d8b0`. The finished tasks of `1.4.1-windows.3` follow.

**N71 (tque #3754) is done** (2026-12-24, `windows` `196c21e06`, merged at
`666b03c48`), for `1.4.1-windows.3`. `gooztty +version >> file` and every other
action measured replaced the text already in the file, because the actions
wrote from offset 0; they now use `writerStreaming`. `1.4.1-windows.2`
lists it as a known issue. `scripts\test-windows-cli-output.ps1` covers it
(30 of 30 checks).

**N72 (tque #3757) is done** (2026-12-24, `windows` `b15b665ec`, merged at
`266165a35`), for `1.4.1-windows.3`: the installer no longer starts Gooztty.
Inno Setup enables RedirectionGuard on Setup and child processes inherit it,
so in a window started from the last page Windows refused links made without
elevation (NTSTATUS `0xc00004bc`). In such a window the full Zig tests fail
`realPath resolves through symlinks` and `zig build` panics on a Scoop
junction in `PATH`. Close it and start Gooztty from the Start menu before
running tests, or start the test script with `explorer.exe <file>.cmd`, whose
children do not inherit the restriction. N73 (tque #3758) checked this way on
2026-12-24 that the link test passes and that the build works with the junction
in `PATH`. `1.4.1-windows.2` lists this as a known issue.

**N31 (tque #1634, #55) is done** (2026-12-24), for `1.4.1-windows.3`: `split-divider-color` and the
dimming of unfocused panes (`windows` `2d1b1765e`, merged at `01ea37e86`).
`scripts\test-windows-split-dim.ps1` reads the colors from the screen, so
nothing may cover the test window. High contrast was checked in N65.

**N61 (tque #1635, #61) is done** (2026-12-24), for `1.4.1-windows.3`:
`focus-follows-mouse` (`windows` `efc645f62`, merged at `f0d75c2d2`).
`scripts\test-windows-focus-follows-mouse.ps1` moves the real pointer for about
ten seconds; do not touch the mouse during it. Unlike upstream, the search bar keeps its focus while the
pointer moves in the same pane.

**N29 (tque #1637, #56) is done** (2026-12-24), for `1.4.1-windows.3`:
`window-position-x/y` in device pixels (`windows` `a99cfdea0`, merged at
`2d0f59296`). `scripts\test-windows-window-position.ps1` checks it on every
monitor, one of them at 150% on the development PC.
`window-step-resize` stays open in #56.

**N28 (tque #1638, part of #25) is done** (2026-12-24), for `1.4.1-windows.3`:
`set_window_title`, `copy_title_to_clipboard` and the minimum window size
(`windows` `64eb9c60c`, merged at `141a40dba`).
`scripts\test-windows-title-size.ps1` checks them in about ten seconds; it
uses the clipboard and puts the previous content back. A saved session does
not keep the window title. #25 stays open for the other actions.

**N63 (tque #1640, #60) is done** (2026-12-24), for `1.4.1-windows.3`: the
resize overlay (`windows` `875f48065`, merged at `009274db2`).
`scripts\test-windows-resize-overlay.ps1` checks it in about ten seconds. High
contrast and the 150% monitor were checked in N65.

**N30 (tque #1639, #63) is done** (2026-12-24), for `1.4.1-windows.3`:
`initial-window` and `quit-after-last-window-closed-delay` (`windows`
`a57ab9bdc`, merged at `abac6e56a`). Without a registered global keybinding
`initial-window = false` still opens a window and says why (owner's decision).
`scripts\test-windows-lifetime.ps1` checks both; `-Part Hidden` needs no screen.

**N62 (tque #1644, part of #51) is done** (2026-12-24), for
`1.4.1-windows.3`: the bell sound, played by Media Foundation (`windows`
`53c75f199`, merged at `98bef3003`). `scripts\test-windows-bell-audio.ps1`
checks it with the Windows peak meters and needs a playback device; when the
scoop shim of ffmpeg does not start, pass the real path with `-Ffmpeg`. The
bell border is separate work and keeps #51 open.

**N32 (tque #1645, #65) is done** (2026-12-24), for `1.4.1-windows.3`: link
previews (`windows` `789754ada`, merged at `ec2b6faeb`).
`scripts\test-windows-link-preview.ps1` moves the real pointer and holds the
right Ctrl key, because the synthetic left one does not arrive on the
development PC. `OverlayLabel.zig` is the popup shared with the resize
overlay.

**N33 (tque #1646, #53) is done** (2026-12-24), for `1.4.1-windows.3`: the
`precision` multiplier for touchpads (`windows` `f2236433b`, merged at
`64f3c59ac`). Windows reports touchpad scrolling as a mouse wheel, also through
`GetCurrentInputMessageSource`; `Touchpad.zig` recognizes it by the raw reports
of the touchpad. `scripts\test-windows-scroll.ps1` checks the wheel by itself;
`-Touchpad` needs a person to scroll twice.

**N70 (tque #3660) is done** (2026-12-24, `windows` `0accdf17e`, merged at
`af25bfddb`): the scrollbar check failed on OpenGL builds because the script
scrolled before the output had finished. The bright background of OpenGL with
`alpha-blending = native` is an upstream defect (sRGB encoded twice) and is not
changed; D3D11 is not affected.

**N26 (tque #1648, #74) is done** (2026-12-24, `windows` `a43e6a78b`, merged at
`504853b24`), for `1.4.1-windows.3`: idle windows are drawn again after a GPU
reset. An idle window did not notice the lost device, and the frame presented
by the recovery was lost because the composition of Windows restarts later.
`scripts/test-windows-device-loss.ps1` simulates both on a hook build. A real
reset needs `dxcap -forcetdr` in the owner's elevated terminal; close that
terminal before other GUI scripts, because synthetic keys are blocked while an
elevated window is in front.

**N39 (tque #1650, #62) is done** (2026-12-24, `windows` `a4a73fb61`, merged at
`012200087`), for `1.4.1-windows.3`: panes are rearranged within a tab by
dragging a handle (`PaneDragHandle.zig`, `SplitTree.move`). `9ff4cf31a` fixed
quick drags and a handle that stayed, both found by repeating the script.
`scripts/test-windows-pane-drag.ps1` drags with the real pointer. Moving panes
between tabs and windows stays with #75.

**N74 (tque #3818) is done** (2026-12-24, `windows` `5adf9cbe8`, merged at
`d75aad6dc`), for `1.4.1-windows.3`: a click on the empty part of a pane no
longer pushes its text into the scrollback when the pane gets shorter.
`Surface.forgetBlankClick` drops the tracked click before a resize, on Windows
only. Upstream has the defect too (`3b9972e41`); check this function at a
synchronization that touches the selection gesture or
`PageList.trimTrailingBlankRows`.

**N75 (tque #3839) is done** (2026-12-24, `windows` `fad902850`, merged at
`5f939c360`), for `1.4.1-windows.3`: `window-width` and `window-height` give the
configured grid on scaled monitors. The core hands Win32 device pixels
(`recomputeInitialSize` in `src/Surface.zig`, guarded by the app runtime).

What N65 taught:

- The monitor at 150% (374,1440) is covered by a transparent topmost window of
  `virtual-touchpad-engine`, a program of the owner. Synthetic pointer input
  does not reach Gooztty there, so the pane drag and link preview scripts fail
  on that monitor. Do not stop that program. The owner was asked to try both
  there by hand and reported no problems.
- `scripts\test-windows-lifetime.ps1` failed once while the full Zig tests ran
  beside it ("The process did not exit") and passed in the three runs after
  that and on the candidate. The cause is not known; if it fails again, keep
  the log.
- `zig-out\n57-auto.ps1` predates the scripts of P4 to P8. The full list of a
  candidate check is in `zig-out\logs\n65b-20261224-195416\summary.json`; the
  IPC cases need a Debug hook build while the owner's Gooztty runs.

The Kitty drag and drop protocol starts after upstream connects it to the shared
application layer (Section 6 of the plan). The owner has not decided whether
the `zig` on `PATH` (0.17.1) should return to 0.17.0.

What N56 and N57 taught:

- The lifecycle script fails its four IPC cases (33 of 37 pass) while the
  owner's Gooztty runs, because that process holds the IPC pipe. A debug
  build of the same source passed all 38.
- `zig-out\n57-auto.ps1` (untracked) runs all automated candidate checks and
  writes `zig-out\logs\n57-<timestamp>\summary.json`.
- After an upstream synchronization run
  `scripts\update-third-party-notices.ps1`; it fails on a package it does
  not know.
- The executable uses the GUI subsystem: `cmd` and PowerShell prompts do not
  wait for it, batch files and Git Bash do.
- Builds of this plan set `ZIG_GLOBAL_CACHE_DIR` to the main checkout's
  `zig-out\n50-cache` and `ZIG_LOCAL_PKG_DIR` to `zig-out\n50-pkg-gooztty`
  (`n50-pkg-windows` for `windows`).

What D2 taught:

- The Windows executable has no stdin handle and no console when a shell
  starts it. Upstream code that asks whether stdin is a terminal gets "no".
- OpenSSH for Windows writes CRLF; parsers of its output must drop the CR.
- Upstream strings may name `ghostty` literally. After a merge, search the
  new code for such names and use `src/brand.zig`.

What D1 taught:

- Let `zig build` fetch dependencies into an unused cache
  (`ZIG_GLOBAL_CACHE_DIR`, `ZIG_LOCAL_PKG_DIR`). A cache filled by
  `zig fetch <url>` on Windows was rejected by `zig build` with a hash
  mismatch.
- The fork's reflow drops unstyled trailing blanks (`677ccc239`), so the
  expectation of one upstream test in `src/terminal/Terminal.zig` ("resize
  prompt redraw keeps the previous prompt when reflow joins rows") differs
  from upstream by a trailing space. Expect the same in later merges.
- The stage driver is `zig-out\n51-run.ps1` (untracked), which runs the
  compile steps three at a time and the GUI steps one by one; it writes
  `zig-out/logs/<stage>-<timestamp>/summary.json`.
- `scripts\test-windows-window-state.ps1` clicks and captures the screen.
  It keeps its windows on top and waits for held modifier keys, but another
  topmost window can still cover them, and the run can still exit 0. Run one
  GUI test at a time and look at every capture.

Notes for later tasks, from reading only (nothing was run or changed):

- Fixes for P4-P8 items change Win32 code on `windows`; check each issue's code
  references against the code at that time, since the synchronization may
  move them.

## 6. Where Things Are

| Path | Contents |
|---|---|
| `src/brand.zig` | Product names |
| `src/brand_env.zig`, `src/brand_text.zig` | Old-variable removal; compile-time message rewriting |
| `src/build/brand_rewrite*.zig`, `src/build/BrandRewriteStep.zig` | Build-time rewriting of installed files and help strings |
| `src/apprt/win32` | Win32 application runtime (fork-only) |
| `src/renderer/D3D11.zig`, `src/renderer/d3d11` | D3D11 renderer |
| `dist/windows` | Icon, manifest, resource script, Inno Setup script, `version.txt`, icon script |
| `scripts/*.ps1` | Release, installer, ZIP, diagnostics and regression scripts |
| `docs/windows-port-log.md` | Dated evidence, newest first |

Worktrees under `.worktrees` (do not reset or clean them without the owner):

| Worktree | Use |
|---|---|
| `windows-nov` | `windows` branch, at `fad902850`; work for `windows` happens here |
| `n51-d1-opengl` | Detached at `500e73182`; the D1 OpenGL build used for comparison in N51, evidence only |
| `main-nov` | `main` branch, at `d898337d1` (D3); the next synchronization starts here |
| `upstream-preflight-d1/d2/d3` | Detached at the three fixed points of the 2026-12 plan; N48 evidence only |
| `n17-candidate-dfe142a` | Released candidate `dfe142a76`; holds the N06, N11 and N13 evidence under `zig-out/logs` and an earlier, unused signed artifact set |
| `n17-candidate-0a7cba0` | The first candidate, superseded |
| `n04-gooztty`, `n05-gooztty`, `n15-gooztty`, `n16-gooztty`, `p0-a`, `upstream-preflight-a/b/c` | 2026-11 plan stage snapshots and fixed points; evidence only |

The published `1.4.1-windows.1` artifacts are in the main checkout's
`zig-out/installer` and `zig-out/zip`, built from `zig-out/release`.

## 7. Summary of the 2026-11 Plan

The [2026-11 plan](windows-plan-2026-11.md) is complete; the
[2026-11 report](windows-november-report.md) has the outcome, every task,
the failures and corrections, and the open issues.

- `1.4.1-windows.1` was released on 2026-11-01 from tag `v1.4.1-windows.1`
  (`a993a4ef8`), built from candidate `dfe142a76` (upstream `fbed180a5`,
  Zig 0.17.0). Verification is in the
  [release notes](windows-release-notes.md#141-windows1), the
  [candidate ledger](windows-november-final-candidate-dfe142a.json) and the
  [N18 artifact ledger](windows-november-n18-artifacts.json).
- Closed during the 2026-11 plan: #9, #10, #30, #50, #52 and #57. New: #73 and #74 (both closed since).
- The 180-minute soak (N11) needed four attempts; the first three stopped on
  test script problems, not on the executable. The real GPU fault check
  (N13) found #74. The N18 rebuild in the main checkout differed only in line
  endings until the source file was restored.
- After the release: the system Zig was upgraded to 0.17.0, `origin/main`
  was pushed to `fbed180a5`, the README states the upstream base, and the
  open issues were sorted into tque `Next`, which the plan started in 2026-12 replaced
  (Section 5).

Do not commit, push, tag, build distributables or change a worktree without
an explicit request from the owner.
