# Gooztty Windows Production-Readiness Roadmap

- Last updated: 2026-12-25
- Current state: `1.4.1-windows.3`, based on upstream `d898337d1` (`1.4.1-dev`) with Zig 0.17.0, was released on 2026-12-25. The plan started in 2026-12 is complete; see its [report](windows-december-report.md). Open work is listed in Section 7, and [`windows-handoff.md`](windows-handoff.md) summarizes how to continue
- Target branch: `gooztty` (maintained there since the 2026-10-25 cutover; see Section 2)
- Baseline commit: `132a5d078` (`docs: add Windows implementation roadmap`)
- Phase breakdown basis: the six phases agreed in the conversation as of 2026-09-14
- Phase 7 basis: the 2026-09-23 [upstream feature development plan](windows-upstream-feature-plan.md)

## 1. Purpose

November N01 completed on 2026-10-31: `windows` commit `ac3ad2b6c` was
merged into `gooztty` at `07be8fc21`. Parity now requires an explicit exe;
the fresh-build wrapper records source/dependency hashes and failures.
Both cwd inheritance modes passed on both products, with exit 0 and
captures inspected. This does not resolve #69's intermittent failures
(N19), or establish physical IME acceptance. See the
[preflight record](windows-november-preflight.md) for evidence and N03 status.

N04's [automated baseline comparison](windows-november-baseline.md) is
recorded for both products. Full Zig tests passed 4,123 with 64 skipped per
product; automated IME and all 37 lifecycle cases passed. Owner-close config
diagnostics failed, and GUI/parity have recorded failures and capture limits.
Additional Gooztty captures were inspected; a scrollbar timeout remains recorded for N19.
The owner accepted partial commit and focus resume on both products; both sessions exited cleanly. The owner also accepted IME placement during asynchronous output. Both asynchronous-output sessions exited 0 with their probes stopped. N04 is complete as a baseline record; N05 dependencies are satisfied. Config and scrollbar failures remain tracked by N02/N19.

N05 fixed-A / Zig 0.17 implementation and both product snapshot checks are recorded in [the migration record](windows-november-a-migration.md). The baseline config owner-close failure remains. Windows c6669ed65 and Gooztty f2b98c662 are merged; additional builds, Win32/resource checks at these SHAs and Claude Code review are complete. N05 is complete; N02/N19 and final physical acceptance remain separate.

Bring the native Windows build of Ghostty up to the stability and usability
needed for daily use. Full implementation parity with the macOS/Linux builds
is not required; instead, bring the main features and user experience close
to them using approaches suited to the Windows API and desktop environment.

On this branch, implementation proceeds without waiting for the mattn build
to be merged upstream. Even if features later overlap with upstream or the
mattn build, production readiness takes priority, and differences will be
reconciled at merge time.

Phases 1-6 record the original Windows production-readiness work. Phase 7
tracks subsequent feature coverage. This roadmap is the source of truth for
phase priorities, status, and issue tracking; the
[feature development plan](windows-upstream-feature-plan.md) contains the
feature-level design questions and acceptance checks. Update both when scope,
order, or status changes.

## 2. Repository Operation

| Remote | Purpose | push |
|---|---|---|
| `origin` (`fukuyori/gooztty`; named `fukuyori/ghostty` until 2026-12-25) | Keep upstream history on `main`; maintain the Windows port on `windows`; develop and publish Gooztty on `gooztty`, the default branch since 2026-10-25. Pull requests are not used; their creation is limited to collaborators | Enabled |
| `upstream` (`ghostty-org/ghostty`) | Source for continuous merges from the official build | Disabled |
| `mattn` (`mattn/ghostty`) | Reference for the earlier Windows implementation | Disabled |

