# Gooztty Release Notes

This is the release history of the Windows previews. Versions up to
`1.3.2-windows.16` were published under the name Ghostty. See the
[Changelog](windows-changelog.md) for the full list of changes between
versions with their commits, the
[Version Update Checklist](version-update-checklist.md) for the version
numbering rules, the [User Guide](windows.md) for configuration and known
limitations, and the [Roadmap](windows-roadmap.md) for implementation status.

Publication status is maintained in
[GitHub Releases](https://github.com/fukuyori/gooztty/releases). These notes
record each version's changes, verification results and limitations.

## 1.4.1-windows.3

- Source: `gooztty`. The release candidate was fixed at `5f939c360`.
- Base version: unchanged from `1.4.1-windows.2` (upstream `d898337d1`), built
  with Zig 0.17.0.

### Changes Since 1.4.1-windows.2

New default behavior:

- **Unfocused panes are dimmed**, as in upstream Ghostty.
  `unfocused-split-opacity = 1` keeps the previous look (#55).
- **The size of a pane is shown while it is resized.** `resize-overlay = never`
  turns it off (#60).
- Holding Ctrl over a link shows its target in a corner of the pane;
  `link-previews = false` turns it off (#65).
- With two or more panes, a handle appears at the top of the pane under the
  pointer. Dragging it onto another pane of the tab moves the pane there;
  `drag-handle = never` turns it off (#62).
- The `precision` value of `mouse-scroll-multiplier` applies to precision
  touchpads, and `discrete` no longer does (#53).
- A window cannot be made smaller than 10 columns and 4 rows per pane (#25).

New options and actions:

- `split-divider-color` (#55), `focus-follows-mouse` (#61),
  `window-position-x` and `window-position-y` (#56), `initial-window` and
  `quit-after-last-window-closed-delay` (#63), and the `audio` bell with
  `bell-audio-path` and `bell-audio-volume` (#51).
- `set_window_title` and `copy_title_to_clipboard` (#25).
- `gooztty +edit-config` starts the editor in `VISUAL` or `EDITOR` (#27).

Fixes:

- After a GPU reset, windows without focus are drawn again without waiting for
  the pointer (#74).
- `+validate-config` works when its output is piped (#73), and `>>` appends the
  output of command line actions instead of replacing the file.
- The installer no longer offers to start Gooztty. Shells in a window started
  that way could not follow links such as Scoop's.
- A click on the empty part of a pane no longer scrolls the text out of view
  when the pane then gets shorter.
- On a monitor scaled above 100%, `window-width` and `window-height` give the
  configured columns and rows; the window was smaller before.

See the [changelog](windows-changelog.md#141-windows3) for the commits and the
[user guide](windows.md) for the options.

### Verification

Each change was checked on Debug builds of `windows` and `gooztty`; the
[roadmap](windows-roadmap.md) lists the results under the 2026-12 plan.

Acceptance of the fixed candidate `5f939c360` (ledger
`docs/windows-december-candidate-5f939c3.json`), unsigned Release SHA-256
`A3C9B24A4A8230BAB51DEDF9B47F3199F3F3051F0499E034681A61E383EA0A8E`:

- Full Zig suite: 4,580 passed, 94 skipped. `test-lib-vt`: 7,514 passed, 68
  skipped. Hook Win32 tests: 213 passed, one skipped.
- GUI scripts: 24 of 24 runs passed. The IPC lifecycle cases ran on a Debug
  build of the same source, because the owner's running Gooztty held the
  endpoint.
- High contrast, and a theme change while no window was open, passed.
- Owner checks on 2026-12-24: keyboard, Japanese IME, pane rearranging, link
  previews and a monitor at 150%, no problems.
- 180-minute soak on 2026-12-25: 1734 of 1734 runs passed, each with a
  graceful exit, and no candidate process was left.

Distribution checks of the artifacts the owner built with `-Sign` on
2026-12-25 (ledger `docs/windows-december-n67-artifacts.json`):

- The release tree matches the candidate in all 28 files.
- `gooztty-1.4.1-windows.3-x64-setup.exe` (SHA-256
  `6923B1ECD4C1668A9E33D240223ACF45FFD900C01D43625E99C4C0EBE379B010`): the
  installer and the executable staged for it are signed (`Valid`,
  timestamped); the other staged files match the release tree.
- `gooztty-1.4.1-windows.3-x64-portable.zip` (SHA-256
  `D6EA4DDD52D410D2A5FD3FFFF99105F2DF6E108727AB7F669DBAE0B7E0468742`): 30
  files under one folder. Apart from the signed executable and the added
  `LICENSE` and third-party notices, it matches the release tree.

### Known Issues

- Closing a window right after a font size change, or right after it opened on
  a monitor with another scale, leaves the old font data in memory until
  Gooztty exits. No abnormal exit was seen on Release builds. Earlier versions
  should be affected too; it is fixed for the next version (#78).
- The known limitations are in the [user guide](windows.md#known-limitations).

## 1.4.1-windows.2

- Source: `gooztty`. The release candidate was fixed at `391ad3016`.
- Base version: upstream Ghostty 1.4.1 series (`1.4.1-dev`), synchronized
  through fixed commit `d898337d1` on `windows` (`32465aaba`), built with
  Zig 0.17.0.

### Changes Since 1.4.1-windows.1

- **Themes are no longer bundled.** Earlier versions installed the
  iTerm2-Color-Schemes collection under `share\gooztty\themes`; upstream
  Ghostty stopped installing it on Windows and Gooztty follows. A
  configuration with `theme = <name>` that relied on a bundled theme now
  reports `theme "<name>" not found` and uses the default colors. To keep
  the theme, put its file in `%LOCALAPPDATA%\gooztty\themes`
  (`%XDG_CONFIG_HOME%\gooztty\themes` when that variable is set), or give
  an absolute path. The files are in the `ghostty` directory of
  [iTerm2-Color-Schemes](https://github.com/mbadolato/iTerm2-Color-Schemes).
  See [Themes](windows.md#themes).
- `window-close-tab-focus = left` selects the left neighbor after the
  current tab closes; the default stays `right` (#76).
- The `set_window_theme` action switches between light and dark for the
  session, from the command palette or a keybinding (#76).
- Emoji edges are no longer too dark.
- `+list-themes` says so when it finds no themes instead of printing nothing.
- `THIRD-PARTY-NOTICES.md` covers every bundled library, font and script.
- Upstream changes through `d898337d1` (2026-12-22) are included;
  the [Changelog](windows-changelog.md#141-windows2) lists them.

### Verification

Acceptance of the fixed candidate `391ad3016` (ledger
`docs/windows-december-candidate-391ad30.json`), unsigned Release SHA-256
`FD35A45F16B315204FA6B6BA148CF29FD145594C2FB4E8E05CBDFF72C4247CFA`:

- Full Zig suite: 4,562 passed, 94 skipped. `test-lib-vt`: 7,514 passed, 68
  skipped. Hook Win32 tests: 197 passed, one skipped.
- Window state, controlled GPU recovery and power resume, both parity modes,
  config diagnostics, IME position, theme and tab checks (28/28) and `+ssh`
  (7/7) passed.
- Lifecycle: 33 of 37 cases passed on the hook Release build. The other four
  need the IPC endpoint that the owner's running Gooztty held; all 38 cases
  passed on a Debug build of the same source.
- Owner checks on 2026-12-23: keyboard, mouse, Japanese IME, DPI, images and
  emoji, no problems.
- 180-minute soak on 2026-12-24: 1764 of 1764 runs passed, each with a
  graceful exit, and no candidate process was left.

Distribution checks of the artifacts the owner built with `-Sign` on
2026-12-24 (ledger `docs/windows-december-n59-artifacts.json`):

- The release tree matches the candidate in all 28 files.
- `gooztty-1.4.1-windows.2-x64-setup.exe` (SHA-256
  `936B4387EF4D8F305803474A02543ACEAE5F20E8335A9354BE9FF3E57ED2F668`): the
  installer and the executable packed into it are signed (`Valid`,
  timestamped); the other packed files match the release tree.
- `gooztty-1.4.1-windows.2-x64-portable.zip` (SHA-256
  `085EA4071131E0F7C0F085C58051F9BC5E44F808DD274DAAE3CFE2113B169044`): 30
  files under one folder. Apart from the signed executable and the added
  `LICENSE` and third-party notices, it matches the release tree.

### Known Issues

- Appending the output of a command line action to an existing file, as in
  `gooztty +version >> file`, writes from the start of the file and replaces
  the existing text. Write the output to a new file instead. This also
  affects `1.4.1-windows.1`; the fix is planned for `1.4.1-windows.3`.
- In a window that the installer opened with "Launch Gooztty" on its last
  page, programs reached through junctions or symbolic links made without
  elevation, such as Scoop's, may fail to start or open. Close Gooztty and
  start it again from the Start menu. The installer of `1.4.1-windows.3`
  will no longer offer to start it.
- The known issues listed for `1.4.1-windows.1` still apply.

## 1.4.1-windows.1

- Source: tag `v1.4.1-windows.1` (`a993a4ef8`) on `gooztty`. The release
  candidate was fixed at `dfe142a76`; the distribution was built at
  `badab046a`, and the commits after the candidate change documentation and
  verification scripts only.
- Base version: upstream Ghostty 1.4.1 series (`1.4.1-dev`), synchronized
  through `v1.4.0` and fixed commit `fbed180a5` on `windows`
  (`06d12a298`), built with Zig 0.17.0. The preview sequence starts at 1
  for 1.4.1.

### Changes Since 1.3.2-windows.17

- Upstream changes through `fbed180a5`, including Kitty graphics placement
  and animation, terminal snapshots, and SSH and shell integration updates.
  Windows GPU recovery image rebuilds, input mode 9001 and the Gooztty
  names are kept.
- Follow the Windows light/dark app mode: `theme = light:X,dark:Y` and
  `window-theme = system` use the current mode at startup and when it
  changes (#52).
- `window-inherit-font-size`: new windows, tabs and splits start at the
  previously focused surface's font size (#57).
- `window-theme = system` no longer draws a dark title bar in light mode.
- The user guide describes how to install the terminfo entry for plain
  `ssh` and that the shell `ssh` wrappers go through `+ssh` (#72).

See the [changelog](windows-changelog.md#141-windows1) for the full list.

### Verification

Acceptance of the fixed candidate `dfe142a76` (ledger
`docs/windows-november-final-candidate-dfe142a.json`), normal Release
SHA-256 `73EC1252059675A13703E88AEEEF5B8172991F66435DC299CB436E18B4B45940`:

- Full Zig suite: 4262 passed, 67 skipped. Hook Win32 tests: 200 passed,
  one skipped.
- Window state, controlled GPU recovery and power resume, both parity
  modes, config diagnostics (8/8 after the #66 test correction), 37
  lifecycle cases with hooks disabled, and IME verification (7/7) passed.
- Owner checks: Japanese IME partial commit and focus departure on this
  candidate; mixed DPI (100%, 125%, 150%), pointer hiding, light/dark mode
  following and font size inheritance on earlier builds of the same code.
- 180-minute soak on 2026-11-01: 1803 of 1803 runs passed, each with a
  graceful exit, and no process was left (#9). Three earlier attempts
  stopped on defects in the test scripts, which were fixed without changing
  the executable.
- Real GPU fault on 2026-11-01: one `dxcap -forcetdr` reset the NVIDIA
  adapter in use; Gooztty detected the device loss and recovered on its
  first attempt, and typing, resizing and exit worked afterwards (#10). The
  window was not redrawn until the pointer moved over it (#74).

Distribution checks of the artifacts the owner built with `-Sign` on
2026-11-01 (ledger `docs/windows-november-n18-artifacts.json`):

- The release tree matches the candidate: the executable, the ConPTY files,
  `brand.json` and all 843 share files. A first build differed in the line
  endings of the PowerShell shell integration script and was rebuilt.
- `gooztty-1.4.1-windows.1-x64-setup.exe` (SHA-256
  `B7969AA957D7AAD39CD47BCC31B7AAAAAF727C354F7DF2C9F07D57F4CA07FEB1`): the
  installer, the installed executable and the uninstaller are signed
  (`Valid`, timestamped). The owner upgraded `1.3.2-windows.17`, uninstalled
  and installed it again; the installed version is `1.4.1-windows.1`.
- `gooztty-1.4.1-windows.1-x64-portable.zip` (SHA-256
  `945A4FB64AF2482CEA92E94CC0307C1A530C0D1DC142CF5358C88EE15D2A43CD`): 849
  files under one folder. Apart from the signed executable and the added
  `LICENSE` and third-party notices, it matches the release tree.

### Known Issues

- After a GPU timeout and recovery, the window stays transparent below the
  title bar until the pointer moves over it (#74).
- `gooztty +validate-config` fails with `FileTooBig` when its output is
  piped (#73).
- `gooztty +ssh`, and the shell `ssh` wrappers that use it, open the session
  in a new console window instead of the current pane (#72). Plain `ssh`
  works.
- Closing the owner window from the taskbar while a configuration error
  dialog is open is redirected to the dialog (#66).
- The limitations listed for `1.3.2-windows.17` still apply.

## 1.3.2-windows.17

- Source: `gooztty` after `1.3.2-windows.16`, including the `windows`
  changes through `1f2b06f3f`.
- Base version: upstream Ghostty 1.3.2 series (`1.3.2-dev`), synchronized
  through `b58ef1d67`.
- Product name: Gooztty, the first version under this name. It installs as
  a separate application beside the Ghostty for Windows previews; nothing is
  migrated automatically (see the README, "Moving from Ghostty for
  Windows").

### Changes Since 1.3.2-windows.16

- Rename the application to Gooztty: `gooztty.exe`, `share\gooztty`,
  `%LOCALAPPDATA%\gooztty\config.gooztty`, `TERM=xterm-gooztty`,
  `TERM_PROGRAM=gooztty`, `GOOZTTY_*` variables, window classes, IPC pipe,
  notification identity `fukuyori.Gooztty` and a new installer AppId (#31).
- New application icon from the ghoultty artwork.
- Remove the old Ghostty's terminal variables from the child environment
  when started from inside Ghostty (#67), and leave libghostty-vt out of the
  release tree (#68).
- Sharp window icons at any display scale (#70), and a working `+ssh`
  terminfo install on Windows (#71).
- Japanese IME input in the PowerShell prompt no longer repeats doubled
  characters (`112233円` became `11222333円` in `1.3.2-windows.16`).

See the [changelog](windows-changelog.md#132-windows17) for the full list.

### Verification

Development checks of release builds made from the `gooztty` sources,
before the distribution was built:

- Full Zig suite: 95/95 steps on `gooztty` at `6fc32eb68` (4121 passed, 64
  skipped) and on `windows` at `8392c08b1` (4122 passed, 64 skipped). The
  `windows..gooztty` code difference is `src/brand.zig` only.
- Executable: `+version`, `--help`, file properties and icon; the
  window-state regression passed (exit 0, no forced termination).
- Configuration: `%LOCALAPPDATA%\gooztty\config.gooztty`, precedence of
  `XDG_CONFIG_HOME`, the extensionless legacy file, reload, the template
  written on first launch, and the old `ghostty` directory left unread.
- Terminal identity: `TERM`, `TERM_PROGRAM`, `GOOZTTY_*` variables,
  XTVERSION `gooztty 1.3.2-windows.16` (before the version change), the
  user terminfo entry, PowerShell shell integration, and SSH to a Linux
  host with `xterm-gooztty` installed by `+ssh` and Neovim colors inside
  Gooztty.
- Names left in the release tree are the approved exceptions only
  (upstream URLs and attribution, version history, platform-only option
  descriptions, the `window-theme = ghostty` value).
- Owner-run UI and notification checks on 2026-10-25: title, tabs,
  taskbar, Alt+Tab, icon sizes, configuration error dialog, Narrator,
  multiple windows, 150% scaling, toasts under the Gooztty name, click
  activation, the notification settings entry, command-finished toasts and
  removal on exit.
- IME input in the PowerShell prompt: the owner's `112233えん` commit gave
  `112233円` with a probe build of the fix; the window-state regression and
  the full Zig suite (4123 passed, 64 skipped) passed.

Distribution checks of the artifacts the owner built with `-Sign` on
2026-10-25 (installer from `94a0dc5b9`; archive from `e038edd3d`, which adds
only the archive script):

- `gooztty-1.3.2-windows.17-x64-setup.exe`: the installer, the staged
  executable and the installed uninstaller are signed (`Valid`, timestamped);
  product `Gooztty`, version `1.3.2-windows.17`. The installed tree holds the
  Gooztty executable, the ConPTY host, the resources and the `xterm-gooztty`
  terminfo entries only. A first installer built from an older release tree
  also carried the old Ghostty terminfo files and was replaced;
  `build-release.ps1` now starts from an empty output directory.
- `gooztty-1.3.2-windows.17-x64-portable.zip` (SHA-256
  `03E1970E86B8C064F667D25B581A3E3DABD04ACE95AD7E4A0E8339799F09589E`): 801
  files under one folder, with the signed executable, `LICENSE` and the
  third-party notices; only `Ghostty Default Style Dark` (an upstream theme)
  keeps the old name.
- Beside the installed `1.3.2-windows.16`: separate Apps & features entries,
  Start menu groups, `PATH` entries and notification identities; `gooztty`
  and `ghostty` resolve to their own executables in PowerShell and cmd;
  Gooztty started from the Start menu opened its own window while Ghostty kept
  running; removing Gooztty left the old Ghostty, its settings and
  `%LOCALAPPDATA%\gooztty` in place.

### Known Limitations

- `gooztty +ssh` run from a shell opens the SSH session in a new console
  window (Windows Terminal) instead of the current pane (#72). Plain `ssh`
  inside Gooztty works.
- Settings, themes and the terminfo entries of the old Ghostty are not
  migrated; copy them by hand as the README describes.
- The limitations listed for `1.3.2-windows.16` still apply.

## 1.3.2-windows.16

- Source: `windows` after `1.3.2-windows.15`, through F8 desktop
  notifications (#21).
- Base version: upstream Ghostty 1.3.2 series (`1.3.2-dev`).
- Product name: Ghostty. The Gooztty rename remains a separate later change.

### Changes Since 1.3.2-windows.15

- Show desktop notifications (OSC 9 / OSC 777) and command-finished
  notifications as Windows toasts, with click-to-present and the upstream
  `notify-on-command-finish*` settings. BEL supports `bell-features`
  `system`, `attention` and `title` (F8, #21).
- Add `global:` keybindings and the quick terminal (F7, #24).
- Restore windows, tabs, splits and working directories with opt-in
  `window-save-state`, and report PowerShell working directories through
  automatic shell integration (F6, #35).
- Copy terminal output as HTML (`HTML Format`) and mixed HTML/plain text
  (F5, #34).
- Show OSC 9;4 progress on the taskbar button (F4, #33).
- Follow the terminal cursor throughout Japanese IME composition, so a
  partial commit no longer leaves the remaining composition drawn over
  committed text (#48).

See the [changelog](windows-changelog.md#132-windows16) for the full list.

### Verification

These are source and Debug-build checks made during development; they
precede the `.16` distribution and do not verify its artifacts.

- F8: Win32 tests passed (195, one skipped, normal and hook-enabled), and
  owner-run acceptance on 2026-10-18 passed notification delivery, click
  activation, command-finished policy, bell effects, turned-off
  notifications, removal on pane close and exit, and exit code 0.
- F7: owner-run real-key acceptance passed on 2026-10-17.
- F4-F6 and the #48 IME correction: acceptance results are recorded in the
  [roadmap](windows-roadmap.md) and the [port log](windows-port-log.md).

With the installed `.16` preview on 2026-10-18, the owner confirmed that a
toast from the installed executable registered the installed icon path, and
that uninstallation removed both notification registry keys
(`AppUserModelId\fukuyori.Ghostty` and its notification settings).

### Known Limitations

- OSC 9, OSC 777 and BEL reach Ghostty only through the bundled ConPTY host;
  the ConPTY built into Windows drops them. Command-finished notifications
  need a shell that reports OSC 133; the automatic PowerShell integration
  does not.
- Session restoration starts new shells and does not restore process or
  terminal contents. Active top-level window selection and physical monitor
  disconnect were not tested.
- Broad screen-reader/COM acceptance, physical GPU-device-loss checks, and a
  several-hour soak remain separate open verification items.

## 1.3.2-windows.15

- Source: `v1.3.2-windows.15` (`fa5815ddb`), including the changes through
  `9c89f4057` and the preview version/documentation update.
- Base version: upstream Ghostty 1.3.2 series (`1.3.2-dev`).
- Product name: Ghostty. The Gooztty rename remains a separate later change.

### Changes Since 1.3.2-windows.14

- Synchronize the Windows port with upstream through `6d53bafb1` and complete
  the Win32 application-runtime restructuring (#12).
- Support opt-in `CSI 8 t` window resize requests and keep the ConPTY console
  grid synchronized when a request is ignored or constrained (#45, #46).
- Prevent Ctrl+click URL opening from deadlocking the UI, and reject invalid
  URL-as-file paths before Debug path validation (#36, #47).
- Defer configuration, close, tab-title and file-drop dialogs out of core
  callbacks, preserving live targets across modal operations.
- Improve accessible terminal names and tab change notifications.
- Fix creation rollback crashes and restore tab, focus and split-zoom state
  after failed creation. Remove the unpainted strip when tab-bar creation
  fails. Add opt-in regression coverage for rollback and IPC timeout (#49);
  distributed binaries do not enable these test hooks.

### Verification

Prior source verification includes the restructuring's full Zig suite,
window-state/parity/context-menu checks, 20-run soak and owner-operated
keyboard, IME, mouse, appearance and mixed-DPI checks. The rollback follow-up
passed 37 controlled cases and four captured-window inspections. Its final
layout correction passed 182 Win32 tests with one skipped. See the
[port log](windows-port-log.md) for exact binaries, saved evidence and scope.
These results precede the `.15` distribution and do not by themselves verify
its signed artifacts.

An unfiltered `zig build test --summary all` run on the final source during
`.15` preparation completed with exit 0: 91/91 steps succeeded, 4040 tests
passed and 62 skipped. This run includes the fallback-layout correction.
The log retains a `failed command:` line after two formatter roundtrip stderr
messages; the same run reports `test success` and the successful counts above.
Evidence: `zig-out/logs/windows15-full-zig-test.log` and
`windows15-full-zig-test-exit.txt`.

The `.15` baseline-CPU ReleaseFast build completed all 128 steps. Its unsigned
`ghostty.exe` is 26,672,128 bytes with SHA-256
`27742510382E1BB8CD8C56994304E6C24E7DF2F77AA039A143DAF778A3D62B6E`.
It reports `1.3.2-windows.15` and numeric version `1.3.2.15`; `--version` and
`+list-keybinds --default` both exited 0. The lifecycle test controls were
ignored by this distribution build, with exit 0 and no leftover processes.

Automated checks against that unsigned executable passed window-state and
command-palette checks, parity with working-directory inheritance enabled and
disabled, four modal-action cases, eight configuration-diagnostic cases,
context-menu checks, and 20 soak iterations (116 seconds, all graceful exits).
The window-state run covered four monitors at 96 DPI; it did not enable the
optional scrollbar, renderer-wakeup, GPU-recovery or power-resume checks.
The configuration startup-error image was visually inspected. The inspected
palette and search captures contained another window, so their appearance is
not verified by this run. These automated checks do not replace physical
keyboard, mouse and IME acceptance of the installed preview.

Evidence is saved under `zig-out/logs/`: `windows15-release-build.log`,
`windows15-cli.json`, `windows15-hooks-disabled.json`,
`windows15-window-state.json`, `windows15-parity.json`,
`windows15-parity-no-inherit.json`, `modal-actions-20261015-194113-086.json`,
`config-diagnostics-20261015-194118-383.json`, `windows15-context-menu.json`
and `windows15-soak.json`.

The signed staged executable is 26,683,248 bytes with SHA-256
`72512E7B14C361B8C937BAE0921DBC963BE4EA7EE4496EA13C84539240DA18A7`.
Its Authenticode signature is Valid and timestamped. Its `--version` and
`+list-keybinds --default` checks exited 0, and the lifecycle hook-rejection
check passed with exit 0, no forced termination and no leftover processes.

The signed installer `ghostty-1.3.2-windows.15-x64-setup.exe` is 17,880,720
bytes with SHA-256
`FE09E927320F3632EEAE57A65C41371187AE69CF346440E58F64496F393C8DF5`.
Its Authenticode signature is Valid and timestamped. Inno Setup completed
with signed-uninstaller support enabled. Evidence:
`zig-out/logs/windows15-installer-build.log`, `windows15-signed-artifacts.json`
and `windows15-signed-hooks-disabled.json`.

On 2026-10-15 the owner reported completing upgrade, uninstallation and
installation checks, then confirmed terminal display, keyboard, mouse and
Japanese IME operation in the installed `.15` preview. These are
owner-reported results; no installation logs or additional runtime captures
were supplied. This acceptance is separate from the signed staging-tree
CLI checks above and does not establish a fix for the known IME defect below.

### Known Limitations

- Microsoft Japanese IME partial commit can leave the remaining composition
  drawn over committed text (#48). The recorded committed text reaching the
  shell is correct; this defect is present in the `.15` build described here.
  The subsequent correction and its 2026-10-16 acceptance are recorded in the
  [port log](windows-port-log.md#2026-10-16-partial-ime-commit-diagnostics-48).
- Broad screen-reader/COM acceptance, physical GPU-device-loss and sleep/resume
  checks, and a several-hour soak remain separate open verification items.

## 1.3.2-windows.14

- Released: 2026-09-29
- Source: `v1.3.2-windows.14` (`cdfeab50c`)
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)

### Changes Since 1.3.2-windows.13

- Add DEC private mode 9001 (Win32 input mode) so ConPTY receives lossless
  Win32 key records instead of reconstructing physical keys from legacy bytes.
- Preserve Ctrl+Space as `VK=32`, scan code 57, and Unicode 32 for both press
  and release. Kitty keyboard encoding remains higher priority, while events
  without Win32 metadata retain the existing encoder behavior.
- Carry Win32 metadata through direct `WM_KEYDOWN` input, pending `WM_CHAR`
  input, modifier-only events, releases, unidentified keys, and committed IME
  text without changing non-Windows unidentified-key handling.

### Verification

Before the version bump, targeted Win32 and libghostty-vt tests, the Debug
build, and the full suite passed (3904 passed, 62 skipped). Runtime logs showed
mode 9001 being enabled by both the bundled OpenConsole and the OS ConPTY
fallback. Physical left-Ctrl+Space produced matching native press and release
records in both paths. Bundled OpenConsole also passed ordinary text,
modifier-only input, consumed-binding suppression, and Microsoft IME commit of
`あ` as `VK=0`, scan code 0, and Unicode 12354.

The baseline-CPU ReleaseFast build completed all 128 steps. Its unsigned
`ghostty.exe` is 26,572,288 bytes with SHA-256
`880FA981E2890ABFE8EFC0D5F2F2061BF40953F0C7DB7B4A5944B1CA4BA17026`.
It reports `1.3.2-windows.14`, numeric version `1.3.2.14`, ReleaseFast, Win32,
D3D11, and IOCP; `--version` and `+list-keybinds --default` both exited 0.

The signed staged executable is 26,583,408 bytes with SHA-256
`A9A30180014856A7EF844CA8C33F1292FD9D2451F0865705128CA9B9ED8D7C3A`.
Its Authenticode signature is Valid and timestamped, and its CLI version and
default-keybinding checks both exited 0.

The signed x64 installer is 17,850,784 bytes with SHA-256
`07CDA1FBC64C17E5AB2628856272E0B0A2E7FF86CE391602517FA7A2764764CA`.
The installer signature is Valid and timestamped; the embedded uninstaller was
signed during compilation. The staged tree contains the matching `conpty.dll`
and `OpenConsole.exe`, and Inno Setup included `THIRD-PARTY-NOTICES.md` from
`dist/windows`.

The [published GitHub Release](https://github.com/fukuyori/ghostty/releases/tag/v1.3.2-windows.14)
is neither a draft nor marked as a prerelease. Its installer was downloaded
again after publication; its 17,850,784-byte size and SHA-256 match the local
artifact, and its Authenticode signature remains Valid and timestamped.
The owner subsequently confirmed installation, upgrade, installed-runtime
execution, and uninstallation on real hardware.

### Known Limitations

- IME-consumed presses can be followed by unmatched release records. The input
  probe continued normally and received committed text, but behavior in other
  ConPTY applications has not been exhaustively evaluated.
- A layout with dead keys remains unverified. `WM_DEADCHAR` is not currently
  included in the Win32 apprt's translated-character path.

## 1.3.2-windows.13

- Released: 2026-09-28
- Source: `v1.3.2-windows.13` (`9a45da6f7`)
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)

### Changes Since 1.3.2-windows.12

- Select configured Regular, Bold, Italic, and Bold Italic font faces by their
  requested traits.
- Use DirectWrite system fallback after configured and embedded fonts, with
  Unicode-path memory loading when FreeType cannot open the returned path.
- Suppress duplicate translated Ctrl+Space input and preserve Shift+Insert as
  clipboard paste on Windows.
- Release the Windows frame permit before a blocking renderer-health update,
  and handle expected or unexpected ConPTY read completion without an
  `unreachable` failure.
- Add secure same-session named-pipe IPC for
  `ghostty.exe +new-tab -e <command>`, including title, working-directory,
  shell-integration, and surface targeting overrides.

### Verification

Before the version bump, targeted and real-hardware checks passed for font
family diagnostics, configured styles, fallback sizing, DirectWrite fallback,
Ctrl+Space, Shift+Insert, renderer recovery, ConPTY lifecycle handling, and
Win32 IPC. IPC acceptance covered explicit, fallback, and implicit surface
targeting, concurrent requests, dialog and move/resize modal loops, both
elevation directions, and clean final shutdown.

The baseline-CPU ReleaseFast build completed all 128 steps. Its unsigned
`ghostty.exe` is 26,568,192 bytes with SHA-256
`B24F84CB2DC5C71570810E9076F6496CE4A5BDE2A98211D05F244163D454D7FB`.
It reports `1.3.2-windows.13`, numeric version `1.3.2.13`, ReleaseFast,
Win32, D3D11, and IOCP; `--version` and `+list-keybinds --default` both exited
0.

The signed staged executable is 26,579,312 bytes with SHA-256
`80D4E1882267CE1F4C7E58A8F22228009EDFF76E3848CF60A4B087D046ED741C`.
Its Authenticode signature is Valid, its CLI version and default-keybinding
checks exited 0, and the owner confirmed normal terminal display and basic
input on real hardware.

The signed x64 installer is 17,848,928 bytes with SHA-256
`7E292843197FBF7C0A24DB8059E6D0A52FCE921D4D7A1BF7EA70568F75FC9168`.
The installer and staged executable signatures are Valid and timestamped; the
build also signed the embedded uninstaller. The staged tree contains the
matching `conpty.dll` and `OpenConsole.exe`, and Inno Setup included
`THIRD-PARTY-NOTICES.md` directly from `dist/windows`.

The owner confirmed installation, upgrade from `.12`, and uninstallation on
real hardware. A separate inspection of the installed tree has not been run
for this preview. The signed installer is published at the
[GitHub Release](https://github.com/fukuyori/ghostty/releases/tag/v1.3.2-windows.13).

### Known Limitations

- The IPC scope is `+new-tab -e`; `+new-window`, quick terminal, splits, and
  profile or launch-menu selection are not included.
- Windows 10, actual device loss, and actual sleep/resume remain outside the
  real-hardware checks for this preview.
- This preview retains the Ghostty product name and shared configuration path.
  Rebranding remains tracked separately in #31.

## 1.3.2-windows.12

- Prepared: 2026-09-26
- Source tag: `v1.3.2-windows.12` (`0327dbce1`)
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. This release adds the first three Phase 7 features to the
  native Windows runtime.

### Changes Since 1.3.2-windows.11

- Add a native command palette opened with `Ctrl+Shift+P`, including configured
  commands, live pane destinations, search, shortcut labels, IME-safe Enter,
  focus restoration, and config-reload and owner-window lifecycle handling.
- Add slim per-pane overlay scrollbars for `scrollbar = system`, with
  `scrollbar = never` disabling them. The bars follow key, wheel, search, and
  alternate-screen state, support real-pointer dragging, and remain independent
  across splits.
- Accept Explorer file and directory drops on terminal panes. PowerShell paths
  use single-quote escaping, cmd paths use double quotes, and unsafe cmd `%` or
  `!` paths are rejected. Drops insert text without pressing Enter.
- Extend the native regression with palette, scrollbar, drag-race,
  history-boundary, DPI, high-contrast, and lifecycle coverage. Make the soak
  preserve pre-existing manual test-state evidence while detecting new leaks.

### Verification

Before the version bump, the current source passed the full Debug test suite
(3874 passed, 62 skipped), the Win32 test-hook suite (149 passed, 1 skipped),
the combined native F1/F2 regression, physical Japanese IME confirmation,
real-pointer scrollbar dragging, high-contrast display, 100%/125% mixed-DPI
display, real Explorer drop quoting and pane targeting, and target-window
closure during an Explorer drag. A baseline-CPU ReleaseFast verification build
also passed the combined F1/F2 regression and a 20/20 soak. These results are
source verification and remain distinct from the `.12` distribution checks
recorded below.

The final baseline-CPU ReleaseFast distribution completed all 128 build steps.
Its unsigned `ghostty.exe` is 26,484,736 bytes, reports
`1.3.2-windows.12` / numeric `1.3.2.12`, and has SHA-256
`53F5443CBFBA60EF8E325D0D07A80D456CA92EE10030499851D6EC7B0E130F68`.
The final executable passed the combined command-palette and overlay-scrollbar
native regression with exit code 0 and no forced termination; its three
screenshots were inspected. It then passed 20/20 soak iterations with no
failures in 119.596 seconds.

The signed x64 installer is 17,826,288 bytes with SHA-256
`2C76382B9E5B0FD85D9C79EB0388A5C6AF7F71E46EAB7EB33DDF803726C5AC20`.
The installer, staged executable, and generated uninstaller have Valid
Authenticode signatures; the installer and executable are timestamped. An
installed-device check upgraded `1.3.2-windows.11` to `.12`, verified the
registered and executable versions, bundled ConPTY files, and signatures, and
then ran the combined native regression. Its first history-limit scrollbar
measurement timed out; an unchanged rerun passed with exit code 0, no forced
termination, and normal inspected screenshots. Silent uninstallation returned
0 and removed the installation directory and registry entry while preserving
the user configuration directory. Reinstallation returned 0 and left the
signed `.12` executable installed with no Ghostty process remaining.

After publication, the GitHub Release asset was downloaded again. Its size and
SHA-256 matched the locally verified installer, and its timestamped
Authenticode signature remained Valid. This publication record is a
documentation-only change after the source tag.

### Known Limitations

- A normal Explorer process cannot drop into an elevated Ghostty window due to
  Windows integrity-level isolation. Use a non-elevated Ghostty window.
- File-drop quoting follows the pane's configured startup shell. Switching to
  another shell inside an existing terminal is not detected; WSL/MSYS path
  translation is not included.
- This preview retains the Ghostty product name and shared configuration path.
  The separate rebranding plan remains future work.

## 1.3.2-windows.11

- Prepared: 2026-09-22
- Source tag: `v1.3.2-windows.11` (`969d637e3`)
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)

### Changes Since 1.3.2-windows.10

- Right-clicking a blank row opens the context menu without creating a
  full-row selection. Right-click word selection and existing selections
  remain available.
- Add native per-pane terminal search, native-drive OSC 7 cwd inheritance,
  system mouse cursor shapes and hide-while-typing behavior. Configure
  ConPTY resize to avoid pulling scrollback into its active screen.
- These additions need physical IME and mixed-DPI acceptance checks. OSC 7
  requires a shell that emits native Windows drive paths; WSL/MSYS path
  translation and automatic PowerShell prompt integration are not included.
- Integrate upstream `main` through `bd1c82bc5` (2026-09-22), including Bash
  shell-integration and terminal-core fixes. Preserve the Windows D3D11 and
  WGL rendering paths across upstream's graphics lifecycle changes.

### Verification

Before the version bump, dedicated Debug builds passed the controlled
search, cwd inheritance, cursor, resize, blank-row context-menu, and
window-state checks recorded in the [Roadmap](windows-roadmap.md).
The usability run passed 148 tests with 1 skipped; the subsequent focused
blank-row context-menu run passed 77/77. These are separate historical runs,
not test results for a `1.3.2-windows.11` distribution build.

On the ReleaseFast, baseline CPU distribution build, 2026-09-22:

| Item | Result |
|---|---|
| Release build script | 128/128 steps succeeded; PE32+, x64, WindowsGui, resources, icons, compiled terminfo, and bundled ConPTY files verified |
| Executable metadata and `--version` | `1.3.2-windows.11`, numeric version `1.3.2.11`, `IsDebug` False, ReleaseFast, Win32, D3D11, IOCP |
| Win32-filtered unit tests with hooks (separate Debug test executable) | 149 passed, 1 skipped, 0 failed |
| Native search, cwd inheritance, cursor behavior, resize | Passed with inheritance enabled and disabled; search screenshots inspected; exit code 0 |
| Blank-row context menu | Blank rows open the menu without a new selection; word selection is `alpha`; existing `alpha beta` selection survives right-clicks inside it and on a blank row. Screenshots inspected; exit code 0 |
| Window-state regression | Passed terminal input, IME process keys, startup grid, split focus, config reload, multiple windows, four monitors, window states, and clean exit; no forced termination |
| Final 20-iteration soak with grid-process diagnostics | 20 passed, 0 failed, 119.3 seconds, all graceful exits, no temporary-state entries or Ghostty processes left behind |

The first cursor check timed out waiting for the OSC 22 hand cursor. Runs
with additional timeout diagnostics subsequently passed on the same binary;
the original timeout's cause was not established. An initial soak attempt
stopped because retained reproduction inputs occupied the temporary-state
directory; the scripts now preserve them under `zig-out/test-fixtures`.
The next soak passed 17 runs and timed out on run 18 while reading startup
rows. Grid-process logs and failure screenshots are now captured separately;
the final 20-run soak passed, but the earlier timeout has not been
established as fixed. The diagnostic script's intermediate hidden-window
wait was also corrected before that final run. Results are preserved in
`zig-out/logs/windows11-soak-{grid-timeout,diagnostic,final}.json`.

Distribution artifacts prepared on 2026-09-22:

| Item | Result |
|---|---|
| `ghostty-1.3.2-windows.11-x64-setup.exe` | 17,807,728 bytes; product version `1.3.2-windows.11`, numeric version `1.3.2.11` |
| Installer and staged executable signatures | Valid, timestamped, `CN=Noriaki Fukuyori` |
| Signed staged executable | `--version` and window-state regression passed; exit code 0, no forced termination |
| Embedded uninstaller | Signed successfully during Inno Setup compilation |
| Installer SHA-256 | `42df813be2f2bee2c511ad7a94b3345eef4fe818c3155ecc25b3680aae0d9fb8` |
| Published asset | Re-downloaded from GitHub Releases; SHA-256 matches the verified installer, timestamped Authenticode signature Valid |

Physical IME composition in the search field and mixed-DPI presentation
remain unverified; all four tested monitors were at 96 DPI. GPU recovery and
power resume were not run on this distribution build (they require test
hooks). Installer installation, upgrade, and uninstallation were not rerun.

This release retains the current product name. Renaming and rebranding are
the highest priority starting with the next release, tracked in
[#31](https://github.com/fukuyori/gooztty/issues/31).

This release does not change the distributed `1.3.2-windows.10`
installer or its source tag.

## 1.3.2-windows.10

- Prepared: 2026-09-19
- Source tag: `v1.3.2-windows.10`
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. Programs that read terminfo now resolve `xterm-ghostty`
  from a working directory on any drive. The signed installer was built by the
  repository owner on 2026-09-20.

### Changes Since 1.3.2-windows.9

- Register the compiled terminfo entry in the running user's
  `%USERPROFILE%\.terminfo\78\xterm-ghostty` at startup. `TERMINFO` points at
  Ghostty's own `share\terminfo`, but the ncurses that Git for Windows ships
  resolves that Windows-style path only from a working directory on the drive
  Ghostty is installed on, so from anywhere else `less`, `tput`, and anything
  else that reads terminfo reported `'xterm-ghostty': unknown terminal type.`
  An entry already in place is never replaced, the copy goes through a
  temporary file and a move that refuses to overwrite, and a failure only
  writes to the log.
- Report the compiled entry as `TerminfoUserEntry` from
  `scripts/build-installer.ps1`.
- Correct the terminfo section of `docs/windows.md`, which said this ncurses
  does not accept a Windows-style `TERMINFO` path at all.

### Verification

On a Debug build, 2026-09-19:

| Item | Result |
|---|---|
| `zig build` | Succeeded |
| `zig build test` | 3840 passed, 62 skipped, 0 failed |
| Unit tests for the empty, occupied, and leftover-temporary-file cases | Added; the totals above are 3 higher than the 3837 of `1.3.2-windows.5` with the skip count unchanged |
| Registration with nothing in `%USERPROFILE%\.terminfo`, launched from `D:` | The entry appeared with the same SHA-256 as the shipped file, and no temporary file was left behind |
| `tput longname` and `tput colors` from `D:` afterwards | `Ghostty` and `256`, both with the `TERMINFO` Ghostty exports and with none. Before the fix both reported `unknown terminal` |
| Registration with a sentinel file already at the destination | Untouched, and no temporary file left behind |
| The failure this fixes, measured with ncurses 6.6 from PowerShell and Git Bash | `tput longname` reported `Ghostty` from a working directory on `C:` and `unknown terminal` from one on `D:`, for the value Ghostty exports and for an all-backslash path alike; a POSIX `/c/...` path resolved from either |

The executables used for the checks above are unsigned Debug builds.

On the ReleaseFast, baseline CPU executable after the version bump,
2026-09-20:

| Item | Result |
|---|---|
| Version information on `zig-out\release\bin\ghostty.exe` | `FileVersion` and `ProductVersion` 1.3.2-windows.10, numeric version 1.3.2.10, `IsDebug` False |
| `--version` on the installed executable | `Ghostty 1.3.2-windows.10`, ReleaseFast, `.win32` runtime, D3D11 renderer, IOCP libxev |
| Window-state regression on the distribution build (terminal input, IME process keys, startup grid, split pane click focus, config reload, multiple windows, shell eligibility, 4 monitors, maximize/minimize/restore, clean exit) | All items passed, exit code 0, no forced termination |
| 20-iteration soak run on the distribution build | All 20 passed, 0 failures, 0 non-graceful exits, 0 errors recorded, 115.4 seconds elapsed |
| Temporary files left behind by the soak run | None |

The four monitors are all at 96 DPI, so this run is not a mixed-DPI check.
GPU resource re-creation and power resume were not included, because they
need a `-Dwin32-test-hooks=true` build.

Distribution on 2026-09-20:

| Item | Result |
|---|---|
| `ghostty-1.3.2-windows.10-x64-setup.exe` | Built by the repository owner, 17,800,680 bytes, `ProductVersion` 1.3.2-windows.10 |
| Installer signature | Valid, `CN=Noriaki Fukuyori` |
| Staged executable signature | Valid |

### Known Limitations

- Cygwin, a standalone MSYS2, and a `HOME` pointed somewhere else keep the
  home directory outside the Windows profile, so the entry registered at
  startup is not the one they read. Those environments still need the
  one-time `tic` described in `docs/windows.md`.

## 1.3.2-windows.9

- Prepared: 2026-09-17
- Source tag: `v1.3.2-windows.9`
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. Numpad digits and operators are no longer entered twice.
  Actual numpad input confirmed by the repository owner. The signed installer
  was built by the repository owner on 2026-09-17.

### Changes Since 1.3.2-windows.8

- Fix numpad digits and operators being entered twice (`0` arrived as
  `00`). The Win32 runtime dispatched the numpad key press to the core and
  then also sent the `WM_CHAR` text for the same keystroke; the numpad virtual
  keys are now text keys, so the two travel as one key event. The duplication
  predates `1.3.2-windows.1`.
- In Kitty keyboard disambiguation mode, a numpad digit arrives as its text
  alone instead of both `CSI 57399;129u` and the digit.
- Extend the Win32 text key classification test to the numpad keys.

### Verification

Before the version bump, on a Debug build of the fix, 2026-09-17:

| Item | Result |
|---|---|
| `zig build test -Dtest-filter="classify Win32 text keys"` | Passed |
| `zig build test -Dtest-filter=Win32 -Dwin32-test-hooks=true` | 145 passed, 1 skipped, 0 failed |
| Numpad `0`, `1`, `.`, `+` posted to a surface, bytes recorded by a program in the terminal | Each arrives once in normal, Kitty disambiguation, and application keypad modes. The `1.3.2-windows.8` release, `1.3.2-windows.6`, and a 2026-09-15 build all sent `00`, `11`, `..`, `++` |
| Shift input from `1.3.2-windows.8` (`:`, `?`, `A`; Shift+Enter) | Unchanged: text, and `CSI 13;130u` for Shift+Enter |
| Window-state regression | All items passed, exit code 0, no forced termination |
| Actual numpad input | Confirmed by the repository owner |

On the ReleaseFast, baseline CPU executable after the version bump,
2026-09-17:

| Item | Result |
|---|---|
| Release build script checks (PE32+, x64, WindowsGui, version information, icon, resources, compiled terminfo) | Passed. `FileVersion` and `ProductVersion` 1.3.2-windows.9, numeric version 1.3.2.9, `IsDebug` False, `bin\conpty.dll` and `bin\OpenConsole.exe` present |
| `--version`, `+list-keybinds --default` | Exit code 0; `--version` reports `Ghostty 1.3.2-windows.9` and `ReleaseFast` |
| Numpad and Shift input | Numpad `0`, `1`, `.`, `+` arrive once in normal and Kitty disambiguation modes; `:`, `?`, `A` arrive as text |
| Window-state regression on the distribution build (terminal input, IME process keys, split pane click focus, startup grid, config reload, splits, 4 monitors, multiple windows, maximize/minimize/restore, clean exit) | All items passed, exit code 0, no forced termination |
| The same regression plus GPU resource re-creation (2 controlled failures) and power resume on the test-hook build | All items passed. Resources re-created, renderers recovered on all 3 surfaces, terminal sessions preserved, duplicate resume suppressed |
| 20-iteration soak test on the test-hook build (including GPU re-creation and controlled power resume) | All 20 passed, 0 failures, 135.4 seconds elapsed |

The executables used for the checks above are unsigned builds.

Distribution on 2026-09-17:

| Item | Result |
|---|---|
| Signed installer | Built by the repository owner with `scripts/build-installer.ps1 -Sign`. `ghostty-1.3.2-windows.9-x64-setup.exe` and the staged `bin\ghostty.exe` report 1.3.2-windows.9, numeric version 1.3.2.9, `IsDebug` False; Authenticode status checked locally: Valid |

### Building This Version

The release script reads `dist/windows/version.txt` from the working tree:

```powershell
./scripts/build-release.ps1
./zig-out/release/bin/ghostty.exe --version
```

The target version is `1.3.2-windows.9`, with numeric version `1.3.2.9`.
Use `./scripts/build-installer.ps1 -Sign` for the signed installer.

### Known Limitations

The existing limitations of `1.3.2-windows.8` still apply.

## 1.3.2-windows.8

- Prepared: 2026-09-17
- Source tag: `v1.3.2-windows.8`
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. Input fix verified, including actual use in antigravity,
  as reported and confirmed by the repository owner. Release executable and
  signed installer verified locally on 2026-09-17.

### Changes Since 1.3.2-windows.7

- Fix Shift character input in antigravity by marking Shift as consumed in
  Win32 `WM_CHAR` text events. The Kitty keyboard encoder can then send the
  generated text in disambiguation mode. Existing AltGr consumption remains.
- Add tests for consumed Shift and AltGr modifiers and for plain-text
  encoding of `:`, `?`, and `A` with consumed Shift.

### Verification

The following results were reported by the repository owner for the input
fix before this version bump on 2026-09-17:

| Item | Result |
|---|---|
| `zig build test -Dtest-filter="consumed text modifiers"` | Passed |
| `zig build test -Dtest-filter="plain text with consumed shift"` | Passed |
| `zig build test -Dtest-filter=Win32 -Dwin32-test-hooks=true` | Passed |
| `zig build` | Succeeded |
| Actual Shift character input in antigravity (`:`, `?`, `!`) | Passed; confirmed by the repository owner |

Subsequent local artifact checks on 2026-09-17 confirmed:

- The distribution executable reports `Ghostty 1.3.2-windows.8` and
  `ReleaseFast` through `--version`.
- The release executable, staged distribution executable, and installer
  report `1.3.2-windows.8` with `IsDebug` set to `False`.
- Authenticode signatures on the staged executable and
  `ghostty-1.3.2-windows.8-x64-setup.exe` are `Valid`.

### Building This Version

The release script reads `dist/windows/version.txt` from the working tree:

```powershell
./scripts/build-release.ps1
./zig-out/release/bin/ghostty.exe --version
```

The target version is `1.3.2-windows.8`, with numeric version `1.3.2.8`.
Use `./scripts/build-installer.ps1 -Sign` for the signed installer.

### Known Limitations

The existing limitations of `1.3.2-windows.7` still apply.

## 1.3.2-windows.7

- Prepared: 2026-09-17
- Source tag: `v1.3.2-windows.7`
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. Distribution build, signing, and installer verification
  completed; confirmed by the repository owner on 2026-09-17.

### Changes Since 1.3.2-windows.6

- Fix an unresponsive window after terminal output fills the renderer's
  64-message mailbox. Windows IOCP Async handles now share their notification
  state across copies, so terminal IO can wake the renderer and let it drain
  the queue before a focus change needs more space.
- Add unit coverage and the optional `-TestRendererWakeup` window regression,
  which emits 70 spaced output batches and checks split focus, pane closure,
  subsequent input, and a captured window image.

### Verification

Automated fix verification used a separate Debug build with test hooks on
2026-09-17, before the version bump. The repository owner subsequently
confirmed completion of distribution-build, signing, and installer
verification for `1.3.2-windows.7`. These are recorded separately below.

| Item | Result |
|---|---|
| Regression on the previous Release executable | Reproduced the focus hang after 70 spaced output batches |
| Same regression on the fixed Debug executable | Passed; output through batch 70 and subsequent input visually checked in the capture |
| Win32 unit tests with test hooks | 144 passed, 1 skipped, 0 failed |
| Window-state checks, controlled GPU recreation and power-resume notifications | Passed; 4 monitors, recovery on all 3 surfaces, terminal sessions preserved, exit code 0, no forced termination |
| 20 ordinary window regression iterations | 20 passed, 0 failed, 102.153 seconds; clean exits and no remaining test processes |
| Distribution build and installer verification | Completed; confirmed by the repository owner on 2026-09-17 |
| Distribution version metadata | Release executable and installer report 1.3.2-windows.7, numeric version 1.3.2.7, and IsDebug False |
| Signing | Completed; confirmed by the repository owner. Authenticode status of the staged executable and installer also checked locally: Valid. The original release-tree executable remains unsigned, as the installer script signs its staged copy |

### Building This Version

The release script reads `dist/windows/version.txt` from the working tree:

```powershell
./scripts/build-release.ps1
./zig-out/release/bin/ghostty.exe --version
```

The version is `1.3.2-windows.7`, with numeric version `1.3.2.7`.
Use `./scripts/build-installer.ps1 -Sign` to sign the staged distribution
executable and build the signed installer. Test-hook builds must not be
distributed.

### Known Limitations

The existing limitations of `1.3.2-windows.6` still apply. Real GPU device
loss, physical sleep/resume, and several-hour endurance testing remain
separate verification items. There is no automatic update.

## 1.3.2-windows.6

- Release date: 2026-09-16
- Tag: `v1.3.2-windows.6`
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. Adds a right-click context menu to `1.3.2-windows.5`.
- Distribution format: the portable executable and resources generated by
  `scripts/build-release.ps1`, including `bin\conpty.dll` and
  `bin\OpenConsole.exe`, and an installer built from that release tree with
  `scripts/build-installer.ps1`. There is no automatic update.

### Reproducing This Version

```powershell
git checkout v1.3.2-windows.6
./scripts/build-release.ps1 -AdditionalZigArgs '-Dversion-string=1.3.2-windows.6'
./zig-out/release/bin/ghostty.exe --version
```

`--version` and the `FileVersion` file property are `1.3.2-windows.6`, and the
numeric version is `1.3.2.6`. To verify GPU recovery and power resume with the
regression script, use a separate build with `-TestHooks`. Do not include it in
the distribution.

### Changes Since 1.3.2-windows.5

The [changelog](windows-changelog.md) lists these with their commits.

- Right-clicking in a terminal opens a context menu with Copy, Paste, Clear,
  Reset, and the Split, Tab, Window, and Config submenus. It does not open
  while the program in the terminal is using the mouse, and the menu key and
  Shift+F10 still go to the terminal.

### Verification

Verified on 2026-09-16 on Windows 11 Pro (10.0.26200, four monitors) against
the ReleaseFast, baseline CPU executable.

| Item | Result |
|---|---|
| Release build script checks (PE32+, x64, WindowsGui, version information, icon, resources, compiled terminfo) | Passed. `FileVersion` and `ProductVersion` 1.3.2-windows.6, numeric version 1.3.2.6, `IsDebug` False, `bin\conpty.dll` and `bin\OpenConsole.exe` present |
| `--version`, `+list-keybinds --default` | Exit code 0 |
| Window-state regression on the distribution build (terminal input, IME process keys, split pane click focus, startup grid, config reload, splits, 4 monitors, multiple windows, maximize/minimize/restore, clean exit) | All items passed, exit code 0, no forced termination |
| The same regression plus GPU resource re-creation (2 controlled failures) and power resume on the test-hook build | All items passed. Resources re-created, renderers recovered on all 3 surfaces, terminal sessions preserved, duplicate resume suppressed |
| 20-iteration soak test (including GPU re-creation and controlled power resume) | All 20 passed, 0 failures, 131.4 seconds elapsed |
| Unit tests | 3838 of 3900 passed, 62 skipped, 0 failed |
| Context menu | A posted right-click opens the menu, Escape closes it, and Split then Split Right takes the window from 1 pane to 2. With mouse reporting turned on in the shell, a right-click opens no menu |
| Context menu with a real mouse | Confirmed on real hardware |
| Installer | `scripts/build-installer.ps1` confirmed on real hardware |

The executables used for the automated checks above were unsigned builds.

### Known Limitations

Unchanged from `1.3.2-windows.1`; see that section below. The context menu
does not offer the surface title prompt, the window title prompt, or notify on
next command finish.


## 1.3.2-windows.5

- Release date: 2026-09-16
- Tag: `v1.3.2-windows.5`
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. A bug-fix release for `1.3.2-windows.4`; splitting a pane
  no longer empties the pane that was split.
- Distribution format: the portable executable and resources generated by
  `scripts/build-release.ps1`, including `bin\conpty.dll` and
  `bin\OpenConsole.exe`, and an installer built from that release tree with
  `scripts/build-installer.ps1`. There is no automatic update.

### Reproducing This Version

```powershell
git checkout v1.3.2-windows.5
./scripts/build-release.ps1 -AdditionalZigArgs '-Dversion-string=1.3.2-windows.5'
./zig-out/release/bin/ghostty.exe --version
```

`--version` and the `FileVersion` file property are `1.3.2-windows.5`, and the
numeric version is `1.3.2.5`. To verify GPU recovery and power resume with the
regression script, use a separate build with `-TestHooks`. Do not include it in
the distribution.

### Changes Since 1.3.2-windows.4

The [changelog](windows-changelog.md) lists these with their commits.

- Splitting a pane no longer empties the pane that was split. The ConPTY host
  introduced in `1.3.2-windows.4` clears lines by writing spaces, and reflow
  wrapped those spaces into extra rows when the pane narrowed, pushing its
  contents into scrollback.

### Verification

Verified on 2026-09-16 on Windows 11 Pro (10.0.26200, four monitors: three at
96 DPI and one at 120 DPI) against the ReleaseFast, baseline CPU executable.

| Item | Result |
|---|---|
| Release build script checks (PE32+, x64, WindowsGui, version information, icon, resources) | Passed. `FileVersion` and `ProductVersion` 1.3.2-windows.5, numeric version 1.3.2.5, `IsDebug` False |
| `--version`, `+list-keybinds --default` | Exit code 0 |
| Window-state regression on the distribution build (terminal input, IME process keys, split pane click focus, startup grid, config reload, splits, 4 monitors, multiple windows, maximize/minimize/restore, clean exit) | All items passed, exit code 0, no forced termination |
| The same regression plus GPU resource re-creation (2 controlled failures) and power resume on the test-hook build | All items passed. Resources re-created, renderers recovered on all 3 surfaces, terminal sessions preserved, duplicate resume suppressed |
| 20-iteration soak test (including GPU re-creation and controlled power resume) | All 20 passed, 0 failures, 133.0 seconds elapsed |
| Unit tests | 3837 of 3899 passed, 62 skipped, 0 failed |
| Split pane | After splitting and clicking back into the original pane, the command and its output remain. The new reflow test fails without the fix |
| Installer | `scripts/build-installer.ps1` succeeds (`TerminfoCompiled` True) and the payload contains `bin\ghostty.exe`, `bin\conpty.dll`, `bin\OpenConsole.exe`, and `THIRD-PARTY-NOTICES.md` |

The installer script check above built an unsigned installer. A right-aligned
prompt still wraps its last character onto a new row when its pane narrows;
it is real content out to the old right edge, and the shell does not redraw
it.

### Known Limitations

Unchanged from `1.3.2-windows.1`; see that section below.


## 1.3.2-windows.4

- Release date: 2026-09-16
- Tag: `v1.3.2-windows.4`
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. A bug-fix release for `1.3.2-windows.3`; programs running
  in Ghostty can draw images.
- Distribution format: the portable executable and resources generated by
  `scripts/build-release.ps1`, and an installer built from that release tree
  with `scripts/build-installer.ps1`. From this version the distribution also
  carries `bin\conpty.dll` and `bin\OpenConsole.exe`. The signed installer
  `ghostty-1.3.2-windows.4-x64-setup.exe` is published as a release asset on
  [the release page](https://github.com/fukuyori/ghostty/releases/tag/v1.3.2-windows.4).
  There is no automatic update.

### Reproducing This Version

```powershell
git checkout v1.3.2-windows.4
./scripts/build-release.ps1 -AdditionalZigArgs '-Dversion-string=1.3.2-windows.4'
./zig-out/release/bin/ghostty.exe --version
```

`--version` and the `FileVersion` file property are `1.3.2-windows.4`, and the
numeric version is `1.3.2.4`. The release script fetches the ConPTY host with
`scripts/fetch-conpty.ps1` before building; a build without it cannot show
images. To verify GPU recovery and power resume with the regression script,
use a separate build with `-TestHooks`. Do not include it in the
distribution.

### Changes Since 1.3.2-windows.3

The [changelog](windows-changelog.md) lists these with their commits.

- Programs running in Ghostty can draw images with the Kitty graphics
  protocol. Two unrelated faults had to be fixed: the ConPTY in `kernel32.dll`
  discarded the APC sequences the protocol travels in, and the D3D11 image
  shader clipped every image quad away before rasterizing it.
- Ghostty now loads the OpenConsole ConPTY host from beside its own
  executable, falling back to `kernel32.dll` when it isn't there. Query
  replies round-trip as a result: `ESC [ c` is answered by Ghostty rather than
  by the in-box console host, and `ESC [ 16 t` reports the cell size.
- The distribution and the installer carry `conpty.dll`, `OpenConsole.exe`,
  and the MIT notice they are redistributed under.

### Verification

Verified on 2026-09-16 on Windows 11 Pro (10.0.26200, four monitors: three at
96 DPI and one at 120 DPI) against the ReleaseFast, baseline CPU executable.

| Item | Result |
|---|---|
| Release build script checks (PE32+, x64, WindowsGui, version information, icon, resources, compiled terminfo) | Passed. `FileVersion` 1.3.2-windows.4, numeric version 1.3.2.4, `IsDebug` False, `TerminfoCompiled` True |
| `--version`, `+list-keybinds --default` | Exit code 0 |
| Window-state regression on the distribution build (terminal input, IME process keys, split pane click focus, startup grid, config reload, splits, 4 monitors, multiple windows, maximize/minimize/restore, clean exit) | All items passed, exit code 0, no forced termination |
| The same regression plus GPU resource re-creation (2 controlled failures) and power resume on the test-hook build | All items passed. Resources re-created, renderer recovered, terminal session preserved |
| 20-iteration soak test (including GPU re-creation and controlled power resume) | All 20 passed, 0 failures, 141.9 seconds elapsed |
| Unit tests | 3835 of 3897 passed, 62 skipped, 0 failed, across 77 build steps |
| Images through the Kitty graphics protocol | `terminal-browser` renders a page. The log reports `using the sideloaded conpty.dll next to our executable` |
| Installer | `scripts/build-installer.ps1` succeeds and the payload contains `bin\conpty.dll`, `bin\OpenConsole.exe`, and `THIRD-PARTY-NOTICES.md` |
| Published installer | `ghostty-1.3.2-windows.4-x64-setup.exe`, 17798192 bytes. `FileVersion` and `ProductVersion` 1.3.2-windows.4. Authenticode signature `Valid`, signer `CN=Noriaki Fukuyori`, timestamped by Sectigo |

The six manual Windows shell acceptance items carry over the results that
passed on 2026-09-15; this version changes nothing related to Alt+Tab, the
taskbar, or Snap. The published installer is signed and verified as a file.
The image path is verified with
`terminal-browser` only, not with other programs that draw images.

### Known Limitations

Unchanged from `1.3.2-windows.1`; see that section below.


## 1.3.2-windows.3

- Release date: 2026-09-16
- Tag: `v1.3.2-windows.3`
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. A bug-fix release for `1.3.2-windows.2`; it fixes every
  known issue listed for that version.
- Distribution format: the portable executable and resources generated by
  `scripts/build-release.ps1`, and an installer built from that release tree
  with `scripts/build-installer.ps1`. There is no automatic update. Signing is
  done at distribution time.

### Reproducing This Version

```powershell
git checkout v1.3.2-windows.3
./scripts/build-release.ps1 -AdditionalZigArgs '-Dversion-string=1.3.2-windows.3'
./zig-out/release/bin/ghostty.exe --version
```

`--version` and the `FileVersion` file property are `1.3.2-windows.3`, and the
numeric version is `1.3.2.3`. To verify GPU recovery and power resume with the
regression script, use a separate build with `-TestHooks`. Do not include it in
the distribution.

### Changes Since 1.3.2-windows.2

The [changelog](windows-changelog.md) lists these with their commits.

- A click moves keyboard focus to the split pane under the cursor. The pane
  the split did not focus no longer looks unresponsive.
- Programs that read a terminfo database resolve `xterm-ghostty`. The build
  compiles the database when `tic` is available, and the installer ships it.
- The installer file name no longer changes on every commit, and packaging a
  development build warns that it is not a distributable release.
- The user guide documents fonts, including how `font-family` matches family
  names and which faces are resized.

### Verification

Verified on 2026-09-16 on Windows 11 Pro (10.0.26200, four monitors: three at
96 DPI and one at 120 DPI) against the ReleaseFast, baseline CPU executable.

| Item | Result |
|---|---|
| Release build script checks (PE32+, x64, WindowsGui, version information, icon, resources, compiled terminfo) | Passed. `FileVersion` 1.3.2-windows.3, numeric version 1.3.2.3, `IsDebug` False, `TerminfoCompiled` True |
| `--version`, `+list-keybinds --default` | Exit code 0 |
| Window-state regression on the distribution build (terminal input, IME process keys, split pane click focus, startup grid, config reload, splits, 4 monitors, multiple windows, maximize/minimize/restore, clean exit) | All items passed, exit code 0, no forced termination |
| The same regression plus GPU resource re-creation (2 controlled failures) and power resume (3 surfaces) on the test-hook build | All items passed |
| 20-iteration soak test (including GPU re-creation and controlled power resume) | All 20 processes passed, 0 failures, 115.0 seconds elapsed, no leftover temporary files |
| Unit tests for Win32, D3D11, and build helpers | Passed |

The six manual Windows shell acceptance items carry over the results that
passed on 2026-09-15 with the icon-fix build; this version changes nothing
related to Alt+Tab, the taskbar, or Snap.

### Known Limitations

Unchanged from `1.3.2-windows.1`; see that section below. The font behavior
described in the user guide is tracked as issues
[1](https://github.com/fukuyori/gooztty/issues/1),
[2](https://github.com/fukuyori/gooztty/issues/2), and
[3](https://github.com/fukuyori/gooztty/issues/3).

## 1.3.2-windows.2

- Release date: 2026-09-15
- Tag: `v1.3.2-windows.2`
- Base version: upstream Ghostty 1.3.2 series (the in-development `1.3.2-dev`)
- Status: preview. A bug-fix release for `1.3.2-windows.1`; it fixes every
  known issue listed for that version.
- Distribution format: the portable executable and resources generated by
  `scripts/build-release.ps1`, and an installer built from that release tree
  with `scripts/build-installer.ps1`. There is no automatic update. Signing is
  done at distribution time.

### Reproducing This Version

```powershell
git checkout v1.3.2-windows.2
./scripts/build-release.ps1 -AdditionalZigArgs '-Dversion-string=1.3.2-windows.2'
./zig-out/release/bin/ghostty.exe --version
```

`--version` and the `FileVersion` file property are `1.3.2-windows.2`, and the
numeric version is `1.3.2.2`. From this version on, a checkout of the tag also
builds the published version without `-Dversion-string`. To verify GPU recovery
and power resume with the regression script, use a separate build with
`-TestHooks`. Do not include it in the distribution.

### Changes Since 1.3.2-windows.1

The [changelog](windows-changelog.md) lists these with their commits.

- Keys consumed by an IME no longer reach the terminal. During Japanese
  composition, Enter no longer inserts a newline around the committed text and
  Backspace no longer deletes already committed characters. Tab, the arrow
  keys, and Escape are affected the same way and are also fixed.
- The startup window size is applied to the terminal. With `window-width` and
  `window-height` set, the terminal grid and the ConPTY now match the window
  immediately, instead of staying at the default 800x600 equivalent until the
  first manual resize.
- A checkout of a preview tag builds without `-Dversion-string`. The build
  system now accepts `vX.Y.Z-<pre-release>` tags whose numeric part matches
  `build.zig.zon`.
- New: an Inno Setup installer script (`scripts/build-installer.ps1` and
  `dist/windows/ghostty.iss`) that offers per-user or machine-wide
  installation, Start Menu and optional desktop shortcuts, an optional `PATH`
  entry removed on uninstall, English and Japanese wizards, and `-Sign` for
  signing the executable, the installer, and the uninstaller.
- The regression script gained two phases: one that rejects keys consumed by
  an IME, and one that checks the terminal grid right after startup. Both fail
  against the `1.3.2-windows.1` build.

### Verification

Verified on 2026-09-15 on Windows 11 Pro (10.0.26200, four monitors: three at
96 DPI and one at 120 DPI) against the ReleaseFast, baseline CPU executable.

| Item | Result |
|---|---|
| Release build script checks (PE32+, x64, WindowsGui, version information, icon, resources) | Passed. `FileVersion` 1.3.2-windows.2, numeric version 1.3.2.2, `IsDebug` False |
| `--version`, `+list-keybinds --default` | Exit code 0 |
| Window-state regression on the distribution build (terminal input, IME process keys, startup grid, config reload, splits, 4 monitors, multiple windows, maximize/minimize/restore, clean exit) | All items passed, exit code 0, no forced termination |
| The same regression plus GPU resource re-creation (2 controlled failures) and power resume (3 surfaces) on the test-hook build | All items passed |
| 20-iteration soak test (including GPU re-creation and controlled power resume) | All 20 processes passed, 0 failures, 110.7 seconds elapsed, no leftover temporary files |
| Unit tests for Win32, D3D11, and build helpers | Passed |

The six manual Windows shell acceptance items carry over the results that
passed on 2026-09-15 with the icon-fix build; this version changes nothing
related to Alt+Tab, the taskbar, or Snap.

### Known Issues

Both are fixed in `1.3.2-windows.3`.

- After a split, clicking the pane that the split did not focus does not move
  keyboard focus to it, so that pane looks unresponsive and typing keeps going
  to the other one. Child windows never take focus on their own and the mouse
  handler did not set it. Moving between panes with `goto_split` works. Fixed
  in the next version.
- Programs that read a terminfo database report
  `'xterm-ghostty': unknown terminal type.` The Windows build ships only the
  terminfo source, not a compiled database, while still setting
  `TERM=xterm-ghostty`. Native Windows console programs are unaffected; MSYS2,
  Git Bash, Cygwin, WSL, and remote hosts are. Compiling the entry once with
  `tic -x -o ~/.terminfo <source>` works around it. The next version ships the
  compiled database and documents the remaining cases.

### Known Limitations

Unchanged from `1.3.2-windows.1`; see that section below.

## 1.3.2-windows.1

- Release date: 2026-09-15
- Tag: `v1.3.2-windows.1`
- Base version: upstream Ghostty 1.3.2 series (the first Windows preview based
  on the in-development `1.3.2-dev`)
- Status: preview. It covers what has been verified on Windows 11, and the
  not-verified items below are published as known limitations.
- Distribution format: the portable executable and resources generated by
  `scripts/build-release.ps1`. No installer or automatic update is included.
  Signing is done separately at distribution time.

### Reproducing This Version

```powershell
git checkout v1.3.2-windows.1
./scripts/build-release.ps1 -AdditionalZigArgs '-Dversion-string=1.3.2-windows.1'
./zig-out/release/bin/ghostty.exe --version
```

`--version` and the `FileVersion` file property are `1.3.2-windows.1`, and the
numeric version is `1.3.2.1`. To verify GPU recovery and power resume with the
regression script, use a separate build with `-TestHooks`. Do not include it in
the distribution.

### Highlights

- Win32-native window, title bar, tab bar, and split borders
- Rendering with D3D11 and DirectComposition, background transparency
- Automatic re-creation of GPU resources on device loss and power resume (with
  timer retries, failure notification, and a cycle limit)
- Multiple windows, native tabs, and nested split panes, operable from both
  keyboard and mouse
- Windows IME, clipboard, URL and file operations
- Layout-independent key identification based on scan codes, and unmodified
  characters from the current layout
- Per-Monitor V2 DPI, high contrast, and tab information exposed through MSAA
- Loading and reloading of `%LOCALAPPDATA%\ghostty\config.ghostty`
- Scripts for the Release build, window-state regression, soak test, shell
  acceptance test, and startup diagnostic log

### Verification

On 2026-09-15, the following was verified on Windows 11 Pro (10.0.26200, four
monitors: three at 96 DPI and one at 120 DPI) against the ReleaseFast, baseline
CPU executable.

| Item | Result |
|---|---|
| Release build script checks (PE32+, x64, WindowsGui, version information, icon, resources) | Passed. `FileVersion` 1.3.2-windows.1, numeric version 1.3.2.1, `IsDebug` False |
| `--version`, `+list-keybinds --default` | Exit code 0 |
| Window-state regression (terminal input, config reload, splits, moving across 4 monitors, multiple windows, maximize/minimize/restore, normal exit) | All items passed on the distribution build, exit code 0, no forced termination |
| The same regression plus GPU resource re-creation (2 controlled failures) and power resume (3 surfaces) | All items passed on the test-hook build |
| 20-iteration soak test (including GPU re-creation and controlled power resume) | All 20 processes passed, 0 failures, 51 seconds elapsed, no leftover temporary files |
| Unit tests for Win32, D3D11, and build helpers | Passed |

The six manual Windows shell acceptance items carry over the results that
passed on 2026-09-15 with the icon-fix build. This version has no changes
related to Alt+Tab, the taskbar, or Snap. Authenticode signing is done
separately at distribution time.

### Known Issues

All of these are fixed in `1.3.2-windows.2`.

- When `window-width` and `window-height` are set, the terminal grid and ConPTY
  right after startup remain at the default 800×600 equivalent (about 26 rows),
  and the lower part of the window is unused. Resizing the window once corrects
  this. The cause is that the resize notification from `initial_size` during
  core initialization is not delivered; this will be fixed in the next version.
- Running `zig build` without `-Dversion-string` with the tag `v1.3.2-windows.1`
  checked out fails because the build system rejects the tag format. Passing
  `-Dversion-string=1.3.2-windows.1` as in the reproduction steps succeeds. The
  next version will accept the tag format.
- Keys consumed by an IME also reach the terminal. While composing Japanese
  text, Enter inserts a newline around the committed text and Backspace
  deletes already committed characters in addition to the composition. Other
  control keys used during conversion (Tab, arrows, Escape) leak the same way.
  This will be fixed in the next version.

### Known Limitations

- Windows 10 is not verified. Verified on Windows 11.
- 144 DPI and 192 DPI are covered by unit tests only and are not verified on
  real hardware. Mixed 96 DPI and 120 DPI environments are verified by
  automated regression.
- Keyboard layouts other than the Japanese layout are not verified on real
  hardware.
- Resuming from an actual PC sleep, recovery from an actual GPU device loss,
  and continuous operation on the scale of several hours are not verified.
  Controlled resume using Windows notifications and the 20-iteration soak test
  are verified.
- Screen reading with Narrator or NVDA, and display in an environment with high
  contrast actually enabled, are not verified.
- `background-blur` varies in quality depending on the environment, so
  disabling it is recommended.
- There is no installer or automatic update. There is no GUI equivalent to the
  macOS settings window or the Linux GTK integration.
- If another process of the same user posts the power notification message,
  GPU resources are re-created for all surfaces. The display is only briefly
  disturbed and the session is preserved.