| Branch | Purpose | Status |
|---|---|---|
| `main` | Mirror upstream `main` without Windows-specific changes | At `d898337d1` (2026-12-22, `1.4.1-dev`), fixed point D3 and the last of the [2026-12 plan](windows-plan-2026-12.md), merged into `windows` (`32465aaba`) and `gooztty` (`5dab56cdb`) on 2026-12-23. `1.4.1-windows.1` is based on `fbed180a5`, the fixed point C of the November plan (Zig 0.17 migration, [#50](https://github.com/fukuyori/gooztty/issues/50), closed). Later upstream changes belong to the next plan |
| `windows` | Track upstream via `main`, implement upstream Ghostty features on Windows (including F4-F8), and fix port defects. This responsibility continues after `gooztty` is created. Publishes nothing and edits only the port log among the documentation | Merged into `gooztty` after each change |
| `gooztty` | Long-lived branch created from `windows`: the rename, features or behavior extensions not provided by upstream Ghostty, product distribution, and user-facing documentation | Created on 2026-10-25 from `842825597`; GitHub default branch and current working branch. The rename is complete (`1.3.2-windows.17`) |
| `rebrand/gozitty` | Provisional rename branch, superseded by `gooztty` | Local branch from `windows` at `d440594ab`; not pushed; deleted only on request |

Branch ownership follows purpose, not implementation date: Windows support
for an upstream Ghostty feature belongs on `windows`, even when that support
is newly implemented after `gooztty` exists. Gooztty-specific work means the
rename or functionality beyond upstream's feature contract. F4-F8 belong on
`windows`; a Windows-specific API or design does not change that ownership.
Separate mixed changes by responsibility and resolve unclear behavior before
implementation. Section 1.2 of the [rebranding plan](windows-rebranding-plan.md)
contains examples and fix/PR routing rules.

- The three-tier structure was decided on 2026-10-12. Changes flow one way:
  upstream → `main` → `windows` → `gooztty`; `gooztty` is never merged into
  `windows`. The boundary, fix routing, verification, documentation, and
  release rules are in Section 1.2 of the
  [rebranding plan](windows-rebranding-plan.md). Check the history and
  working tree before creating `gooztty`. Do not force-push. The transition
  to this workflow was completed on 2026-10-25.
- Upstream synchronization comes before the rename (decided 2026-10-11).
  Smooth upstream merges after the rename are the rebrand's top priority;
  the rules are in Section 1.1 of the
  [rebranding plan](windows-rebranding-plan.md). The prerequisite synchronization
  completed on 2026-10-12: 238 upstream commits through `6d53bafb1` were
  integrated into `windows` via `main`, with verification recorded in the
  [port log](windows-port-log.md). This is the completed synchronization
  baseline, not a claim that it includes later upstream commits.
  Upstream no longer builds or tests core on
  Windows ([ghostty-org/ghostty#14608](https://github.com/ghostty-org/ghostty/pull/14608)),
  so each synchronization must restore the Windows build and tests itself.
- The GitHub repository is `fukuyori/gooztty`; the owner renamed it on
  2026-12-25. The decision of 2026-10-11 had kept `fukuyori/ghostty` during
  the product rename. See Section 5 of the [rebranding plan](windows-rebranding-plan.md).
- The 2026-09-22 integration targets upstream `bd1c82bc5`, via local `main`.
  It adds 142 upstream commits to the working tree after the distributed
  `1.3.2-windows.10` preview; it does not move that release's tag. The ConPTY
  resize option was initially left at its upstream default. The subsequent
  Windows usability work enables it specifically for ConPTY.
- The mattn build is kept as a reference for history and implementation.
- Keep the settings that prevent accidental pushes to upstream/mattn.
- Commits, tags, pushes, and package creation are done only when explicitly
  requested.

## 3. Definition of Done

For the Windows build to be judged "production ready", all of the following
conditions must be met.

1. No crashes or leftover processes on normal exit, on closing a window, or
   on closing multiple windows.
2. `%LOCALAPPDATA%\ghostty\config.ghostty` is loaded and config reload works.
3. Keyboard, IME, mouse, selection, clipboard, and URL handling are usable.
4. D3D11/DirectComposition rendering is stable and transparency settings are
   applied.
5. The main operations for multiple windows, split panes, and tabs work both
   via the GUI and via key bindings.
6. Layout does not break on DPI changes, multiple monitors, maximize,
   minimize, or restore.
7. Release builds can be produced with a reproducible script.
8. The real-hardware test items for the supported Windows version are satisfied and known
   limitations are documented.

## 4. Status Notation

- `Done`: the completion criteria are met and the build and relevant tests
  pass.
- `Partially done`: deliverables exist, but verification required for the
  release decision remains.
- `In progress`: the basic implementation exists, but unimplemented items or
  real-hardware verification remain.
- `Not started`: design or implementation has not begun.
- `On hold`: not currently enabled due to technical constraints or quality
  judgment.

Progress percentages are rough estimates of work volume, not test pass
rates. When completion criteria change, update the percentages and remaining
work in this document at the same time.

## 5. Overall Progress

| Phase | Content | Status | Estimate |
|---|---|---|---:|
| 1 | Basic runtime | Done | 100% |
| 2 | Rendering foundation | Done | 100% |
| 3 | Window features | Done | 100% |
| 4 | Split panes | Done | 100% |
| 5 | Windows GUI polish | Done | 100% |
| 6 | Release quality | Done | 100% |
| 7 | Upstream feature coverage on Windows (F1-F8) | Done | 100% |

The original six production-readiness phases are done. Phase 7 is done
(2026-10-18): it has completed F1-F8 implementation and acceptance
verification. F6 includes owner-run
multi-window save/relaunch and controlled Windows runtime checks for its edge
cases. F7 implementation and owner-run real-key acceptance are complete; F8
implementation and owner-run acceptance are complete.
Its scope does not change
the historical completion status of Phases 1-6. On 2026-09-15 the first preview build
`1.3.2-windows.1` (tag `v1.3.2-windows.1`) was finalized after passing
Release verification, and later previews followed. The preceding Windows
preview, `1.3.2-windows.10` (tag `v1.3.2-windows.10`), makes programs
that read terminfo resolve `xterm-ghostty` from a working directory on any
drive, by registering the compiled entry in the running user's
`%USERPROFILE%\.terminfo`. The ReleaseFast executable reports
`1.3.2-windows.10`, the window-state regression passed on the distribution
build, and a 20-iteration soak run passed 20 of 20 in 115.4 seconds. The
owner built the signed installer, which reports `1.3.2-windows.10` with a
Valid signature. The earlier preview, `1.3.2-windows.9`, fixes numpad digits
and operators being entered twice.

The earlier preview `1.3.2-windows.12` uses source commit `0327dbce1`. It adds the native command palette, per-pane
overlay scrollbars, and Explorer file and directory drops. Debug, real-input,
high-contrast, mixed-DPI, ReleaseFast regression, soak, signed installer,
upgrade, uninstallation, and reinstallation evidence is recorded in Phase 7
and the release notes. The signed installer is available on
[GitHub Releases](https://github.com/fukuyori/ghostty/releases/tag/v1.3.2-windows.12).
This preview retains the current product name;
rebranding remains tracked separately in [#31](https://github.com/fukuyori/gooztty/issues/31).

The latest preview is `1.4.1-windows.3` (tag `v1.4.1-windows.3`); the
[release notes](windows-release-notes.md) cover every version. The last
preview under the name Ghostty is `1.3.2-windows.16` (tag `v1.3.2-windows.16`),
including F4-F8 and the #48 IME correction before the Gooztty rename, for the
owner-run release after F8 (Section 7 step 7). See the
[release notes](windows-release-notes.md#132-windows16).

The preceding Windows preview is `1.3.2-windows.15`, including changes through
`9c89f4057`. The ReleaseFast build and automated
unsigned-distribution checks passed, including 20 soak iterations. The signed
installer and staged executable have Valid timestamped signatures; signed
CLI and hook-rejection checks passed. On 2026-10-15 the owner reported
completing upgrade, uninstallation and installation checks, then confirmed
terminal display, keyboard, mouse and Japanese IME operation in the installed
preview. These are owner-reported results; the partial IME commit defect
(#48) was present in that preview. Its subsequent correction and physical
acceptance on 2026-10-16 are recorded in the
[port log](windows-port-log.md#2026-10-16-partial-ime-commit-diagnostics-48). See the
[release notes](windows-release-notes.md#132-windows15) for evidence and the
limits of the captured-image checks.
The full Zig suite was rerun after the final fallback-layout correction:
4040 passed, 62 skipped, 91/91 steps succeeded and exit 0.

The earlier preview `1.3.2-windows.14`
(`cdfeab50c`) adds DEC private mode 9001
so ConPTY receives native Win32 key records and preserves the physical identity
of Ctrl+Space. Source, unit, and physical-input verification passed before the
version bump; ReleaseFast, signing, packaging, and signed-installer verification
subsequently passed. The published installer was downloaded again with matching
size and SHA-256 and a Valid timestamped signature. The owner subsequently
confirmed installation, upgrade, installed-runtime execution, and uninstallation
on real hardware.

Remaining real-hardware verification, open decisions, and
deferred refactoring are tracked as GitHub issues, listed in "7. Next Steps".
Release history is recorded in `docs/windows-release-notes.md`.
The `1.3.2-windows.7` Windows IOCP notification fix addresses the 2026-09-17 hang:
copied Async handles now share the registered waiter rather than accumulating
notifications in separate values.
Phase 5 covers not only tabs but also the title bar, mouse operation of split
dividers, GUI state display, appearance, DPI, and accessibility.

At the baseline `5ec0d2b05`, overall progress was about 70% and Phase 5 about
25%. Since then, the tab ownership foundation, tab operations, the tab bar,
click handling, drag reordering, mouse resizing of split dividers, split zoom
state display, and overflow handling for many tabs were implemented, and
custom tab renaming via existing actions and the GUI was added, so Phase 5
was updated to about 85%. Dedicated split divider rendering, DPI tracking,
and high contrast support were then added, raising it to about 88%.
Per-DPI tab bar fonts and repositioning verification across four monitors
were completed, raising it to about 90%. The default tab key bindings were
verified in the executable binary, and accessible names and state change
notifications for the tab bar were added, raising it to about 93%. Individual
tabs were then exposed as MSAA child elements, and selection and the default
action were verified, raising it to about 96%. Dedicated high contrast
handling was then added to the tab bar and title bar, raising it to about
97%. Finally, DPI and rectangle tracking of the tab bar and split dividers
across four monitors mixing 96 DPI and 120 DPI was verified with the Release
executable, raising it to about 98%. On 2026-09-16 the remaining verification,
decisions, and deferred items were moved to GitHub issues, and Phases 5 and 6
were marked done.

## 6. Phase-by-Phase Plan

### Phase 1: Basic Runtime

Status: **Done**

Implemented:

- Win32 native application runtime
- Keyboard input and character input
- Clipboard
- Mouse input
- DPI, title, and focus handling
- IME composition window following the cursor position
- Safe rendering updates on the renderer thread
- Window close and process exit handling

Key commits:

- `667a1ed03` `win32: add minimal native application runtime`
- `b003769f3` `win32: add keyboard input handling`
- `e1144ab45` `win32: add clipboard integration`
- `62941c5f5` `win32: add mouse input handling`
- `1802c4d6b` `win32: add DPI, title, and focus handling`
- `d8bbd2aa0` `win32: position IME window at cursor`
- `fb451d5ea` `win32: keep buffer swaps on renderer thread`

Completion criteria:

- No dropped input, hangs, or crashes during basic terminal operation.
- Japanese IME conversion candidates appear near the input position.
- Copy, paste, and mouse selection work.

### Phase 2: Rendering Foundation

Status: **Done**

Implemented:

- OpenGL-compatible build and viewport synchronization
- DirectComposition rendering foundation
- Terminal shaders for D3D11
- D3D11 renderer
- Background transparency via `background-opacity`
- Experimental implementation of Windows backdrop and Gaussian blur
- Transparency and backdrop updates on config changes
- Image rendering for the Kitty graphics protocol, which needed both the
  OpenConsole ConPTY host (the one in `kernel32.dll` discards the APC
  sequences the protocol travels in) and a fix to the D3D11 image vertex
  shader, which passed a z that `ortho2d` turned into clip `z = -1` so
  every quad was clipped away

Known quality issues after phase completion:

- Images were not drawn at all until `1.3.2-windows.4`, and neither fault
  logged anything. This phase was marked done on text rendering alone.
- Background transparency is usable.
- Blur has an implementation path, but on some environments it produces an
  incomplete blur and does not meet the quality bar. The currently
  recommended state is blur disabled.
- Reliably mapping the `background-blur` value to the appearance on Windows
  is incomplete and is tracked in [#11](https://github.com/fukuyori/gooztty/issues/11).

Completion criteria:

- The terminal can be rendered with D3D11/DirectComposition.
- `background-opacity` is reflected on screen.
- A program using the Kitty graphics protocol can display an image.
- The OpenGL-compatible configuration can be built.

### Phase 3: Window Features

Status: **Done**

Implemented:

- Multiple windows
- Surface and window close lifecycle
- Loading and reloading the config file
- Opening the config file
- Opening URLs in the default application
- Maximize, fullscreen, decoration toggle, initial size, size reset
- Window title and focus synchronization

Quality issues after phase completion:

- Clean up Windows default shell detection and the `cmd.exe` fallback
  display.
- Creating multiple windows, closing them individually and all at once,
  moving focus between windows, and hiding and restoring all at once are
  verified by automated regression.
- Synchronization of a `window-show-tab-bar` config reload across multiple
  windows is verified by automated regression. Other GUI and surface settings
  are verified item by item.

Completion criteria:

- Changes to `%LOCALAPPDATA%\ghostty\config.ghostty` are correctly applied
  on restart or reload.
- Multiple windows can be closed safely, individually and all at once.
- Maximize, fullscreen, decorations, title, and focus can be operated.

### Phase 4: Split Panes

Status: **Done**

Implemented:

- Horizontal and vertical splits
- Moving focus to a split target
- Resizing splits via key bindings
- Equalizing split sizes
- Split zoom
- Closing a split surface and transferring focus
- Independent split tree per tab

GUI issues after phase completion:

- Mouse dragging and hover display of dividers are handled in Phase 5, as
  originally categorized.
- Tests combining complex split trees with tab switching are handled in
  Phase 6.

Completion criteria:

- Create, move, resize, and close do not break in nested configurations of
  2 to 6 panes.
- The original split ratio and focus are restored after unzooming.
- Pane operations do not affect the split state of other tabs.

### Phase 5: Windows GUI Polish

Status: **Done**

Phase breakdown:

| Item | Progress | Status |
|---|---:|---|
| Native title bar | 100% | Native DPI tracking, dark mode, colors, sync with tab name, and high contrast implemented |
| Tab management foundation | 100% | Ownership structure and lifecycle implemented |
| Tab bar display | 100% | Basic rendering, state display, and overflow for many tabs supported |
| Tab operations | 100% | Select, close, add, rename, key/wheel navigation, and drag implemented |
| Split divider GUI | 100% | Dedicated rendering, hover, DPI and high contrast, drag, and minimum size constraints implemented |
| GUI state display | 100% | Focus, custom tab name, title, and split zoom state supported |
| Appearance and usability tuning | 100% | Divider display, tab bar DPI, system colors, and MSAA exposure of individual tabs implemented |

Implemented:

- `Window -> Tab -> Surface/SplitTree` ownership structure
- New tab, close tab, and moving to the previous/next/numbered/last tab
- Tab reorder action
- Per-tab split tree with focus retention
- Layout that shows only the active tab
- Tab title updates
- Native tab bar with tab names, close buttons, and a new tab button
- Deactivated owned-window approach that coexists with DirectComposition
- `auto`, `always`, and `never` for `window-show-tab-bar`
- Tab bar tracking of DPI, parent window movement, size, and visibility
- Adding, selecting, and closing tabs in the executable binary
- Tab reordering using the Windows drag threshold and mouse capture
- Retention of the active tab, focus, and split state during a drag
- Split divider hit testing that identifies the target in nested layouts
- DPI-tracking divider hit areas and horizontal/vertical resize cursors
- Drag resizing of split dividers using mouse capture
- Minimum pane size constraints based on cell dimensions and padding
- `ZOOM` indicator at the right end of the tab bar showing the active tab's
  split zoom state
- Even with `window-show-tab-bar=auto`, the tab bar is shown while zoomed
  to display the state
- Visible range and left/right scroll buttons for many tabs that keep a
  practical minimum width
- Automatic tracking that always keeps the selected tab within the visible
  range
- Previous/next navigation via the mouse wheel over the tab bar
- Tab drag reordering that can continue over the overflow scroll buttons
- Custom tab renaming via the existing `set_tab_title` and
  `prompt_tab_title` actions
- Native edit dialog opened by double-clicking a tab
- Priority rule that keeps a custom tab name for the tab's lifetime and
  reverts to the terminal title when left blank
- Synchronization of the active tab's custom name with the top-level window
  title
- Dedicated split divider window layered over DirectComposition that does not
  block the mouse
- Normal and hover divider colors blended from theme colors, with physical
  pixel width according to DPI
- System colors and a 2 logical px width under Windows high contrast
- Tab bar that uses the Windows window, text, and selection colors under
  high contrast
- Handling that removes the custom DWM title bar color when high contrast
  starts and returns it to system management
- Re-reading the high contrast state and reapplying the title bar on system
  color and theme changes
- Divider repositioning and redraw on system color and theme setting changes
- DPI tracking of tab bar height, padding, buttons, decorations, and the
  Segoe UI font
- Tab bar repositioning and redraw using the Per-Monitor V2 parent window
  DPI
- Exposure of the tab count, selected position, and selected title as the
  tab bar's accessible name
- Win32 accessibility event notifications on tab name, selection, and
  reorder changes
- Exposure of the tab list and individual tabs as MSAA page tab list and
  page tab elements
- Exposure of each tab's name, description, selection state, screen
  position, hit testing, and default action
- Connection of MSAA select and default action to the normal tab operation
  path for tab switching

Recent verification:

- 2026-09-22, blank-row context menu: Windows right-click skips automatic
  selection on rows made entirely of empty cells, spaces, or tabs. Word/link
  selection on text, existing selections, and the menu remain available;
  double-click behavior is unchanged. The focused unit run passed 77/77
  tests, including empty/space/tab rows, text elsewhere on the row, Japanese,
  and a combining mark on a space. A dedicated Debug build passed 128/128
  build steps. `scripts/test-windows-context-menu.ps1` reproduced the unwanted
  blank-row selection on the earlier `parity-d3d11` binary, then passed on
  `zig-out/blank-context/bin/ghostty.exe`. It uses SendInput with the machine's
  swapped-button setting, verifies Copy is disabled on unselected blank rows,
  checks the selected text via `search_selection` without using the clipboard,
  and confirms `alpha` word selection and preservation of `alpha beta` both
  inside that selection and on a separate blank row. Menu/selection PNGs were
  inspected; the test process exited with code 0. Result logs are
  `zig-out/logs/blank-context-{before,after}.log`, and the successful image
  session is `blank-context-20260922-210459-297`. This is controlled native
  input verification; user-operated mouse acceptance remains separate.
  The existing window-state regression also passed on the same Debug build
  with exit code 0 and no forced termination; see
  `zig-out/logs/blank-context-window-state.log`.

- 2026-09-22, Windows usability work after the upstream merge: the working
  tree adds ConPTY resize configuration, local native-drive OSC 7 cwd
  inheritance, per-pane native search, and system mouse pointer behavior.
  `scripts/test-windows-parity.ps1` exercises these features in dedicated
  processes; `-DisableCwdInheritance` checks the three opt-out settings.
  Win32-filtered tests with hooks passed 148, skipped 1, and failed none.
  Dedicated D3D11 and OpenGL Debug builds each passed 128/128 build steps.
  Both passed scrollback search (3 matches), Unicode search (2 matches),
  next/previous navigation, empty/no-match queries, query refocusing and
  reopening, per-tab visibility and query isolation, closing a split with
  an active search, eight resize cycles, subsequent shell input, OSC 22
  pointer changes, typing hide/motion restore, and window/tab/split cwd
  inheritance. D3D11 also passed with all three inheritance settings off.
  Remote-host and Unix-path reports preserved the last accepted native cwd.
  Each run exited with code 0, and the dedicated test applications did not
  remain running. D3D11/OpenGL search screenshots were inspected after fixing
  GDI control redirection and stale pixels on resizing the search bar.
  Final result logs are `zig-out/logs/parity-final-{d3d11,no-inherit,opengl}.log`;
  screenshot sessions are `parity-20260922-203350-007` (D3D11) and
  `parity-20260922-203407-322` (OpenGL). The existing D3D11 window-state
  regression also passed, including input, IME process-key suppression,
  startup grid, split focus, config reload, multiple windows, window states,
  and clean exit; its log is `zig-out/logs/parity-window-state.log`. All four
  monitors in that run were 96 DPI, so it is not mixed-DPI evidence.
  Physical IME composition in the search edit and mixed-DPI presentation
  remain acceptance work. WSL/MSYS path translation, PowerShell prompt
  injection, and link URL tooltips are not implemented by this change.

- 2026-09-14: Executed new tab, select first tab, and close first tab in
  sequence.
- Verified the native surface count changes `1 -> 2 -> 1`.
- Verified the displayed surface switches to the selected target after tab
  selection.
- 2026-09-14: In a 3-tab layout, dragged the first tab to the end and
  verified it remains active after reordering.
- Selected the first tab after reordering and verified the former second tab
  is displayed.
- 2026-09-14: Created a right split in the executable binary and dragged the
  divider 80px; verified the left pane width changes `601 -> 681px`.
- 2026-09-14: Enabled split zoom in a 1-tab layout and verified `ZOOM` appears
  at the right end of the tab bar without overlapping the tab name, close
  button, or add button.
- 2026-09-14: Triggered overflow display with a 14-tab layout and verified
  the left/right scroll buttons, the selected tab, and the add button do not
  overlap.
- Verified the active surface switches to the next target with the left
  scroll button and with the mouse wheel, respectively.
- 2026-09-14: Double-clicked a tab to set the custom name `Windows tab` and
  verified the tab's effective name and the top-level window title are
  synchronized.
- Confirmed with an empty edit field and verified the custom name is cleared
  and the terminal title reverts to `Ghostty`.
- 2026-09-14: Verified with the 96 DPI executable binary that a 1px split
  divider is created and changes from the normal color `0x4C4C4C` to the
  hover color `0xA5A5A5`.
- Dragged the same divider 60px and verified the divider window and the pane
  boundary move 60px.
- 2026-09-15: Moved the Release executable window across four monitors
  mixing 96 DPI and 120 DPI and verified with the automated regression
  script that the tab bar height switches between 32px and 40px, that the
  DPI of the parent matches that of the tab bar and split dividers, and that
  the split dividers track the content area.
- Verified by unit test that at 120, 144, and 192 DPI the tab bar height is
  40, 48, and 64px and the font height is 15, 18, and 24px.
- 2026-09-14: Verified in the executable binary's default key binding list
  that shortcuts for adding, closing, navigating, and reordering tabs are
  registered.
- Executed each action from temporary F5 to F9 bindings and verified the tab
  count, selected position, and reordered position are reflected in the
  accessible name in order.
- Verified in the executable binary that a name of the form
  `Ghostty tabs. 1 tab. Active tab 1: ...` can be obtained from MSAA
  `OBJID_CLIENT`.
- 2026-09-14: Retrieved a 2-tab layout as MSAA child count 2, list role 60,
  and tab role 37, and verified the individual names, the `selectable` and
  `selected` states, and selection value 2.
- Executed the MSAA default action on the first tab and verified the
  selection value changes `2 -> 1`.
- Retrieved individual tab information through both the IAccessible vtable
  path and the IDispatch path.
- Added MSAA regression tests that verify child ID ranges, selected and
  offscreen states, and first/last/previous/next navigation using pure
  functions shared with the implementation.
- Verified by unit test that the high contrast tab bar palette uses only
  system colors and no configured colors, and that the title bar reverts to
  the DWM default color.

Key commits:

- `59f3ff822` `win32: prepare native split windowing`
- `571e4d2c4` `win32: enable native terminal splits`
- `5ec0d2b05` `win32: complete split controls and backdrop effects`
- `7f698b54b` `win32: add native tab management and tab bar`

Follow-up work is tracked as issues:

- [#4](https://github.com/fukuyori/gooztty/issues/4): right-click does not open a context menu (fixed for `1.3.2-windows.6`)
- [#6](https://github.com/fukuyori/gooztty/issues/6): verify the GUI with high contrast enabled (verified 2026-10-14; closed)
- [#5](https://github.com/fukuyori/gooztty/issues/5): verify the GUI at 144 and 192 DPI on real hardware (owner-reported 2026-10-18; closed)
- [#7](https://github.com/fukuyori/gooztty/issues/7): verify tab accessibility with a screen reader (owner-reported 2026-10-18; closed)
- [#8](https://github.com/fukuyori/gooztty/issues/8): verify rendering and input after a real sleep and resume (confirmed by the owner on 2026-10-17; closed)

Completion criteria:

- Tabs can be created, selected, moved, and closed via both key bindings and
  GUI operations.
- The pane layout within a tab is retained after switching tabs.
- The close button and the active tab remain reachable with many tabs.
- Split dividers can be identified with the mouse and dragged to resize.
- Main GUI states such as split zoom can be identified on screen.
- The tab bar does not linger, disappear, or shift position on window
  movement or state changes.
- A tab bar failure does not make Ghostty itself unable to start.

### Phase 6: Release Quality

Status: **Done** (preview build `1.3.2-windows.6`)

Implemented:

- Release build script for PowerShell `scripts/build-release.ps1`
- Basic Debug/Release build paths
- Windows production-readiness roadmap and verification matrix
- Windows build features, build instructions, and six-phase overview at the
  top of the README
- User guide summarizing the Windows build's build steps, config path,
  default keys, and known limitations
- Diagnostic launch script that saves standard output, standard error, and
  the exit code even under the GUI subsystem
- Window state regression script that, in a dedicated process with a
  temporary config, checks character input and command execution, config
  reload, creation/movement/hide-all/restore/individual close/close-all of
  multiple windows, config reload synchronization across multiple windows,
  Windows shell eligibility, mixed DPI monitor movement, tab bar and split
  divider tracking, maximize, minimize, restore, and clean exit
- Soak test script that runs the window state regression repeatedly by
  iteration count or duration, optionally adds consecutive GPU recreation
  and controlled power resume to each iteration, and incrementally saves
  results and log paths to JSON
- Manual acceptance test script that guides the user through Alt+Tab,
  taskbar, snap, and multi-window Windows shell manual operations, and
  through real-hardware sleep resume only when explicitly selected, and
  incrementally saves pass/fail, environment, and logs to JSON. Sleep resume
  also automatically cross-checks the power notifications and renderer
  recovery counts in the diagnostic log
- Handling that loads the multi-resolution Ghostty icon embedded in the
  executable at the system large and small sizes and sets it on the
  top-level window class. If the resource is missing, a warning is logged
  and startup continues with the Windows default icon
- Verification of the Release artifact's PE format, CPU architecture, GUI
  subsystem, embedded icon, and required resources
- Consistency check of the Release artifact's CLI version, Windows file
  version, product version, and Debug flag
- Handling that, on a D3D11 present failure, distinguishes DXGI device
  removed, hung, reset, and driver internal error, and records the present
  HRESULT and the result of `GetDeviceRemovedReason` in the diagnostic log
- Handling that, after device lost detection, recreates the D3D11 device,
  DirectComposition, shaders, swap chain, and image resources on the
  renderer thread and resumes rendering while keeping the existing terminal
  session
- Power resume handling that records a Windows suspend and, on the first
  resume notification, recreates the D3D11 renderers of all windows, all
  tabs, and all panes exactly once
- Controlled regression test that triggers the above resource recreation
  without causing a physical GPU failure and checks recovery completion and
  command execution in the same terminal session, once or a specified
  number of consecutive times
- Finite retry handling that, when GPU resource reinitialization fails,
  retries up to 6 times per cycle with renderer thread timer waits of 100ms,
  250ms, 1 second, 2 seconds, and 5 seconds, notifies the app when all
  attempts fail, and restarts for up to 3 cycles. After the final failure it
  stays in a rendering-stopped state, leaves a diagnostic log, and resumes
  on power resume
- Detection handling that, when frame preparation other than `Present`
  (buffer writes, texture uploads, target creation) fails, also queries the
  device removed reason and starts recovery if the device is lost
- Path that posts core wakeups to a message-only window so core mailbox
  processing does not stall during modal loops
- Close handling that suppresses duplicate close requests for the same
  surface and checks that a posted pointer is still alive before
  dereferencing it
- Fallback that continues window creation and runs without a tab bar even
  if tab bar creation fails
- Handling that keeps the active tab and focus when a split in a background
  tab is closed
- Handling that shows the same confirmation dialog as `close_all_windows`
  once for the `quit` action when there are running processes
- Handling that launches the regression and acceptance scripts with
  `--config-default-files=false` to isolate them from the user's config
- Compilation of the terminfo database on Windows with `tic` when it is
  available, installed next to the terminfo source so that programs reading
  terminfo can resolve `xterm-ghostty`
- Registration of that compiled entry in the running user's
  `%USERPROFILE%\.terminfo\78` at startup, which is where the ncurses in Git
  for Windows finds it from a working directory on any drive. An entry
  already in place is never replaced, and the copy goes through a temporary
  file and a move that refuses to overwrite
- Layout-independent key input handling that determines the physical key
  from the scan code and the core's key code table and obtains the
  unmodified character of the current layout with `ToUnicodeEx`. Only
  messages without a scan code fall back to the virtual key table.
  Keyboard messages carrying `VK_PROCESSKEY` are handed to the IME instead
  of the terminal, so keys consumed while composing do not reach the shell
- Consumption of Shift in `WM_CHAR` text events, alongside existing AltGr
  handling, so Kitty keyboard disambiguation mode preserves generated
  characters. The owner confirmed Shift input in antigravity on 2026-09-17.
- Classification of the numpad digit and operator virtual keys as text keys,
  so a numpad keystroke is sent once as one key event carrying its
  `WM_CHAR` text instead of twice. The owner confirmed numpad input on
  2026-09-17.
- Handling that restricts test hooks (`GHOSTTY_TEST_DEVICE_RECOVERY`,
  `WM_USER+3/+4`, controlled failure injection) to builds with
  `-Dwin32-test-hooks=true`, with regression scripts querying hook
  availability right after startup
- In-process cache of compiled HLSL bytecode. Eliminates recompilation on
  device recovery
- Removal of the redundant `Flush` before `Present`
- Inclusion of the `src/build/WindowsVersionResource.zig` unit tests in
  `zig build test`
- Version numbering rule `X.Y.Z-windows.N` for Windows previews, with the
  sequence number `N` reflected in the fourth element of the Windows numeric
  version. The Release script checks consistency between the numeric and
  string versions
- Inno Setup script `dist/windows/ghostty.iss` and creation script
  `scripts/build-installer.ps1`. Copies the Release tree, checks the
  version, and offers per-user or all-users installation, a Start menu
  entry, an optional desktop icon and `PATH` addition, and English and
  Japanese wizards. `-Sign` applies SHA-256 Authenticode signatures and
  timestamps to the executable, installer, and uninstaller
- `docs/version-update-checklist.md`, which separates the version
  information paths and update conditions for Ghostty itself, libghostty-vt,
  and the source tarball
- Windows resource handling that generates the Windows numeric version,
  `FileVersion`, `ProductVersion`, and Debug flag from Ghostty's Semantic
  Version

Recent verification:

- 2026-09-22: Upstream integration through `bd1c82bc5`, verified on dedicated
  Debug builds with Win32 test hooks under `zig-out/upstream-merge-d3d11`
  and `zig-out/upstream-merge-opengl`. Both builds passed 128/128 build steps
  and report the Win32 runtime, IOCP, and their respective D3D11/OpenGL
  renderer. The Win32-filtered hook tests passed. The full
  `zig build test -Dwin32-test-hooks=true` run passed 3864 tests, skipped 62,
  and failed none (3926 total, including the build-helper tests); the main
  test runner took about seven minutes after compilation. The libghostty-vt
  resize test command passed 451/451 tests across its two runners.
  Both renderers passed the window-state regression and 70-batch renderer
  wakeup test; captured images were inspected and showed the final batch and
  responsive prompt. Both exited with code 0 without forced termination.
  D3D11 additionally passed three controlled GPU rebuilds with two injected
  failures per surface and the controlled suspend/resume checks, including
  recovery of all three surfaces. Its 20-run soak passed 20/20 in 119.6 seconds,
  with no failed or non-graceful runs and no leftover test applications;
  the summary is `zig-out/logs/upstream-merge-soak.json`. Logs are in
  `zig-out/logs/upstream-merge-*.log`; the D3D11 and OpenGL screenshot sessions
  are `window-state-20260922-193327-281-ec111a01` and
  `window-state-20260922-193435-860-66aa666c` respectively.
  This is integration validation, not a ReleaseFast build or signed release.
  All four monitors were at 96 DPI; mixed DPI, physical GPU loss/sleep, and
  manual IME composition were not tested in this run.

- Executed a nonexistent CLI action and obtained exit code 1 and the
  pre-initialization error message from the standard error log.
- Executed `+list-keybinds --default` and obtained exit code 0, the CLI
  output, and the `GHOSTTY_LOG` startup information from the standard output
  and standard error logs, respectively.
- 2026-09-14: All 109 build steps of the ReleaseFast, baseline CPU build
  succeeded.
- Verified the Release executable as `PE32+`, `x64`, and `WindowsGui`, and
  confirmed 7 shell integration files, 607 theme files, and a size of
  26341376 bytes.
- The Release executable's `--version` and `+list-keybinds --default`
  completed with exit code 0. The Authenticode signature is `NotSigned`.
- Verified that in the Debug build the CLI, `FileVersion`, and
  `ProductVersion` are `1.3.2-windows-+4a8fa7933`, the numeric version is
  `1.3.2.0`, and `IsDebug` is True.
- Verified that in a ReleaseFast build with `-Dversion-string=1.3.2`, the
  CLI and Windows string versions are `1.3.2`, the numeric version is
  `1.3.2.0`, and `IsDebug` is False.
- 2026-09-15: In a dedicated Release process, verified in sequence the
  normal state `1220x955`, maximized `2528x1456`, minimized, return to the
  previous maximized state, and restore to the normal state `1220x955`. The
  exit code after `WM_CLOSE` was 0 and no forced termination was needed.
- In the same dedicated process, verified top-level style `0x16CF0000`,
  extended style `0x00200100`, no owner window, root match, and DWM not
  cloaked. Structural eligibility for snap, Alt+Tab, and the taskbar was
  True in every case.
- 2026-09-15: Automatically moved a dedicated Release window across four
  monitors. The tab bar height was 32px on the three 96 DPI screens and
  40px on the one 120 DPI screen; verified the DPI match between the parent
  and the tab bar and split dividers, the ownership relation, width and
  origin, and tracking of the content area. The initial rectangle was
  restored after the test.
- Fixed a PTY read stop race detected in the exit test with split panes and
  verified exit code 0 with no forced termination across 3 iterations of
  the Debug build and in the ReleaseFast build.
- 2026-09-15: Had the Release executable load a temporary config created
  inside the repository, changed `window-show-tab-bar` through
  `always -> never -> always`, and ran a config reload each time. Verified
  the tab bar hides and reappears, and the subsequent mixed DPI, split, and
  exit tests succeeded across 3 iterations. The temporary config was
  deleted after each test.
- 2026-09-15: Sent a string and Enter to the Release executable's dedicated
  `cmd.exe` terminal and verified that a temporary marker inside the
  repository is created with the expected content. This exercised the path
  from terminal input through ConPTY to command execution in the shell; the
  temporary marker was deleted after the test.
- 2026-09-15: Created a second top-level window in the same Release process
  and verified shell eligibility. After closing only the second window with
  `WM_CLOSE`, the original window and the process survived, and after
  recreating it, `close_all_windows` terminated all windows and the process
  with exit code 0.
- 2026-09-15: Verified that `goto_window:next` moves from the original
  window to the second and the next operation cycles back to the original.
  Also verified that `toggle_visibility` hides both windows at once and
  running it again restores both.
- 2026-09-15: With two windows open, reloaded `window-show-tab-bar` through
  `always -> never -> always` and verified both tab bars hide and reappear
  in sync, and verified the ownership relation, position, and DPI after
  restoration.
- 2026-09-15: Ran the soak test script in fixed-count mode for 2 iterations
  and in duration mode for 1 iteration; config synchronization, window
  movement, visibility toggling, and clean exit succeeded in all 3 runs.
  Also verified that each iteration's results and log paths can be reloaded
  from the JSON. In an isolated test specifying a nonexistent executable,
  verified the failure count, error details, and incomplete state are saved
  to JSON.
- 2026-09-15: Ran the iterative soak baseline test of the Release executable
  20 times without waits, and all 20 independent processes completed with
  exit code 0. All records for config synchronization, window movement,
  visibility toggling, and clean exit succeeded, the 40 individual logs
  contained no known anomaly terms, and there were no leftover temporary
  files. Elapsed time was 40.054 seconds.
- 2026-09-15: Checked the list display and interactive recording path of the
  Windows shell manual acceptance test. In a control flow test with all 6
  items skipped, verified the distinction between completed and failed,
  JSON recording, the diagnostic log, normal exit, and temporary config
  deletion. When aborting at the first item, also verified the incomplete
  state and reason are saved, the process exits, and the temporary config is
  deleted. These are not pass confirmations of the shell manual operations.
- 2026-09-15: In manual operation on Windows 11, minimize/restore/focus from
  the taskbar, left/right snap, snap layouts, Alt+Tab and taskbar selection
  with 2 windows, and individual/all close from the taskbar preview passed.
  In Alt+Tab the window was shown and selectable, but the icon was not the
  Ghostty-specific one, so the overall result was recorded as 5 items passed
  and 1 item failed. There was no forced termination, log anomaly, or
  leftover temporary file.
- 2026-09-15: Fixed the issue where the large and small icons of the
  top-level window class were not set. The 110-item ReleaseFast build, the
  full window regression including the class icons, and a standalone visual
  retest of Alt+Tab succeeded. The manual acceptance test now also supports
  specifying items. In the first 3-iteration run, the existing window cycle
  wait timed out once, but the subsequent standalone run and a second
  3-iteration run all succeeded, so it was included in subsequent iterative
  verification.
- 2026-09-15: Ran a further 20 iterations on the icon-fixed Release, and all
  20 independent processes succeeded in 37.661 seconds. The window cycle
  timeout did not recur, and there were no problems with the records of all
  features, the 40 logs, exit handling, or temporary file deletion.
- 2026-09-15: Added embedded icon verification to the Release build script.
  The 110 ReleaseFast build steps succeeded, and 1 icon group and
  extractable large and small icons were confirmed in the artifact.
- 2026-09-15: Extended the D3D11 `Present` error diagnostics so that DXGI
  device lost HRESULTs and the device removed reason are distinguished and
  recorded. Completed unit tests for the error classification.
- 2026-09-15: Implemented automatic recreation of D3D11, DirectComposition,
  and renderer-owned GPU resources. Ran controlled recovery 20 consecutive
  times in the same terminal session of a dedicated Release process and
  verified 20 starts, 20 completions, 0 failures, and 0 known log anomalies.
  Also verified command execution after each recovery, the subsequent full
  window regression, exit code 0, and no forced termination. The normal
  regression with test hooks disabled also succeeded. Recovery from an actual
  GPU device lost or driver failure has not yet been verified.
- 2026-09-15: Implemented a path that handles `WM_POWERBROADCAST` suspend and
  resume notifications and recreates all D3D11 renderers on resume. Sent
  controlled notifications to a dedicated Release process; after recovering
  a single surface, all 3 surfaces of a split window and a separate window
  were recovered simultaneously. Re-execution due to duplicate resume
  notifications was suppressed; in total, verified 2 suspend detections, 2
  resume detections, 4 GPU recreation starts and 4 completions, 0 failures,
  terminal session retention, the full window regression, and clean exit.
  The OpenGL-compatible ReleaseFast build and the normal GUI regression also
  succeeded. A test that actually puts the PC to sleep has not yet been
  done.
- 2026-09-15: Added an explicitly selectable `power-resume` to the manual
  acceptance test. It is not included in the normal 6 items; after
  execution, the suspend/resume notifications, planned recovery count,
  completion count, and failure count are automatically cross-checked from
  the diagnostic log and saved to JSON. It is verified that the item list and
  the default 6 items are unchanged, but a pass/fail record from real
  hardware sleep has not been made.
- 2026-09-15: Made it possible to enable a GPU recreation count and
  controlled power resume from the soak test. Ran 20 independent processes
  on the Release build: all 20 succeeded, 0 failed processes, 0 invalid JSON
  records, 0 leftover temporary files. All 100 GPU resource recreations (5
  per process) completed, with 0 recovery failures, in 59.004 seconds.
- 2026-09-15: Fixed the issue where window class registration failed in the
  unit test executable, which has no icon resource. Icon loading is now a
  warning rather than a fatal error and continues with the default icon.
  Added a unit test for the fallback.
- 2026-09-15: On the current tree after the icon fix, passed the 138 Win32
  unit tests, the Debug build, and diff check, and ran the regression once
  with the Debug executable through 2 GPU recreations with 1 controlled
  failure, controlled power resume for a single surface and all 3 surfaces,
  4-monitor movement, multiple windows, and clean exit. Exit code 0, no
  forced termination, no leftover temporary files.
- 2026-09-22: Published `v1.3.2-windows.11`, source commit `969d637e3`,
  with the signed x64 installer as the latest GitHub Release. Re-downloaded
  the published installer and verified its timestamped Authenticode signature
  is Valid and its SHA-256 is
  `42df813be2f2bee2c511ad7a94b3345eef4fe818c3155ecc25b3680aae0d9fb8`.
  The source tag stays on the release commit; this publication record is a
  subsequent documentation-only update.
- 2026-09-26: Prepared the `1.3.2-windows.12` ReleaseFast/baseline
  distribution (128/128 build steps, version `1.3.2-windows.12`, numeric
  `1.3.2.12`, PE32+ x64 WindowsGui, `IsDebug` False). The unsigned executable
  is 26,484,736 bytes with SHA-256
  `53F5443CBFBA60EF8E325D0D07A80D456CA92EE10030499851D6EC7B0E130F68`.
  The final distribution passed the combined F1/F2 native regression with
  exit code 0 and no forced termination, and its palette and single/split
  scrollbar screenshots were inspected. It then passed 20/20 soak iterations
  with zero failures in 119.596 seconds. The signed x64 installer is
  17,826,288 bytes with SHA-256
  `2C76382B9E5B0FD85D9C79EB0388A5C6AF7F71E46EAB7EB33DDF803726C5AC20`;
  the installer, staged executable, and uninstaller signatures are Valid, and
  the installer and executable are timestamped. An installed-device upgrade
  from `.11` to `.12` returned 0 and the registered and executable versions,
  bundled ConPTY files, and signatures were verified. The first installed
  combined regression timed out measuring the history-limit scrollbar thumb;
  an unchanged rerun passed with exit code 0, no forced termination, and
  normal inspected screenshots. Silent uninstallation returned 0, removed
  the installation directory and registry entry, preserved the user config,
  and left no Ghostty process. Reinstallation returned 0 and restored the
  signed `.12` executable.
- 2026-09-26: Published `v1.3.2-windows.12`, source commit `0327dbce1`,
  as the latest GitHub Release with the signed x64 installer. Re-downloaded
  the published asset and verified its 17,826,288-byte size and SHA-256
  `2C76382B9E5B0FD85D9C79EB0388A5C6AF7F71E46EAB7EB33DDF803726C5AC20`
  match the local artifact and its timestamped Authenticode signature remains
  Valid. The source tag stays on the release commit; this publication record
  is a subsequent documentation-only update.
- 2026-09-22: Prepared the `1.3.2-windows.11` ReleaseFast/baseline build
  (128/128 build steps, version `1.3.2-windows.11`, numeric `1.3.2.11`,
  Win32/D3D11/IOCP, `IsDebug` False). Win32-filtered Debug tests with hooks
  passed 149, skipped 1, and failed none; the earlier 148-pass record is
  retained as a separate run before the blank-row test was added.
  Distribution checks passed search, cwd inheritance with all three settings
  enabled and disabled, cursor shape/visibility, resize/input continuity,
  blank-row menus and existing selections, and window state. Screenshots
  were inspected. The first cursor check timed out; diagnostic reruns passed
  without changing the product binary, and its cause remains unestablished.
  The first soak found 29 retained reproduction directories in the cleanup
  area. Both new scripts now retain inputs under `zig-out/test-fixtures`;
  the existing evidence was preserved there. The next soak passed 17 runs,
  then timed out reading startup rows on run 18. Grid-process stdout/stderr,
  failure screenshots, and marker files are now retained separately. After
  correcting the diagnostic script's hidden-window wait, the final soak
  passed 20/20 in 119.3 seconds, with all graceful exits and no leftover
  temporary-state entries or Ghostty processes. This does not establish
  the earlier timeout as fixed. See `zig-out/logs/windows11-unit.log`,
  `windows11-parity-{diagnostic,no-inherit,final}.log`,
  `windows11-context-menu-final.log`, `windows11-window-state.log`, and
  `windows11-soak-{grid-timeout,diagnostic,final}.json` in the same directory.
  The signed installer is 17,807,728 bytes; it and the staged executable
  have Valid timestamped signatures. Inno Setup signed the uninstaller.
  The signed staged executable also passed `--version` and window-state
  regression with exit code 0 and no forced termination; see
  `windows11-signed-window-state.log`.
  See `windows11-installer.log` and `windows11-artifacts.json`. Installation,
  upgrade, and uninstallation were not rerun. Physical search IME and mixed
  DPI remain unverified (all four monitors were 96 DPI); GPU/power hooks
  were not exercised on this distribution build.
- 2026-09-20: Verified `1.3.2-windows.10` on the ReleaseFast build. The
  executable and the installed copy both report `1.3.2-windows.10`, with
  numeric version 1.3.2.10 and `IsDebug` False. `ghostty.exe` is a GUI
  subsystem application, so PowerShell prints its `--version` output only
  when it is piped, as the README says. The window-state regression passed on
  the distribution build: terminal input, IME process keys, the startup grid,
  split pane click focus, config reload, multiple windows, shell eligibility,
  four monitors, and maximize, minimize, and restore, with exit code 0 and no
  forced termination. A 20-iteration soak run passed 20 of 20 in 115.4
  seconds with no failures, no non-graceful exits, and no recorded errors.
  The owner built the signed installer, whose signature and staged executable
  signature are both Valid. The four monitors are all at 96 DPI, so this is
  not a mixed-DPI check, and GPU resource re-creation and power resume were
  not included because they need a `-Dwin32-test-hooks=true` build.
- 2026-09-20, after the tag: Fixed the temporary directory the new terminfo
  unit tests left behind. Checking the soak run for leftover temporary files
  turned it up: the tests created a random directory under a fixed parent,
  `%TEMP%\ghostty-terminfo-test`, and deleted only the child, so the parent
  stayed. They now use a single directory that deletion takes with it. After
  the change `zig build test` passed 3840 of 3902 with 62 skipped and 0
  failures, the same counts as before it, and `%TEMP%` held no
  `ghostty-terminfo-test*` directory. This touches a helper called only from
  the tests, so the build distributed as `1.3.2-windows.10` is unaffected,
  the tag was left where it is, and the release notes record only the
  distribution build's verification.
- 2026-09-19: Fixed `'xterm-ghostty': unknown terminal type.` still appearing
  outside the install drive, and corrected what the 2026-09-15 entry below
  says about the cause. The ncurses in Git for Windows does accept the
  Windows-style path Ghostty puts in `TERMINFO`, but only from a working
  directory on the drive Ghostty is installed on. Measured with ncurses 6.6
  from both PowerShell and Git Bash: `tput longname` reported `Ghostty` from
  `C:\Users\<user>` and `unknown terminal` from `D:\home\source\zig\ghostty`,
  both for the mixed-separator value Ghostty exports and for an
  all-backslash one, while a POSIX `/c/...` path resolved from either. Only
  the dependence on the current drive is measured; dropping the drive letter
  and taking the rest from the root of the current drive would explain it but
  is not confirmed. Ghostty now copies its compiled entry to
  `%USERPROFILE%\.terminfo\78\xterm-ghostty` before starting the child
  process, which ncurses searches whatever `TERMINFO` holds
  (`src/os/terminfo.zig`); `78` is the hex form of `x` and an entry in `x\`
  is not read. It never replaces what is already there, writes through a
  temporary file beside the destination and moves it with `MoveFileExW`
  without `MOVEFILE_REPLACE_EXISTING`, and never stops startup on failure.
  The installer was deliberately left alone: Inno Setup documents that
  user-level files must not be written from an administrative install mode
  installer, and a machine-wide install runs as whoever elevated it, not as
  the people who will run Ghostty. Verified on a debug build launched from
  `D:`: with nothing registered the entry appeared with the same SHA-256 as
  the shipped file and no temporary file left behind, after which
  `tput longname` and `tput colors` reported `Ghostty` and `256` both with
  the exported `TERMINFO` and with none; with a sentinel already in place it
  was untouched. Three unit tests cover the empty, occupied, and
  leftover-temporary-file cases, and the unit tests passed 3840 of 3902 with
  62 skipped and 0 failures. WezTerm was examined for prior art and has none:
  its default `TERM` is `xterm-256color`, it sets no `TERMINFO`, ships no
  terminfo in its Windows installer, and never writes `~/.terminfo`. Not
  covered: Cygwin, a standalone MSYS2, and a `HOME` pointed elsewhere, which
  keep the home directory outside the Windows profile and still need the
  one-time `tic`.
- 2026-09-16: Added the right-click context menu (#4) and prepared
  `1.3.2-windows.6`. The core already selected the word under a right press
  and left the press unconsumed for the runtime to show a menu, which the
  Windows runtime ignored. The runtime now remembers an unconsumed right
  press and opens a native popup menu on release. The first attempt never
  opened: a debug log showed the pending flag set on press and cleared by
  release, because releasing mouse capture sends `WM_CAPTURECHANGED`
  synchronously and its handler cleared the flag; it now clears only when
  capture is lost with a button still down. With the debug executable, a
  posted right-click opened the menu, Escape closed it, Split then Split
  Right took the window from 1 pane to 2, and with mouse reporting turned on
  (`mouse_event` normal) the press was consumed and no menu opened. The
  ReleaseFast build reports `1.3.2-windows.6`, numeric version 1.3.2.6, and
  `IsDebug` False, repeats both menu results, and the unit tests passed 3838
  of 3900 with 62 skipped and 0 failures. The window-state regression passed
  on the distribution build and on the test-hook build with 2 controlled GPU
  recovery failures and power resume, and a 20-iteration soak run completed
  20 of 20 in 131.4 seconds with no failures. The installer script and the
  menu with a real mouse were confirmed on real hardware.
- 2026-09-16: Found and fixed why splitting a pane emptied it, and prepared
  `1.3.2-windows.5`. On `1.3.2-windows.4`, a split followed by a click back
  into the original pane showed nothing but the cursor, while the in-box host
  kept the text. Recording the bytes each host sent showed the OpenConsole
  host clearing lines with literal spaces (62 runs up to the full 140 columns,
  no erase sequences) and sending nothing at all on resize. Logging the resize
  showed the cause in Ghostty: narrowing from 140 to 69 columns took the
  screen from 30 rows to 90 and the cursor to row 0, because reflow kept the
  spaces as content and wrapped each row into three. Ruled out along the way:
  the `CreatePseudoConsole` flags (0x0, 0x1, 0x2, and 0x7 all emptied the
  pane), prompt clearing on resize (it ran but cleared nothing, as the shell
  emits no OSC 133 marks), and an intermediate tiny size (there was none).
  After the fix a split keeps the command and its output, a regression test
  fails without it, and the unit tests passed 3837 of 3899 with 62 skipped and
  0 failures. The window-state regression passed on the distribution build
  and on the test-hook build with 2 controlled GPU recovery failures and
  power resume, a 20-iteration soak run completed 20 of 20 in 133.0 seconds
  with no failures, and the installer script built a payload carrying the
  ConPTY pair. The right-aligned prompt still wraps its last character onto a
  new row when the pane narrows, on either host: it is real content out to the
  old right edge, and the shell does not redraw it.
- 2026-09-16: Found and fixed why programs could not draw images, and
  prepared `1.3.2-windows.4`. Two unrelated faults hid each other. Driving
  `CreatePseudoConsole` directly on Windows 11 26200 showed the ConPTY in
  `kernel32.dll` passing text and OSC but discarding APC, at flags 0, and
  the OpenConsole host passing all three, at flags 0, 0x7, and 0xF: it is
  the host, not the flags, and `PSEUDOCONSOLE_PASSTHROUGH_MODE` is in no
  Windows SDK header and changed nothing. With the OpenConsole host loaded
  from beside the executable, DA1 came back as Ghostty's `ESC [ ?62;22;52 c`
  rather than the in-box host's `ESC [ ?61;...c`, `ESC [ 16 t` reported the
  cell size, and the Kitty graphics query was answered. Images still did
  not appear: the D3D11 image vertex shader passed `z = 1.0` to a
  projection that negates z, so every quad sat at clip `z = -1` and was
  clipped away, with the placement built, the texture ready, and the draw
  call issued every frame and nothing logged. After both fixes,
  `terminal-browser` rendered a page in a ReleaseFast build.
  `scripts/build-release.ps1` and `scripts/build-installer.ps1` both
  succeeded, and the installer payload contained `bin\conpty.dll`,
  `bin\OpenConsole.exe`, and `THIRD-PARTY-NOTICES.md`. The window-state
  regression passed on the distribution build, and on the test-hook build
  with 2 controlled GPU recovery failures and power resume. A 20-iteration
  soak run completed 20 of 20 in 141.9 seconds with no failures. The unit
  tests passed 3835 of 3897 with 62 skipped and 0 failures across 77 build
  steps. `--version` and `+list-keybinds --default` returned exit code 0.
- 2026-09-16: Released the preview build `1.3.2-windows.3`. Built the
  distribution and `-TestHooks` ReleaseFast binaries with
  `-Dversion-string=1.3.2-windows.3` and confirmed `FileVersion`
  `1.3.2-windows.3`, numeric version `1.3.2.3`, `IsDebug` False, and a
  compiled terminfo database in both. The distribution build passed the full
  window-state regression including the IME, split focus, and startup grid
  phases, and `--version` and `+list-keybinds --default` returned exit code 0.
  The test-hook build passed the same regression plus 2 controlled GPU
  recovery failures and power resume across 3 surfaces, and a 20-iteration
  soak run completed 20 of 20 in 115.0 seconds with no failures and no
  leftover temporary files. The Win32, D3D11, and build helper unit tests
  passed.
- 2026-09-16: Investigated the reported imbalance between Latin and Japanese
  text and found the font size adjustment working as designed. Instrumented
  the fallback load path and measured, at `font-size = 12`: the primary face
  reports 1 em = 16.00 px and a cell width of 9.000 px; it has no ideograph,
  so `ic_width` is null and the estimator `min(asciiHeight, 2 x cell_width)`
  yields 18.000 px; the fallback face reports a real `ic_width` of 16.00 px,
  giving a factor of 1.1250, after which the face is 13.5 pt with an
  ideograph width of 18.00 px, exactly two cells. The instrumentation was
  removed after the measurement. Three separate problems were found instead:
  the configured `font-family` was `Moralerspace Neon Regular`, which is a
  style name rather than a family name and therefore matched nothing, and
  Ghostty silently used a different face without a warning in the diagnostic
  log; the automatic fallback on Windows takes the first font file in
  `%SYSTEMROOT%\Fonts` and then `%LOCALAPPDATA%\Microsoft\Windows\Fonts`
  that contains the codepoint, with no regard for monospacing, language, or
  pairing, because there is no equivalent of the CoreText
  `CTFontCreateForString` path used on macOS; and the size adjustment applies
  to automatic fallbacks but never to a face named in `font-family`
  (`src/font/SharedGridSet.zig`), with no setting to change either side. The
  asymmetry is upstream behavior and is left as is. The findings are
  documented in the "Fonts" section of `docs/windows.md` and tracked as
  issues 1 (silent substitution), 2 (first-match fallback), and 3 (the size
  adjustment asymmetry).
- 2026-09-15: Fixed keyboard focus not following a click into another split
  pane. Surfaces are `WS_CHILD` windows, which never take focus on their own,
  and `handleMouseButton` passed the event to the core without calling
  `SetFocus`. With a single pane the top-level `WM_SETFOCUS` handler always
  routed focus to the only surface, so the omission stayed hidden; after a
  split, the pane the split did not focus ignored every keystroke and looked
  unresponsive, while `goto_split` still worked. A press now focuses the
  surface under the cursor, and the existing `WM_SETFOCUS` handler updates the
  active tab and focused surface from there. Verified by measuring the focused
  window with `GetGUIThreadInfo`: before the fix a click on the other pane left
  focus on the split pane and typed text ran there; after it, focus and the
  typed command follow the click. Added a regression phase that clicks each
  pane in turn and requires focus to follow; it passed 3 consecutive runs and
  fails against the released 1.3.2-windows.2 build.
- 2026-09-15: Fixed `'xterm-ghostty': unknown terminal type.` reported by
  programs that read a terminfo database. Ghostty sets `TERM=xterm-ghostty`
  and points `TERMINFO` at the install tree, but the build skipped compiling
  the database on Windows (`if (os_tag == .windows) break :terminfo;` in
  `src/build/GhosttyResources.zig`), so only the source file was installed.
  Native Windows console programs ignore terminfo and were unaffected, which
  is why this went unnoticed. The build now compiles the database with `tic`
  when it can be found, searching the Git for Windows, MSYS2, and Cygwin
  locations in addition to `PATH`, and warns when it cannot. Verified that a
  clean build installs `67/ghostty` and `78/xterm-ghostty` next to the source,
  and that the compiled entry resolves. Separately, the ncurses build used by
  MSYS2 and Git Bash does not accept the Windows-style path Ghostty puts in
  `TERMINFO`; it does fall through to `~/.terminfo`, so a one-time
  `tic -x -o ~/.terminfo` there resolves the entry with `TERM` untouched,
  which was verified with a scratch home directory (`tput longname` reported
  `Ghostty` and `tput colors` reported 256). That step, and the equivalents
  for WSL and SSH, are documented in `docs/windows.md`. The Release build
  script now reports whether the compiled database is present and warns when
  it is missing.
- 2026-09-15: Finalized the preview build `1.3.2-windows.2` as a bug-fix
  release for `1.3.2-windows.1`. Built two ReleaseFast, baseline CPU binaries
  with `-Dversion-string=1.3.2-windows.2`, one for distribution and one with
  `-TestHooks`, and confirmed `FileVersion` `1.3.2-windows.2`, numeric version
  `1.3.2.2`, and `IsDebug` False. The distribution build passed the full
  window-state regression including the new IME and startup grid phases, and
  `--version` and `+list-keybinds --default` returned exit code 0. The
  test-hook build passed the same regression plus 2 controlled GPU recovery
  failures and power resume across 3 surfaces, and a 20-iteration soak run
  with GPU recreation and controlled power resume completed 20 of 20 in 110.7
  seconds with no failures and no leftover temporary files. The Win32, D3D11,
  and build helper unit tests passed. While running the soak, a pre-existing
  race in the regression script surfaced: the marker files are read while
  cmd.exe still holds them open, which raised a sharing violation. The marker
  waits now share a helper that treats that as "not ready yet".
- 2026-09-15: Fixed a bug where keys consumed by an IME also reached the
  terminal, so that during Japanese composition Enter inserted a newline and
  Backspace deleted already committed characters. Windows substitutes
  `VK_PROCESSKEY` for the virtual key of every keystroke an active IME
  consumes while leaving the physical scan code intact; because keys are
  resolved from the scan code, those messages produced real `.enter` and
  `.backspace` presses, and `shouldDispatchKeyPress` did not stop them
  because `VK_PROCESSKEY` is not a text virtual key. Printable keys produced
  no output because the apprt does not set `utf8`, so only control keys
  (Enter, Backspace, Tab, arrows, Escape) were visible. This was a
  regression from the scan code change in `eab11dfd5`: before it,
  `mapVirtualKey` returned `.unidentified` for `VK_PROCESSKEY` and the
  message was dropped. `WM_KEYDOWN`/`WM_KEYUP` now reject `VK_PROCESSKEY`
  and pass it to `DefWindowProc`. Verified by posting `VK_PROCESSKEY` with
  the real scan codes to a dedicated process: before the fix the Enter ran
  the pending command line and the Backspace turned `AB` into `A`; after the
  fix neither reaches the shell. Added a unit test and a regression phase
  that types a command, sends composition Enter and Backspace, and requires
  the shell output to be unchanged. The Release 1.3.2-windows.1 build fails
  that phase, and the fixed build passed it on 3 consecutive runs.
- 2026-09-15: Fixed a bug where the terminal grid and ConPTY remained at the
  default 800x600 equivalent right after startup. When `window-width` and
  `window-height` are set, the resize via `initial_size` during core
  initialization generates a `WM_SIZE` for the child window, but at that
  point `core_surface` is not yet set so `sizeCallback` is not called, and
  the relayout after initialization completes produces no notification
  because the rectangle is the same. Added a fix that synchronizes the size
  once right after the core is set, and verified that the reproduction steps
  that gave 26 rows before resize and 45 after on Release 1.3.2-windows.1
  now match in the fixed build. Added a phase to the regression script that
  launches a dedicated process with the tab bar hidden and `window-width`
  and `window-height` specified, and checks that the `mode con` row count
  right after startup matches the configured value 45 and does not change
  after a 1px resize. Verified 3 consecutive successes with the fixed Debug
  build and a failure with "26 rows" on the unfixed Release 1.3.2-windows.1.
  Because the bug is hidden by repositioning while the tab bar is shown, the
  check is performed with the tab bar hidden. Note that within roughly the
  first 100ms after startup, ConPTY has just been created at a provisional
  size and is changed to the configured size after the IO thread's coalescing
  timer. Additionally, fixed the issue where `zig build` without
  `-Dversion-string` failed on a checkout of tag `vX.Y.Z-<pre>`, so that the
  version is determined from the tag (verified that `--version` on a tagged
  checkout is `1.3.2-windows.1`).
- 2026-09-15: Added the installer creation script using Inno Setup. Created
  `ghostty-1.3.2-windows.1-x64-setup.exe` unsigned (about 17MB,
  `ProductVersion` and numeric version matching the executable), and
  verified with `-Sign` using a temporary self-signed certificate and no
  timestamp that SHA-256 signatures are applied to all three of the
  executable, uninstaller, and installer. The certificate and output were
  deleted after verification.
- 2026-09-15: Finalized the preview build `1.3.2-windows.1`. Built two
  ReleaseFast binaries with `-Dversion-string=1.3.2-windows.1`, one for
  distribution (no hooks) and one for regression (`-TestHooks`), and verified
  numeric version `1.3.2.1`, `IsDebug` False, and a match between the CLI
  version and the file properties. With the regression build, ran the full
  window regression including GPU recreation with 2 controlled failures and
  power resume of 3 surfaces, and the 20-iteration soak test (20 successes,
  0 failures, 51 seconds); with the distribution build, verified the normal
  regression and exit code 0 for `--version` and
  `+list-keybinds --default`. Added the release notes
  `docs/windows-release-notes.md` and recorded the version number and
  reproduction steps in the README and the user guide.
- 2026-09-15: Set the version numbering rule for Windows previews to
  `X.Y.Z-windows.N`, with the sequence number reflected in the fourth
  element of the numeric version. Added the rule, tag name, and verification
  procedure to `docs/version-update-checklist.md`. Verified file properties
  `1.3.2.4` and the correct `IsDebug` value both in the version resource
  unit tests and in a Debug build and the Release script (ReleaseFast, with
  a consistency check between the numeric and string versions added) with
  `-Dversion-string=1.3.2-windows.4`. When passing directly from PowerShell,
  the argument must be quoted.
- 2026-09-15: Fixed medium-severity item 9 and the low-severity code review items.
  Layout-independent key identification via scan codes and the unmodified
  character via `ToUnicodeEx`, restriction of test hooks to
  `-Dwin32-test-hooks` with pre-checks in the scripts, HLSL bytecode
  caching, removal of the `Flush` before `Present`, and inclusion of the
  version resource generation unit tests. Passed the Win32, D3D11, and build
  helpers tests, Debug builds with and without hooks, and diff check, and
  ran the regression with the hook-enabled Debug executable through 2
  controlled failures, power resume, 4 monitors, multiple windows, and clean
  exit. Verified that with the hook-less executable the script stops with a
  clear error instead of waiting. Real-hardware verification with other
  keyboard layouts has not been done. Splitting App.zig and direct back
  buffer rendering were deferred (now [#12](https://github.com/fukuyori/gooztty/issues/12) and [#13](https://github.com/fukuyori/gooztty/issues/13)).
- 2026-09-15: Fixed the 4 medium severity code review items. Non-fatal tab
  bar creation failure, focus retention when closing a split in a background
  tab, the confirmation dialog for `quit`, and isolation of the regression
  and acceptance scripts from the user's config. Passed the Win32 unit tests,
  Debug build, and diff check, and ran the regression with a Debug executable
  that does not load the user's config through 2 controlled failures, power
  resume, 4 monitors, multiple windows, and clean exit.
- 2026-09-15: Fixed the 5 high severity code review items. Prevention of
  double-posted close requests and freed pointer dereferences, moving
  wakeups to a message-only window, timer-based retries for GPU recovery
  with failure notification and a cycle limit, detection of device lost
  occurring outside `Present`, and unzooming when a sibling of a zoomed pane
  is closed. Passed the Win32 unit tests, Debug build, and diff check, and
  ran regressions with the Debug executable for 2 controlled failures
  (recovered on the 3rd attempt) and 7 controlled failures (recovered on the
  2nd attempt of the 2nd cycle after 6 failures in the 1st cycle, about 21
  seconds), through power resume, 4 monitors, multiple windows, and clean
  exit. The stop path when all 3 cycles fail has not been verified in
  isolation.
- 2026-09-15: Added finite retries, up to 3 times, to GPU recreation. With 2
  controlled failures, recovery occurred on the 3rd attempt after 100ms and
  250ms waits, and the terminal session and the full GUI regression
  succeeded. With 3 controlled failures, verified 2 retry waits, 1 final
  failure, 0 fourth attempts, and 0 leftover temporary files. The D3D11 and
  OpenGL-compatible ReleaseFast builds also succeeded.

The diagnostic launch log continues to be used for initialization failure and
rendering recovery investigations. The distribution formats are a portable
executable and an Inno Setup installer, with signing done via the installer
creation script's `-Sign`; from `1.3.2-windows.4` the signed installer is
published as a release asset.

Follow-up work is tracked as issues:

- [#5](https://github.com/fukuyori/gooztty/issues/5): verify the GUI at 144 and 192 DPI on real hardware (owner-reported 2026-10-18; closed)
- [#8](https://github.com/fukuyori/gooztty/issues/8): verify rendering and input after a real sleep and resume (confirmed by the owner on 2026-10-17; closed)
- [#9](https://github.com/fukuyori/gooztty/issues/9): run a soak test lasting several hours (180-minute soak passed 2026-11-01; closed)
- [#10](https://github.com/fukuyori/gooztty/issues/10): verify recovery from a real GPU device loss or driver failure (real TDR recovery 2026-11-01; closed; redraw defect #74 fixed 2026-12-24)
- [#11](https://github.com/fukuyori/gooztty/issues/11): decide whether background-blur is supported or a limitation

Deferred refactoring (raised in the 2026-09-15 code review):

- [#12](https://github.com/fukuyori/gooztty/issues/12): split `src/apprt/win32/App.zig` by responsibility. On 2026-10-12 this became a required step before `gooztty` is created; see "Win32 apprt restructuring" in Section 7
- [#13](https://github.com/fukuyori/gooztty/issues/13): render directly to the back buffer when no custom shader is used

Completion criteria:

- The test table below is satisfied.
- The Release build starts in a clean environment.
- Known limitations and configuration methods can be found in the user
  documentation.
- When creating packages, verify the artifacts after an explicit request.

### Phase 7: Upstream Feature Coverage on Windows

Status: **Done** (2026-10-18). F1-F5 implementation and acceptance checks are
complete. F6 implementation and acceptance checks are complete, including
multi-window/per-pane working directories and controlled edge-case runtime
checks. F7 implementation and owner-run real-key acceptance are complete.
F8 implementation and owner-run acceptance are complete.
This is a new phase after the six
completed production-readiness phases. It is not part of the historical
`1.3.2-windows.11` distribution evidence.

Use upstream Ghostty settings, actions, defaults, and behavior as the
compatibility contract. The local noctty checkout is a reference for Windows
constraints, not a source of new product requirements or code to adopt.
Keep shared-core changes minimal and Windows-specific behavior in the Win32
runtime. The [feature development plan](windows-upstream-feature-plan.md)
records the detailed scope, open questions, code references, and acceptance
checks; this roadmap owns ordering and status.

| Order | ID | Feature and upstream contract | Issue | Status | Entry and acceptance gate |
|---|---|---|---|---|---|
| 1 | F1 | Command palette: `toggle_command_palette`, `command-palette-entry` | [#17](https://github.com/fukuyori/gooztty/issues/17) | Done | Controlled display, Up/Down, dismiss/focus, IME process-key suppression, config reload, and owner-window closure checks passed; owner confirmed real Up/Down, new-tab action, open-tab jump, physical Japanese IME conversion Enter without command execution, readable high contrast, and scaled unclipped controls at 125% DPI |
| 2 | F2 | Per-pane scrollbar: `scrollbar = system / never`, `scroll_to_row` | [#23](https://github.com/fukuyori/gooztty/issues/23) | Done | Controlled reveal, captured thumb pixels, auto-hide, `never`/`system` config reload, key/wheel/search position sync, split independence, alternate-screen transitions, exact controlled drag, output/pane-close drag races, empty/reached-limit history, and maximize/restore tracking passed; owner confirmed real-pointer drag and auto-hide, a distinguishable high-contrast thumb, and correctly scaled overlay geometry at 125% DPI |
| 3 | F3 | Explorer file/directory drop into a pane | [#32](https://github.com/fukuyori/gooztty/issues/32) | Done | Owner captured single/multiple PowerShell drops without Enter, `%`/`!` rejection warnings, cmd double quoting without Enter, and right-split-only delivery in development builds. Normal Explorer could not drop into an elevated test window. A real drag held over a Debug target until its scheduled shell exit confirmed clean target-window closure and cancellation without Explorer errors |
| Independent | F4 | Taskbar progress from `progress_report` and `progress-style` | [#33](https://github.com/fukuyori/gooztty/issues/33) | Done | Win32 OSC 9;4 and ITaskbarList3 integration; aggregates every pane and tab by Windows Terminal priority; owner confirms real-taskbar acceptance complete |
| Independent | F5 | HTML and mixed clipboard output | [#34](https://github.com/fukuyori/gooztty/issues/34) | Done | HTML-only/mixed formats and CF_HTML offsets passed; Word preserved red styling, Notepad accepted all mixed lines, and OSC 52 wrote the expected plain text |
| Independent | F6 | Session save/restore: `window-save-state` | [#35](https://github.com/fukuyori/gooztty/issues/35) | Done | Owner confirmed two-window/per-pane PowerShell save and relaunch. Isolated Windows runtime checks covered invalid-state fallback, unavailable paths, focused-pane/active-tab/title restoration, off-screen placement clamping, and skipped restoration for configured/CLI `working-directory` and CLI `--command` overrides. Saved-state hashes were unchanged for the CLI override checks. Active top-level window selection and physical monitor disconnect were not tested |
| Later design | F7 | Quick terminal and `global:` bindings | [#24](https://github.com/fukuyori/gooztty/issues/24) | Done | RegisterHotKey global bindings (unregistrable ones disabled and reported), captionless topmost tool window, work-area geometry. Owner-run real-key checks passed for other-app toggling, focus return, taskbar/Alt+Tab exclusion, splits/shell exit, conflict reporting, autohide, reload with `none`, mouse screen on a 125% monitor, virtual desktops, zero-window lifetime, unreachable-quit confirmation, and clean exit. Layout switching omitted by the owner; monitor disconnect not tested |
| Later design | F8 | Desktop and command-finish notifications | [#21](https://github.com/fukuyori/gooztty/issues/21) | Done | Toasts under the current `fukuyori.Ghostty` AUMID; ConPTY transport and unpackaged toast activation were probed first. Owner-run acceptance on 2026-10-18 passed OSC 9/777 delivery and focus suppression, banner and Notification Center clicks (tab selection, split zoom cleared), `unfocused`/`always` command-finished policy with threshold and exit codes, BEL sound/flash/title prefix, literal special characters, removal on pane close and exit, turned-off notifications logged once, and exit code 0. With the installed `1.3.2-windows.16`, a toast registered the installed icon path and uninstallation removed both notification registry keys. Revalidate new-name registration/activation separately in Section 7 step 10 |

At the 2026-09-26 checkpoint, F3's main normal-window Explorer scenarios had
real input evidence and the elevated-window limit had been observed. F1 and F2
still had the acceptance gaps listed above.

Subsequent controlled runs verified F1 IME process-key suppression and config
reload while a palette remained open, plus F2 removal and recreation of the
overlay across `never`/`system` reloads. A five-run repetition passed with exit
code 0 and no forced termination in every run. These do not replace the
then-pending physical IME, mixed-DPI, high-contrast, and pointer acceptance
checks. Physical IME and pointer acceptance were completed later as recorded
below; high contrast and mixed DPI were also completed later.

A later controlled split check found that divider hover intercepted the left
pane's right edge before its overlay scrollbar could reveal. Evaluating
scrollbar hover first fixed that conflict without removing divider handling.
Five consecutive post-fix runs verified that each split pane reveals only its
own scrollbar and that both bars remain aligned with their pane after maximize
and restore. Each run exited with code 0 without forced termination; the
captured thumb and command-palette images were inspected, the Win32-filtered
tests passed, and no residual Ghostty or Zig process remained.

Three subsequent controlled runs measured scrollbar position changes from the
same bottom state. On a 949-pixel track with a 221-pixel thumb, scroll-to-top
placed it at 3, scroll-to-bottom at 725, page-up at 503, wheel-up at 710, and
search-result navigation at 405. All three runs retained the split and resize
checks, exited with code 0, and required no forced termination.

Three following controlled runs verified that alternate screen suppresses the
history overlay even on edge hover and that returning to the normal screen
restores it. Position synchronization, split independence, and resize tracking
remained successful; every run exited with code 0 without forced termination.

Three controlled drag runs requested thumb top 364 and measured 361 each time;
the four-pixel tolerance accounts for integer truncation when converting the
pointer position to a terminal row and the updated row back to pixels. Each run
also produced 40 lines during an active drag and closed a temporary third pane
while its scrollbar owned capture. The original window and two panes survived,
and all runs exited with code 0 without forced termination.

A dedicated history-boundary process configured
`scrollback-limit-lines = 64`, first verified that edge hover cannot reveal a
scrollbar with empty history, then produced 2000 rows and exported the retained
history. Five runs each retained 29 rows numbered 1930 through 1958, discarded
the oldest marker, and kept a usable thumb. After allowing the renderer to
consume the final output batch, two final runs both measured a 573-pixel thumb
on a 949-pixel track. The dedicated processes exited with code 0 without forced
termination and their retained-history evidence is stored with the session
logs.

The subsequent full Debug `zig build test --summary all` run completed all
91 build steps and passed 3874 of 3936 tests, with 62 skipped. Its initial run
found one incorrect command-palette matcher expectation: `rld cfg` is an
ordered subsequence of `Reload Configuration`. After correcting the test
expectation, both the focused matcher test and the full suite passed; the
runtime matcher was not changed.

A final Debug `zig build` succeeded, followed by a combined command-palette
and overlay-scrollbar native regression with exit code 0 and no forced
termination. The saved palette, single-pane scrollbar, and split-pane
scrollbar images were inspected and showed the expected controls and overlays.
The Win32 test-hook suite passed 149 of 150 tests with one skipped. The native
run exercised four monitors, but each reported 96 DPI, so it is not mixed-DPI
evidence.

The owner then confirmed physical Japanese IME handling in the Debug build:
after entering a Japanese query and pressing conversion Enter, the palette
remained open with the confirmed text and did not execute a command. The
captured image is stored with the 2026-09-26 session logs.

In the same Debug process, the owner produced 500 lines and completed the F2
real-pointer acceptance sequence. Moving to the pane edge revealed the
overlay, dragging the thumb upward reached older output, and the bar hid after
release and pointer departure.

The owner then enabled Windows high contrast and captured both features. The
command palette retained readable input, selection, command list, description,
and buttons; the scrollbar thumb remained distinguishable from the black
terminal background. Normal display was restored afterward. The evidence
images are stored with the 2026-09-26 session logs. All connected monitors
still reported 96 DPI, so mixed-DPI acceptance remains open.

For F3 target-window closure, the owner held a real Explorer drag over a normal
Debug window while its PowerShell child performed a measured 20-second wait
and exited. The window closed at the expected time; canceling the drag caused
no Explorer error or abnormal behavior. Together with the earlier quoting,
rejection, and pane-targeting evidence, this completes F3 acceptance.

For mixed-DPI acceptance, the owner changed monitor 3 from 96 to 120 DPI
(125%). The combined F1/F2 native regression completed with exit code 0 and no
forced termination; the parent, tab bar, and divider all reported 120 DPI on
that monitor while the other three remained at 96 DPI. The tab bar scaled from
1204 x 32 to 1507 x 40, and the divider tracked the scaled pane. Captures on
monitor 3 showed the command palette and overlay scrollbar scaled and
unclipped. After restoring monitor 3 to 100%, a final native regression passed
and reported all four monitors at 96 DPI.

A separate baseline-CPU ReleaseFast verification build completed all 128
steps. The build script validated PE32+ x64 WindowsGui metadata, version
`1.3.2-windows.11` / numeric `1.3.2.11`, icon resources, shell integration,
compiled terminfo, 607 themes, and SHA-256
`B36DDD5BC0B87153115BA8F4CE110A53C2C334DB7CF7E38E46DB419EB90B93D9`.
The first combined F1/F2 run exposed a regression-harness race that observed
the second palette dialog before its edit and list controls existed. After the
script was changed to wait for both controls, the same Release executable
passed the combined native regression with exit code 0 and no forced
termination. The Release palette and single/split scrollbar captures were
inspected and showed the expected controls and overlays. The first soak attempt
then found two pre-existing manual-evidence directories in
`zig-out/test-state`. The soak harness now snapshots and preserves the initial
entry set while detecting any per-iteration addition or removal. The
ReleaseFast executable subsequently passed 20 of 20 soak iterations with zero
failures in 119.803 seconds; its summary is
`zig-out/logs/windows-soak-20260926-122035-488.json`. The owner then completed
a real Explorer drop into the ReleaseFast executable: `README.md` was inserted
as a quoted path without Enter or command execution.

F1 -> F2 -> F3 is the recommended initial feature order. F4 and F5 are
independent increments. F6 design follows F5; F7 and F8 are scheduled after
F6. This ordering is not a hard technical dependency. Rebranding
[#31](https://github.com/fukuyori/gooztty/issues/31) is a special project
outside the Phase 7 feature order.

Each feature moves through scope/design decision, implementation, focused
tests, GUI or actual-output inspection, and relevant real input/device
verification. A passing build alone does not mark a feature Done. Record
tested executable, commit, OS, DPI, shell, logs/images, exit code, and
remaining gaps. Release-build evidence is separate from Debug/controlled
tests. Section 9 gives the common verification floor. Phase 7 is Done only
when F1-F8 each pass their acceptance gate and the verification matrix and
feature plan reflect the results.

These gates cover upstream-compatible Windows behavior with the current
product identity. F8 must verify notification registration and activation
for that identity where required by its chosen API. Revalidation with the
new Gooztty identity belongs to Section 7 step 10 and is recorded separately;
it does not replace the Windows-feature acceptance checks.

Other shared capabilities remain candidates: tab overview, structural
undo/redo, and the background-opacity toggle. Their value and compatibility
scope must be reassessed after F1-F8; they are not part of Phase 7 completion.

## 7. Next Steps

### Plan started in 2026-11 (completed)

The [November work plan, revision 3](windows-plan-2026-11.md) has seven
phases: baseline, Zig 0.17 migration at `3d07ef9e2`, synchronization through
`v1.4.0`, synchronization through fixed commit `fbed180a5`, final Gooztty
integration audit, acceptance/endurance, and month-end reporting. Each
integration stage flows through `main` → `windows` → `gooztty` with checks.
After the 2026-11-01 revision (plan Section 10), the November work items are
tracked under `Gooztty > 2026-11` in tque. The plan is complete:
`1.4.1-windows.1` was released on 2026-11-01, and the
[report](windows-november-report.md) lists every task. Upstream Test CI is
not Windows GUI acceptance.

### After 1.4.1-windows.3

The [plan started in 2026-12](windows-plan-2026-12.md) is complete, with
`1.4.1-windows.2` and `1.4.1-windows.3` released; its
[report](windows-december-report.md) lists every task. There is no plan for
the next version yet. It already has one fix, N76 (#78). Open work is tracked
as [issues](https://github.com/fukuyori/gooztty/issues):

| Work | Issue | Notes |
|---|---|---|
| "Notify on Next Command Finish" in the context menu | [#77](https://github.com/fukuyori/gooztty/issues/77) | Small; the notification itself exists (F8) |
| `+ssh` opens the session in a new console window | [#72](https://github.com/fukuyori/gooztty/issues/72) | Documented as a known limitation with plain `ssh` use (N08); attaching to the parent console or a console helper executable remain |
| Moving panes between tabs and windows, and undo | [#75](https://github.com/fukuyori/gooztty/issues/75), [#64](https://github.com/fukuyori/gooztty/issues/64) | Share the history and lifetime of panes. Rearranging within a tab is done (#62) |
| Remainders of partly done issues | [#25](https://github.com/fukuyori/gooztty/issues/25), [#51](https://github.com/fukuyori/gooztty/issues/51), [#56](https://github.com/fukuyori/gooztty/issues/56) | Smaller actions and indicators, the bell border, `window-step-resize` |
| Other configuration options | #54, #58, #59 | See [configuration support](windows-config-support.md) |
| Test reliability | [#66](https://github.com/fukuyori/gooztty/issues/66), [#69](https://github.com/fukuyori/gooztty/issues/69) | N69 and N70 fixed causes in the scripts; both issues stay open |
| Other limitations and design questions | #11, #13, #14, #18, #26, #28, #29, #44 | |
| Kitty drag and drop (OSC 72) | N55 | Starts after upstream connects it to the shared application layer |

[`windows-handoff.md`](windows-handoff.md) summarizes the current state,
procedures and known pitfalls for whoever continues the work.

### Schedule through the rename (completed)

The schedule was revised on 2026-10-16: fix #48 and implement F4-F8 on
`windows` before the rename, then the owner performs a release under the
current Ghostty name. Create `gooztty` immediately before rename
implementation, then verify the renamed product. Branch creation is not a
prerequisite for upstream-feature Windows support. The
[rebranding plan](windows-rebranding-plan.md) retains
the naming decisions, compatibility boundary and rename acceptance checks
for [#31](https://github.com/fukuyori/gooztty/issues/31).

Phase 0 was completed on 2026-10-12: upstream through `6d53bafb1` was merged
into `windows`, and the build, Zig tests, and window-state regression pass.
The details are in the [port log](windows-port-log.md). Upstream's new
`resize_window` action (`CSI 8 t`, off by default through
`vt-window-resize-allowed`) was implemented on `windows` the same day
([#45](https://github.com/fukuyori/gooztty/issues/45)); it started the
incremental Win32 apprt split with `WindowState.zig`.

Completed work is excluded from the remaining schedule:

| Work | Status | Evidence / issue handling |
|---|---|---|
| Upstream baseline synchronization | Done | Through `6d53bafb1` (2026-10-12), then through `b58ef1d67` before cutover (2026-10-25, `ab098bf02`); details in the port log |
| Win32 apprt restructuring | Done | Completed 2026-10-15; #12 closed |
| F1 command palette, F2 scrollbar, F3 file/directory drop | Done | Implementation and acceptance verification complete |
| Creation rollback and IPC timeout verification | Done | 37 controlled cases verified; #49 closed on 2026-10-18 |

#### Ordered work

This is a dependency-based sequence, not a calendar or effort estimate.
It records planned work only; this revision does not start implementation,
create branches, change GitHub settings, or authorize commits, pushes or
packaging. Resolve open specifications before implementing the affected item.

| Order | Work | Branch | Completion condition / dependency |
|---|---|---|---|
| 1 | Diagnose and fix partial IME commit overlap (#48) | `windows` | Done — cause confirmed from the reproduction trace; cursor-following correction, automated regressions and owner-operated Japanese IME acceptance passed on 2026-10-16 |
| 2 | F4 taskbar progress (#33) | `windows` | Done — owner confirms real-taskbar acceptance is complete |
| 3 | F5 HTML clipboard (#34) | `windows` | Done — HTML-only/mixed formats and CF_HTML offsets confirmed on the real clipboard; Word rich-text, Notepad plain-text, and OSC 52 checks passed |
| 4 | F6 session save/restore (#35) | `windows` | Done — owner-confirmed multi-window/per-pane PowerShell save and relaunch plus isolated runtime checks for invalid state, unavailable directories, focused pane/active tab/title, off-screen placement, and configured/CLI startup overrides; active top-level window selection and physical monitor disconnect were not tested |
| 5 | F7 quick terminal/global bindings (#24) | `windows` | Done — implemented and accepted with owner-run real-key checks on 2026-10-17 |
| 6 | F8 desktop/command-finish notifications (#21) | `windows` | Done — implemented (toast API, per-user AUMID, in-process click, uninstall cleanup) and accepted with owner-run checks on 2026-10-18. New Gooztty identity integration is separate |
| 7 | Owner-run release after F8 | `windows` | Done — the owner built the signed `1.3.2-windows.16` installer from tag `v1.3.2-windows.16` under the current Ghostty name, before branch cutover. This schedule does not authorize the agent to build packages, sign, tag or publish |
| 8 | Branch workflow (rebranding Phase 2), immediately before the rename | `windows` → `gooztty` | Done on 2026-10-25 — name indirection with unchanged values and the pre-cutover upstream synchronization were completed on `windows`. Default branch `gooztty`, no pull requests (changes go directly to the owning branch) and no emergency distribution during the rename were decided. `gooztty` was created from `842825597`, pushed and made the default branch, and `AGENTS.md` was updated on each branch ([port log](windows-port-log.md#2026-10-25-branch-cutover-to-gooztty-rename-step-8-31)) |
| 9 | Integrate the Gooztty name (rebranding Phases 5-8) | `gooztty` | Select the agreed product-name values using the mechanisms already implemented on `windows`; apply the icon, installer identity and documentation changes, and verify build/UI/configuration/terminal/distribution outputs including F4-F8 naming sites. Done on 2026-10-25: Gooztty values in `src/brand.zig` (`e68b18c76`), icon (`e50c52cce`, small sizes cropped in `839b35a73`), inherited `GHOSTTY_*` removal (#67) and libghostty-vt left out of the release tree (#68) through `windows`, F4-F8 naming sites checked, distribution scripts verified to take every name from `brand.json`, the README and user documentation rewritten, and the development checks passed (full Zig suite, Debug build, `windows..gooztty` code difference limited to `src/brand.zig`) |
| 10 | Acceptance requiring the renamed application | `gooztty` | Verify final names/paths/resources/terminal identity, notification identity and activation where applicable, signed artifacts, fresh/side-by-side installation and removal, and the final integrated runtime. Done on 2026-10-25 for `1.3.2-windows.17`: executable, configuration, terminal identity (including SSH to a Linux host), artifact names, UI and notifications passed on release builds, with #70, #71 and the PowerShell IME duplication fixed on the way; the owner-built signed installer and portable ZIP passed their checks, and Gooztty ran beside the installed `1.3.2-windows.16` with separate entries, commands and notification identity. `+ssh` opening a new console window is tracked as #72. Release notes record the details |

Step 1 is Done (2026-10-16). The owner's reproduction and trace confirmed
that the IME position remains at the old origin after asynchronous terminal
output advances the cursor. A correction now follows the cursor during
composition. Win32 tests, controlled asynchronous-position/lifecycle checks
and window-state regression passed. The owner confirmed that the corrected
build no longer overlaps; the probe recorded `庭にはにわ` and exit 0. See the
[diagnostic record](windows-port-log.md#2026-10-16-partial-ime-commit-diagnostics-48).

#### Additional work around the rename

These items ran alongside the ordered work. The rename-related items are
done; real-hardware verification, the Zig migration and the remaining
acceptance gaps stay open after the rename.

| Work | Timing and prerequisites |
|---|---|
| Real-hardware verification (#5-#10) | On the existing-name build: 144/192 DPI, high contrast, screen readers, actual sleep/resume, several-hour endurance and real GPU-loss recovery. Sleep/resume is confirmed working by the owner (2026-10-17). High contrast was verified on 2026-10-14; the owner reported 144/192 DPI title bar, tab bar and divider checks and Narrator tab selection-state speech on 2026-10-18 (#5-#8 closed). Windows 10 is outside the support target. The November plan schedules the three-hour repeated-process soak as N11; real GPU-loss investigation and acceptance are deferred to the December-or-later candidate queue (N12/N13). Continue other checks when hardware is available |
| F4-F8 specifications | Done — F4-F8 were specified, implemented and accepted on `windows` before the rename |
| Build, distribution and output name indirection | Done on `windows` with `ghostty` values before step 8; `gooztty` changes only the values in `src/brand.zig` |
| Upstream synchronization before cutover | Done on 2026-10-25 through `b58ef1d67` (`ab098bf02`) |
| Rename preparation | Done — naming sites inventoried, icon assets prepared, and migration instructions written in the README |
| Zig migration (#50) | Upstream's Zig 0.17 migration PR #14519 and libxev PR #249 were merged on 2026-10-20 (checked 2026-10-31). The November plan migrated Windows to Zig 0.17 and integrated upstream in stages through `fbed180a5`; #50 closed on 2026-10-31, and `1.4.1-windows.1` passed acceptance and was released on 2026-11-01 |
| Other recorded acceptance gaps | Track search-specific physical IME/mixed-DPI checks, OpenGL, forced Acrylic fallback, terminal/divider capture loss and remaining accessibility checks against their existing evidence. Schedule checks when their environments are available; the completion of historical phases does not prove these checks passed. Windows 10 is unsupported and excluded from acceptance |

Unavailable hardware and upstream prerequisites remain explicit pending
conditions; they do not turn these items into rename-dependent work. Windows
10 is outside the support target; acceptance criteria apply to Windows 11.

#### Verification after the rename

Step 10 used the renamed build and was completed on 2026-10-25 for `1.3.2-windows.17` (see the [release notes](windows-release-notes.md#132-windows17)). It covered:

- Product names and icons in the UI, CLI, file properties and accessibility.
- Configuration/resource paths, terminal identity, shell integration and
  notification identity/activation where affected by the new name.
- Signed distribution artifacts, fresh installation, coexistence with the
  old Ghostty installation, and removal without affecting the old product.
- Final integrated runtime checks and regression checks affected by renaming.

Retain earlier feature evidence; do not treat every completed feature as
unverified solely because the name changes. Release operations remain with
the repository owner, and publication status remains in GitHub Releases.

### Win32 apprt restructuring

Status: **Completed** on `windows` on 2026-10-15 (final verification at
`92d3a5d25`); it had to be completed before `gooztty` is created (decided
2026-10-12), tracked as
[#12](https://github.com/fukuyori/gooztty/issues/12).
`src/apprt/win32` is fork-only (upstream has no `win32` apprt), so the
restructuring causes no upstream conflicts. It must be complete before
`gooztty` exists, because splitting continued afterwards would move code on
`windows` that `gooztty` also edits and would conflict at every
`windows` → `gooztty` merge.

The split is incremental (decided 2026-10-12). Whenever a change on
`windows` modifies `src/apprt/win32`, the group of code it touches is first
moved to its own file in a separate behavior-preserving commit, and the
change follows in its own commit. Splits are never made inside a merge
commit. Groups that no change has touched are split in a final pass. The
restructuring is complete when every group listed below lives in its own
file and `App.zig` keeps only the application lifecycle and the wiring
between groups; only then is `gooztty` created.

As of 2026-10-12 the directory holds 20 files and 14,515 lines; `App.zig`
alone is 6,274 lines and combines the application lifecycle and wakeup
window, the action dispatch (`performAction`), tab and window commands and
dialogs, window state (fullscreen, decorations, sizing), URL opening and its
safety checks, configuration reload and editing, IPC handling, split layout,
window-class registration and native window creation, background blur, tab
bar painting and input, keyboard and IME translation, mouse and split-divider
dragging, and the window procedures.

Goals:

1. Isolate the code that calls core APIs (action dispatch, surface creation,
   configuration updates), so that the `windows` changes needed after an
   upstream merge stay in few files.
2. Split the remaining responsibilities into files by the groups above, so
   that Gooztty's features can be added as new files and registered from
   existing ones with a small change.
3. Give Win32 identifiers (window class names, the IPC pipe prefix, window
   titles) one definition.
4. Do not change behavior. Verify each split commit on `windows` with the
   Zig test suite and the regression checks for the moved group. After the
   final pass, run the Zig test suite,
   `scripts/test-windows-window-state.ps1`, `scripts/test-windows-parity.ps1`,
   `scripts/test-windows-context-menu.ps1`, `scripts/test-windows-soak.ps1`,
   and a GUI check of tabs, splits, IME, DPI, and IPC.
5. The name indirection is placed on `windows` (rebranding plan, Section 2,
   decided 2026-10-12). Runtime identifiers were centralized during the
   restructuring. Build, distribution and output-name indirection remains
   a separate pre-cutover task in Section 7, with `ghostty` values unchanged.
   Its remaining scope does not reopen the completed file restructuring.

The concrete file split was recorded on 2026-10-12, after the first two
splits (`WindowState.zig` for #45 and `ShellOpen.zig` for #36), and revised
after a Codex review of the call graph and shared state. Later splits follow
this layout.

| File | Responsibility |
|---|---|
| `App.zig` | Initialization, `run`/`terminate`/`wakeup`, the message loop and wakeup window, App state, ownership lookups, and thin apprt entry points that forward to the modules below |
| `Actions.zig` (new) | The body of `performAction`: dispatch only, forwarding each action to its owning module |
| `WindowLifecycle.zig` (new) | Window, tab, and split creation (including core surface initialization and rollback), close requests and confirmation, teardown, and tab/window removal |
| `WindowCommands.zig` (new) | Navigation, reordering, resize/equalize/zoom, and tab activation |
| `WindowState.zig` (exists) | Maximize, fullscreen, decorations, sizing, `resize_window`, plus window-state transfer, presentation, visibility toggling, and the startup show |
| `ShellOpen.zig` (exists) | URL and file opening and the OSC 8 policy |
| `TabTitles.zig` (exists) | Title actions, the tab-title dialog, window-title synchronization, and title-change notification |
| `ConfigActions.zig` (exists) | Reload and update, `config_change`, diagnostics, editing the configuration, scrollbar configuration |
| `IpcHandler.zig` (new) | The CLI IPC entry point, UI request ownership and dispatch, and results; transport stays in `IpcTransport.zig` |
| `WindowLayout.zig` (exists) | Pane, search, scrollbar and tab-bar placement, content bounds, visibility policy, and size/move/DPI handling |
| `NativeWindow.zig` (exists) | Window-class registration using supplied procedures, icons, styles, and raw HWND creation; callers retain userdata, ownership, and cleanup |
| `WindowAppearance.zig` (exists) | Background-blur policy and fallback, and high-contrast and theme refresh; the composition objects stay in `Backdrop.zig` |
| `SplitDivider.zig` (exists) | Divider layout, painting and window procedure, colors, invalidation, hit testing, drag, capture, and cursor |
| `TabBarController.zig` (exists) | Tab-bar paint preparation, pointer, drag, and wheel handling, viewport, invalidation, and the tab-bar window procedure; drawing and geometry stay in `TabBar.zig` |
| `TabBarAccessibility.zig` (exists) | The provider plus accessible-name synchronization, event notifications, lookup, and detachment |
| `Keyboard.zig` (new) | Key translation and the complete key, character, and IME-placement handling, including suppression state and its reset on focus loss |
| `Mouse.zig` (exists) | Cursor shape plus terminal mouse buttons, motion, capture release, wheel, and coordinate helpers |
| `FileDrop.zig` (exists) | Shell classification and path formatting plus native drop collection, paste handling, and warning display; the window procedure retains target checks and HDROP cleanup |
| `CommandPalette.zig` (exists) | Native palette plus posted display requests, App-side presentation, and surface ownership/identity checks around the modal loop |
| `SearchBar.zig` (exists) | Native search controls plus search start/end and result-update actions; `App.performAction` forwards to this module |
| `Recovery.zig` (exists) | GPU recovery budget and power suspend/resume handling, including the test messages |
| `WndProc.zig` (new) | Parent and surface window-procedure dispatch and userdata lookup, delegating to the modules above |

Rules for each split:

- One group per commit, behavior unchanged; tests move with the code they
  test and stay discoverable (`src/apprt/win32.zig` and App's comptime
  block).
- `Window.zig`, `Tab.zig`, and `SplitTree.zig` stay ownership and layout
  models; App fields are not reorganized during extraction.
- Preserve the sequencing the code relies on: ownership before core
  initialization and its rollback on failure; renderer and core teardown
  before destroying the child HWND; close requests posted rather than run
  inside a core callback; IPC requests surviving a timeout and released at
  shutdown; palette actions revalidating the surface; divider capture
  cancelled before tab or surface ownership changes.
- A core adapter that gathers the calls into core APIs (surface
  initialization, configuration updates, event submission) was suggested but
  is not part of this pass; whether to add one is decided after the split,
  from how scattered those calls remain.

Order: the brand source first (below), then the small groups (tab titles,
configuration actions, recovery, window appearance), the additions to
existing files, `NativeWindow`, `WindowLayout` and `SplitDivider`,
`TabBarController`, `WindowLifecycle` and `WindowCommands`, `Keyboard`,
`Actions`, and `WndProc` last because it reaches every other group.

Progress on 2026-10-14: `TabTitles.zig` now owns the title actions, rename
dialog, focused-window title synchronization, and title-change notification.
The Debug build, Win32 Zig tests (174 passed, one skipped), and window-state
regression passed. A controlled title check verified setting and clearing an
override, retaining it across OSC title updates, Japanese rename and cancel,
and title restoration when switching tabs; the dialog and renamed window
captures were inspected. Both GUI checks exited with code 0 without forced
termination. This is synthetic-input evidence; the grouped manual checks
remain due. See the [port log](windows-port-log.md) for the executable hash
and evidence paths.

The subsequent `ConfigActions.zig` extraction on 2026-10-14 moved configuration
reload/update, `config_change`, diagnostics, editor launch, scrollbar
configuration, and their four existing unit tests. The Debug build, Win32
tests (174 passed, one skipped), and unmodified window-state regression
passed. A temporary copy of the extended regression kept test windows above
other apps for screen-pixel measurements; palette reload and scrollbar
`never`/`system` switching passed. Dedicated checks verified startup/reload
diagnostics, valid reload, and `VISUAL` editor invocation with a Japanese,
space-containing config path. Captures were inspected; all successful GUI
runs exited 0 without forced termination. The port log records the initial
occluded capture and the test adjustment. Grouped manual checks remain due.

The subsequent `Recovery.zig` extraction on 2026-10-14 moved GPU recovery
scheduling and its cycle budget, power-event handling, the test messages,
and the existing power-event classification test. Normal and hook-enabled
Debug builds passed, as did the Win32 tests (174 passed, one skipped) and
normal window-state regression. The hook-enabled run completed three GPU
recoveries with two injected failures per surface, power-resume recovery
across three surfaces, and duplicate-resume suppression. A capture after
recovery was inspected. Separate probes returned zero when hooks were
compiled out or disabled at runtime. All successful GUI runs exited 0
without forced termination. This is controlled recovery evidence, not real
device-loss or system-suspend verification; grouped manual checks remain due.
See the port log for artifacts and executable hashes.

The subsequent `WindowAppearance.zig` extraction on 2026-10-14 moved
background-blur policy, cleanup and fallback, high-contrast detection,
theme-change refresh, and the existing blur-policy test. Source comparison
confirmed unchanged function and test bodies; the theme handler differs
only in module qualification and indentation. Win32 tests (174 passed, one
skipped), the unmodified window-state regression, and controlled blur/theme/
high-contrast checks passed. Captures show radius changes, blur removal,
opaque background, split panes, and high-contrast restoration. The dedicated
processes exited 0 without forced termination; system contrast flags were
restored. The Acrylic fallback was not forced and grouped manual checks
remain due. An earlier fixture with an invalid scrollbar value left modal
diagnostics open and crashed on close; the stack and reproduction sequence
are retained in the port log. The subsequent fix queues diagnostic text and
displays it from the outer message loop after core callbacks return, so a
modal owner-close cannot free the Surface underneath a reload key callback.
The defect also reproduced on the saved pre-WindowAppearance executable.
See the port log for the fix's verification.

The additions to existing modules began with `SearchBar.zig` on 2026-10-14:
search start/end and result-update actions now live there, with App forwarding
the calls. Source comparison confirmed unchanged bodies after qualification.
The Debug build, Win32 tests (178 passed, one skipped), and unmodified
window-state regression passed. A paced, search-focused copy of the parity
script passed navigation, Unicode, empty/no-match queries, refocus/reopen,
resize, post-search input, and tab/split isolation and close, exiting 0.
The unmodified parity script hit repeated characters in its synthetic
post-search command, also reproduced on a saved pre-extraction executable;
the subsequent diagnosis isolated the extra characters to .NET 10.0.12's
`Console.ReadKey` cached-repeat handling. Raw console records preserve the
input, and a child-local repeated-record injection reproduces the extra
character. The tracked parity fixture now pairs character messages with key-up
messages and verifies an exact repeated-character payload without pacing.
Full parity passed with cwd inheritance both enabled and disabled, including
cursor checks; both runs exited 0 without forced termination. Captures were
inspected after making the test window topmost only during capture. Grouped
physical input/IME checks remain. Source evidence and logs are recorded in
the port log.

The subsequent `CommandPalette.zig` extraction on 2026-10-14 moved posted
display requests and App-side presentation into the existing module. Source
comparison confirmed unchanged bodies after qualification, including the
surface ownership/ID guards. The Debug build, Win32 tests (178 passed, one
skipped), palette-query filtered tests (77 passed), and the window-state
regression with `-TestCommandPalette` passed. Dedicated checks verified
duplicate-open suppression, filtered command execution, tab jumps, ignoring
a closed jump target, selected source closure, and deferred reload diagnostics.
Successful GUI checks exited 0 without forced termination. An unobscured
filtered-palette capture was inspected; the port log records the partly
obscured generic capture and fixture corrections. Grouped manual checks
remain due.

The subsequent `FileDrop.zig` extraction on 2026-10-14 moved native path
collection, paste handling, and warning display into the existing module.
The window procedure retains target checks, error selection, and `DragFinish`.
Source comparison confirmed unchanged bodies after qualification. The Debug
build, Win32 tests (178 passed, one skipped), file-drop filtered tests
(78 passed), and unmodified window-state regression passed. Synthetic native
drops verified shell-classified quoted text, Unicode/multiple paths, separate
pane delivery, no automatic Enter, and rejection warnings. All three fixture
processes exited 0 without forced termination; pane and warning captures were
inspected after explicitly showing the test windows. This does not establish
physical Explorer drops, shell argument parsing, or warning-owner closure;
see the port log for scope and evidence. Grouped manual checks remain due.

The subsequent `Mouse.zig` extraction on 2026-10-14 moved terminal buttons,
motion, capture release, wheel and coordinate helpers, cursor actions, and
three existing unit tests. Source comparison confirms unchanged bodies after
qualification. The Debug build, Win32 tests (178 passed, one skipped), normal
window-state and parity regressions passed. Dedicated visible-window checks
also passed right-click/drag selection and vertical-wheel/scrollbar behavior;
menu, search, and split captures were inspected. Successful GUI runs exited 0
and left no dedicated processes. The port log records the initial obstructed
context-menu run and the temporary visibility adjustments. Physical input,
terminal capture-loss acceptance, and grouped manual checks remain due.

The subsequent `TabBarAccessibility.zig` extraction on 2026-10-14 moved
accessible-name synchronization, WinEvent notification, provider lookup and
detachment, and the name-format test. Source comparison confirms unchanged
helper bodies; App retains provider creation and message dispatch. The Debug
build, Win32 tests (178 passed, one skipped), normal window-state regression,
and existing title fixture passed. The fixture checks tab-bar HWND name text
through title changes, overrides, Japanese rename/cancel, and tab switching;
dialog and renamed-window captures were inspected. Both GUI runs exited 0
without forced termination. WinEvent client delivery, retained COM references
after closure, and screen-reader acceptance were not exercised. See the port
log for evidence; grouped manual checks remain due.

The subsequent `NativeWindow.zig` extraction on 2026-10-14 moved class
registration, icons, creation styles, five HWND creation helpers, and two
existing tests. App supplies the existing procedures and retains userdata,
ownership, fallback, and cleanup sequencing. Source comparison confirmed
unchanged bodies after qualification and procedure parameters. The Debug
build, Win32 tests (178 passed, one skipped), normal window-state regression,
existing title fixture, and eight diagnostic lifecycle cases passed. Class
icons, styles, four-monitor layout, tab/split/multiwindow behavior, and normal
exit were checked; renamed-window and diagnostic captures were inspected.
All GUI exits were 0 without forced termination. OpenGL runtime and injected
native-creation failures were not exercised; grouped manual checks remain due.
See the port log for evidence.

The subsequent `WindowLayout.zig` extraction on 2026-10-14 moved placement,
content bounds, visibility policy, size/move/DPI handlers, and two existing
tests. Source comparison confirmed unchanged bodies after qualification;
divider and viewport helpers remain in App until their controllers are split.
The Debug build, Win32 tests (178 passed, one skipped), and normal window-state
regression passed. Two initial parity runs stopped at cursor hiding; subsequent
unchanged full runs passed both pre-layout and current binaries, without
establishing the earlier failures' cause. The extended overlay check passed
after its separate history window was also explicitly shown/raised. Search
and split captures were inspected; successful GUI runs exited 0 with no
dedicated processes left. See the port log for each failure and final result.
All four monitors used 96 DPI; mixed-DPI and grouped manual checks remain due.

The subsequent `SplitDivider.zig` extraction on 2026-10-14 moved divider
placement, gap sizing, painting, hit testing, drag/capture, cursor handling,
the native window procedure, and the existing thickness test. Window retains
state; App retains input arbitration and teardown ordering. Source comparison
confirmed unchanged bodies after helper naming/visibility normalization.
The Debug build, Win32 tests (178 passed, one skipped), normal window-state
regression, and visible-window overlay checks passed. Four-monitor divider
layout and maximize/restore were checked; the split capture was inspected.
Main/history exits were 0 without forced termination or leftover test
processes. Overlay drag checks cover scrollbars; physical divider dragging,
divider capture loss, mixed-DPI transitions, and grouped manual acceptance
remain due. See the port log for evidence.

The subsequent `TabBarController.zig` extraction on 2026-10-14 moved tab-bar
paint preparation, pointer/drag/wheel handling, viewport, invalidation, and
the native window procedure, including accessibility dispatch. Drawing and
geometry remain in TabBar; Window retains state. App exposes its existing
new-tab, close-tab and state-transfer helpers without changing their bodies.
Moved source and remaining App code compare equal after naming, qualification,
method-call syntax and visibility normalization. Debug build: 128/128 steps
succeeded. Following the explicit test request, Win32 tests (178 passed, one
skipped), normal window-state regression, the existing title fixture and 11
synthetic tab interaction checks passed. These cover new-tab/close/selection,
reorder, native capture loss, overflow wheel/buttons, posted accessibility
selection and viewport restoration. Title, reordered and overflow captures
were inspected. GUI runs exited 0 without forced termination or leftover test
processes. The controller fixture's initial tab-creation wait failure and its
refined completion condition are recorded separately in the port log.
Subsequent Computer Use SendInput checks passed tab creation/reorder/selection,
divider dragging and pane focus. Real IME composition/candidate/commit passed
in the rename dialog and terminal; the recorder received exact Japanese UTF-8.
These checks are injected input, not human physical-device evidence.
SystemSettings was not targetable; Narrator audio could not be captured and
its accessibility was restricted by integrity level. The user subsequently
confirmed audible reading. A subsequent display 1/2 round
trip passed at 100%/125%: the window reported 120 DPI on display 2 and 96 DPI
after return. Divider dragging, pane input, tab creation and state preservation
were checked. After the user opened Narrator speech recap, replay confirmed
selected/renamed window titles, dialog edit values and OK/Cancel labels, and
the selected title after closure. New-tab creation announced only `Ghostty`;
the shell's subsequent title was absent from the history. In a separate
owner-operated check, the user heard only `ウインドウ`, without the title.
The owner check is complete with failed title announcement. This is a recorded
finding, not a blanket screen-reader pass. Tab role/ordinal/selected-state
speech and broader COM/WinEvent acceptance remain unconfirmed.
The subsequent review fixes move remaining close/title/file-drop dialogs out
of callbacks and preserve targets by surface ID. The pre-fix rename/shell-exit
crash was reproduced; four modal-lifetime regressions pass after the fix.
Terminal child windows now expose their effective title, and drag reorder
updates the accessible tab order/name. Focused-element names, new-tab title
updates and rename were checked through Computer Use. The owner subsequently
confirmed Narrator title speech and the automatic final-title announcement
after new-tab creation, using only the instructed operations. See the latest
port-log entry for this scoped owner confirmation.
See the port log for these tool limitations.
Physical input, detailed screen-reader/COM client behavior and
grouped manual acceptance remain due. See the port log for the hash and evidence.
On 2026-10-15 `WindowLifecycle.zig` took window, tab, and split creation
(including core surface initialization and rollback), close requests and
confirmation, tab/window removal, and shutdown teardown. App keeps the
`requestSurfaceClose` entry point. The Debug build, Win32 tests (179 passed,
one skipped), window-state, modal-action, config-diagnostic and parity
regressions passed; IPC `+new-tab` matched the previous executable. See the
[port log](windows-port-log.md).
The same day `WindowCommands.zig` took window, tab and split navigation, tab
reordering, split resize/equalize/zoom, and tab activation. The Debug build,
Win32 tests (179 passed, one skipped), window-state (with palette checks),
parity and modal-action regressions passed, and a dedicated split/tab command
check matched the previous executable at every step.
`Keyboard.zig` then took key translation, key/character/IME message
handling, character suppression with its reset on focus loss, and IME
composition placement, with the ten keyboard tests. The Debug build, Win32
tests (179 passed, one skipped), window-state with palette checks, parity and
modal-action regressions passed with synthetic messages, and the owner's
physical keyboard and Japanese IME check passed. That check found a partial
IME commit leaving the remaining composition over the committed text, tracked
as [#48](https://github.com/fukuyori/gooztty/issues/48).
The additions to `WindowState.zig` followed: the startup show, terminal
presentation, visibility toggling and window-state transfer moved out of App;
`windowStateSurface` stays in App as an ownership lookup. The Debug build,
Win32 tests, window-state with palette checks, the split/tab command check,
parity and modal-action regressions passed.
`Actions.zig` then took the action dispatch (the `performAction` body); App
keeps the apprt entry point. The Debug build, Win32 tests, window-state with
palette checks, the split/tab command check, parity, modal-action and
config-diagnostic regressions passed.
`WndProc.zig` then took the parent and terminal window procedure and the
userdata lookup. The Debug build, Win32 tests, window-state with palette
checks and with GPU/power recovery on a hook build, the split/tab command
check, parity, modal-action, config-diagnostic and context-menu regressions
passed.
`IpcHandler.zig` then took the CLI IPC entry point, UI request ownership and
dispatch, and results. The Debug build, Win32 tests, IPC `+new-tab` and
no-server comparisons with the previous executable, window-state with palette
checks, parity, modal-action and config-diagnostic regressions passed.
Every group in the layout table now has its own file. The final verification
pass (goal 4 above) was completed on 2026-10-15 at `92d3a5d25`: the full Zig
test suite (4037 passed, 62 skipped), window-state, parity, context-menu, a
20-run soak, and an owner-operated GUI check of tabs, splits, Japanese IME, a
96/120 DPI move and IPC all passed. The overlay-scrollbar check, which could
not measure while another window covered it, passed with the existing topmost
copy of the script. Items left unexercised by individual steps then passed:
file drop, palette jumps, float-on-top, reset window size, the configuration
editor window, startup maximize and fullscreen, and IPC `+new-tab` arguments
(`--title`, `--working-directory` and an `-e` command distinguished from the
default shell).
An owner-operated check on the German layout then passed AltGr symbols,
Ctrl+Alt equivalence, dead-key composition and Ctrl shortcuts. IPC timeout
and injected creation failures were not exercised in that pass. A subsequent
follow-up for [#49](https://github.com/fukuyori/gooztty/issues/49) added
controlled checks, fixed the observed rollback defects, and passed 33
creation cases plus four IPC cases. Both desktop builds passed 128/128
steps. Image inspection found a reserved strip after tab-bar creation
failure; after correction, both desktop builds, all 37 cases and four
capture inspections passed. Verification of this controlled-failure scope
is complete. After the final layout correction, hook-enabled Win32 tests
passed 182 tests with one skipped. The subsequent unfiltered suite during
`.15` preparation included that correction: 4040 passed, 62 skipped,
91/91 steps, exit 0. Issue #49 was closed on 2026-10-18.
The controlled-failure verification used working-tree changes based on
`653033b4c`. See the
[port log](windows-port-log.md#2026-10-15-creation-rollback-and-ipc-ui-timeout-49).
Of the grouped manual checks described under "Verification" below, the
input (keyboard, IME, dragging), display (DPI, layout, recovery) and IPC
areas were covered in this pass, and a following owner-operated check
covered physical mouse input (selection, copy/paste, wheel, context-menu
split, click focus) and appearance (opacity, title-bar colors, blur, light
and dark themes, high contrast). Blur application and the paste are
evidenced in the logs; the rest is owner-confirmed. The restructuring is
complete and #12 is closed. The following rebranding phase, the branch
workflow described in the
[rebranding plan](windows-rebranding-plan.md#12-branch-tiers), became
Section 7 step 8 under the revised schedule and was completed on 2026-10-25,
after #48, F4-F8, the owner-run release, the name indirection and the
pre-cutover upstream synchronization.

The name indirection is a fork-owned `src/brand.zig` usable by the runtime and
the build, holding the current `ghostty` values. Runtime identifiers move to
it first (window classes, display name and titles, branded dialog text, the
IPC pipe prefix, the recovery test environment variables, the Gaussian effect
class string); `IpcProtocol.zig`'s `GHTYIPC1` signature is referenced from it
without changing its bytes. Build and distribution sites (executable name,
`ghostty.rc`, resource layout, release and installer scripts, test scripts)
remain pending and are explicitly scheduled before step 8. Their implementation
stays on `windows`; the product values remain `ghostty` until the rename.

Verification: every split commit runs the build, the Win32 Zig tests, and
`scripts/test-windows-window-state.ps1` against the new executable. Manual
GUI checks are batched by area once its groups are split: input (keyboard,
IME, mouse, divider and tab-bar dragging), display (DPI, layout, appearance,
recovery with `-TestGpuRecovery` and `-TestPowerResume`), and IPC (real
`+new-tab` requests); the final pass runs the checks listed in goal 4.

The following list retains the earlier implementation sequence and its
completion evidence. For remaining work, use the revised schedule above.

1. [#40](https://github.com/fukuyori/gooztty/issues/40): Ctrl+Space double
   sending. Implemented and acceptance-verified at `5d3c06231`; the issue can
   be closed.
2. [#43](https://github.com/fukuyori/gooztty/issues/43): implement DEC private
   mode 9001 (Win32 input mode) so ConPTY receives lossless Win32 key records,
   including the physical identity of Ctrl+Space. The design is recorded under
   "Input correctness: #40 and #43" below. Implemented on 2026-09-29; targeted,
   full-suite, and Ctrl+Space runtime verification passed, while the remaining
   physical-input acceptance cases are listed below.
3. [#1](https://github.com/fukuyori/gooztty/issues/1): unmatched-family
   diagnostics and family-name matching. Measured and documented on
   2026-09-28; no code change was required and the issue can be closed.
4. [#2](https://github.com/fukuyori/gooztty/issues/2): configured
   Regular/Bold/Italic/Bold Italic face selection. Implemented and verified on
   2026-09-28; the issue can be closed after commit.
5. [#3](https://github.com/fukuyori/gooztty/issues/3): upstream font-size
   adjustment. Measured on 2026-09-28; no breakage or code change was found,
   and the issue can be closed after the documentation commit.
6. [#42](https://github.com/fukuyori/gooztty/issues/42): Windows
   system-font fallback. The initial DirectWrite implementation and controlled
   CLI and visual verification are complete. Unicode user-font paths and
   concurrent access to the shared DirectWrite objects are covered by targeted
   tests.
7. [#37](https://github.com/fukuyori/gooztty/issues/37): restore the Windows
   Shift+Insert clipboard-paste default. Implemented and verified with the
   physical shortcut on 2026-09-28.
8. [#38](https://github.com/fukuyori/gooztty/issues/38): prevent renderer
   health publication from retaining a frame permit while blocked. Implemented
   and verified with controlled GPU recovery on 2026-09-28.
9. [#39](https://github.com/fukuyori/gooztty/issues/39): handle expected
   ConPTY pipe-closure errors and unexpected `ReadFile` failures without
   reaching `unreachable`. Implemented and verified with controlled process
   lifecycle checks on 2026-09-28.
10. [#15](https://github.com/fukuyori/gooztty/issues/15): implement the scoped
   Win32 `+new-tab -e` IPC support. Implemented in `c1330c1f9`, `e575087f9`,
   and `4ce993273`, and acceptance-verified on 2026-09-28.
11. [#46](https://github.com/fukuyori/gooztty/issues/46): keep ConPTY's
    console size in step with Ghostty's grid when a `CSI 8 t` resize request
    is ignored. Implemented and verified with the bundled OpenConsole on
    2026-10-12; see "ConPTY size correctness: #46" below.
12. [#36](https://github.com/fukuyori/gooztty/issues/36): call
    `ShellExecuteW` for URLs and the configuration file off the UI thread.
    Reproduced, root-caused, and fixed on 2026-10-12; see "UI-thread shell
    execution: #36" below.
13. [#47](https://github.com/fukuyori/gooztty/issues/47): stop a Debug build
    from panicking when a plain-text URL is Ctrl+clicked. Fixed on
    2026-10-12; see "Debug panic on plain-text URLs: #47" below.
14. Phase 7 F4 [#33](https://github.com/fukuyori/gooztty/issues/33): taskbar
   progress — implemented and accepted; closed on 2026-10-18.
15. Phase 7 F5 [#34](https://github.com/fukuyori/gooztty/issues/34): HTML and
   mixed clipboard output — implemented and accepted; closed on 2026-10-18.
16. Phase 7 F6 [#35](https://github.com/fukuyori/gooztty/issues/35): session
   save and restore — implemented and accepted; closed on 2026-10-18. See
   Section 6 and the feature development plan for the tested scope and
   remaining untested edge cases.
17. Phase 7 F7 [#24](https://github.com/fukuyori/gooztty/issues/24): quick
   terminal and `global:` bindings — implemented and accepted; closed on
   2026-10-18.
18. Phase 7 F8 [#21](https://github.com/fukuyori/gooztty/issues/21): desktop
    and command-finish notifications — implemented and accepted, including
    the bell ([#22](https://github.com/fukuyori/gooztty/issues/22)); both
    closed on 2026-10-18.

#47 follows #36 and precedes F4. It does not affect releases (verified with a
ReleaseFast build), but it crashes the Debug build on an ordinary link click,
which is the build every Windows check runs on, and it was found while
verifying #36. It is a defect in how shared code behaves on Windows, so it is
fixed on `windows` before `gooztty` is created; the fix touches the shared
`src/Surface.zig` and must stay guarded by `builtin.os.tag == .windows`.

#46 and #36 are placed before F4 for the same reason as #37-#39 below: known
correctness defects are addressed before another feature is added. Both are
defects in the port, so they are fixed on `windows` (rebranding plan, Section
1.2), and fixing them before `gooztty` is created avoids carrying them across
the `windows` → `gooztty` merge. #46 comes first because its mismatch was
measured on 2026-10-12 and follows directly from the #45 work; #36 would
freeze every window if it occurs, but it was found by static comparison and
has not been reproduced. #46 does not wait for Phase 1: its fix is expected
in the Windows paths of termio or the pty rather than in `src/apprt/win32`,
which the investigation will confirm. #36 changes `src/apprt/win32`, so its
URL-opening code is first moved to its own file in a separate
behavior-preserving commit (Win32 apprt restructuring above).

#37-#39 are placed between #42 and the larger #15 IPC feature so known
correctness and recovery defects are addressed before adding another Win32
subsystem. #37 comes first because it affects a conventional daily shortcut
and has a narrow fix. #38 follows because a blocked health notification can
stall GPU recovery, despite its lower expected frequency. #39 follows #38
because its release-build failure is serious but requires an unusual ConPTY
read error. #15 followed these bounded fixes and completed its implementation
and acceptance checks on 2026-09-28.

Close each issue after its implementation and acceptance checks pass. Profile
selection [#41](https://github.com/fukuyori/gooztty/issues/41) has no separate
implementation: after #15 passes, record that `+new-tab -e` is the supported
alternative rather than a profile feature, then close #41. Real-hardware
verification and background-blur #11 remain separate from this implementation
order.

Search-bar focus restoration and message-loop routing remain review items.
Physical search IME input and mixed-DPI presentation remain unverified.

Real-hardware verification in the user's environment:

- [#5](https://github.com/fukuyori/gooztty/issues/5): GUI at 144 and 192 DPI (owner-reported 2026-10-18; closed)
- [#6](https://github.com/fukuyori/gooztty/issues/6): high contrast (verified 2026-10-14; closed)
- [#7](https://github.com/fukuyori/gooztty/issues/7): tab accessibility with a screen reader (owner-reported 2026-10-18; closed)
- [#8](https://github.com/fukuyori/gooztty/issues/8): real sleep and resume (confirmed by the owner on 2026-10-17; closed)
- [#9](https://github.com/fukuyori/gooztty/issues/9): multi-hour soak (passed 2026-11-01; closed)
- [#10](https://github.com/fukuyori/gooztty/issues/10): real GPU device loss or driver failure (recovered 2026-11-01; closed; #74 fixed 2026-12-24)

### Detailed scopes

#### Font work: #1, #2, #3, and #42

- [#1](https://github.com/fukuyori/gooztty/issues/1): unmatched font family
  handling. `src/font/SharedGridSet.zig` already logs
  `font-family <style> not found: <name>`. Initial scope and completion
  criteria:
  1. Configure a family that does not exist in a current build.
  2. Check whether the existing warning reaches stderr and the diagnostic
     output; if it does not, fix the log path.
  3. Measure how far family matching reaches with name ID 1 in Japanese and
     English and with name ID 16. The current Win32 `familyMatches()` checks
     only FreeType `family_name` and `Face.name()`, and `Face.name()`
     (`src/font/face/freetype.zig`) returns the first name ID 1 entry it finds
     without choosing a language.
  4. Check that `+list-fonts --family=<name>` returns the same result as
     `font-family`.
  5. Document in the Windows user documentation how to check a family with
     `+list-fonts`.

  Completed on 2026-09-28 with the Debug executable. A deliberately missing
  family produced the existing warning for Regular, Bold, Italic, and Bold
  Italic in the diagnostic stderr log, so the log path needed no code change.
  `+list-fonts "--family=Yu Gothic"` and `font-family = "Yu Gothic"` both
  matched, as did `Moralerspace Neon`; `游ゴシック` and
  `Moralerspace Neon Regular` matched neither path. The installed Yu Gothic
  files contain Japanese and English name ID 1 and ID 16 records. In Yu Gothic
  Medium, ID 1 is `Yu Gothic Medium` and ID 16 is `Yu Gothic`; the query for
  `Yu Gothic` included the Medium face through FreeType's `family_name`.
  The localized Japanese ID 1/16 spelling was not exposed by that path.
  `+list-fonts` therefore agreed with configured-family discovery for every
  measured name. The Windows guide now documents the filtered command, its
  required PowerShell quoting, localized-name behavior, and the family versus
  full-name distinction.

  Out of the initial scope: exact full-name matching, because macOS has a
  measured match for the same string while the current Windows FreeType path
  and Linux matching have not been confirmed, so the behavior as a common
  specification including Windows and Linux is not settled; measure name ID 1
  in each language and ID 16 first, and do not widen the matching
  automatically. Showing close candidates is also out of scope. The shared
  upstream warning text is not changed to mention `+list-fonts`; the Windows
  documentation carries that guidance instead. A mistyped name is never
  silently corrected to another face.
- [#2](https://github.com/fukuyori/gooztty/issues/2): configured face
  selection. Make Win32 `discover()` select the Regular, Bold, Italic, and
  Bold Italic faces of a configured family using upstream descriptor/style
  semantics. Candidates within the same family are ranked, and Regular is
  preferred over Bold for a Regular request. When an explicitly requested
  Bold or Italic attribute does not exist, discovery fails and the upstream
  `completeStyles` synthetic style handling takes over. Named instances are
  included only as far as normal enumeration returns them;
  variable-axis-specific handling is out of the initial scope. Honor the
  `font-style` style string with upstream descriptor semantics. The internal
  matching API is an implementation detail, not a product decision; any API
  selected during implementation must preserve the supported Windows version.
  System fallback after the configured faces do not contain a character is
  not part of #2 and is tracked separately in #42.

  Implemented on 2026-09-28. Win32 `discover()` collects every matching face,
  requires at least one match for the requested traits or explicit style, and
  ranks trait matches, exact/fuzzy style names, and glyph count before
  returning candidates. All faces in a scanned TTC are considered. An absent
  explicit style returns no discovery result so shared `completeStyles`
  remains responsible for synthesis. `discoverFallback()` retains its former
  unranked first-glyph-match path so this change does not pre-empt #42.
  Targeted Windows tests select Arial Regular, Bold, Italic, and Bold Italic
  and reject a missing explicit style. `zig build` passed. A configured
  Moralerspace Neon installation with separate Regular and Bold files selected
  those faces separately; missing Italic and Bold Italic faces returned no
  discovery result and were synthesized. Captured Latin and Japanese text
  showed distinct Regular, Bold, Italic, and Bold Italic rendering without
  missing glyphs or visible cell overflow. The test exited without a remaining
  Ghostty process.
- [#3](https://github.com/fukuyori/gooztty/issues/3): configured/fallback font
  size adjustment. Keep the current upstream `.ic_width` adjustment (upstream
  #7840) unchanged while measuring the existing behavior. No automatic
  adjustment is added for configured families and no fork-specific setting is
  added. The measurement checks that the upstream behavior does not break on
  Windows: a primary without ideographs (estimated `ic_width`) and a primary
  with ideographs (real `ic_width`), fallbacks such as BIZ UDGothic and Noto
  CJK, 12, 16, and 24 pt, 100/125/150/200% DPI, two-cell full-width characters,
  baseline, top/bottom clipping, apparent height, automatic fallback versus
  an explicitly configured family, and screen captures. Unless clipping or a
  broken cell width is found, #3 needs no code change. The future system
  fallback implementation must follow the result of #3, but does not block
  completing #3.

  Completed on 2026-09-28 without a code change. With Cascadia Code NF as the
  primary, automatic and explicitly configured BIZ UDGothic were captured at
  12, 16, and 24 pt on a 96-DPI display. The 16 pt pair was then captured in
  windows whose DPI was verified with `GetDpiForWindow` as 96, 120, 144, and
  192 (100%, 125%, 150%, and 200%). Full-width characters remained on two
  cells with no baseline failure or top/bottom clipping. At 200%, long lines
  wrapped because the fixed window contained fewer cells; this was not glyph
  clipping. Automatic BIZ UDGothic was visibly larger than the same explicitly
  configured face at every measured size and DPI, confirming the existing
  `.ic_width` versus `.none` distinction. Noto Sans JP was also compared at
  16 pt and 100% using `font-codepoint-map` for the adjusted path and a second
  configured family for the unadjusted path; it showed little visible size
  difference and no layout failure. `+show-face` confirmed BIZ UDGothic and
  Noto Sans JP for both paths. Moralerspace Neon measured the
  primary-with-ideographs branch: `+show-face` confirmed that the primary
  supplied U+6C34 `水`, the metric source for a real `ic_width`, while missing
  U+9F98 `龘` used `微軟正黑體`. Automatic and
  explicitly configured `微軟正黑體` looked nearly identical, retained
  two-cell placement, and showed no clipping at 16 pt and 96 DPI. Screen
  captures were inspected for every reported condition. The evidence does not
  justify changing the upstream default or adding a fork-specific setting.
- [#42](https://github.com/fukuyori/gooztty/issues/42): Windows system-font
  fallback after the configured faces do not contain a requested character.
  The initial implementation uses DirectWrite `MapCharacters` with the system
  font collection, the user's Windows locale, the primary Regular family, and
  Regular/Normal/Normal traits. It preserves the upstream order of configured
  fonts, embedded symbol and Noto emoji faces, then system fallback. It does
  not reorder the result, hardcode `ja-JP`, use `FontLink\SystemLink`, apply
  the returned scale, or carry primary-font variation axes to the unrelated
  fallback face.

  Discovery remains one Unicode scalar at a time, including a UTF-16 surrogate
  pair for a supplementary scalar, so the upstream resolver and shaper retain
  responsibility for presentation selectors and ZWJ sequences. The returned
  DirectWrite face is accepted only when it has exactly one local font file;
  its local path and `IDWriteFontFace::GetIndex()` are passed to the existing
  FreeType/`DeferredFace` path, which verifies that the selected face contains
  the requested glyph. Non-local and multi-file faces are logged and rejected;
  variable instances and simulated styles are not applied in this initial
  scope.

  On 2026-09-28, the UTF-16 scalar test, targeted Windows font-discovery test,
  and Debug build passed. With Consolas as the configured primary,
  `+show-face` selected `Yu Gothic UI` for U+65E5 and `MingLiU-ExtB` for
  supplementary U+20000; both diagnostic runs exited 0. Captured terminal
  output at 12 and 24 pt showed Japanese text, U+9F98, and U+20000 as rendered
  glyphs rather than replacement boxes. Cell boundaries, baseline, top/bottom
  clipping, and overlap with following Latin descenders were normal. A review
  then fixed cleanup when DirectWrite and FreeType disagree and made the
  primary family optional: a missing or non-UTF-8 family name now continues
  with a null DirectWrite base family instead of disabling system fallback.

  A targeted Windows test copied an embedded font beneath a Japanese directory
  and filename. `FT_New_Face` could not open that UTF-8 path, so the Windows
  fallback loader now reads the file through Zig's Unicode-aware filesystem
  API and opens it from memory when direct path loading fails. The deferred
  face retains those bytes for its metadata face; the final loaded face gets
  its own copy and owns it after the deferred face is destroyed. Face indexes
  are preserved for collections. Separate tests verify Unicode-path usability
  regardless of the active Windows code page and the memory-backed metadata
  and independently loaded faces.

  This memory path is limited to DirectWrite system fallback. Configured-family
  discovery still opens scanned files by path, so a configured user font under
  a non-ASCII profile path may fail independently of #42 and should be tracked
  separately if reproduced. The memory path also duplicates the complete font
  while converting a deferred face to a loaded face. This may temporarily cost
  tens of megabytes for a large CJK collection, but is accepted for the uncommon
  Unicode-path fallback case rather than optimized in this issue.

  Access to the shared DirectWrite fallback and font collection is serialized
  around the complete mapping and conversion operation. The optional
  `DirectWrite` value is accessed by pointer so its mutex is never copied. A
  four-thread test concurrently resolved ASCII, Japanese, rare CJK, and a
  supplementary-plane ideograph through the same DirectWrite objects. This
  work does not expand the completion conditions of #1, #2, or #3.

#### Windows correctness: #37, #38, and #39

- [#37](https://github.com/fukuyori/gooztty/issues/37): Shift+Insert is first
  bound to `paste_from_clipboard`, then overwritten by
  `paste_from_selection`, which the Win32 runtime does not support. Fixed by
  retaining the standard clipboard binding on Windows while preserving the
  upstream default on every other platform. The targeted
  Windows default-keybinding test and `zig build` passed. With the clipboard
  set to `SHIFT_INSERT_37_OK`, one physical Shift+Insert followed by Enter
  produced the exact token and the test displayed `PASS: clipboard text pasted
  exactly once.` on 2026-09-28.
- [#38](https://github.com/fukuyori/gooztty/issues/38): `frameCompleted`
  publishes a health transition with an indefinitely blocking mailbox push
  before releasing the frame permit. On Windows only, fixed by releasing the
  swap-chain frame before publishing health, so a full surface mailbox cannot
  retain the frame permit while the D3D11 renderer waits for the UI thread.
  Non-Windows platforms retain upstream's health-before-release order: Metal
  invokes completion from a GPU callback, and releasing first could let swap-
  chain teardown free the renderer before that callback finishes using it.
  Renderer-targeted tests passed. A test-hook Debug build completed five
  consecutive controlled GPU recovery cycles, and a separate cycle completed
  after two injected recovery failures; both checks recreated resources,
  preserved the terminal session, exited normally, and left no forced
  termination. The exact full-mailbox stall was not injected. D3D11 can still
  block in health publication while holding `draw_mutex`; whether the UI thread
  can acquire the same mutex in an opposing order remains an unverified,
  separate investigation. The custom-shader double-release path also remains
  outside this issue.
- [#39](https://github.com/fukuyori/gooztty/issues/39): the Windows ConPTY read
  loop reaches `unreachable` for every `ReadFile` failure except
  `OPERATION_ABORTED`. Fixed by preserving the existing cancellation path,
  treating `BROKEN_PIPE`, `PIPE_NOT_CONNECTED`, and `INVALID_HANDLE` as normal
  end of stream, and logging then exiting the reader for every other error.
  The existing shutdown sequence is unchanged. The error classification has a
  targeted test. A normal PowerShell child exited with status 0 and Ghostty
  exited with status 0. After forcibly terminating a sleeping PowerShell child,
  Ghostty preserved its existing abnormal-exit display; closing that window
  then stopped the IO thread, closed the surface, exited with status 0, and left
  neither process running. The standard window-state check also exited with
  status 0 without forced termination. The three pipe-close error values and an
  unexpected `ReadFile` failure were verified through the classification test,
  not injected into a live ConPTY read.

#### ConPTY size correctness: #46

Status: **Implemented** on 2026-10-12 for the bundled OpenConsole; the
inbox conhost remains a limitation.

- **Defect:** the bundled OpenConsole applies `CSI 8 ; rows ; cols t` to its
  own console buffer and also passes the sequence to Ghostty. When Ghostty does not
  resize (`vt-window-resize-allowed = false`, the default, or a Win32 window
  that is maximized, minimized, fullscreen, snapped, or holds more than one
  surface), the shell sees a console size that differs from Ghostty's grid
  until the next resize. Programs that size their output from the console
  then draw for the wrong grid.
- **Measured on 2026-10-12** (recorded in the
  [port log](windows-port-log.md) for #45): starting at 80×24, after
  `CSI 8;30;100 t` the shell reported 100×30 in every case, while Ghostty
  stayed at 80×24 with the default configuration and at 250×67 while
  maximized.
- **Investigation:** resending `ResizePseudoConsole` with Ghostty's
  unchanged grid (a 1px window nudge) returned the console to Ghostty's size,
  so ConPTY does not skip a resize to the size it was last given. Filtering
  the sequence cannot help, because ConPTY has already resized when Ghostty
  receives it. A ConPTY flag was not investigated.
- **Fix:** on Windows, `Surface.resizeWindow` always queues a
  `conpty_resync` IO message when it returns, whether the request was
  disabled, ignored, accepted, or failed. The IO thread coalesces it with
  resizes: a pending resize sets the pty size itself, and otherwise only the
  backend is resized to the current grid, leaving terminal state
  (synchronized output, size reports) untouched. The design compared
  resending on receipt (briefly restores the old size before an accepted
  resize) and resending only when the apprt rejects (misses disabled
  requests and accepted requests that leave the size unchanged), following a
  Codex design review.
- **Verified on 2026-10-12** with the bundled OpenConsole and no window
  nudge: the shell's console matched Ghostty's grid with the request
  disabled (80×24), allowed (100×30), while maximized (250×67), for
  `CSI 8;20 t` (80×20), and for an oversized `CSI 8;200;400 t` clamped to
  the work area (249×66). Each run queued one resync. `zig build test` and
  `scripts/test-windows-window-state.ps1` pass.
- **Limitation:** with the inbox conhost (used only when `conpty.dll` and
  `OpenConsole.exe` are missing), the console still takes the requested
  size, but the sequence did not reach Ghostty in three of three runs, so
  Ghostty cannot detect the change.
- **Not verified:** real TUIs and Vim's `:set columns=` / `:set lines=`, and
  a deterministic test of the coalescing order.

#### UI-thread shell execution: #36

Status: **Implemented** on 2026-10-12.

- **Defect:** the Polter fork recorded that two close `ShellExecuteW` calls
  on the thread that owns the windows, the first one cold, froze every
  window. Only that finding was used; Polter's code was not.
- **Reproduction:** Ctrl+clicking an OSC 8 `http://` link twice in a fresh
  Debug instance hung the UI thread, by automated input and by hand. Opening
  the configuration file twice did not hang in four runs.
- **Root cause** (non-invasive `cdb` stack of the hung UI thread):
  `processLinks` runs with the renderer state mutex held and calls
  `open_url`; the Win32 handler called `ShellExecuteW` on the UI thread,
  which dispatched the Ctrl key-up while waiting; the re-entered
  `keyCallback` → `modsChanged` locked the same non-recursive mutex on the
  same thread. A Codex review found the same deadlock through the OSC 8
  confirmation and blocked-link `MessageBoxW` (`WM_KILLFOCUS` →
  `focusCallback`).
- **Fix:** `src/apprt/win32/ShellOpen.zig` (split from `App.zig` first
  without behavior changes). `open_url` only copies the request into a
  queue and arms a timer on the wakeup window; the outermost message loop
  runs the queue, outside every core callback, and the timer keeps the loop
  returning until it has. The URL policy and its dialogs run there, and
  `ShellExecuteW` runs on a detached worker that initializes COM (STA,
  OLE1DDE disabled), has no owner window, allocates from the process-lifetime
  page allocator, and logs failures with a job id and `GetLastError` but
  never the URL. Queued requests are discarded once `WM_QUIT` is pending.
- **Behavior changes:** `open_url` reports a queued request as handled, so a
  later shell failure no longer falls back to the core opener; opening the
  configuration file reports that the worker started; several opens may reach
  the shell out of order.
- **Verified on 2026-10-12:** by hand, double Ctrl+click on an OSC 8 web link,
  a custom-scheme link (confirmation dialog), and a `file:` link (blocked
  dialog) left the window responsive. The Win32 tests and
  `scripts/test-windows-window-state.ps1` pass; the full `zig build test`
  passed on the split commit. The final revision (drain timer, quit check,
  worker allocator) was checked by hand the same way: the web link opened
  the browser twice (two shell opens in the log) and both dialogs returned
  to a responsive window.
- **Remaining:** a closed window's handle reused by a newer Ghostty window
  can parent a queued dialog. The first Ctrl+click on an inactive window
  only activates it and does not open the link (existing behavior). In a
  Debug build, Ctrl+clicking a plain-text URL panics in
  `Surface.resolvePathForOpening`, which joins the URL to the pwd and
  checks it as a file; this is separate from #36.

#### Debug panic on plain-text URLs: #47

Status: **Implemented** on 2026-10-12.

- **Defect:** for a link detected in plain text, `Surface.processLinks` calls
  `resolvePathForOpening`, which joins the text to the terminal's pwd and
  checks the result with `std.Io.Dir.accessAbsolute`. For a URL the joined
  path contains `:` after the first component; NT returns
  `OBJECT_NAME_INVALID`, and Zig's std panics on that status in Debug builds.
- **Measured on 2026-10-12:** Ctrl+clicking `http://127.0.0.1:65530/` printed
  as plain text panicked a Debug build at `4985657fb` (once by automated
  input, once by hand, same stack). A ReleaseFast build of the same commit
  opened the browser and kept running.
- **Fix:** the new fork-only `src/os/windows_path.zig` provides
  `isCheckable`, which rejects a path with `:` after an optional drive or
  device prefix, the other characters NTFS forbids in names, control
  characters, a component longer than 255 UTF-16 code units, a path too long
  for std's fixed conversion buffer, or text that is not valid WTF-8. On
  Windows, `resolvePathForOpening` returns null for such a joined path, and
  for one that is still relative (`D:notes.txt` against a pwd on another
  drive, which `accessAbsolute` asserts against), so the text opens as is.
  Shared-code changes: a guarded block in `src/Surface.zig` and three lines
  in `src/os/main.zig` (export and Windows test reference). A Codex review
  found the component, total-length, and drive-relative cases.
- **Limitations:** an alternate data stream (`./file.txt:stream`) is no
  longer resolved against the pwd and opens as typed. A URL with `..`
  segments (`http://host/../../file`) can still collapse into a file under
  the pwd; that predates #47 and does not panic.
- **Verified on 2026-10-12:** by hand on the Debug build, Ctrl+clicking the
  plain-text `http://127.0.0.1:65530/` opened the browser without a panic,
  and `./notes.txt` printed in the terminal opened relative to the working
  directory. Unit tests cover valid and invalid paths.

#### Input correctness: #40 and #43

- [#40](https://github.com/fukuyori/gooztty/issues/40): Ctrl+Space sent twice.
  Fixed at `5d3c06231`. The Win32 surface now records a consumed or closed
  physical key's scan code and extended-key flag and suppresses matching
  translated character messages. An ignored physical event does not suppress
  its character input.

  The code path is known: `TranslateMessage` runs before dispatch;
  `WM_KEYDOWN` sends Ctrl + text keys as physical events and clears
  `pending_text_key`; a printable `WM_CHAR` can then send a second event.
  `pending_text_key == null` alone is not a safe suppression condition because
  it covers both a physical event that returned `.consumed` and one that
  returned `.ignored`, where the character message may be the only input.
  First capture a reproduction log through `WM_KEYDOWN`, `TranslateMessage`,
  `WM_CHAR`, the Ghostty key event and result, and the bytes written to the
  PTY. The fix applies to Ctrl combinations that reproduce this same path, not
  only Ctrl+Space.

  Implementation approach: after a physical `WM_KEYDOWN` or
  `WM_SYSKEYDOWN` returns `.consumed` or `.closed`, store its scan code and
  extended-key flag on the Win32 surface. Suppress every following
  `WM_CHAR`/`WM_SYSCHAR` with the same values until the next keydown or keyup,
  rather than suppressing only one UTF-16 code unit. This covers surrogate
  pairs and layouts that produce multiple character messages. Clear
  `pending_high_surrogate` when suppressing, but retain the suppression state
  until the next `WM_KEYDOWN`, `WM_SYSKEYDOWN`, `WM_KEYUP`, or `WM_SYSKEYUP`
  (including `VK_PROCESSKEY`), or until focus loss. If the physical event
  returns `.ignored`, do not suppress the character message and clear any
  previous suppression state. Record `.closed` too because native
  teardown is posted asynchronously; repeated close requests are already
  guarded by `close_requested`.

  The design review required the following checks before implementation.
  Win32 does not
  guarantee a one-to-one relationship between key and character messages, and
  the high word of a character message's `lParam` describes the most recent
  preceding keydown. Verify matching scan codes, extended-key flags, and
  repeat counts for Ctrl+Space; repeat sequences and each `keyCallback`
  result; surrogate and multiple-character output; Ctrl + dead key followed
  by another character; and the ordering of `WM_CHAR` and
  `WM_CLOSE_SURFACE`. Also record the existing Alt/`WM_SYSCHAR` path, but do
  not expand #40 to an Alt or dead-key-state fix without reproduced evidence.
  Acceptance completed on 2026-09-28 with the Debug executable built from the
  fix: normal mode produced one NUL for Ctrl+Space; kitty protocol produced one
  `CSI 32;133u` (Ctrl plus the active lock modifier) and no trailing space;
  `unconsumed:ctrl+space=scroll_to_bottom` passed one NUL without duplication;
  and the available Ctrl combinations produced one PTY input each. Microsoft
  IME converted and committed `日本語`, and the UTF-8 bytes were verified in
  the captured file. Holding Ctrl+Space produced one kitty sequence and no
  automatic repeat on this system. Ctrl+[ and Ctrl+- remained owned by other
  shortcuts and could not be disabled, and AltGr was unavailable with the
  tested JIS/Microsoft IME layout; these cases were explicitly excluded from
  this environment's acceptance rather than marked as passed. The test exited
  without a remaining Ghostty process. Targeted Win32 tests and `zig build`
  had already passed before the real-input checks.

- [#43](https://github.com/fukuyori/gooztty/issues/43): preserve Win32 key
  identity through ConPTY by implementing DEC private mode 9001. A JIS-layout
  Ctrl+Space currently reaches ConPTY through the legacy encoder as NUL, from
  which ConPTY reconstructs Ctrl+Shift+2 (`VK_2`, scan code 3) instead of the
  original Ctrl+Space. The literal quote reported by the issue was not
  reproduced locally, but the lossy conversion and incorrect reconstructed
  Win32 key record were captured directly. The native Win32 input sequence for
  the tested left-Ctrl+Space is `ESC[32;57;32;1;8;1_` on press and the
  corresponding sequence with key-down set to zero on release.

  Activation follows the terminal mode only. Parse DECSET/DECRST 9001 into a
  shared terminal mode and add the required public macro to
  `include/ghostty/vt/modes.h`; do not enable the mode merely because Ghostty
  is running on Windows. OpenConsole sends `?9001h` when starting a ConPTY,
  sends `?9001l` when ending it, and sends the set sequence again after RIS.
  Kitty keyboard encoding has priority over Win32 input mode, matching Windows
  Terminal. Otherwise use Win32 encoding only when mode 9001 is set and the
  `KeyEvent` carries Win32 metadata. A mode-9001 event without that metadata,
  including an event produced by a non-Windows apprt, retains the existing
  encoder behavior.

  Add optional Win32 metadata to `KeyEvent` with the fields needed for
  `KEY_EVENT_RECORD`: virtual-key code, scan code, Unicode value, key-down
  state, control-key state, and repeat count. Encode them as
  `CSI Vk;Sc;Uc;Kd;Cs;Rc_`. In this mode the Win32 apprt forwards presses,
  releases, modifier-only events, and keys that the shared key mapping reports
  as `.unidentified`; these events must not depend on the legacy encoder
  producing bytes.

  Character-producing input has two distinct sources. For text keys where
  `shouldDispatchKeyPress` is false (unmodified, Shift-modified, and AltGr
  input) and for committed IME text, retain the physical metadata in
  `pending_text_key` when available and use the Unicode value actually received
  in `WM_CHAR`/`WM_SYSCHAR`. For keys sent from `WM_KEYDOWN`, including
  Ctrl-modified keys, left-Alt-modified keys, and non-character keys, compute
  the Unicode value there with `ToUnicodeEx` using the actual modifier state and
  flag `0x4`, so the query does not mutate the keyboard's dead-key state; use
  zero when the key produces no character.
  Thus Ctrl+Space carries Unicode 32 even though the legacy encoding would have
  reduced it to NUL. Keep the #40 scan-code suppression: when the keydown is
  consumed or closes the surface, discard its later translated character
  message rather than emitting a duplicate.

  Windows Terminal's character path resolves a virtual key from the preceding
  matching key event, then from the scan code, then from the character, and
  synthesizes a key-down record. Follow that order where Ghostty has the same
  information. IME-consumed `VK_PROCESSKEY` events themselves remain excluded;
  committed IME characters use their actual `WM_CHAR` value and the available
  scan-code/virtual-key metadata, falling back to virtual key zero only when it
  cannot be recovered. Do not bypass Win32 input mode by sending committed IME
  text as plain UTF-8.

  Binding handling remains authoritative. `maybeHandleBinding` already records
  a consumed press in `last_trigger` and consumes its matching release, so the
  implementation must preserve that behavior and test that neither event leaks
  to ConPTY. The `.ignore` action returns `.ignored` before setting
  `last_trigger`; verify it separately during implementation rather than
  treating it as a consumed binding.

  Focused tests must cover mode set/reset and Kitty priority; exact Win32
  formatting; Ctrl+Space press and release; modifier-only and otherwise
  unidentified events; the `WM_CHAR`/`pending_text_key` path; the
  `WM_KEYDOWN`/`ToUnicodeEx` path; IME commit; legacy fallback when Win32
  metadata is absent; suppression of the release after a consumed binding; and
  preservation of #40's translated-character suppression. Runtime acceptance
  must capture Ghostty's receipt of `?9001h` and the resulting raw ConPTY input
  records with both the bundled OpenConsole and the OS-provided ConPTY fallback,
  then exercise physical Ctrl+Space, ordinary text, release events,
  modifier-only input, bindings, and Japanese IME composition/commit. Build and
  unit-test success alone are not acceptance evidence.

  Implemented on 2026-09-29. The shared terminal state now parses and exposes
  mode 9001, including the public libghostty-vt mode macro and snapshot bit;
  `KeyEvent` carries optional Win32 metadata; the encoder applies Kitty first,
  Win32 second when both the mode and metadata are present, and legacy encoding
  otherwise. The Win32 apprt supplies metadata from both the direct key path and
  the pending `WM_CHAR` path, including key-up, modifier-only, and unidentified
  records. Targeted tests, `zig build -Demit-lib-vt`, `zig build`, and the full
  `zig build test --summary all` passed (3904 passed, 62 skipped). Runtime logs
  showed receipt of `?9001h` for both the bundled OpenConsole and the OS ConPTY
  fallback. With IME off, physical left-Ctrl+Space produced matching key-down
  and key-up records with `VK=32`, scan code 57, Unicode 32, and control state
  40 in both paths. Control state 40 includes left Ctrl and the enabled NumLock
  state. A run with IME on showed the IME consuming the Space press; it is not
  counted as Ctrl+Space terminal-input acceptance. That run also delivered the
  real Space key-up record without a matching key-down record, confirming that
  an IME-consumed `VK_PROCESSKEY` press can be followed by a normal release.
  Physical acceptance with the bundled OpenConsole then verified ordinary `a`
  as matching key-down/key-up records (`VK=65`, scan code 30, Unicode 97), and
  left Shift alone as modifier-only press/repeat/release records. A temporary
  consumed `Ctrl+B` binding allowed the Ctrl records through but suppressed
  both B press and B release. Microsoft IME composition committed `あ` as a
  Win32 key-down record with `VK=0`, scan code 0, and Unicode 12354 (`U+3042`),
  rather than bypassing mode 9001 as plain UTF-8. The IME run also recorded
  releases for IME-consumed Convert, A, and Enter presses without corresponding
  key-down records. The `ReadConsoleInputW` probe continued normally and
  received the committed character, but the effect of unmatched releases on
  other ConPTY applications remains unevaluated. A layout with dead keys must
  also verify key-down and key-up records: Win32 currently receives a dead key
  through `WM_DEADCHAR`, which the apprt does not handle, so a release may
  otherwise arrive without its press. The tested JIS/Microsoft IME layout does
  not provide that acceptance case.

  This downstream mode also extends shared snapshot state. It currently owns
  mode bit 43 and raises the Kaitai schema maximum to 44 bits. If upstream adds
  another mode at the end of `modes.zig`, its bit assignment can collide with
  this fork, requiring an explicit ordering decision during the merge and a
  snapshot-compatibility review. This matters before persistent snapshots are
  used by work such as #35 session save/restore. The
  `consumedBindingRelease` extraction in shared `Surface.zig` is behaviorally
  neutral and exists only to test release suppression, but it is another
  downstream change to reconcile in future upstream merges.

  This implementation necessarily touches shared upstream files, including
  `src/terminal/modes.zig`, `src/input/key.zig`, `src/input/key_encode.zig`, and
  `include/ghostty/vt/modes.h`. Keep those changes minimal and isolated because
  they add likely conflict points during future upstream merges; the Win32
  collection and reconstruction logic remains in the Win32 apprt.

#### CLI IPC and profiles: #15 and #41

- [#15](https://github.com/fukuyori/gooztty/issues/15): CLI IPC, limited to
  `+new-tab -e`. `+new-window`, the quick terminal, splits, and profiles are
  out of scope. Implemented in `c1330c1f9`, `e575087f9`, and `4ce993273`.
  Decisions:
  - Transport: a byte-mode named pipe. Use the stable fork-specific internal
    namespace
    `\\.\pipe\fukuyori.ghostty.win32-ipc-<session-id>-<sid-hash>-<channel>`;
    do not derive it from the display name or product version. `<channel>`
    separates Debug from release builds so a development process cannot claim
    the distributed application's endpoint. Protocol versions remain in the
    request header, not in the pipe name.
  - Server ownership: the first process owns the endpoint. Use
    `FILE_FLAG_FIRST_PIPE_INSTANCE` only for the initial pipe instance; any
    additional concurrent instances omit it. A later process that cannot own
    the endpoint logs that IPC service is disabled for that process.
  - Ghostty not running: report an explicit error and exit 1; launching is
    later work. On `ERROR_PIPE_BUSY`, wait for the pipe for a bounded interval
    and retry instead of treating it as no server.
  - Target, following upstream GTK (`src/apprt/gtk/class/application.zig`):
    `--surface-id` 0 or unset uses the focused surface, an ID that is not
    found falls back to the focused surface, and with no focused surface a
    new window is created. Return and log whether the requested ID or a
    fallback target was used.
  - Focus: select the newly created tab, matching upstream GTK, but do not use
    `AllowSetForegroundWindow` and do not force an existing background window
    to the foreground. A newly created window follows the normal Win32 window
    creation and display path.
  - Arguments: carry `surface_id` separately in the request envelope and send
    the CLI argument array as is. A Win32-specific parser mirrors GTK
    `Overrides.parse` for `-e`, `--command`, the automatically inserted
    `--working-directory`, `--shell-integration`, and `--title`; do not move
    the GTK parser into shared code. An invalid command fails the request, an
    invalid shell-integration value is warned about and ignored, and every
    argument after `-e` belongs to the command. Extend Win32 `WindowOptions`
    and the new-tab/new-window initialization path with working-directory and
    explicit shell-integration overrides rather than always replacing a
    supplied value with `detect`.
  - `--class`: not supported in the initial scope, stated explicitly.
  - Protocol: versioned, UTF-8, and length-prefixed. A request contains magic,
    version, action (`new_tab` initially), `surface_id`, and length-prefixed
    arguments. Responses distinguish success, target fallback, invalid
    request, unsupported version, and internal error. Limit the complete
    payload to 64 KiB and the argument count to 1024; reject an oversized
    request without allocating or reading beyond those limits.
  - ACL: build a DACL from the server token's logon SID, allow only the same
    logon session, and use `PIPE_REJECT_REMOTE_CLIENTS`. Do not add a special
    elevation bypass. Real-hardware checks on 2026-09-28 created and displayed
    a tab in both directions: an elevated client reached a non-elevated server
    (`IPC ADMIN TO USER` / `IPC_ADMIN_TO_USER_OK`), and a non-elevated client
    reached an elevated server (`IPC USER TO ADMIN` /
    `IPC_USER_TO_ADMIN_OK`). Neither direction returned `AccessDenied`.
  - Completion and timeout: a pipe worker posts a window message to an
    app-owned UI window, not the `WM_WAKEUP` thread-message path, then waits
    for the UI result. Report success only after the UI thread has created and
    selected the tab. If the UI does not answer within the bounded timeout,
    print that completion is unknown and the tab may still be created later,
    then exit 1; do not introduce a fork-specific timeout exit code.
  - Acceptance on 2026-09-28: the targeted Win32 IPC tests and Debug build
    passed. A missing server produced the documented error and exit 1. Real
    requests created and selected tabs with explicit and implicit
    `GHOSTTY_SURFACE_ID` targeting, target fallback, `-e`, `--title`,
    `--working-directory`, and `--shell-integration=none`. Requests completed
    while the tab-title and close-confirmation dialogs were open and while the
    window was being moved or resized. Two concurrent requests completed, both
    elevation combinations above succeeded, and final shutdown left no
    Ghostty or test-command processes.
- [#41](https://github.com/fukuyori/gooztty/issues/41): per-tab profile
  selection. Decided not to implement: upstream has no profile selection, and
  a fork-specific profile or launch menu is not added. The completed #15
  implementation provides `ghostty +new-tab -e <command>` as the supported
  way to open a tab with a specific shell, but it is not a profile feature.
  Record that alternative in #41 and close it; there is no separate #41 code
  change.

#### System-fallback follow-up topics for #42

- Measure fallback search time and `SharedGrid` exclusive-lock hold time before
  deciding on two-phase lookup or a cross-grid negative cache.
- Verify emoji in separate stages: selected face, FreeType COLR/CPAL
  detection, actual color rendering, and a screen capture. VS16, skin tones,
  and ZWJ sequences may be separate issues.

Out of scope for the font work: a notification UI for unmatched families,
hardcoding `ja-JP`, and a fork-specific monospace-first reordering of fallback
candidates.

#### Separate product decision

- [#11](https://github.com/fukuyori/gooztty/issues/11): background blur
  support or limitation. It is not part of the ordered implementation queue
  above.

#### Kitten compatibility investigation: #44

Status: **Under consideration**; implementation scope and priority have not
been decided. [#44](https://github.com/fukuyori/gooztty/issues/44) tracks
`kitten icat`, `diff`, `themes`, `hints`, and `transfer`. This is a research
and design item outside the ordered implementation queue and Phase 7 F1-F8.
The existing graphics and keyboard protocols do not establish that the
individual kittens work in this Windows fork.

| Kitten | Existing foundation | Investigation and remaining work |
|---|---|---|
| `icat` | Kitty Graphics rendering is implemented in Phase 2; recorded display verification uses `terminal-browser` only | Verify image display, placement, deletion, and resize with the actual kitten; distinguish stream, file, and memory transfer across Windows, WSL, and SSH. Shared-memory support remains tracked by [#29](https://github.com/fukuyori/gooztty/issues/29) |
| `diff` | Kitty Keyboard Protocol and image rendering are implemented; Ghostty has no builtin diff viewer | Verify text, directory, and image diffs, search, key input, and mouse operation; identify missing protocol support or execution-environment constraints |
| `themes` | Ghostty has its own `theme` setting and `+list-themes` listing/preview implementation | Compare existing Ghostty functionality with kitten integration or theme conversion; distinguish temporary OSC color previews from persistent configuration and verify restoration, reload, and restart behavior |
| `hints` | URL and OSC 8 link opening exist; keyboard selection through text labels is not implemented | Compare kitten integration with a native Ghostty feature; define screen-text acquisition, hint rendering/filtering, open/paste actions, IME, split-pane, scrollback, and cancellation behavior |
| `transfer` | Kitty File Transfer Protocol (OSC 5113) is not implemented; DnD and clipboard protocols are separate | Decide send/receive scope, user permission prompts, path validation, overwrites, cancellation, size limits, WSL/SSH behavior, and Windows link/attribute/permission handling; consider delta transfer separately |

Investigation completion criteria:

- Record the kitten version and acquisition/execution method; verify native
  Windows, WSL, and SSH execution separately rather than assuming availability.
- Test `icat` and `diff` first, recording logs, actual display or captured
  images, and real input results. Keep unverified cases explicitly unverified.
- For each kitten, choose existing Ghostty functionality, a compatibility fix,
  implementation after design, or out of scope, with reasons and acceptance
  conditions. Review shared-core impact, upstream compatibility, and the
  licenses of any referenced or reused code and themes.
- Update this roadmap with the decisions and priority, and create separate
  implementation issues where needed. This investigation does not commit the
  project to implementing all five kittens.

Deferred refactoring:

- [#12](https://github.com/fukuyori/gooztty/issues/12): no longer deferred;
  it is the "Win32 apprt restructuring" step above
- [#13](https://github.com/fukuyori/gooztty/issues/13): render directly to the back buffer when no custom shader is used

Release history and evidence for already distributed builds remain in
[release notes](windows-release-notes.md) and Section 8 of this roadmap.

## 8. Verification Matrix

`Not verified` means that real-hardware verification is not complete even if
the code exists.

The Win32 extraction rows preserve the scope of each dated run. For later
coverage of their pending items, use the final verification row and the
[port log](windows-port-log.md#2026-10-15-win32-apprt-restructuring-final-verification-12);
for example, AltGr, mixed DPI and grouped manual checks were subsequently
covered. Completion of the restructuring does not imply that every earlier
limit was exercised. IPC timeout and creation-failure rollback (#49) now
have a separate follow-up row below. OpenGL,
forced Acrylic fallback, terminal/divider capture loss, broader accessibility
acceptance and the ISO-only AltGr+< key remain outside the recorded final
pass. The partial IME commit correction (#48) has its own verification row.

| Category | Test item | Current |
|---|---|---|
| Input | Partial IME commit overlap (#48) | Done (2026-10-16). The trace confirmed that the terminal cursor moved after the commit notification while the IMM composition point stayed at the old origin. Cursor tracking during composition corrects the placement. Normal and diagnostic Debug builds passed 128/128 steps; Win32 tests passed 182 with one skipped; six controlled placement/lifecycle groups and window-state regressions passed. The owner confirmed no overlap during physical Japanese IME partial commit; the probe recorded `庭にはにわ`, matching UTF-8 bytes, exit 0 and no crash/leak marker. See the [port log](windows-port-log.md#2026-10-16-partial-ime-commit-diagnostics-48) for hashes and logs |
| Win32 lifecycle | Creation rollback (#49) and IPC UI timeout | 2026-10-15, follow-up verified as working-tree changes based on `653033b4c`: 33 creation cases plus four IPC cases passed, no forced termination/crash/leak diagnostics or observed process leftovers. Ordinary-build test controls were rejected; normal tab creation/exit, window-state and four modal-action cases passed. Win32 tests with and without hooks each passed 182 tests, one skipped; the full suite before the fallback-layout correction passed 4039 tests with 63 skipped, 91/91 steps, exit 0. The port log explains the misleading `failed command:` line from the Zig runner. Image inspection exposed a reserved strip with no tab bar; a native-geometry assertion reproduced it. After correction, hook-enabled Win32 tests passed 182 tests, one skipped; both owner-run desktop Debug builds passed 128/128 steps including `tic`, all 37 capture-enabled cases passed with zero fallback insets, and all four images passed inspection. Normal-build control rejection also passed. Desktop acceptance is complete for this scope. The later full suite during `.15` preparation included the correction: 4040 passed, 62 skipped, 91/91 steps, exit 0. #49 was closed on 2026-10-18. See the [port log](windows-port-log.md#2026-10-15-creation-rollback-and-ipc-ui-timeout-49) for hashes, logs and injection limits |
| Win32 review fixes | Modal lifetime and accessible names | 2026-10-14: Debug 128/128, Win32 179 passed/one skipped, four modal-action scenarios, eight config-diagnostic scenarios, window-state and three file-drop modes passed. Rename plus shell exit: baseline exit 3, fixed exit 0. Native key/pointer checks preserved close target after an earlier tab exited; new-tab/renamed focused names and reordered tab metadata matched. Owner confirmed Narrator title speech and automatic new-tab final-title announcement; broad COM/WinEvent and terminal-content acceptance remain open; see the port log |
| Configuration | Diagnostic dialog lifetime | Fixed by displaying queued diagnostics outside core callbacks on 2026-10-14. Baseline owner-close reproduced exit 3; final Debug build, Win32 tests (178 passed, one skipped), eight diagnostic lifecycle scenarios, and normal window regression passed. Captures inspected; all final GUI cases exited 0 without forced termination and no dedicated processes remained. See the port log |
| Win32 restructuring | Final verification pass (#12) | On 2026-10-15 at `92d3a5d25`: full Zig test suite (91/91 steps, 4037 passed, 62 skipped), window-state with palette checks, parity, context-menu and a 20-run soak (20/20) passed, all exits 0 without forced termination. Owner-operated physical check of tabs, splits, Japanese IME (terminal and tab-title dialog), a 96/120 DPI move and IPC `+new-tab` passed with exit 0. The overlay-scrollbar check, blocked by another window in the unmodified script on both this and the previous executable, passed with the topmost copy (exit 0). Follow-up fixtures passed for file drop, palette jumps, float-on-top, reset window size, the configuration editor, startup maximize/fullscreen and IPC `+new-tab` arguments (`--title`, `--working-directory`, and an `-e` command distinguished from the default shell). An owner-operated German-layout check passed AltGr symbols (`@€{[]}\~`), Ctrl+Alt equivalence, dead keys (`âé`) and Ctrl+C, exit 0. Grouped manual checks covered keyboard/IME, dragging, DPI/layout, recovery and IPC, and a later owner-operated check covered physical mouse input and appearance (blur application and paste logged; the rest owner-confirmed), exit 0. IPC timeout and injected creation failures (#49) were left for the follow-up above; #48 was unresolved in this run and later passed the separate correction checks above |
| Win32 restructuring | `IpcHandler.zig` extraction (#12) | Debug build, Win32 tests (179 passed, one skipped), IPC `+new-tab` (tab created, client exit 0, fallback reported) and no-server client output matched the previous executable; window-state with palette checks, parity, four modal-action cases and eight config-diagnostic cases passed on 2026-10-15; these GUI regressions all exited 0 without forced termination. The IPC test servers were ended by their own PID after the `Close Terminal?` check, and the no-server client exited 1 as expected. Parity initially failed on both executables while the system cursor was suppressed and passed after the owner moved the mouse. IPC timeout, `+new-tab` arguments and grouped manual acceptance remain |
| Win32 restructuring | `WndProc.zig` extraction (#12) | Debug build, Win32 tests (179 passed, one skipped), window-state with palette checks, GPU recovery and power resume on a hook build, the split/tab command check, parity, four modal-action cases, eight config-diagnostic cases and the context-menu check passed on 2026-10-15; all exits 0 without forced termination. The moved window procedure is identical apart from `pub`. File drop in this run, physical input and grouped manual acceptance remain |
| Win32 restructuring | `Actions.zig` extraction (#12) | Debug build, Win32 tests (179 passed, one skipped), window-state with palette checks, the split/tab command check, parity, four modal-action cases and eight config-diagnostic cases passed on 2026-10-15; all exits 0 without forced termination. The dispatch body differs from HEAD only in its name. Actions without a regression path and grouped manual acceptance remain |
| Win32 restructuring | `WindowState.zig` additions (#12) | Debug build, Win32 tests (179 passed, one skipped), window-state with palette checks (startup, maximize/minimize/restore, `goto_window`, `toggle_visibility` hide/restore together), the split/tab command check including `move_tab` state transfer, parity and four modal-action cases passed on 2026-10-15; all exits 0 without forced termination. Normalized comparison matches all moved lines. `present_terminal` binding, configured startup maximize/fullscreen and grouped manual acceptance remain |
| Win32 restructuring | `Keyboard.zig` extraction (#12) | Debug build, Win32 tests (179 passed, one skipped; ten moved keyboard tests included), window-state with palette checks (text/Enter delivery, IME process-key suppression), parity and four modal-action cases passed on 2026-10-15 with synthetic messages; all exits 0 without forced termination. Normalized source comparison differs only in the new forwarding functions. Owner-operated physical keyboard and Japanese IME check passed (IME commit, Shift symbols, arrows, Ctrl+C, exit 0); it found the partial-commit composition overlap tracked as #48. A later owner-operated German-layout check passed AltGr, Ctrl+Alt equivalence and dead keys (see the final verification row). Grouped manual acceptance remains |
| Win32 restructuring | `WindowCommands.zig` extraction (#12) | Debug build, Win32 tests (179 passed, one skipped), window-state with palette checks, parity and four modal-action cases passed on 2026-10-15. A dedicated check of split, `goto_split`, `resize_split`, `equalize_splits`, `toggle_split_zoom`, `new_tab`, `move_tab` and `goto_tab` matched the previous executable at every step in two runs each; all exits 0 without forced termination. A first run with unrecorded foreground state differed and is retained in the port log. Palette tab jump, physical input and grouped manual acceptance remain |
| Win32 restructuring | `WindowLifecycle.zig` extraction (#12) | Debug build, Win32 tests (179 passed, one skipped), window-state (multi-window create/close/recreate/close-all), four modal-action cases, eight config-diagnostic cases and parity passed on 2026-10-15; all exits 0 without forced termination. IPC `+new-tab` behaved identically to the previous executable, including a pre-existing server warning. Injected creation failures (#49), physical input and grouped manual acceptance remain; see the port log |
| Win32 restructuring | `WindowLayout.zig` extraction (#12) | Debug build, Win32 tests (178 passed, one skipped), normal window-state, final full parity, and visible-window overlay checks passed on 2026-10-14; search/split captures inspected. Initial cursor/measurement failures and baseline comparison are recorded separately in the port log. Mixed-DPI and manual acceptance remain |
| Win32 restructuring | `SplitDivider.zig` extraction (#12) | Debug build, Win32 tests (178 passed, one skipped), normal window-state, and visible-window overlay checks passed on 2026-10-14; divider placement on four monitors and split capture checked. Physical divider dragging, divider capture loss, mixed-DPI transitions, and manual acceptance remain |
| Win32 restructuring | `TabBarController.zig` extraction (#12) | Source comparison, Debug build (128/128), Win32 tests (178 passed, one skipped), window-state, title and 11 synthetic tab interaction checks passed on 2026-10-14; captures inspected. Computer Use SendInput tab/divider checks and real IME composition/conversion/commit passed. Native capture loss and overflow behavior checked. Narrator speech recap confirmed selection/rename/dialog/closure titles and values; new-tab later shell-title speech was absent; the subsequent owner check spoke only `ウインドウ`, without the title; 100%/125% display 1/2 round trip passed with measured 96/120 DPI; human physical input, detailed screen-reader/COM and manual acceptance remain |
| Win32 restructuring | `NativeWindow.zig` extraction (#12) | Debug build, Win32 tests (178 passed, one skipped), normal window-state, existing title checks, and eight diagnostic lifecycle cases passed on 2026-10-14. Icons/styles, four-monitor layout and normal exit checked; captures inspected. OpenGL runtime, injected native-creation failures (#49), and grouped manual acceptance remain; see the port log |
| Win32 restructuring | `TabBarAccessibility.zig` App-side extraction (#12) | Debug build, Win32 tests (178 passed, one skipped), normal window-state and title checks passed on 2026-10-14. HWND accessible-name text and Japanese rename/cancel checked; captures inspected, both GUI exits 0 without forced termination. WinEvent client delivery, retained COM references after close, and screen-reader acceptance not exercised; see the port log |
| Win32 restructuring | `Mouse.zig` terminal input extraction (#12) | Debug build, Win32 tests (178 passed, one skipped), normal window-state and parity checks passed on 2026-10-14. Visible-window context-menu and overlay-scrollbar checks passed; menu, search, and split captures inspected. Physical input and terminal capture-loss acceptance remain; see the port log for scope |
| Win32 restructuring | `FileDrop.zig` native handling extraction (#12) | Debug build, Win32 tests (178 passed, one skipped), file-drop filtered tests (78 passed), and normal window-state regression passed on 2026-10-14. Synthetic drops verified quoting, Unicode, pane targeting, no Enter, and rejection warnings; captures inspected, all exits 0 without forced termination. Physical Explorer and grouped manual checks remain; see the port log for scope |
| Win32 restructuring | `CommandPalette.zig` App-side extraction (#12) | Debug build, Win32 tests (178 passed, one skipped), palette-query filtered tests (77 passed), window-state regression with palette checks, deferred diagnostic regression, and dedicated action/jump/closed-target checks passed on 2026-10-14. GUI exits 0 with no forced termination; filtered palette capture inspected. Grouped manual checks remain; see the port log |
| Win32 restructuring | `SearchBar.zig` action extraction (#12) | Debug build, Win32 tests (178 passed, one skipped), and unmodified window-state regression passed on 2026-10-14. A paced search-focused regression passed with exit 0; search capture inspected. Unmodified parity failed on repeated synthetic command characters, also reproduced on a saved pre-extraction executable; subsequently isolated to .NET cached-repeat handling. The corrected tracked parity fixture passes all checks without pacing in both cwd inheritance modes, exit 0; final captures inspected. Grouped manual checks remain; see the port log |
| Win32 restructuring | `WindowAppearance.zig` extraction (#12) | Debug build, Win32 tests (174 passed, one skipped), window-state regression, and controlled blur/theme/high-contrast checks passed on 2026-10-14; captures inspected and system contrast restored. Acrylic fallback and grouped manual checks remain. The invalid-config/modal-close finding is addressed by the subsequent diagnostic queue fix; see the port log |
| Win32 restructuring | `Recovery.zig` extraction (#12) | Normal and hook-enabled Debug builds, Win32 tests (174 passed, one skipped), normal window regression, three controlled GPU recoveries with two injected failures per surface, and power recovery across three surfaces passed on 2026-10-14. Duplicate resume suppressed; disabled-hook probes returned zero. Post-recovery capture inspected. Actual device loss/system suspend remain unverified; see the port log |
| Win32 restructuring | `ConfigActions.zig` extraction (#12) | Debug build, Win32 tests (174 passed, one skipped), and unmodified window-state regression passed on 2026-10-14. Extended palette/scrollbar checks passed with test-window stacking adjusted for captures; dedicated diagnostics/reload/editor checks passed. Captures inspected; grouped manual checks remain. See the port log for scope and evidence |
| Win32 restructuring | `TabTitles.zig` extraction (#12) | Debug build, Win32 tests (174 passed, one skipped), window-state regression, and controlled title actions/dialog/tab-switch checks passed on 2026-10-14. Dialog and renamed-window captures inspected; both GUI checks exited 0 without forced termination. Grouped manual checks remain; see the port log |
| Feature expansion | Phase 7, F1-F8 | F1-F6 implementation and scoped acceptance checks passed; F4 real-taskbar and F6 multi-window/per-pane PowerShell save/relaunch are owner-confirmed. F6 isolated checks covered invalid state, unavailable paths, focused pane/active tab/title, placement clamping, and configured/CLI startup overrides. Active top-level window selection and physical monitor disconnect were not tested. F7 build, Win32 tests (190 passed, one skipped), controlled runs, and owner-run real-key acceptance passed on 2026-10-17; layout switching was omitted and monitor disconnect was not tested. F8 build, Win32 tests (195 passed, one skipped) and owner-run acceptance of delivery, activation, command-finished policy, bell effects, turned-off notifications and removal passed on 2026-10-18. See Section 6 and the feature development plan |
| Startup | Debug build startup | Verified |
| Startup | Release build startup | PE, resources, CLI, and a dedicated GUI process verified |
| Release | `1.3.2-windows.1` | Regression, 20-iteration soak, and CLI verified with the distribution and regression Release builds. Signing at distribution time |
| Release | `1.3.2-windows.2` | Bug-fix preview. Regression including the IME and startup grid phases, 20-iteration soak, and CLI verified with the distribution and regression Release builds |
| Release | `1.3.2-windows.3` | Bug-fix preview. Regression including the split focus phase, 20-iteration soak, and CLI verified with both Release builds. Compiled terminfo shipped |
| Release | `1.3.2-windows.7` | Fix regression and 20-iteration soak passed with the Debug test build. Distribution-build, signing, and installer verification completed by the repository owner; staged executable and installer signatures locally confirmed Valid |
| Release | `1.3.2-windows.8` | Input tests, Win32 tests with hooks, Debug build, and actual antigravity input passed as reported by the owner. ReleaseFast CLI and executable/installer version metadata verified locally; staged executable and installer signatures Valid |
| Release | `1.3.2-windows.10` | Terminfo registration in the user's home. Unit tests (3840/3902, 62 skipped) and registration against an empty, an occupied, and a leftover-temporary-file destination passed on a Debug build launched from `D:`; `tput longname` and `tput colors` then resolved from `D:`. ReleaseFast version metadata verified, window-state regression and 20-iteration soak (20/20, 115.4 s) passed on the distribution build. Signed installer built by the owner; installer and staged executable signatures Valid. GPU recovery and power resume not run (needs a test-hook build) |
| Release | `1.3.2-windows.9` | Numpad double-input fix. Win32 tests with hooks, window-state regression, and recorded numpad input passed on a Debug build; actual numpad input confirmed by the owner; ReleaseFast CLI and version metadata verified; regression on the distribution and test-hook ReleaseFast builds and 20-iteration soak (20/20) passed. Signed installer built by the owner; installer and staged executable signatures Valid |
| Release | `1.3.2-windows.11` | Source: `969d637e3`. ReleaseFast metadata/runtime and native regressions passed; final soak 20/20 (119.3 s), no process or temporary-state leftovers. Signed installer and staged executable signatures Valid. Earlier cursor/startup-row timeouts remain unexplained; physical IME/mixed DPI and installation/upgrade/uninstallation remain unverified |
| Release | `1.3.2-windows.12` | Source: `0327dbce1`. ReleaseFast metadata and combined F1/F2 regression passed; final soak 20/20 (119.596 s). Signed installer, staged executable, and uninstaller signatures Valid and upgrade from `.11`, installed runtime, uninstallation cleanup, config preservation, and reinstallation verified. The published installer was re-downloaded with matching size/hash and a Valid timestamped signature. The first installed scrollbar-history measurement timed out; an unchanged rerun passed |
| Release | `1.3.2-windows.13` | Source: `v1.3.2-windows.13` (`9a45da6f7`). ReleaseFast build passed 128/128 steps and reports `1.3.2-windows.13`, numeric `1.3.2.13`, x64 WindowsGui, ReleaseFast. CLI version and default-keybinding checks exited 0. Signed staged executable and installer signatures are Valid and timestamped; the uninstaller was signed during compilation. The published installer size and SHA-256 match the local artifact. Owner confirmed real display and basic input plus installation, upgrade from `.12`, and uninstallation on real hardware. A separate installed-tree inspection remains |
| Release | `1.3.2-windows.14` | Source: `v1.3.2-windows.14` (`cdfeab50c`) for Win32 input mode (#43). Source verification passed targeted/libghostty-vt/full tests and physical input through bundled and OS ConPTY. ReleaseFast passed 128/128 steps and reports `1.3.2-windows.14`, numeric `1.3.2.14`, x64 WindowsGui, ReleaseFast. CLI checks exited 0. The staged executable and installer signatures are Valid and timestamped; the uninstaller was signed during compilation. The published installer was downloaded again with matching size and SHA-256 and a Valid timestamped signature. The owner confirmed installation, upgrade, installed-runtime execution, and uninstallation on real hardware |
| Release | `1.3.2-windows.15` | Final full Zig suite: 4040 passed, 62 skipped, 91/91 steps, exit 0. ReleaseFast build passed 128/128 steps; unsigned distribution passed CLI, hook rejection, window-state/palette, parity, modal/config-diagnostic/context-menu checks and 20/20 soak. Local staged executable and installer signatures were Valid and timestamped; signed CLI and hook rejection passed. Owner confirmed upgrade, uninstall/install, terminal display, keyboard, mouse and Japanese IME. #48 was present in this build; the subsequent correction is recorded in the separate input row. See the release notes for capture limitations and evidence |
| Release | `1.4.1-windows.1` | Source: `v1.4.1-windows.1` (`a993a4ef8`); candidate `dfe142a76`, distribution built at `badab046a` with no `src` change. Full Zig suite 4262 passed, 67 skipped; hook Win32 tests 200 with one skipped; window-state, controlled GPU/power recovery, parity, config diagnostics 8/8, 37 lifecycle cases and IME verification 7/7 passed. 180-minute soak 1803/1803. Real `dxcap -forcetdr` recovery passed with delayed redraw (#74). Release tree identical to the candidate; installer, installed executable and uninstaller signatures Valid and timestamped; the published asset hashes match; owner upgrade, uninstall and new install. See the release notes and the [N18 ledger](windows-november-n18-artifacts.json) |
| Release | `1.4.1-windows.2` | Source: `v1.4.1-windows.2` (`70a82d8b0`); candidate `391ad3016`. Full Zig suite 4562 passed, 94 skipped; `test-lib-vt` 7514 passed, 68 skipped; hook Win32 tests 197 with one skipped. GUI checks passed; four IPC lifecycle cases ran on a Debug build. Owner checks passed. 180-minute soak 1764/1764. Release tree identical to the candidate; signatures Valid and timestamped. See the [candidate](windows-december-candidate-391ad30.json) and [artifact](windows-december-n59-artifacts.json) ledgers |
| Release | `1.4.1-windows.3` | Source: `v1.4.1-windows.3` (`36a996956`); candidate `5f939c360`. Full Zig suite 4580 passed, 94 skipped; `test-lib-vt` 7514 passed, 68 skipped; hook Win32 tests 213 with one skipped. GUI scripts 24/24; IPC lifecycle cases ran on a Debug build. High contrast and owner checks passed. 180-minute soak 1734/1734. Release tree identical to the candidate; signatures Valid and timestamped; the published asset hashes match. See the [candidate](windows-december-candidate-5f939c3.json) and [artifact](windows-december-n67-artifacts.json) ledgers |
| Fonts | Configured family matching (#1) | 2026-09-28: missing-family warnings reached diagnostic stderr; English family names, localized Yu Gothic records, typographic family records, full-name rejection, and agreement between `+list-fonts --family` and configured discovery were measured. The Windows guide documents exact-name checking. No code change was required |
| Fonts | Configured style selection (#2) | 2026-09-28: targeted Windows tests selected Arial Regular/Bold/Italic/Bold Italic and rejected a missing explicit style; Moralerspace Neon selected separate Regular/Bold files and synthesized missing italic styles. Captured Latin and Japanese output showed the four distinct styles without missing glyphs or visible cell overflow. System fallback remains unchanged |
| Fonts | Fallback size adjustment (#3) | 2026-09-28: Cascadia Code NF with automatic/explicit BIZ UDGothic passed at 12/16/24 pt and 96/120/144/192 DPI; Noto Sans JP passed at 16 pt and 96 DPI. Moralerspace Neon supplied the real primary `ic_width` glyph `水` while missing `龘` exercised a separate `微軟正黑體` fallback. Two-cell placement, baseline, and clipping were normal. The configured/fallback size asymmetry remains the upstream `.none`/`.ic_width` behavior, so no code or setting was added |
| Fonts | Automatic fallback (#42) | 2026-09-28: DirectWrite `MapCharacters` implementation, UTF-16 scalar test, targeted Windows discovery test, and Debug build passed. With Consolas primary, `+show-face` selected `Yu Gothic UI` for U+65E5 and `MingLiU-ExtB` for U+20000, both with exit 0. Captured 12/24 pt output showed Japanese, U+9F98, and U+20000 glyphs without replacement boxes, clipping, boundary failure, or overlap. A Japanese path reproduced the FreeType path failure and passed through the memory fallback, including deferred-to-loaded ownership. A four-thread test passed through the serialized shared DirectWrite objects |
| Distribution | Inno Setup installer | Creation and signing verified; the installer carries a valid Authenticode signature |
| Version info | CLI version display | Verified with the Release build |
| Version info | Windows file properties | String version, numeric version, and Debug flag verified for Debug and Release |
| Startup | Diagnostic log and exit code capture | Verified for both normal and failing CLI |
| Config | Config loading from LocalAppData | Verified |
| Config | Config reload | Tab bar hide/reshow via a temporary config and synchronization across multiple windows automatically verified with the Release build |
| CLI | Win32 `+new-tab -e` IPC (#15) | 2026-09-28: targeted Win32 IPC tests and Debug build passed. Real requests verified explicit, fallback, and implicit `GHOSTTY_SURFACE_ID` targeting; command, title, working-directory, and shell-integration overrides; concurrent requests; tab-title and close-confirmation modal loops; move/resize modal loops; and both elevated/non-elevated directions. Final shutdown left no Ghostty or test-command processes |
| Input | Keyboard and IME | Character input and Enter automatically verified with the Release build, IME basically verified |
| Input | Ctrl+Space translated-input suppression (#40) | 2026-09-28: normal and kitty modes, `unconsumed:` passthrough, available Ctrl combinations, and Japanese IME conversion/commit passed with the Debug executable. Ctrl+[ and Ctrl+- were owned by non-disableable shortcuts, Ctrl+Space did not auto-repeat, and AltGr was unavailable on the tested JIS/Microsoft IME layout; those cases were excluded rather than marked as passed |
| Input | Win32 input mode / DEC private mode 9001 (#43) | Implemented 2026-09-29. Targeted/libghostty-vt/full tests and Debug build passed. Runtime logs confirmed `?9001h`; physical left-Ctrl+Space produced matching native press/release records through both bundled OpenConsole and the OS ConPTY fallback with IME off. Bundled OpenConsole also passed ordinary text, modifier-only input, consumed-binding suppression, and Microsoft IME commit of `あ` as `VK=0`, scan code 0, Unicode 12354. IME-consumed presses produced unmatched releases without disrupting the input probe; broader application impact and a layout with dead keys remain unverified |
| Input | Shift+Insert clipboard paste (#37) | 2026-09-28: Windows retains `paste_from_clipboard` instead of replacing it with unsupported selection paste. The targeted default-keybinding test and Debug build passed; physical Shift+Insert pasted `SHIFT_INSERT_37_OK` exactly once and displayed PASS |
| Input | Shift text in Kitty keyboard disambiguation mode | 2026-09-17: consumed-modifier and encoding tests passed; actual `:`, `?`, and `!` input in antigravity confirmed by the owner |
| Input | Numpad digits and operators | 2026-09-17: `0`, `1`, `.`, and `+` arrive once in normal, Kitty disambiguation, and application keypad modes (before: twice); actual numpad input confirmed by the owner |
| Input | Mouse and clipboard | `1.3.2-windows.11`: OSC 22 cursor shapes, hide/restore on typing, and blank-row context-menu behavior tested on Debug and ReleaseFast builds. The 2026-10-15 grouped manual check subsequently covered physical selection, copy/paste, wheel and pane focus: selection and paste have logged evidence; double/triple click, wheel and focus are owner-confirmed. See the final restructuring row and port log; terminal/divider capture-loss acceptance remains separate |
| Terminal | ConPTY resize | `1.3.2-windows.11`: backend disables scrollback pull; reset/resize unit regression and eight native resize cycles with search/input continuity passed; Debug and ReleaseFast coverage |
| Terminal | ConPTY read failure handling (#39) | 2026-09-28: targeted error classification and Win32 exec tests passed. A normal child exit and closing the abnormal-exit display after forced child termination both ended Ghostty with status 0 and no leftover processes; the standard window-state check also exited cleanly. Live `ReadFile` error injection was not performed |
| Shell | OSC 7 cwd inheritance | `1.3.2-windows.11`: native local-drive paths supported for windows, tabs and splits; Unicode/space paths and remote/Unix-path rejection tested on Debug and ReleaseFast builds. WSL/MSYS translation remains unsupported |
| GUI | Terminal search | `1.3.2-windows.11`: per-pane native bar; scrollback, Unicode, navigation, empty/no matches, tab visibility, and closing a pane during search tested on Debug and ReleaseFast builds. Physical IME and mixed-DPI acceptance remain |
| Rendering | D3D11 display | Verified |
| Rendering | Copied IOCP wakeups and full renderer mailbox | 2026-09-17: old preview reproduced a focus hang after 70 spaced output batches; fixed Debug test build passed output, split/focus/close, subsequent input, screenshot inspection, and clean exit. Win32 tests: 144 passed, 1 skipped; ordinary window regression: 20/20 clean exits |
| Rendering | Frame permit before health publication (#38) | 2026-09-28: Windows/D3D11 `frameCompleted` releases the swap-chain frame before a potentially blocking health notification; non-Windows platforms retain upstream ordering for callback-lifetime safety. Renderer-targeted tests passed. A test-hook Debug build completed five recovery cycles plus one cycle after two injected failures, preserving the terminal session and exiting normally. The exact full-mailbox stall was not injected; a possible `draw_mutex` interaction remains a separate investigation |
| Rendering | GPU resource recreation | 100 consecutive controlled recreations and finite retries automatically verified with the Release build. Recovery from a real GPU timeout (`dxcap -forcetdr`) passed for `1.4.1-windows.1` (N13); the delayed redraw it found (#74) is fixed in `1.4.1-windows.3` |
| Rendering | Background transparency | Verified |
| Rendering | Variable blur | On hold |
| Window | Multiple windows | Create, move, cycle, hide-all/restore, individual close, and close-all automatically verified with the Release build |
| Pane | Create, move, resize, close | Basically verified |
| Pane | Mouse drag of dividers | Verified in the executable binary |
| Pane | Normal and hover rendering of dividers | Verified in the 96 DPI executable binary |
| GUI | High contrast rendering | Implemented for dividers, tab bar and title bar. F1/F2 high-contrast display was owner-confirmed on 2026-09-26; the 2026-10-15 grouped check also includes owner-reported high contrast on/off. The 2026-10-14 controlled check enabled Windows high contrast and observed the divider widen from 1 to 2 px and the title bar, tab bar and scrollbars change, with captures inspected; restoring returned the configured appearance. #6 closed on 2026-10-18 |
| GUI state | Split zoom state display | Verified in the executable binary |
| Tab | Key operations | Default bindings verified. Controlled tab-command regression and owner-operated tab checks passed during the 2026-10-15 restructuring acceptance; see the final verification row and port log. The grouped report is not an exhaustive per-binding checklist; record any remaining binding-specific gaps separately |
| Tab | Accessibility | Individual tabs checked via MSAA; terminal child names and drag-reorder metadata corrected on 2026-10-14 and inspected through Computer Use. Earlier owner title speech failed; after the fix, the owner confirmed title speech and automatic new-tab final-title announcement. On 2026-10-18 the owner reported confirming tab selection-state speech with Narrator (#7 closed); no captures or logs were supplied. Tab-role/ordinal speech, broad COM and terminal-content acceptance remain open |
| Tab | Tab bar rendering | Verified |
| Tab | All tab bar click operations | Verified |
| Tab | Drag reordering | Verified |
| Tab | Overflow operations with 14 tabs | Verified |
| Tab | Setting a custom name and clearing it by leaving it blank | Verified in the executable binary |
| DPI | 96 DPI | DPI and rectangles of parent, tab bar, and split dividers automatically verified on 3 monitors |
| DPI | 120 DPI | 40px tab bar and split divider tracking automatically verified on real hardware |
| DPI | 144 and 192 DPI | Dimension and font generation tested. On 2026-10-18 the owner reported checking the title bar, tab bar and split dividers on real hardware at 150% and 200% (#5 closed); no captures or logs were supplied |
| DPI | Monitor movement between different DPIs | Automatically verified across 4 monitors at 96 DPI and 120 DPI |
| Window | Maximize, minimize, restore | Automatically regression verified in a dedicated Release process |
| Windows shell | Snap, Alt+Tab, taskbar eligibility | All 6 manual operation items verified with the fixed Release |
| Resume | Sleep | Owner confirmed real-machine sleep/resume works (2026-10-17); controlled power-notification checks also pass |
| OS | Windows 11 | Basically verified in the development environment |
| OS | Windows 10 | Unsupported; excluded from acceptance |

## 9. Verification for Each Change

Depending on the scope of the change, run at least the following.

```powershell
zig fmt src/apprt/win32
zig build test -Dtest-filter=Win32
zig build
git diff --check
```

- GUI changes are not considered done on a successful build alone. Check the
  actual display or captured images.
- Input changes are verified by real-hardware key, mouse, and IME operation.
- For IME placement changes, run `./scripts/verify-windows-ime.ps1`. It
  records HEAD, the working-tree patch and changed-file hashes, exact
  commands, executable hashes and exit codes for normal/hook builds and
  Win32 tests, controlled placement/lifecycle checks and both window-state
  regressions. `./scripts/test-windows-ime-position.ps1` can run the
  controlled checks separately on a hook build. Timer dispatch after
  cancellation tests the inactive guard, not OS timer removal or actual
  queued-message delivery. `-SimulateCloseTimeout` deliberately fails to
  verify owned-process cleanup; it must report forced termination and must
  not report successful window closure.
  Run `./scripts/test-windows-ime.ps1` separately for physical partial
  commit. Also record whether composition survives focus loss/return before
  testing a subsequent partial commit. Output-heavy/TUI, resize/DPI and
  other-IME cases need separate evidence; the basic MS-IME result does not
  establish them. Never distribute a hook build.
- Window lifecycle changes are verified for leftover processes and exit
  codes.
- For changes to closing windows, the renderer thread's messages or font
  changes, also run
  `./scripts/test-windows-early-close.ps1 -Executable <debug-build>`. Only a
  Debug build detects font data that is not released.
- For creation rollback or IPC request lifetime changes, build with
  `-Dwin32-test-hooks=true --prefix zig-out/lifecycle-hooks` and run
  `./scripts/test-windows-lifecycle.ps1`. It enables the lifecycle environment
  variable only for its dedicated test processes. Use `-Area Rollback` or
  `-Area Ipc` to narrow the checks, and `-CaptureWindows` to save representative
  windows for inspection (capture failure fails that case). Also run
  `-Area HooksDisabled -Executable <ordinary-build>` to check that test
  controls are ignored in a build without hooks. Never distribute a hook
  build; automated state checks do not replace display inspection.
  For final desktop acceptance, `./scripts/verify-windows-lifecycle.ps1`
  runs both builds and these checks, records exit codes/hashes/image paths,
  and stops at the first failed step. Inspect its four captures separately.
- For configuration diagnostics or modal lifetime changes, also run
  `./scripts/test-windows-config-diagnostics.ps1 -Executable <test-build>`.
  It checks startup/reload dialogs, repeated reloads, dismissal, owner and
  shell closure, a surviving second window, and reload during the command
  palette. Inspect its dialog captures and process exit records.
- For renderer or IO wakeup changes, also run
  `./scripts/test-windows-window-state.ps1 -Executable <test-build> -TestRendererWakeup`.
  It takes about 40 seconds longer, exercises output beyond the 64-message
  queue capacity, and saves a PNG under `zig-out/logs` for visual inspection.
- Release artifacts are created only for script verification or on explicit
  request.

## 10. Known Risks

### Growing divergence from upstream

Because the Windows implementation moves ahead, conflicts are possible when
merging upstream. Keep commits per feature and run the Win32 tests before
and after merging.

### Divergence between `windows` and `gooztty`

With three tiers, every synchronization needs a second merge from
`windows` into `gooztty`. Conflicts at that step arise where a port change on
`windows` overlaps a rename site or a Gooztty feature, most likely in
`src/apprt/win32`. Keep the boundary in Section 1.2 of the
[rebranding plan](windows-rebranding-plan.md), add Gooztty features as new
files, and route Win32 identifiers through one definition. A fix made only
on `gooztty` for a port defect would leave `windows` behind; fix port
defects on `windows` first.

### Duplicate implementation with the mattn build

The implementation may overlap with one that later lands upstream. At this
stage, do not wait; keep the reference available and check API boundaries
and licensing at integration time.

### Mixing DirectComposition with Win32 GUI

Ordinary GDI child windows may not render when combined with
`WS_EX_NOREDIRECTIONBITMAP`. Because the tab bar uses the owned-window
approach, focus testing on Z-order, DPI, monitor movement, and visibility.

### Environment differences in the Windows backdrop API

The presence and quality of blur vary with DWM/Windows.UI.Composition
support. Keep a fallback that does not lose startup or transparency on
failure.

## 11. Rules for Updating the Plan

When each step is completed, update the following in the same change or in
an immediately following documentation change.

1. Phase status; record an estimated percentage only when one has been established
2. Implemented items and remaining work
3. Verification matrix
4. Supporting commits
5. Newly discovered limitations and risks
6. For Phase 7, F1-F8 status, priority, issue links, and the corresponding feature-plan details

When adding or removing steps, also review the completion criteria and
overall progress at the same time.




November P0 investigation is complete, including N07's three-option SSH comparison with the choice still open. See [P0 evidence](windows-november-p0-investigation.md) and [SSH options](windows-november-ssh-options.md). N08 remains gated on the owner's decision. Fixed-B N15 implementation and validation are in [the B migration record](windows-november-b-migration.md); no B merge commits have been created.

`N15` fixed-B snapshot validation is complete on Windows and Gooztty: full Zig/Win32, GUI/parity, controlled GPU/power and lifecycle 37/37 with four inspected captures each. Config diagnostics retain the known wrong-owner failure (7/8 each). Merge commits, actual Gooztty integration and accepted SHAs remain pending; N16 is blocked.

N15 completed at Windows 33709d14e and Gooztty d9cbeef: committed fast builds, Win32 tests and CLI/resource versions passed after source equivalence checks. The preview base is aligned to 1.4.0-windows.1. N16 is eligible; C integration has not started. Known config diagnostics and final physical/distribution acceptance remain open.

N16 merged fixed C at Windows `06d12a298` and Gooztty `281c300ae`. Full Zig/Win32, GUI/parity, controlled GPU/power and lifecycle 37/37 passed on both snapshots. Config diagnostics retain the known wrong-owner assertion; validate-config stdout-pipe FileTooBig also reproduces on B. Both remain open. See [C evidence](windows-november-c-migration.md).

P3A (2026-11-01) brought N08, N09, N10 and N12 into November; all four are done. From the port log merged into Gooztty at `90f286428`:

- N09 (#52, `c47f092d4`): the Windows app light/dark mode is read through `UISettings` at startup and on setting changes, reloads the conditional configuration and reports mode 2031; `window-theme = system` follows the mode. Win32 tests passed 199 with one skipped; a dark-mode startup drew the dark theme with a dark frame (captures inspected), and the owner confirmed switching the mode while running.
- N10 (#57, `728dd9924`): new windows, tabs and splits inherit the previously focused surface's font size when `window-inherit-font-size` is true. Log probes passed for true and false, and the owner confirmed the display.
- The soak script keeps an empty `zig-out/test-state` baseline as an array (`0b28d0a3a`); one iteration passed on candidate `0a7cba0`. The 180-minute run is N11 on the rebuilt candidate.
- N08 documented `+ssh`'s separate console and plain `ssh` use in the user guide; N12 recorded the real GPU fault procedure. N13 needs an owner decision on running it on this machine.
- The candidate is rebuilt to include these changes: N17 and N06 are repeated before N11 and N18.

2026-12 plan, D1 (2026-12-23): N48 and N50 are done and N49 is documented. Upstream through `ef85c9cad` is merged at Windows `500e73182` (merge `d72f48f57`) and Gooztty `446b8cb34`. From the port-log entries of 2026-12-23 and the Gooztty stage ledger:

- Windows: full Zig tests 4,373 passed with 91 skipped, `test-lib-vt` 7,285 passed with 68 skipped, Win32 tests normal and hook, GUI, parity (both settings), config diagnostics 8 of 8, controlled GPU/power, lifecycle and automated IME all passed. Focused checks passed for the `+ssh` terminfo install (4 of 4 cases with a stand-in `ssh`), Kitty images and the width of emoji with skin tone modifiers (same alignment as the `1.4.1-windows.1` candidate).
- Gooztty: all 18 stage steps exited 0; full Zig tests 4,388 passed with 91 skipped, `test-lib-vt` 7,288 passed with 68 skipped, Win32 tests 200 (normal) and 199 (hook) passed with one skipped each. The renderer, split scrollbar, command palette and lifecycle captures were inspected; the first renderer and split scrollbar captures showed another application's window and were retaken in two passing runs, after three runs that timed out while another window covered the test window.
- Themes are not bundled; `build-release.ps1` completes without a `themes` directory. The installer and zip scripts were changed the same way and not run.
- Not run at D1: physical IME, real SSH authentication prompts, real GPU faults, sleep, soak. They belong to N57 and N58.
- Next at that point: N51 (D2), recorded below.

2026-12 plan, D2 (2026-12-23): N51 is done. Upstream through `980756549` is merged at Windows `769d50b0a` and Gooztty `135780291`. From the port-log entry of 2026-12-23 and the Gooztty stage ledger `n51-d2-gooztty-20261223-142342-975`:

- Gooztty: all 18 stage steps exited 0; full Zig tests 4,487 passed with 91 skipped, `test-lib-vt` 7,384 passed with 68 skipped, Win32 tests 200 passed with one skipped (normal and hook), lifecycle 38 of 38. The renderer, split scrollbar, palette and lifecycle captures were inspected.
- `+ssh` with a stand-in `ssh` passed 7 of 7 cases on both branches, including a remote command and a start from a shell in its own console.
- OpenGL built and passed the renderer-wakeup check. Its overlay scrollbar check fails at D1 and D2 alike (N70).
- `test-windows-window-state.ps1` keeps its window on top. It still failed intermittently at D1 and D2 alike (1 of 14 runs each); see N69 below.
- Next at that point: N68 (D3), recorded below.

2026-12 plan, D3 (2026-12-23): upstream through `d898337d1` is merged at Windows `32465aaba` and Gooztty `5dab56cdb`. From the port-log entry of 2026-12-23 and the Gooztty stage ledger `n68-d3-gooztty-20261223-152702-383`:

- Key records come from upstream's win32-input-mode encoder. The owner kept the condition for using it: mode 9001 is set and the Kitty keyboard protocol is off. Records compared with the old encoder on the Japanese, US and German layouts show no difference that a real keyboard produces.
- Gooztty: 17 of 18 stage steps exited 0; full Zig tests 4,560 passed with 94 skipped, `test-lib-vt` 7,514 passed with 68 skipped, Win32 tests 195 passed with one skipped (normal and hook), lifecycle 38 of 38, `+ssh` 7 of 7. The normal GUI step timed out at the scrollbar check.
- That check is intermittent and not specific to D3: with the same options the D3 build failed 2 of 4 runs and the D1 build 2 of 4 (`zig-out/logs/n68-ab`). The captures of a passing D3 run were inspected. N69 found the cause in the test script: another test window covered the scrollbar being read. It also stopped held modifier keys from changing the posted input. With both changes the full test passed 4 of 4 runs on `windows` (`d54039566`) and one run on `gooztty` (`f43d7994a`).
- The owner operated a real US keyboard and the Japanese IME on the Gooztty build on 2026-12-23 and reported no problem; the recorded keys show no lost or repeated characters (`zig-out/logs/n68-keys-20261223-163010`). The Japanese layout is covered by the record comparison. N68 is done.

2026-12 plan, P3 (2026-12-23): Windows `e9be166af`, merged into Gooztty at `cd42a431b`. From the port-log entries of 2026-12-23 and the Gooztty stage ledger `n54-gooztty-20261223-170440-265`:

- N53 (#76): `window-close-tab-focus` and `set_window_theme` work on Windows. On the Gooztty release build 28 of 28 checks on real windows passed (title bar, terminal background, configuration reload, tab close by `close_tab` and by shell exit); two windows were checked on the Windows debug build, 5 of 5.
- N54: D3D11 decodes color glyphs before premultiplying, as upstream does. In the default blending mode the captures match the OpenGL build, which has upstream's fix, pixel for pixel.
- N55: the Kitty drag and drop protocol (OSC 72) stays unconnected; the scope is in Section 6 of the plan.
- Gooztty: 17 of 18 stage steps exited 0; full Zig tests 4,562 passed with 94 skipped, `test-lib-vt` 7,514 passed with 68 skipped, Win32 tests 197 passed with one skipped (normal and hook), lifecycle 38 of 38. The normal GUI step failed at the scrollbar check of the test script. N69 found a second cause there: the test window could cover its own scrollbar when it was made topmost during startup. With the script fixed (`09ac9f963`), 25 of 25 runs passed on that Gooztty build, four of them with all options.

2026-12 plan, R1 candidate `391ad3016` (`1.4.1-windows.2`, 2026-12-23), automated part of N57 (`zig-out/logs/n57-20261223-174727`):

- On the source: full Zig tests 4,562 passed with 94 skipped, `test-lib-vt` 7,514 passed with 68 skipped, Win32 hook tests 197 passed with one skipped.
- On the candidate executables: the window-state test with all options, GPU recovery and power resume, parity with and without directory inheritance, configuration diagnostics, IME position, theme and tab checks 28 of 28, and `+ssh` 7 of 7 passed.
- Lifecycle: 33 of 37 cases passed on the hook Release build. The other four need to own the IPC endpoint, which the owner's running Gooztty held; on a Debug build of the same source, which has its own endpoint, all 38 cases passed, including those four.
- Physical checks by the owner on the candidate (2026-12-23): keyboard, mouse, Japanese IME, DPI, and images and emoji, no problems. N57 is complete.
- 180-minute soak on the candidate (N58, 2026-12-24): 1764 of 1764 runs passed, each with a graceful exit, and no candidate process was left (`zig-out/logs/n58-soak-391ad30.json`).
- Signed installer and ZIP built by the owner (N59, 2026-12-24): signatures valid and timestamped, contents match the candidate (`docs/windows-december-n59-artifacts.json`). R1 is complete.

2026-12 plan, P6 (2026-12-24): N22 (#73) and N27 (#27) are merged at Gooztty `8bd9172e3`. `scripts/test-windows-cli-output.ps1` passed 14 of 14 on a Debug build. On `windows` the full Zig tests passed 4,563 with 94 skipped; `src` differs from it only in `src/brand.zig`.

N71 (2026-12-24): appending the output of command line actions keeps the existing text; Windows `196c21e06`, Gooztty `666b03c48`. `scripts/test-windows-cli-output.ps1` passed 30 of 30 on both. Full Zig tests on `windows`: 4,562 passed, 94 skipped, one failed (`realPath resolves through symlinks`); the same test fails on Gooztty `1875d6c56` without the change, because Windows refused symbolic links in that session.

2026-12 plan, P4, N31 (#55, 2026-12-24): `split-divider-color` and the dimming of unfocused panes; Windows `2d1b1765e`, Gooztty `01ea37e86`. On Debug builds of both, `scripts/test-windows-split-dim.ps1` passed 15 of 15 and `scripts/test-windows-window-state.ps1` passed with exit code 0. Full Zig tests on both: 4,565 passed, 94 skipped, one failed (the link test described under N71). The quick terminal and the display in high contrast are operated on the candidate (N65).

2026-12 plan, P4, N61 (#61, 2026-12-24): `focus-follows-mouse`; Windows `efc645f62`, Gooztty `f0d75c2d2`. On Debug builds of both, `scripts/test-windows-focus-follows-mouse.ps1` passed 18 of 18 with the real pointer, including the quick terminal and its dimmed pane, `scripts/test-windows-split-dim.ps1` 15 of 15, and `scripts/test-windows-window-state.ps1` with exit code 0. Full Zig tests on both: 4,566 passed, 94 skipped, one failed (the link test described under N71). P4 is complete.

2026-12 plan, P5, N29 (#56, 2026-12-24): `window-position-x` and `window-position-y`; Windows `a99cfdea0`, Gooztty `2d0f59296`. On Debug builds of both, `scripts/test-windows-window-position.ps1` passed 10 of 10 on four monitors at 96 DPI and `scripts/test-windows-window-state.ps1` passed; on Gooztty `scripts/test-windows-split-dim.ps1` passed 15 of 15 and `scripts/test-windows-focus-follows-mouse.ps1` 18 of 18. Full Zig tests on both: 4,567 passed, 94 skipped, one failed (the link test described under N71). A monitor with another DPI is operated on the candidate (N65). `window-step-resize` is decided separately.

2026-12 plan, P5, N28 (part of #25, 2026-12-24): `set_window_title`, `copy_title_to_clipboard` and the minimum window size; Windows `64eb9c60c`, Gooztty `141a40dba`. On Debug builds of both, `scripts/test-windows-title-size.ps1` passed 17 of 17, `scripts/test-windows-window-position.ps1` 10 of 10, `scripts/test-windows-split-dim.ps1` 15 of 15, `scripts/test-windows-focus-follows-mouse.ps1` 18 of 18, and `scripts/test-windows-window-state.ps1` passed. Full Zig tests on both: 4,568 passed, 94 skipped, one failed (the link test described under N71).

2026-12 plan, P5, N63 (#60, 2026-12-24): the resize overlay; Windows `875f48065`, Gooztty `009274db2`. On Debug builds of both, `scripts/test-windows-resize-overlay.ps1` passed 20 of 20, the scripts of N28, N29, N31 and N61 passed in full, and `scripts/test-windows-window-state.ps1` passed. Full Zig tests on both: 4,571 passed, 94 skipped, one failed (the link test described under N71). High contrast and another DPI are operated on the candidate (N65).

2026-12 plan, P5, N30 (#63, 2026-12-24): `initial-window` and `quit-after-last-window-closed-delay`; Windows `a57ab9bdc`, Gooztty `abac6e56a`. On Debug builds of both, `scripts/test-windows-lifetime.ps1` passed 11 of 11 with exit code 0 in every case, the scripts of N28, N29, N31, N61 and N63 passed in full, and `scripts/test-windows-window-state.ps1` passed. Full Zig tests on both: 4,572 passed, 94 skipped, one failed (the link test described under N71). A theme change while no window is open is operated on the candidate (N65). P5 is complete.

2026-12 plan, P6, N62 (part of #51, 2026-12-24): the bell sound; Windows `53c75f199`, Gooztty `98bef3003`. On Debug builds of both, `scripts/test-windows-bell-audio.ps1` passed 15 of 15 (WAV, MP3, AAC; FLAC and Ogg Vorbis also played), and the GUI scripts of P4 and P5 passed in full. `scripts/test-windows-window-state.ps1` needed a correction for a monitor at 150% (`fde7e915e`) and passed with four monitors, one of them at 144 DPI. Full Zig tests on both: 4,573 passed, 94 skipped, one failed (the link test described under N71).

2026-12 plan, P6, N32 (#65, 2026-12-24): link previews; Windows `789754ada`, Gooztty `ec2b6faeb`. On Debug builds of both, `scripts/test-windows-link-preview.ps1` passed 21 of 21 with the real pointer, the GUI scripts of P4 and P5 passed in full, and `scripts/test-windows-window-state.ps1` passed. Full Zig tests on both: 4,574 passed, 94 skipped, one failed (the link test described under N71). High contrast is operated on the candidate (N65).

2026-12 plan, P6, N33 (#53, 2026-12-24): the `precision` value of `mouse-scroll-multiplier`; Windows `f2236433b`, Gooztty `64f3c59ac`. On Debug builds of both, `scripts/test-windows-scroll.ps1` passed 5 of 5 with a synthetic wheel, the GUI scripts of P4 and P5 passed in full, and `scripts/test-windows-window-state.ps1` passed. On the Windows build the owner scrolled on a precision touchpad: all 292 messages were recognized and the rows matched `precision:1` and `precision:4`. Full Zig tests on both: 4,576 passed, 94 skipped, one failed (the link test described under N71).

2026-12 plan, P6, N70 (2026-12-24): the overlay scrollbar check on OpenGL builds; Windows `0accdf17e`, Gooztty `af25bfddb`. The script scrolled before the output had finished; it now waits for it. Six of six runs of `scripts/test-windows-window-state.ps1 -TestOverlayScrollbar` passed under load on the Windows builds (five OpenGL, one D3D11) and one of one on Gooztty (D3D11). The brighter background of OpenGL with `alpha-blending = native` is upstream's double sRGB encoding and is left as it is.

2026-12 plan, P7, N26 (#74, 2026-12-24): idle windows after a GPU reset; Windows `a43e6a78b`, Gooztty `504853b24`. With a real reset (`dxcap -forcetdr`, run by the owner) the Windows build with the fix showed its content in the first capture after the screen returned, while the build before it stayed transparent. On hook builds of both, `scripts/test-windows-device-loss.ps1` passed 7 of 7, and the controlled GPU recovery (five in a row, seven injected failures) and power resume passed; on Debug builds of both, the GUI scripts of P4 to P6 for panes, windows, link previews and scrolling and `scripts/test-windows-window-state.ps1` passed. Win32 hook tests on both: 211 passed, one skipped. Full Zig tests on both: 4,576 passed, 94 skipped, one failed (the link test described under N71). P7 is complete.

2026-12 plan, P8, N39 (#62, 2026-12-24): rearranging panes with the mouse and `drag-handle`; Windows `a4a73fb61`, Gooztty `012200087`. On Debug builds of both, `scripts/test-windows-pane-drag.ps1` passed 20 of 20 with the real pointer (each side, nested splits, zoom, Escape, a pane closing during its drag), the GUI scripts of P4 to P6 for panes, windows, link previews and scrolling passed in full, and `scripts/test-windows-window-state.ps1` passed. Win32 hook tests on both: 213 passed, one skipped. Full Zig tests on both: 4,578 passed, 94 skipped, one failed (the link test described under N71). High contrast and another DPI are operated on the candidate (N65). P8 is complete.

2026-12 plan, P6, N74 (2026-12-24): text pushed out of view after a click and a resize; Windows `5adf9cbe8`, Gooztty `d75aad6dc`. The same merge brings `9ff4cf31a`, which fixes quick pane drags and a drag handle that stayed. On Debug builds of both, `scripts/test-windows-pane-drag.ps1` passed 21 of 21 in every repeated run with the final code (20 on Windows, four on Gooztty), eight other GUI scripts for panes, windows, link previews and scrolling passed in full, and `scripts/test-windows-window-state.ps1` passed. Captures on the Windows build show the text kept after the clicks and splits that hid it before. Win32 hook tests on both: 213 passed, one skipped. Full Zig tests on both: 4,579 passed, 94 skipped, one failed (the link test described under N71).

2026-12 plan, P6, N73 (2026-12-24): the link test (`realPath resolves through symlinks`) passed and `zig build` succeeded with a Scoop junction in `PATH` when started from Explorer instead of a window the installer had opened. P6 is complete.

2026-12 plan, P9, N64 (2026-12-24): the second release candidate, `1.4.1-windows.3`, is fixed at `5f939c360` ([ledger](windows-december-candidate-5f939c3.json)); a first one at `846adb1f7` was dropped for N75. The audit compared both Release variants with the first candidate; it found the name Ghostty in a message of `+edit-config`, fixed in `8b598fade` before the candidate was fixed.

2026-12 plan, P9, N75 (2026-12-24): windows on scaled monitors open with the configured columns and rows; Windows `fad902850`, Gooztty `5f939c360`. `scripts/test-windows-window-position.ps1` checks the grid on each monitor (60 x 15 at 96 and 144 DPI). Full Zig tests on Windows, started from Explorer: 4,580 passed, 94 skipped; Win32 hook tests: 213 passed, one skipped.

2026-12 plan, P9, N65 (2026-12-24), automated part on the candidate `5f939c360`: 24 of 24 GUI runs passed (`zig-out/logs/n65b-20261224-195416`): every script of P4 to P8, window state with renderer wakeup, scrollbar and command palette, GPU recovery and power resume, parity in both modes, config diagnostics, lifecycle, IME position, themes and tabs, and `+ssh`. The IPC lifecycle cases ran on a Debug build of the same source. Full Zig tests: 4,580 passed, 94 skipped; `test-lib-vt`: 7,514 passed, 68 skipped; Win32 hook tests: 213 passed, one skipped.

2026-12 plan, P9, N65 (2026-12-24), high contrast on the candidate `5f939c360`, turned on by the owner: unfocused panes are not dimmed, and the dividers, tabs, drag handles, drop mark, size labels and link previews use the system colors. The pane drag (21), resize overlay (20) and link preview (21) checks passed with only their color checks adapted, and the captures were inspected.

2026-12 plan, P9, N65 (2026-12-24), physical operation of the candidate `5f939c360` by the owner: asked to try keyboard input, Japanese IME, pane rearranging, a split after a click, link previews, and the last two pointer operations on the 150% monitor; the owner reported no problems. With `initial-window = false` and no window open, the Windows app mode was changed from dark to light; the next window opened with the light theme, and the process exited with code 0. N65 is complete.

2026-12 plan, P9, N66 (2026-12-25), 180-minute soak on the candidate `5f939c360`: 1734 of 1734 runs passed, each with a graceful exit, no candidate process was left, and the hash of the executable is unchanged (`zig-out/logs/n66-soak-5f939c3.json`). N66 is complete.

2026-12 plan, P9, N67 (2026-12-25): signed installer and ZIP of `1.4.1-windows.3` built by the owner; signatures valid and timestamped, contents match the candidate `5f939c360` ([ledger](windows-december-n67-artifacts.json)). N67 is complete.

2026-12 plan, P9, N76 (#78, 2026-12-25): messages left when a window closes early are freed, among them the old font grid; Windows `a0b746ad5`, Gooztty `43c39d3e3`. `scripts/test-windows-early-close.ps1` failed 14 of 50 runs on a Debug build before the change. After it 50 of 50 passed on Debug builds of both branches and on a Release build of Windows, and `scripts/test-windows-window-state.ps1` passed on the same builds. Full Zig tests on both: 4,582 passed, 94 skipped; Win32 hook tests on Windows: 213 passed, one skipped. The change is not in `1.4.1-windows.3`.

2026-12 plan, P10, N60 (2026-12-25): the [report](windows-december-report.md) closes the plan.
