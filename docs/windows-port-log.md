# Windows Port Log

This log records each upstream synchronization into `windows` and the
evidence for port fixes made on `windows`. Only `windows` edits this file;
`gooztty` takes it unchanged through merges (see Section 1.2 of the
[rebranding plan](windows-rebranding-plan.md)). Newest entries come first.

## 2026-12-25: Font grid left when a window closes early (N76, #78)

- A window that closed while its renderer thread still had messages queued kept
  what those messages owned. A `font_grid` message holds the reference to the
  old font grid, so the grid stayed until the process ended, and a Debug build
  stopped with exit code 3 at the `font_grid_set` assertion in `App.zig`. It
  happened on a monitor with another DPI, where the grid is replaced during
  startup, and right after font size changes.
- Confirmed with a temporary log before the change: closed at once on the 150%
  monitor, 10 of 10 runs left one `font_grid` message and two grids; closed
  after two seconds, or at once on the 96 DPI primary monitor, none did.
- The renderer thread now frees the messages left in its mailbox before it
  destroys the mailbox, as the IO thread already did. `change_config` and the
  search results had the same gap, found by reading the code.
- `scripts/test-windows-early-close.ps1` closes a window at once on every
  monitor and right after font size changes, 10 times each. Before the change
  14 of 50 runs failed on a Debug build (10 at 144 DPI, 4 after font size
  changes); after it 50 of 50 passed on Debug and on Release builds.
- `scripts/test-windows-window-state.ps1` passed on both builds;
  `scripts/test-windows-window-position.ps1` and
  `scripts/test-windows-lifetime.ps1` passed on Debug.
- Full tests: 4,582 passed, 94 skipped. Win32 tests with hooks: 213 passed, one
  skipped.

## 2026-12-24: Window size on scaled monitors (N75)

- With `window-width` and `window-height` set, a window on a monitor at 150%
  got about two thirds of the configured columns and rows. The core divides
  the size by the scale, as macOS and GTK expect, and the Win32 code used the
  result as device pixels. `reset_window_size` had the same error. At 100%
  nothing changes. The defect is older than `1.4.1-windows.2`.
- The core now hands Win32 the size in device pixels, and computes it again
  after a DPI change has updated the padding. A window that
  `window-position-x/y` opens on a monitor with another DPI gets its grid with
  the cells of that monitor instead of a scaled size.
- `scripts/test-windows-window-position.ps1` now checks the grid on every
  monitor: 60 x 15 at 96 and 144 DPI. The previous build fails at 144 DPI.
- Seven other GUI scripts passed. `scripts/test-windows-lifetime.ps1` failed
  once beside the full Zig tests (the process did not exit) and then passed in
  three of three runs alone; the cause of the one failure is not known.
- Full tests, started from Explorer: 4,580 passed, 94 skipped. Win32 tests with
  hooks: 213 passed, one skipped.
- Found meanwhile and not changed here: a Debug build ends with an assertion in
  `App.zig` (`font_grid_set`) when a window is closed right after it opened on
  a monitor with another DPI, before and after this change. The Release
  candidate exited normally in 10 of 10 runs (N76).

## 2026-12-24: Scroll test on Release builds (N65)

- `scripts/test-windows-scroll.ps1` read the wheel direction from a debug log
  line, which Release builds do not write, and stopped there. Without the line
  it now takes the direction from the reports and requires that down and up
  differ. Five of five checks passed on Release and Debug builds. The
  application is unchanged; `-Touchpad` still needs a Debug build.

## 2026-12-24: Name in a message of +edit-config (N64)

- The message that no editor is set named Ghostty literally. It now takes the
  name from `src/brand.zig`. The audit of the `1.4.1-windows.3` candidate
  found it by comparing the strings of the executable.

## 2026-12-24: Text pushed out of view by a click and a resize (N74)

- Clicking the empty part of a pane and then making the pane shorter, for
  example by splitting it down, moved its text into the scrollback.
- Fewer rows remove the blank rows at the bottom first, but
  `PageList.trimTrailingBlankRows` stops at a row with a tracked pin, and the
  last click is one. Clicks at 0%, 60% and 90% of the height showed the
  relation. Upstream has the same code (`3b9972e41`).
- `Surface.forgetBlankClick` drops the click before a resize when its row is
  blank. It stays while the button is held and while there is a selection,
  which Shift+click extends from there. The change is limited to Windows, and
  `PageList.zig` is unchanged. Check it at a synchronization that touches the
  selection gesture or the trimming.
- A test covers a blank row, a row with text and a selection. Captures of the
  same clicks and splits show the text gone before and kept after the change.
- Win32 tests with hooks: 213 passed, one skipped. Nine other GUI scripts
  passed with this change and the next entry.
- Full tests: 4,579 passed, 94 skipped, one failed: the link test described
  under N71 below.
## 2026-12-24: Quick drags and a handle that stayed (N39)

- `scripts/test-windows-pane-drag.ps1` failed in some runs, which showed two
  defects of the entry below. Neither has been released.
- The drag started from the pointer position at the time the button message was
  handled, not from the one in the message. When the pointer had already
  reached the target, the drag counted as a click. The press and the release
  now use the position in their message.
- The handle can appear under a pointer at rest, for example after a split.
  Windows then reports no leave, and the handle stayed until the pointer came
  back. While `auto` shows a handle, a timer checks the pointer ten times a
  second. Asking for the leave message again each time was tried and dropped:
  the messages repeated without end and held back the mouse buttons.
- The script has a check that presses, moves and releases at once (21 checks
  now) and reports the pointer, the handles and a capture when it fails. It
  passed in 20 of 20 runs; the previous build fails.
## 2026-12-24: Rearranging panes with the mouse (N39, #62)

- `drag-handle` works on Windows. A handle of 80 by 12 logical pixels, the size
  on macOS, appears at the top center of a pane; dragging it onto another pane
  of the same tab moves the pane to the nearest side of that one. The half it
  will take is marked in the system highlight color.
- `auto` shows the handle only with two or more panes, as documented for Linux,
  and while the pointer is in the top fifth of the pane, as on macOS. It is
  also hidden while a pane is zoomed, because no other pane is visible then.
  `always` and `never` follow the documentation.
- `SplitTree.move` detaches the leaf and reuses its nodes for the new split, so
  a move allocates nothing and cannot fail halfway. The new split starts at
  half, like upstream.
- The handle and the mark are popups like the dividers and the dimming
  (`PaneDragHandle.zig`), so the terminal and programs that read the mouse see
  nothing of a drag. Escape, losing the pointer capture, hiding or closing the
  pane end a drag; Escape does not reach the terminal.
- Moving a pane to another tab or window belongs to #75.
- `scripts/test-windows-pane-drag.ps1` drags with the real pointer: 20 of 20
  checks passed, and the captures were inspected.
  `scripts/test-windows-window-state.ps1` and eight other GUI scripts passed.
- Win32 tests with hooks: 213 passed, one skipped.
- Full tests: 4,578 passed, 94 skipped, one failed: the link test described
  under N71 below.
- Found meanwhile and not changed here: a pane that existed before the first
  split can lose its visible text when a second split makes it shorter. The
  build before this change does the same (N74).
## 2026-12-24: Idle windows after a GPU reset (N26, #74)

- After a GPU reset (TDR) a window without focus stayed transparent below its
  title bar until the pointer moved over it. There were two causes.
- The renderer finds a lost device when it presents, and an idle window
  without focus presents nothing. `DeviceLossWatch.zig` now registers for
  `ID3D11Device4::RegisterDeviceRemovedEvent` and wakes the renderer.
- The recovery then finished before the composition of Windows was back, and
  the frame presented in between was lost without an error: the device, the
  composition device and `Present` all reported success. With five windows and
  one reset, presenting the last frame again brought the content back, as did a
  second recovery; `Commit` alone and setting the root visual again did not.
- Windows sends `WM_DWMCOMPOSITIONCHANGED` when its composition restarts. The
  window presents its last frames again then and once a second for five
  seconds, because the message does not say from when frames are kept.
- A recovery that needed retries now renders explicitly afterwards. The test
  below also passed without this; nothing in the code guaranteed it.
- Real resets with `dxcap -forcetdr`, run by the owner on an NVIDIA GeForce RTX
  5070, the window without focus and the pointer outside: with both changes the
  content was back in the first capture after the screen returned, while the
  previous build stayed transparent for the 13 seconds recorded.
- `scripts/test-windows-device-loss.ps1` simulates the loss on a build with
  test hooks: 7 of 7 checks passed. Without the notification the panes stay
  empty; with it they are back after about 0.1 seconds.
- The controlled recoveries (five in a row, seven injected failures), the power
  resume check and the GUI scripts of 2026-12-24 passed.
  `scripts/test-windows-lifetime.ps1` fails while an elevated window is in
  front, because Windows then blocks its synthetic keys.
- Full tests: 4,576 passed, 94 skipped, one failed: the link test described
  under N71 below.
## 2026-12-24: Overlay scrollbar test on OpenGL builds (N70)

- `scripts/test-windows-window-state.ps1 -TestOverlayScrollbar` had failed on
  OpenGL builds in 4 of 4 runs at D2. With the correction of N69 it passed in
  3 of 4 runs beside a full Zig test; the application is unchanged.
- In the failed run the capture shows 37 of 180 rows. The script waited a
  fixed 750 ms and then scrolled one page up in a history shorter than a page,
  which correctly ends at the top.
- The script now waits for a marker of the shell and then until the thumb has
  kept its height for 500 ms, in the split panes too. Six of six runs passed
  with 12 of 16 logical processors kept busy, five on OpenGL and one on D3D11.
- `alpha-blending = native` shows a brighter background on OpenGL (`282c34`
  becomes `6e737d`) because the color is encoded as sRGB twice: the shaders
  write encoded colors in this mode, and the target is always
  `GL_SRGB8_ALPHA8` with `GL_FRAMEBUFFER_SRGB` enabled. Encoding the three
  channels once more gives exactly the captured color. Metal and D3D11 select
  the format by the blending mode.
- That is upstream's code (`src/renderer/opengl/Target.zig` is identical on
  `main`) and is not changed here. The default renderer on Windows, D3D11, is
  not affected.
## 2026-12-24: Touchpad scroll multiplier (N33, #53)

- The `precision` value of `mouse-scroll-multiplier` applies to precision
  touchpads, as in GTK and macOS. Before, `discrete` applied to them too.
- At the default `precision:1` a touchpad scrolls three rows per
  `WHEEL_DELTA`, the distance of the default `discrete:3`, so the default
  vertical speed does not change.
- Windows reports a touchpad as a mouse wheel, and
  `GetCurrentInputMessageSource` called both a mouse on the test PC.
  `Touchpad.zig` therefore registers for the raw reports of touchpads: they
  arrived up to 2 ms before each wheel message while the fingers were down.
  Inertia sends wheel messages without reports, at most 31 ms apart; a wheel
  message within 100 ms of a report or of the last touchpad scroll belongs to
  the touchpad. A mouse wheel turned within that time counts as the touchpad.
- `scripts/test-windows-scroll.ps1`: 5 of 5 checks passed with a synthetic
  wheel. With `-Touchpad` the owner scrolled on a precision touchpad: all 292
  messages were recognized, 41 rows at `precision:1` (42 calculated) and 156
  at `precision:4` (156.5 calculated).
- The GUI scripts of 2026-12-24 and `scripts/test-windows-window-state.ps1`
  passed. `scripts/test-windows-focus-follows-mouse.ps1` timed out once at
  the quick terminal while Zig tests ran beside it, then passed twice; the
  cause of the single timeout is not known.
- Full tests: 4,576 passed, 94 skipped, one failed: the link test described
  under N71 below.
## 2026-12-24: Link previews (N32, #65)

- While Ctrl is held over a link, its target appears in the bottom left corner
  of the pane, as in GTK and macOS. `link-previews` (`true`, `false`, `osc8`)
  decides in the core which links have a preview.
- When the pointer is where the label would be, the label moves to the bottom
  right corner, as in GTK, and to the top left one when a long target covers
  both. A target wider than the pane ends in an ellipsis; its host stays
  visible.
- Control characters, zero-width characters and bidirectional controls are
  replaced by U+FFFD, so that a link cannot look like another one.
- `OverlayLabel.zig` is the popup of the resize overlay (N63) taken out of
  `ResizeOverlay.zig`; both labels use it. High contrast uses the system
  colors.
- `scripts/test-windows-link-preview.ps1`: 21 of 21 checks passed with the
  real pointer and a synthetic right Ctrl; the captures were inspected. On the
  test PC the synthetic left Ctrl does not arrive, for a reason outside
  Ghostty; the script reports it when Ctrl does not go down.
- A unit test found that a byte that is not UTF-8 was shown as another letter;
  it now becomes U+FFFD.
- `scripts/test-windows-resize-overlay.ps1` (20 of 20), the other GUI scripts
  of 2026-12-24 and `scripts/test-windows-window-state.ps1` passed.
- Full tests: 4,574 passed, 94 skipped, one failed: the link test described
  under N71 below.

## 2026-12-24: Bell sound (N62, #51)

- The `audio` bell feature plays `bell-audio-path` at `bell-audio-volume`
  with the Media Foundation media engine (owner's decision, 2026-12-24,
  against WAV only). One engine is kept; a bell during the sound starts it
  again, as GTK does. `BellAudio.zig` holds it.
- `mfplat.dll` is loaded on the first bell, from the system directory. The N
  editions of Windows lack it, and the application must still start there.
- The volume is that of the audio stream. The level of the application in the
  Windows volume mixer stays as the user set it.
- A missing required file is logged once until it appears; a missing optional
  file is not logged. A file that cannot be played is logged and tried again
  on the next bell. Neither shows a window.
- The bell border is not part of this change; #51 stays open for it.
- `scripts/test-windows-bell-audio.ps1`: 15 of 15 checks passed. It reads the
  peak meter of the process and, for the volume, of the playback device:
  0.1 at volume 1, 0.025 at volume 0.25. WAV, MP3 and AAC (m4a) are checked;
  FLAC and Ogg Vorbis also played on this Windows 11 installation.
- The GUI scripts of 2026-12-24 and `scripts/test-windows-window-state.ps1`
  passed. The latter failed on builds that had passed before once a monitor was
  set to 150%: Windows scales the window on its way back to a 96 DPI monitor.
  The script now sets the size again at the final DPI; the source is unchanged.
- Full tests: 4,573 passed, 94 skipped, one failed: the link test described
  under N71 below.

## 2026-12-24: Starting without a window and the quit delay (N30, #63)

- `initial-window = false` starts without a window while at least one global
  keybinding is registered. Without one, nothing visible could bring a window
  up, so a window opens and a configuration message gives the reason (owner's
  decision, 2026-12-24; upstream stays running).
- `-e`, `--command`, `--initial-command` and `--working-directory` on the
  command line still open a window: they ask for a specific terminal.
- A start without a window does not restore the saved session either.
- `quit-after-last-window-closed-delay` keeps the application running for that
  time, one second at least, when `quit-after-last-window-closed` is true. A
  new window ends the wait. The delay also runs after a start without a
  window; without a delay the application then waits for its first window, as
  GTK does. `QuitTimer.zig` holds the rules.
- Without windows no theme change reaches the application, so the first window
  reads the light or dark mode and high contrast again.
- `scripts/test-windows-lifetime.ps1`: 11 of 11 checks passed, six of them without
  any window: lifetime, exit code 0, reloads during the delay, the quick
  terminal as the only window, and the unchanged default. The other GUI
  scripts of 2026-12-24 and `scripts/test-windows-window-state.ps1` passed.
  The theme change without a window is operated on the release candidate (N65).
- Full tests: 4,572 passed, 94 skipped, one failed: the link test described
  under N71 below.

## 2026-12-24: Grid size shown while resizing (N63, #60)

- A pane that changes its size shows its columns and rows for
  `resize-overlay-duration`, at `resize-overlay-position`. With several panes
  each resized pane has its own label. All three options apply after a
  configuration reload.
- `after-first` (the default) ignores the first 250 ms after a pane appears,
  the delay GTK uses, so a new window, tab or split pane shows no label.
- The label is a popup owned by the terminal window (`ResizeOverlay.zig`),
  transparent to the pointer and to focus, above the dimming of N31. It
  follows a moved window and disappears with its tab. High contrast uses the
  system colors.
- Opening the search bar is not a resize, although it takes rows from the
  terminal: GTK and macOS draw the search bar over the terminal.
- `scripts/test-windows-resize-overlay.ps1`: 20 of 20 checks passed in three
  runs in a row, at 96 DPI; the captures were inspected. The first run found
  that a label on screen kept its old text when a reload to `never` was
  followed by a resize. The label is now removed.
- `scripts/test-windows-window-state.ps1`, `-window-position.ps1` (10 of 10),
  `-split-dim.ps1` (15 of 15), `-focus-follows-mouse.ps1` (18 of 18) and
  `-title-size.ps1` (17 of 17) passed. Another DPI and high contrast are
  operated on the release candidate (N65).
- Full tests: 4,571 passed, 94 skipped, one failed: the link test described
  under N71 below.

## 2026-12-24: Window title actions and minimum window size (N28, part of #25)

- `set_window_title` sets the caption of the window over the title of the
  active tab until an empty title clears it, as GTK does. The bell mark still
  appears in front of it. The tab, and the name of the pane for assistive
  technology, keep their own title. A saved session does not keep the window
  title.
- `copy_title_to_clipboard` copies the title of the terminal in the pane, not
  a tab or window title set over it. Without a title it does nothing.
- `WM_GETMINMAXINFO` limits the window to 10 columns and 4 rows, the core's
  minimum, for every pane of the active tab, plus dividers, tab bar and
  frame. It is computed on each request, so it follows the font size, the
  splits and the DPI. The limit never exceeds the work area of the monitor.
  The quick terminal is exempt; its size comes from its settings.
- `scripts/test-windows-title-size.ps1`: 17 of 17 checks passed in three runs
  in a row, on a monitor at 96 DPI. Two earlier runs stopped because the
  clipboard could not be opened; the script now retries and names the program
  that holds it, and the source was not changed for this.
- `scripts/test-windows-window-state.ps1`, `-window-position.ps1` (10 of 10),
  `-split-dim.ps1` and `-focus-follows-mouse.ps1` (18 of 18) passed.
- Full tests: 4,568 passed, 94 skipped, one failed: the link test described
  under N71 below.

## 2026-12-24: window-position-x and window-position-y (N29, #56)

- New windows open at the configured position, in device pixels from the
  top-left corner of the primary monitor (owner's decision, 2026-12-24;
  `quick-terminal-size` counts the same way). Both values must be set. Every
  new window uses the position, as on macOS, where it also turns cascading
  off. A restored session keeps its saved position, and the quick terminal
  its own.
- The window is kept inside the work area of the monitor nearest to the
  configured point, not of the one it would cover most: near the bottom edge
  that can be the monitor below. It is fitted twice, because arriving on a
  monitor with another DPI changes its size.
- The position is the outer rectangle of the window, which includes the
  invisible resize border, as in the saved session.
- `scripts/test-windows-window-position.ps1`: 10 of 10 checks passed on four
  monitors, all at 96 DPI. A monitor with another DPI is operated on the
  release candidate (N65).
- `scripts/test-windows-window-state.ps1` stopped once at the IME key check
  and then passed 12 of 12. The failed run wrote 307 times to the terminal by
  that point and every other run 303 times, so input that the script did not
  send had reached the test window.
- Full tests: 4,567 passed, 94 skipped, one failed: the link test described
  under N71 below. `window-step-resize` is decided separately.

## 2026-12-24: focus-follows-mouse (N61, #61)

- With `focus-follows-mouse = true`, moving the pointer over another pane of
  the foreground window gives that pane keyboard focus. Windows in the
  background and other applications keep theirs. A quick terminal with
  `quick-terminal-keyboard-interactivity = none` takes no focus.
- Windows sends `WM_MOUSEMOVE` to a pointer at rest when a window changes
  under it, so only a changed screen position counts, as GTK does with the
  position in the pane. A focus change made with a key therefore stays.
- Different from upstream: the search bar keeps its focus while the pointer
  moves in the same pane. The GTK and macOS code returns it to the terminal.
- `scripts/test-windows-focus-follows-mouse.ps1` moves the real pointer: 18
  of 18 checks passed, including the quick terminal and its dimmed pane,
  which N31 below had left open. The first run stopped after 16 checks: its
  last wait accepted a focus change still in progress. With a wait for the
  final state it passed, without a change to the source.
- The same script on the merged Gooztty build passed 18 of 18. Three other
  runs there stopped: Windows refused to bring the test window to the front
  (the script now clicks a pane in that case); the pointer had left the test
  window (at -45,434, on another monitor); and one in the same check without
  a recorded position. The pointer must not be touched during the run.
- `scripts/test-windows-split-dim.ps1` passed 15 of 15, and
  `scripts/test-windows-window-state.ps1` passed. Full tests: 4,566 passed,
  94 skipped, one failed: the link test described under N71 below.

## 2026-12-24: Split divider color and dimming of unfocused panes (N31, #55)

- `split-divider-color` sets the divider color. Under the pointer the color
  is mixed with the foreground at 50%, so the hover feedback stays visible.
- `unfocused-split-opacity` and `unfocused-split-fill` dim every visible pane
  of a split tab except the last focused one. The default opacity of 0.7 now
  takes effect, as upstream; `1` turns dimming off.
- Each dimmed pane is covered by a layered popup owned by the terminal
  window, transparent to the pointer and placed below the pane's scrollbar
  (`SplitDim.zig`). It does not depend on the renderer. The last focused pane
  stays undimmed while another window is active, as on macOS.
- High contrast keeps the system divider colors and does not dim.
- `scripts/test-windows-split-dim.ps1` compares pixels on the screen: 15 of
  15 checks passed (split, focus change, zoom, tabs, move, minimize and
  restore, reload of all three options, opacity 1, clean exit).
  `scripts/test-windows-window-state.ps1` passed on four monitors at 96 DPI.
- The high contrast behavior is covered by unit tests. Its display and the
  quick terminal are operated on the release candidate (N65).
- Full tests: 4,565 passed, 94 skipped, one failed: the link test described
  under N71 below, in the same session with the same status.

## 2026-12-24: The installer no longer starts the terminal (N72)

- A terminal started from the last page of the installer refused to follow
  junctions and symbolic links made without elevation, such as Scoop's
  (NTSTATUS `0xc00004bc`), and so did every shell in it.
- Cause: Inno Setup (6.7.3 here) enables RedirectionGuard on Setup by default,
  and child processes inherit it. The window that appeared five seconds after
  the uninstaller was written had the policy enforced; one started from
  Explorer did not. This is also why the link test failed under N71 below.
- `ghostty.iss` has no `[Run]` entry any more (owner's decision), so
  RedirectionGuard stays on for Setup itself. ISCC compiled the script with
  output disabled; no installer was built.

## 2026-12-24: Appending the output of command line actions (N71)

- `ghostty +version >> file` replaced the text already in the file. The
  actions wrote with `File.writer`, which is positional and starts at offset
  0, instead of the position `cmd` leaves the file at. All 15 actions and
  error messages measured did so, on standard output and standard error, and
  so did two commands sharing one `>`. Upstream has the same code.
- The writers on the standard output and standard error in `src/cli` and
  `src/main_ghostty.zig` are now `writerStreaming`, as upstream already uses
  in `helpgen.zig` and `main_build_data.zig`. The pipe to the pager and
  writers on ordinary files are unchanged.
- `scripts/test-windows-cli-output.ps1` appends with `>>` and `2>>` from a
  batch file: the 16 new checks all failed before the fix; 30 of 30 checks
  pass after it.
- Full tests: 4,562 passed, 94 skipped, one failed. `realPath resolves
  through symlinks` failed with NTSTATUS `0xc00004bc` (untrusted mount
  point), and fails the same way on Gooztty `1875d6c56` without this change.
  The session's processes ran with the redirection trust policy enforced,
  under which Windows refused a new symbolic link from PowerShell too. The
  same status stopped `zig build` at a Scoop junction on `PATH`; the entry
  was left out of `PATH` for the build.
## 2026-12-23: +edit-config on Windows (N27, #27)

- `+edit-config` starts the editor in `VISUAL` or `EDITOR` with
  `CreateProcess`, waits for it and returns its exit code (owner's decision,
  2026-12-23). Codes above 255 become 1. Without an editor it prints how to
  set one and the path of the file, as upstream does.
- The value is a command line, so it may carry arguments. `CreateProcess`
  only adds `.exe`; when the program is not found, `.cmd` and `.bat` are
  tried, for editors such as `code`. The path is quoted and uses backslashes.
- The executable uses the GUI subsystem. `cmd` and PowerShell do not wait for
  it at a prompt (measured); a batch file and Git Bash do. A terminal editor
  opens in a console window of its own, as `+ssh` does (#72), so it does not
  compete with the shell for input.
- `scripts/test-windows-cli-output.ps1` covers it with stand-in editors: 14 of
  14 checks passed. Full tests: 4,563 passed, 94 skipped.
- Found on the way, not fixed here: command line actions write to a redirected
  file from its start. `ghostty +version >> file` replaced the existing text,
  also on the published `1.4.1-windows.1`. The actions use positional writers
  on the standard output.
- To be merged into `gooztty` after the acceptance of `1.4.1-windows.2`;
  `docs/windows.md` still lists the command as unsupported until then.
## 2026-12-23: +validate-config failed when its output was a pipe (N22, #73)

- With standard output on a pipe, `+validate-config` exited 1 for a valid
  configuration. The log showed `CLI action failed error=error.FileTooBig`.
- Cause, confirmed with a small program: Zig 0.17's `File.Writer.end` sets
  the file length after the flush, and on a Windows pipe that fails with
  `FileTooBig` whether or not anything was written. A file is not affected.
- `+validate-config` and the usage text of `+explain-config` now call
  `flush`. `main_build_data.zig` and `helpgen.zig` use streaming writers,
  for which `end` does not set the length, and are unchanged.
- `scripts/test-windows-cli-output.ps1` runs both actions on pipes and files
  without opening a window: 7 of 8 checks passed before the fix, 8 of 8 after.
  Full tests: 4,562 passed, 94 skipped.
- To be merged into `gooztty` after the acceptance of `1.4.1-windows.2`.
## 2026-12-23: Third-party notices cover every bundled component (N57)

- `dist/windows/THIRD-PARTY-NOTICES.md` listed only the ConPTY host. It now
  covers the libraries, data and fonts in the executable, and the Kitty and
  bash-preexec parts of the shell integration, with the GPL version 3 text.
- `scripts/update-third-party-notices.ps1` writes the file from the license
  files of the fetched packages; `-Check` compares. Texts that no package
  carries are in `dist/windows/licenses`. The script fails on a package it
  does not know, so run it after every upstream synchronization.
- What is linked was taken from `src/build/SharedDeps.zig`. Sentry, breakpad,
  fontconfig and libintl (LGPL) are not part of the Windows build. The fonts
  were confirmed by finding their bytes in the release executable: JetBrains
  Mono (two variable files), Symbols Nerd Font, Noto Color Emoji and Noto
  Emoji.
## 2026-12-23: +list-themes was silent without themes (N56)

- Found while auditing the first release candidate. `src/cli/list_themes.zig`
  wrote "No themes found" and "Could not find the ... resources directory" to
  a buffered stderr and returned without flushing, so the action printed
  nothing and exited 1. The defect is upstream's; it matters here because
  themes are no longer bundled.
- Both messages are flushed. On the debug build, without themes the message
  appears with exit code 1; with one user theme the theme is listed with exit
  code 0.
- A program started from an installed copy inherits its resources directory
  variable. Clear the `GHOSTTY_*` / `GOOZTTY_*`, `TERM*` variables before
  checking the resources of another build.
## 2026-12-23: Second cause of the window-state test failures (N69)

- The scrollbar history check failed once more in the Gooztty stage run after
  the first fix. In 22 recorded runs it failed once: only in that run was the
  history window topmost while its overlay scrollbar was not, so the window
  covered its own scrollbar. In another run neither was topmost.
- The script made the window topmost as soon as it was found, while the
  application was still creating the scrollbar. It now repeats this for the
  window and then its scrollbar once the scrollbar exists, and fails at once
  if either is not topmost. The application is unchanged.
- The failure message now names the class, handle, process and topmost state
  of the scrollbar and of the window visible at its place.
- After the change 0 of 25 runs failed on the Gooztty release build, four of
  them with all options (`zig-out/logs/n69/fixed-*`). At 1 failure in 22, 25
  passes alone would not prove the fix; the recorded state and the new check
  of it do.
## 2026-12-23: Color glyph decoding on D3D11 (N54)

- D3D11 had the defect upstream fixed for OpenGL and Metal in
  `6956bc6a0`: FreeType color glyphs are premultiplied-alpha sRGB, but the
  atlas used an sRGB texture format, which decodes as if alpha were straight.
  Partly transparent pixels, mainly emoji edges, came out too dark.
- The atlas is now `B8G8R8A8_UNORM` and `terminal.hlsl` decodes the color
  for linear blending only, as upstream's shaders do.
- Compared captures of eight emoji on four backgrounds, with the OpenGL build
  as the reference. `linear-corrected` (the default on Windows) and
  `linear`: 4,769 of 195,584 pixels differed by more than 8 levels before
  the fix and no pixel differs at all after it.
- `native` was checked by calculation, because the OpenGL build shows a
  brighter window background in that mode (to be examined with N70). Of 1,242
  edge pixels, 1,025 were off by more than 8 levels before; the largest
  difference after is 1 level.
- D3D11 tests 93 of 93. Captures: `zig-out/logs/n54-emoji-20261223-170400`
  in the main checkout, inspected.
## 2026-12-23: window-close-tab-focus and set_window_theme (N53, #76)

- `window-close-tab-focus` (upstream `3e189128c`): `Window.removeTabAt`
  selects the right or left neighbor of a closed active tab and falls back to
  the only one at the edge. Every way of closing a tab uses it.
- `set_window_theme` (upstream `bbccbb546`): `App.window_theme_override`
  holds the session theme. As on GTK and macOS, `light` and `dark` also set
  the light/dark mode reported to the core, so a conditional `theme` follows.
  It survives reloads, applies to new windows, and drops the caption colors of
  `window-theme = ghostty` while it is active.
- Unchanged: the `window-theme` setting itself still affects only the title
  bar on Windows; the conditional `theme` follows the Windows mode. On GTK
  the setting changes both.
- Debug build: full tests 4,562 passed with 94 skipped, two of them new.
  Real windows: 28 of 28 checks of title bar, terminal background, reload,
  tab close by `close_tab` and by shell exit, and 5 of 5 with two windows
  (`zig-out/logs/n53-check-*` in the main checkout; light and dark captures
  inspected). The window-state test exited 0. The Windows mode was dark.
## 2026-12-23: Intermittent failures of the window-state test (N69)

- `scripts/test-windows-window-state.ps1` failed intermittently on D1, D2 and
  D3 builds alike. Only the script changed; the application did not.
- Scrollbar history check: only the main test window was kept topmost, so it
  could cover the separate history window, whose pixels the check reads. In
  three recorded failures the visible process at the scrollbar was another
  Ghostty than the scrollbar's owner. Every test window is now made topmost
  when it is found, the latest one above the earlier ones.
- Posted keys: a probe showed that a background window sees keys that are
  physically held (5 of 5), so a modifier held by someone using the computer
  changes a posted key. Keys and clicks now wait up to 5 seconds for the
  modifiers to be released.
- The earlier timeouts after a config reload (tab bar) and after sustained
  output (focus, input) did not recur with diagnostics on, so no log ties them
  to held modifiers; that cause is inferred.
- Timeout messages now name the foreground process and any modifiers that
  stayed held, and the scrollbar message names the covering process.
- Results on the D3 build: scrollbar check 4 of 13 runs failed before the
  topmost change and 0 of 12 after it; the default test 0 of 40 after it; all
  options 0 of 4 with both changes, against 2 of 4 before
  (`zig-out/logs/n69`).
## 2026-12-23: Fixed upstream D3 integration and win32-input-mode (N68)

- Merged fixed D3 `d898337d1` (2026-12-22) into `769d50b0a`: 137 upstream
  commits after D2, Zig 0.17.0. `main` was fast-forwarded to D3 first. The
  deleted `.github` files stay deleted.
- Key records now come from upstream's encoder (`src/input/win32.zig`,
  `b295cbfc5`, `eab9d18bc`). The fork's encoder, its optional
  `KeyEvent.win32` and the `win32_input_mode` option (`e31ffe00d`) are
  gone; `src/apprt/win32/Keyboard.zig` fills upstream's
  `KeyEvent.Win32` with the virtual key, scan code, extended bit and
  character. Text without a keystroke, such as an IME commit, still carries
  no key data and is sent as plain text.
- The owner decided on 2026-12-23 to keep the condition for using the
  records: on Windows, `Surface.encodeKeyOpts` sets `win32_input` from
  mode 9001, and the Kitty keyboard protocol takes priority. Upstream never
  sets it by itself, because a program may ask for VT input. Measured with
  the bundled ConPTY and 12 keys, the console host handles that case: a
  program with `ENABLE_VIRTUAL_TERMINAL_INPUT` receives VT sequences (Up as
  `ESC [ A`, Alt+A as `ESC a`, Ctrl+C as `03`), and a normal one receives
  the records and the Ctrl+C and Ctrl+Break events
  (`zig-out/logs/n68-conpty3-*` in the main checkout).
- Old and new records compared over 29,248 combinations of key, modifiers,
  lock keys, press and release on the Japanese, US and German layouts.
  1,068 differ, in two groups: a modifier key's own event given a modifier
  state that contradicts it, and Shift with a keypad key that navigates
  while Num Lock is on, where Windows has already released Shift. Neither
  comes from a real keyboard (`zig-out/logs/n68-win32-tests.log`).
- Two smaller differences follow upstream: records no longer carry the
  Scroll Lock state, and a repeat count above 1 in one message counts as 1.
- `src/font/discovery.zig`: kept the DirectWrite fallback and took
  upstream's error union for `init`. `src/terminal/modes.zig` and
  `modes.h`: took upstream's mode 9001 text; the Kitty paste events limit
  on Windows stays.
- Stage ledger `zig-out/logs/n68-d3-20261223-150901-642/summary.json`,
  SourceUnchanged=true: all 18 steps exited 0. Full tests 4,560 passed with
  94 skipped, `test-lib-vt` 7,514 with 68 skipped, Win32 tests 195 with one
  skipped (normal and hook), lifecycle 38 of 38. `+ssh` passed 7 of 7
  cases and a soak passed 6 of 6 iterations.
- Inspected captures: `window-state-20261223-151755-741-1f84e803`
  (renderer, split scrollbar), `lifecycle-20261223-152059-143` (split) and
  the emoji width capture `n50-emoji-d3-windows-*`.
- Real keyboard and Japanese IME operation needs the owner and is tracked as
  N68-6 (tque #3682).
## 2026-12-23: Fixed upstream D2 integration (N51)

- Merged fixed D2 `980756549` (2026-12-04) into `500e73182`: 124 upstream
  commits after D1, Zig 0.17.0. `main` was fast-forwarded to D2 first. The
  deleted `.github` files stay deleted.
- `src/apprt/win32/App.zig`: `App.tick` lost its argument
  (`06fe4639e`). Surface messages now carry the surface ID
  (`f84279102`); Win32 needed no change for that.
- `src/os/main.zig`: kept both the Darwin and the Windows test references.
- `src/cli/ssh.zig`: took upstream's `ConnectionArgs` and
  `Configuration`, which keep a remote command out of the install
  connection, and removed the fork's `hasRemoteCommand` (#71). The fork's
  install without ControlMaster on Windows stays. Three fixes on top:
  - The remote `infocmp` check added in D1 named `xterm-ghostty`
    literally. It now uses `brand.terminfo_name`; on `gooztty` the check
    looked for an entry that is not installed.
  - `ssh -G` of OpenSSH for Windows (9.5p2 here) ends lines with CRLF, and
    the parser kept the CR in every value, so `requesttty` never matched
    and the install was always skipped. The parser drops CR; a unit test
    covers it.
  - Upstream installs only when stdin is a terminal. The GUI-subsystem
    executable gets no stdin handle from cmd, PowerShell or Git Bash unless
    stdin is redirected (measured with `n51-stdin-probe`), and the spawned
    `ssh` opens a console of its own (#72). A missing handle now counts as
    a terminal; pipes, files and NUL do not.
- `+ssh` with a stand-in `ssh`: 7 of 7 cases passed
  (`zig-out/logs/n51-ssh-windows-20261223-140903` in the main checkout):
  quiet, verbose, failed install, remote command, piped stdin, own console,
  own console with a remote command. The unfixed merge failed 5 of 7.
- Stage ledger `zig-out/logs/n51-d2-20261223-132102-708/summary.json`,
  SourceUnchanged=true: every step exited 0 except `normal-gui`. Full tests
  4,486 passed with 91 skipped, `test-lib-vt` 7,384 with 68 skipped, Win32
  tests 200 with one skipped (normal and hook), lifecycle 38 of 38. The
  `ssh.zig` fixes for CRLF and stdin came after this run; with them the
  full tests passed 4,487 with 91 skipped, and the normal fast build
  (SHA-256 `BC84FE5709B2392F979527F2EDF752A09AF82A6391FA2AFEDAA98CD139427167`)
  passed the GUI test and the `+ssh` cases.
- `normal-gui` failed because another window covered the test window while
  the script read screen pixels. `test-windows-window-state.ps1` now keeps
  its main window topmost without activating it. Failures at other waits
  remain intermittent on a desktop in use, and are not specific to D2: the
  test without options failed 1 of 14 runs on D1 and 1 of 14 on D2, both at
  "the tab bar to hide after config reload" (`zig-out/logs/n51-ab`). A soak
  of three iterations passed two and failed one at the same wait. The cause
  is not identified; it is tracked as N69.
- OpenGL: fast build and the renderer-wakeup GUI test passed. The overlay
  scrollbar test fails on OpenGL at D2 (4 of 4) and also at D1 (2 of 2), so
  D2 did not introduce it; it is tracked as N70.
- Inspected captures: `window-state-20261223-140953-905-d26c3ee7` (split
  scrollbar), `window-state-20261223-135321-553-136894d1` (renderer,
  palette, split scrollbar), `window-state-20261223-142155-132-c1f1b412`
  (OpenGL renderer) and `lifecycle-20261223-134110-399` (split, window).
## 2026-12-23: Release scripts no longer require themes (N50)

- `build-release.ps1`, `build-installer.ps1` and `build-zip.ps1` each
  required `share\<resources>\themes` and stopped without it;
  `build-release.ps1` also required it to be non-empty and reported
  `ThemeFiles`. With D1 the build installs no themes on Windows, so all
  three would stop. The requirement and the field are removed;
  `shell-integration` is still required and must not be empty.
- The three scripts parse without errors. `build-release.ps1` cannot run to
  the end here because `windows` keeps `version.txt` at the cutover value;
  the run is checked on `gooztty`.

## 2026-12-23: Fixed upstream D1 integration (N50)

- Merged fixed D1 `ef85c9cad60caa9b4a9f14fc06868b969e2d74d8` (2026-11-28)
  into the working tree at `eca64ac2a`: 433 upstream commits after
  `fbed180a5`, version 1.4.1-dev, Zig 0.17.0. `main` was fast-forwarded to
  D1 first. The stage checks below ran before the merge commit.
- Kept the deleted fork CI files, `HACKING.md` and `PACKAGING.md` deleted,
  and removed the two workflows upstream added (`lib-docs.yml`,
  `release-lib-vt.yml`) so that no workflow runs on this fork; the three
  new scripts under `.github/scripts` stay, like `freebsd-vm`. `README.md`
  keeps the fork text.
- `build.zig`: kept the `brand` import, took upstream's `c_deps`, dropped
  the `translate_c` import that nothing uses any more.
  `include/ghostty/vt/modes.h`: took upstream's renamed macros and kept
  `GHOSTTY_MODE_WIN32_INPUT`. `src/build/Config.zig`: moved the fork's
  `vX.Y.Z-<pre-release>` tag handling into upstream's new shape.
  `src/terminfo/ghostty.zig`: the description is
  `brand.display_name ++ " terminal emulator"`, so the rename still changes
  `src/brand.zig` only. `src/termio/stream_handler.zig`: took upstream's
  `osc7Host` and kept the Windows branch that accepts `file:///C:/...`
  without a host.
- No Win32 runtime code changed. Upstream's new actions fall through the
  `else` branch of `performAction`; `set_window_theme` is N53.
- Themes: upstream no longer installs them on Windows (`32d1c698b`), and the
  owner decided on 2026-12-05 to follow. Debug, normal fast and hook fast
  outputs contain no `themes` directory, and the theme package was not
  fetched. The package cannot be unpacked on Windows at all
  (`PathAlreadyExists`; see the N48 record on Gooztty,
  `docs/windows-december-preflight.md`).
- Two test changes were needed, both inside test blocks and both made after
  the stage driver had built its executables. The fork's reflow test
  `PageList resize reflow less cols trailing styled spaces wrap` wrote
  `.{ .palette = 4 }`, which upstream's packed `Style.Color` no longer
  accepts; it is now `.palette(4)`. Upstream's new test `Terminal: resize
  prompt redraw keeps the previous prompt when reflow joins rows` expects
  the space after `$` to survive the reflow; this fork drops unstyled
  trailing spaces there (`677ccc239`, `isReflowBlank`), so the expected
  string ends at `$`. The prompt marks the test is about are still checked.
  The unmodified test passes on unmodified D1 on this machine
  (`zig-out/n50-upstream-d1-prompt-test.log` in the main checkout).
- Stage ledger: `zig-out/logs/n50-d1-20261223-110204-736/summary.json`.
  SourceUnchanged=true for the driver run. Debug, normal fast and hook fast
  builds passed. Normal and hook Win32 tests passed. Full tests and
  `test-lib-vt` failed in the driver run on the two tests above
  (`full-tests.log`, `lib-vt-tests.log`, and `-run2` after the first fix);
  after both changes the full tests passed 4,373 with 91 skipped and
  `test-lib-vt` passed 7,285 with 68 skipped (`-run3`).
- Normal GUI, both parity modes (including OSC 7 `CwdWindowTabSplit`) and
  controlled GPU/power recovery passed. Inspected the renderer,
  split-scrollbar and palette captures with prefix
  `window-state-20261223-111015-784-48dfaf30`. Config diagnostics passed
  8/8; each application exited 0 without force.
- Lifecycle `lifecycle-acceptance-20261223-111153-419` passed its automated
  checks and HooksDisabled. Inspected the four captures with prefix
  `lifecycle-20261223-111333-882`. `verify-windows-ime.ps1` passed
  (`ime-verification-20261223-111528-719`).
- Focused checks, run from the main checkout against the normal fast
  executable:
  - `+ssh` with a stand-in `ssh`: 4/4 (quiet and verbose, install success
    and failure). The install command is now `sh -c 'tic -x -o ~/.terminfo
    - ... && infocmp -x xterm-ghostty ...'`; the stand-in from the 2026-11
    stages matched the old command text and had to be rebuilt
    (`zig-out/n50-ssh-probe.c`). On install failure the session gets
    `TERM=xterm-256color`. The installed terminfo source begins
    `xterm-ghostty|ghostty|Ghostty terminal emulator`.
  - Kitty images: placement, resize, scroll, delete, frame control,
    animation and clear passed
    (`zig-out/logs/n16-kitty-n50-d1-windows-20261223-114311`).
  - Emoji with skin tone modifiers (`77c2f8b9f`, `65f90613a`): the capture
    shows the same column alignment as the `1.4.1-windows.1` candidate
    executable (`zig-out/logs/n50-emoji-d1-windows-20261223-114357` and
    `n50-emoji-baseline-20261223-114351`).
- Normal fast SHA256:
  `A3081D3180D69942AAB461B64BB50E291168F1EEC6A558864BC5A2229DF97271`.
  Hook fast SHA256:
  `DB2E72B759FFEB547509DB30A6FB87A7FEE1A12A1297DA48926D1800238734AA`.
  Binaries report `1.4.1-windows+eca64ac2a`, the pre-merge HEAD; use the
  stage source hashes and patch to identify the implementation.
- Not established here: physical IME, real SSH authentication prompts,
  actual GPU faults or sleep, and the soak. The dependency and license
  check for D1 to D3 is the N48 record on Gooztty.

## 2026-11-01: Stale Windows comments in shared code (#30)

- `src/config/Config.zig` `probableCliEnvironment` said Windows is "not a
  real supported target"; the comment now says only what the code does:
  Windows always reports a desktop launch.
- `src/os/locale.zig` said there is no official Windows version and that the
  function is likely unused on Windows. The native runtime calls it at
  startup: the candidate's diagnostic logs show
  `setlocale from env result=Japanese_Japan.932`. The comment now describes
  the Windows fallback branch as reached only when that call fails.
- Comments only; `zig fmt --check` passes on both files.

## 2026-11-01: Window-state waits for child surfaces (N25)

- Correction to the N24 entry below: the split-pane enumeration was not the
  cause of the soak stops. The third 180-minute attempt, run with the N24
  fix, stopped at run 126 with the same `Index was outside the bounds of
  the array.`. A loop that recorded the script stack reproduced it at run
  316 of 600 and pointed at the new-window step: after waiting only for a
  second top-level window, the script indexed `[0]` of that window's
  surface children, which can still be empty; strict mode throws before
  the script's own "not found" check. The N24 change stays as a harmless
  improvement.
- `Wait-ForChildSurface` now waits for the first surface child and reports
  the original message on timeout. It replaces all four direct `[0]`
  lookups: the main surface, the grid and scrollbar-history test windows,
  and the second window.
- 400 consecutive window-state runs against the Gooztty candidate's normal
  Release (`dfe142a76`) passed with no leftover process. The previous
  failure rate was one in 54 to 316 runs; the 180-minute soak is the
  remaining check.

## 2026-11-01: Verification script fixes (N20, N21, N24)

- N24: the second 180-minute soak on Gooztty candidate `dfe142a76` stopped
  at run 54 with `Index was outside the bounds of the array.` in
  `test-windows-window-state.ps1`, between the split and the first pane
  click. The only unguarded index there picks the non-original pane from
  `Get-ChildWindowHandles`, which walked children with `GetWindow` in a
  loop; Microsoft's `GetWindow` remarks say `EnumChildWindows` is more
  reliable. A walk racing the split's z-order change is the likely cause,
  not proven: 150 standalone runs afterwards passed. The helper now uses
  `EnumChildWindows`, keeps direct children only, removes duplicates, and
  the split step waits for two distinct panes including the original.
- N20 (#66): `OwnerCloseWithOtherWindow` closed the first window, which is
  not always the diagnostic's owner. It now closes `GetWindow(dialog,
  GW_OWNER)` after checking that the owner is one of the terminal windows.
  The owner's earlier report that taskbar close redirects to the dialog is
  product behavior and is not changed here.
- N21: `build-release.ps1`, `build-installer.ps1`, `build-zip.ps1`,
  `verify-windows-lifecycle.ps1` and `verify-windows-ime.ps1` took every
  match of `Get-Command` and failed when `zig`, `pwsh`, `ISCC.exe` or
  `signtool.exe` appeared more than once on `PATH`. They now take the first
  match, and the verify scripts run `pwsh` from `$PSHOME`, as
  `verify-windows-parity.ps1` already did.
- Checked against the candidate's normal Release with two `zig` and three
  `pwsh` on `PATH`: a 20-iteration soak passed 20/20; config diagnostics
  passed 8/8 including `OwnerCloseWithOtherWindow`, every app exiting 0
  without force; `verify-windows-lifecycle.ps1` passed 37 cases and
  HooksDisabled, four captures inspected. `build-release.ps1` stopped at
  its version check because `windows` keeps `version.txt` at the cutover
  value; its `zig` lookup is checked on `gooztty`.

## 2026-11-01: Follow the Windows light/dark mode (#52)

- `theme = light:X,dark:Y` always used the light theme: the Win32 runtime
  never reported the system mode. `ColorScheme.zig` reads it the way
  Microsoft's "Support Dark and Light themes in Win32 apps" describes:
  `UISettings` (`IUISettings3.GetColorValue(Foreground)`), dark when the
  foreground is light by the guide's integer test. The interface ID and
  vtable are copied from `windows.ui.viewmanagement.h` (SDK 10.0.26100.0).
  A WinRT failure is logged and reported as light.
- The app reads the mode before creating the first surface and again on
  `WM_SETTINGCHANGE`, `WM_SYSCOLORCHANGE` and `WM_THEMECHANGED`. A change is
  reported to the core app and every surface as the GTK runtime does, so the
  conditional configuration reloads and mode 2031 reports the change.
- `window-theme = system` set the DWM dark-mode attribute to TRUE, which
  draws a dark frame in light mode too. It now follows the detected mode.
- Zig 0.17.0 Debug build and `zig fmt` passed; Win32 tests passed 199 with
  one skipped, including new interface-layout, colour-classification and
  titlebar tests. In dark app mode with Solarized light/dark themes, the
  fixed build logged `scheme=dark`, drew the terminal at `#002B36` with a
  dark frame, and exited 0; the build before this change drew `#FDF6E3`.
  Captures inspected. The owner switched the app mode light and dark while
  it ran and confirmed the terminal and title bar followed.
- Owner display check for the font size inheritance below (#57) passed.

## 2026-11-01: Soak empty test-state baseline and font size inheritance (#57)

- `scripts/test-windows-soak.ps1` stopped the first N11 attempt when
  `zig-out/test-state` was empty: assigning an `if` statement unrolls an
  empty array to `$null`, which `Compare-Object` rejects. The baseline and
  per-run entry lists now wrap the whole `if` in `@(...)`. Checked for a
  missing, empty, grown and shrunk directory on PowerShell 7.6.9, and one
  `-Iterations 1` soak on the Gooztty `0a7cba0` normal Release completed
  1/1 with no leftover process. The 180-minute run is still to be made.
- `window-inherit-font-size` (#57): new windows, tabs and splits now take
  the previously focused surface's font size. As in the embedded runtime,
  the size is applied with `setFontSize` after core surface init and
  `font-size` is left unchanged, so resetting the size returns to the
  configured default. Splits are included, as on macOS and in #57.
- Zig 0.17.0 Debug build and `zig fmt` passed; Win32 tests passed 196 with
  one skipped. A probe raised the font from 12 to 16 points and created a
  tab, a split and a window from the enlarged surface: with the option true
  the stderr log showed four `set font size size=16` lines, with false only
  the one from the increase; both exited 0 with no leftover process. The
  unfixed `0a7cba0` Debug build showed one line with the option true. This
  is log evidence; the owner's display check is still pending.

## 2026-10-31: Fixed upstream C integration checks (N16)

- Integrated fixed C `fbed180a5f181915c92a8f2f561903a6e4645b5a`
  into the working tree based on `cbf203f9e`: 67 upstream commits after B,
  version 1.4.1-dev, Zig 0.17.0. At verification time this was uncommitted.
  Final integration status and accepted SHAs are maintained on Gooztty in
  `docs/windows-november-c-migration.md` and its associated results ledger.
- Kept deleted VOUCHED/test workflow files deleted. In the command title
  conflict, preserved Windows brand.display_name and adopted upstream's
  unlocalized Ghostty title for other platforms. No other port code changed.
- Stage ledger: `zig-out/logs/n16-c-20261031-184237-939/summary.json`.
  SourceUnchanged=true. Debug/normal fast/hook fast builds passed 145/145.
  Full main tests passed 4,244 with 67 skipped; normal/hook Win32 main
  tests passed 196 with one skipped. All three resource checks passed.
- Normal GUI, both parity modes and controlled GPU/power recovery passed.
  Inspected renderer, split-scrollbar and palette captures with prefix
  `window-state-20261031-185842-922-668711ec`.
  Config diagnostics passed 7/8; only the known wrong-owner assertion
  failed. The script exited 1; each application exited 0 without force.
- Lifecycle `lifecycle-acceptance-20261031-190017-195` passed 37/37 and
  HooksDisabled. Inspected all four captures with prefix
  `lifecycle-20261031-190133-934`; no leftover processes were reported.
- Focused checks cover local SSH authentication-message stderr routing,
  terminfo success/failure, configuration validation with regular-file
  output, and Kitty images plus z2d glyph display. Details and helper
  limitations are recorded in the Gooztty migration record.
- Exploratory validate-config with stdout piped returned FileTooBig even
  for valid config. The same failure was reproduced on fixed B; this
  existing pipe-output defect is not fixed or counted as a passing check.
  Physical IME, real SSH authentication, actual GPU faults/sleep and signed
  distribution acceptance remain outside these controlled checks.
- Normal fast SHA256:
  `EDE55F4B1A0966E18067A9B697237D48EEAC928DB3AD63410954FFE470B920BD`.
  Hook fast SHA256:
  `C91107B127F7C21B3BB40B6348F7957ECBEF9BBF39562EE174F822F9839E6DE7`.
  Binaries identify the pre-merge HEAD; use the stage source hashes/patch.
  This documentation entry was added after the stage driver completed;
  application inputs remain unchanged.

## 2026-10-31: Fixed upstream B integration (N15)

- Merged fixed B `83fb95624b0439ee660c2679b43b38c8b63769cd` into the
  working tree at `c6669ed65`. Main is at B, version 1.4.0 / Zig 0.17.0.
  These stage checks preceded Windows merge commit `33709d14e`.
  Gooztty integrated it in `d9cbeef`; the final SHA/build/test ledger is
  maintained on Gooztty in `docs/windows-november-b-migration.md` and
  `docs/windows-november-b-committed-results.json`.
- Kept deleted fork CI files deleted. Resolved Surface env ownership by
  retaining upstream's pre-Exec scope and moving brand cleanup into it.
  Adopted RenderState-based Kitty placement generations and the upstream
  pre-update animation tick without duplicating it. Preserved Windows
  device-recovery image rebuilds and mode 9001. Kitty clipboard paste
  events remain disabled only for the unsupported Windows app, not lib-vt.
- Stage ledger: `zig-out/logs/n15-b-20261031-155820-299/summary.json`.
  SourceUnchanged=true. Debug/normal fast/hook fast passed 145/145 steps.
  Full tests passed 4,211 main cases with 65 skipped; normal/hook Win32
  main tests passed 196 with one skipped. All resource checks passed.
- Normal GUI, both parity modes, and controlled GPU/power recovery passed.
  Renderer, palette and split-scrollbar captures with prefix
  `window-state-20261031-161259-404-47dad0e4` were inspected.
  Config diagnostics retain only OwnerCloseWithOtherWindow's stale-owner
  assertion. P0 investigation identified that this test closes a non-owner;
  it is not treated as a new B regression or as a product fix.
- Lifecycle `lifecycle-acceptance-20261031-161455-803` passed all 37 cases,
  HooksDisabled, and four captures. Case names match the N04 baseline;
  scripts and expected counts were not changed. Inspected the four images
  with prefix `lifecycle-20261031-161815-114`; no leftovers were reported.
- Additional root-workspace evidence: Kitty placement/resize/scroll/delete,
  frame control and animation passed on Debug, and again on hook fast with
  a controlled GPU recovery (counter 0 -> 1). SSH argument/environment
  probes preserve user SetEnv without connecting to a remote server. Bash
  cwd reporting strips injected controls while retaining backslashes.
  Detailed paths and limitations are in the Gooztty migration record.
- Tested normal fast SHA256:
  `5D1401B2F37E934B81B1D44338637E65FADBCE273140A07E5B60814FED646761`.
  Hook fast SHA256:
  `C1CADB4C993A7043FE56A6FC8A985C8589C16E6C80522129A40D784DF9A14AD4`.
  Binaries report `1.4.0-windows+c6669ed65`; use the source patch/hash
  ledger, not HEAD alone, to identify the uncommitted implementation.
- This log entry was added after the stage driver; application code is
  unchanged. Physical IME, real GPU faults/sleep and distribution acceptance
  are not established. After integration, both committed SHAs passed
  normal fast builds, Win32 tests and CLI/resource version checks;
  the final ledger above distinguishes these from the pre-commit checks.

## 2026-10-31: Fixed upstream A and Zig 0.17 migration (N05)

- Fast-forwarded `main` to `3d07ef9e28c4af05065b9e2e546b8ac8f9b62df0`.
  Merged into `windows` from `ac3ad2b6c`. The checks below were performed
  before the merge commit; the final commit ledger is maintained on Gooztty.
- Resolved ten conflicts, retaining the deleted upstream CI, brand indirection,
  Windows synchronous-read cancellation, OSC 7 drive paths, SSH ControlMaster
  workaround and generated version resources. Upstream's new hostname
  validation errors are handled without dropping the local Windows URI case.
- Migrated Windows code to Zig 0.17 allocator, bit-set, reflection, enum and
  formatting APIs. D3D11 uses `[4][4]f32` for its externally laid-out matrix,
  matching upstream OpenGL/Metal and the existing HLSL layout assertions.
  The renderer test fixture uses the same bit conversion as the renderer.
- Updated build-time program lookup and file access; declared icon/manifest
  content and ConPTY metadata dependencies for the configuration cache.
  PowerShell release tooling now requests `-Doptimize=fast`. No version,
  package, signing or publication operation was performed.
- Windows stage evidence: `zig-out/logs/n05-a-20261031-150305-776/summary.json`.
  Debug, normal fast and hook fast builds each passed 145/145 steps. Full
  tests passed (4,108 main tests, 64 skipped; helper tests also passed).
  Normal/hook Win32 main tests each passed 196 with 1 skipped. Aggregate
  counts differ when a helper test is reused from cache; no case was removed.
- Normal GUI/IO, both parity modes, controlled GPU/power recovery, and
  `ime-verification-20261031-150801-836` passed. Inspected the palette,
  renderer, scrollbar and split captures with prefix
  `window-state-20261031-150628-460-92b058c6`, plus both parity captures
  `parity-20261031-150727-945.png` and `parity-20261031-150736-365.png`.
- Config diagnostics passed 7/8; `OwnerCloseWithOtherWindow` still reports
  `Stale diagnostic survived its owner`, as in the N04 baseline. All eight
  processes exited 0 without forced termination. Track this under #66/N02.
  A passing scrollbar/parity run does not resolve intermittent #69/N19.
- The source manifest remained unchanged during the driver. All three exe
  CLI/file/product versions agree; manifests, icons, terminfo and vendor
  ConPTY hashes were checked. Normal fast SHA256:
  `AF7FADDAA5FE708636F603295078EEF8CF2CEB6E54E927EC9ABDA14D0AB18773`.
  Hook fast SHA256:
  `B6591CE6CC1B4D233B0476B95A872308375900345CB3CED5D5B39765EA0F3F12`.
- These binaries report `1.3.2-windows+ac3ad2b6c`; the uncommitted source is
  identified by the recorded patch and hashes, not that HEAD alone. Subsequent documentation and an OpenGL-only correction are recorded below. Physical input/IME, real GPU faults/sleep, and endurance are
  not established by these automated checks. Gooztty integration and the
  accepted commit ledger remain pending.

- Follow-up: the Windows OpenGL `Device.init` path did not return its
  allocated device. Returning `self` restores the optional backend build.
  OpenGL passed 145/145 build steps and the window-state/renderer-wakeup
  check (exit 0, no forced termination); inspected
  `window-state-20261031-152709-842-d2603aaa.renderer.png`.
  The rebuilt default D3D11 fast executable has the identical AF7F... hash
  recorded above. `opengl-followup.json` binds the supplemental build to
  the original D3D11 evidence. The AGENTS WASM example now uses `small`.

## 2026-10-31: Explicit parity target and fresh-build evidence (N01)

- `test-windows-parity.ps1` now rejects an omitted executable instead of
  selecting an old build. It records executable/script hashes, failure,
  exit code and forced termination even when runtime checks fail.
- `verify-windows-parity.ps1` builds into a unique prefix and runs both cwd
  inheritance modes. Its manifest binds HEAD, branch, tracked/untracked
  file hashes and ConPTY files to the commands, Zig version and exe hash;
  changed inputs fail verification.
- On `0e889194bf82212a3493cc17ec33d3bfaceda2d7` with the two uncommitted
  scripts, Zig 0.16.0 completed 142/142 steps. Both runtime modes passed,
  exited 0 and preserved inputs in run
  `zig-out/logs/parity-verification-20261031-133059-678/summary.json`.
  Executable SHA256: `1AB9C982C570BFC74505A04874C9946DDF6C9FF4BD505E5025A9FC7EE9C5EC62`.
- Inspected captures `parity-20261031-133105-706.png` and
  `parity-20261031-133116-254.png` in `zig-out/logs`: search controls,
  highlighted matches and Japanese text are visible. These are controlled
  message tests, not physical keyboard/IME acceptance or endurance proof.
- Earlier failed verification records remain: source changed during the
  first build; the next run exposed multiple pwsh resolutions. The wrapper
  now uses its current PSHOME. One successful run per mode does not resolve
  issue #69's intermittent failures. Gooztty integration/verification remains.

## 2026-10-25: Portable ZIP script and a clean release prefix

- The first Gooztty installer built from `zig-out\release` carried
  `share\terminfo\ghostty.terminfo`, `67\ghostty` and `78\xterm-ghostty`:
  the prefix still held files from earlier Ghostty-named builds
  (`bin\ghostty.exe`, `share\ghostty`, 1549 files instead of 799), because
  `zig build` adds to an existing prefix. The owner rebuilt into an emptied
  prefix; the second installer had only the Gooztty files.
- `build-release.ps1` now empties its output before building when the
  directory holds `brand.json` from an earlier release build, and refuses
  any other non-empty directory.
- New `scripts/build-zip.ps1` builds `<exe>-<version>-x64-portable.zip` from
  the release tree: a top folder with the tree, `LICENSE` and
  `THIRD-PARTY-NOTICES.md`; `-Sign` signs the staged executable with the
  same certificate options as the installer script. It checks the product
  name, the version against `dist/windows/version.txt`, a non-Debug build,
  and that `bin` holds no executable other than the product's and
  `OpenConsole.exe`, then verifies the archive's file count and executable
  entry. The release tree is not modified.
- Verification on `windows` (Ghostty values): a non-empty directory without
  `brand.json` was refused and left intact; a release prefix with an added
  `bin\stale.exe` and `share\oldproduct` was emptied and rebuilt to 799
  files. An unsigned archive held 801 files under
  `ghostty-1.3.2-windows.16-x64-portable/`; an extra `bin\extra.exe` was
  refused. Extracted to another drive and started without inherited
  `GHOSTTY_*` variables, the executable found the archive's own resources
  and ConPTY host, and `+version` and a GUI launch exited 0. Signing was
  not exercised.

## 2026-10-25: IME text duplicated in PowerShell under win32-input-mode

- Owner report: in the PowerShell prompt, composing `112233えん` and
  committing `112233円` produced `11222333円`. `123456円` was correct. It
  happened in the installed `1.3.2-windows.16` and in Gooztty, not in cmd
  or Claude Code, and not in Windows Terminal or WezTerm.
- A temporary key log (not committed) in a ReleaseFast build showed two
  departures from a real keyboard in the win32-input-mode records sent to
  ConPTY: each key the IME took (`VK_PROCESSKEY` press) still sent its
  release with the real virtual key and character, and each committed
  character was sent as a press-only record with a virtual key guessed by
  `VkKeyScan`, without a release. Suppressing the unmatched releases alone
  left `11222333円`; sending the committed characters as plain text fixed
  it. Repeated identical press-only records are the likely trigger, since
  only doubled digits were affected (not confirmed).
- `Keyboard.zig` now remembers keys whose press the IME took
  (`Surface.ime_consumed_keys`, by scan code with the extended bit) and
  does not send their release, and text without a physical keystroke
  (IME commits) carries no win32 key record, so the encoder sends it as
  UTF-8 and ConPTY generates the records.
- Verification: with the probe build the owner's input gave `112233円`,
  and the log showed no IME-key releases and the committed text as plain
  UTF-8 while ordinary keys kept their press and release records. Debug
  build; Win32 tests with hooks 197 passed, 1 skipped; window-state
  regression passed, including the IME Enter/Backspace suppression check
  (exit 0, no forced termination); full Zig suite 95/95 steps, 4123
  passed, 64 skipped.

## 2026-10-25: +ssh terminfo install on Windows (#71)

- The SSH check of the renamed build (rename step 10, ID 33) found that
  `+ssh` never installs the terminfo entry from Windows. The install ran
  `ssh -o ControlMaster=yes -o ControlPersist=no -o ControlPath=...` and
  failed with `getsockname failed: Not a socket`; the session then fell
  back to `TERM=xterm-256color` as designed. The same options with the
  Windows `ssh.exe` alone (`OpenSSH_for_Windows_9.5p2`) failed the same
  way, while a plain connection worked. Interactive sessions get `TERM`
  (`-tt` printed `TERM=xterm-256color`); a command-only session printed an
  empty `TERM` because the server takes `TERM` from the pty request only.
- A Codex review confirmed the install builds the ControlMaster command
  from `src/cli/ssh.zig` and found a second defect shared with upstream:
  every argument after `+ssh`'s flags, including a remote command, goes to
  the install connection before the install script, so `+ssh host cmd`
  sends `cmd <script>` as one command.
- On Windows the install now uses a plain connection without the
  ControlMaster options, and it is skipped when the ssh arguments contain
  a remote command (`hasRemoteCommand`, which finds the destination after
  OpenSSH's options and their values). Both are guarded by
  `builtin.os.tag == .windows`. Without keys the user authenticates twice.
- Verification against a Linux host (`fuk@192.168.12.12`, `tic` present)
  with a scratch build carrying the Gooztty values and `--cache=false`:
  with a remote command, `+ssh` printed "remote command given; skipping
  terminfo install" and ran it with `TERM=xterm-256color` (exit 0); without
  one, it installed `~/.terminfo/x/xterm-gooztty` over a plain connection
  (`infocmp` showed `xterm-gooztty|gooztty|Gooztty,`) and connected with
  `SetEnv=TERM=xterm-gooztty`. New unit tests cover `hasRemoteCommand`.

## 2026-10-25: Window icons at the window's DPI (#70)

- The owner saw a blurry title bar icon at 150% scaling while the text was
  sharp. The window class icons are loaded once at the system DPI sizes
  (`GetSystemMetrics`), so a window at another scale showed a stretched
  16 px small icon.
- `NativeWindow.updateWindowIcons` now loads the large and small icons at
  the window's DPI (`GetSystemMetricsForDpi`, not shared) and sets them with
  `WM_SETICON` after a top-level window is created and on `WM_DPICHANGED`,
  destroying the icons it replaces; `WM_NCDESTROY` releases them. The class
  icons stay as the fallback.
- Verification: Debug build; Win32 tests with hooks 197 passed, 1 skipped;
  window-state regression on the Debug build passed (exit 0, no forced
  termination) with monitors at 96, 144 and 120 DPI. Moving a window by
  `SetWindowPos` gave small/large icons of 16/32 px at 96 DPI, 24/48 at 144,
  20/40 at 120 and 16/32 again at 96, read back with `WM_GETICON` and
  `GetIconInfo`. The owner confirmed on a Gooztty release build that the title bar, taskbar and Alt+Tab icons are sharp at 150% and stay correct back at 100%.

## 2026-10-25: Resource rebuilt when the icon or manifest changes

- During the Gooztty icon check the owner saw the previous icon in the
  taskbar. The executable from a fresh `build-release.ps1` run still
  embedded the old icon, and its timestamp (18:44) was older than the
  changed `ghostty.ico` (18:52): the build reused the compiled resource
  because nothing it tracked had changed. The resource is recompiled when
  the generated `ghostty-version.h` changes, which happened with every
  commit through the version string, so an icon change committed together
  with other changes was picked up, but an uncommitted icon change was not.
- `src/build/WindowsVersionResource.zig` now appends a hash of
  `dist/windows/ghostty.ico` and `dist/windows/ghostty.manifest` to the
  generated header as a comment, so a change to either recompiles the
  resource. The version and name definitions are unchanged.
- Verification: after the change, the Debug and release executables built
  from the uncommitted Gooztty icon embedded the new icon (checked with
  `ExtractAssociatedIcon`), and the owner confirmed it in the taskbar and
  Alt+Tab. Debug build and the header tests passed.

## 2026-10-25: Command palette entry and ConPTY pipe names from brand.zig (#31)

- The acceptance scan of a release build with the Gooztty values found two
  product names outside the help strings that a rename should change: the
  default command palette entry for the `text` action ("Ghostty", "Put a
  little Ghostty in your terminal.", `src/input/command.zig`) and the
  ConPTY pipe name `\\.\pipe\LOCAL\ghostty-pty-<pid>-<n>` (`src/pty.zig`).
  Both now take the name from `src/brand.zig`; the command palette entry
  does so on Windows only, keeping upstream's translatable strings
  elsewhere. Values are unchanged with the Ghostty names.
- Kept by the owner's decision: the crash directory `ghostty/crash`
  (`src/crash/dir.zig`; the crash reporter is not available on Windows)
  and the decorative `impure (ghostty-env)` prompt in the `+list-themes`
  preview.
- Verification: Debug and `-Demit-lib-vt` builds; full Zig suite 95/95
  steps, 4121 passed, 64 skipped; a Debug GUI launch running
  `cmd /c exit 0` exited 0.

## 2026-10-25: libghostty-vt left out of the release tree (#68)

- The terminal does not load `ghostty-vt.dll`: the Debug `gooztty.exe`
  contains no `ghostty-vt` string in ASCII or UTF-16, and its DLL names are
  Windows system DLLs and `conpty.dll`. The installed `1.3.2-windows.16`
  has only `ghostty.exe`, `conpty.dll` and `OpenConsole.exe` in `bin`, and
  the installer never copied the library.
- Decided by the owner: the library is not shipped. `build-release.ps1`
  removes what the default build installs for it (`bin\ghostty-vt.dll` and
  `.pdb`, `lib\ghostty-vt*.lib`, `include\ghostty\vt*`,
  `share\pkgconfig\libghostty-vt*.pc`) and the directories left empty, and
  fails if a `*ghostty-vt*` file remains. `build.zig` keeps upstream's
  install step. The library keeps its upstream name.
- Verification: `build-release.ps1 -OutputDirectory zig-out\release-novt`
  exited 0 (1.3.2-windows.16, 771 theme files, compiled terminfo); the tree
  has only `bin` and `share`, with 799 files. `+version` and a GUI launch
  running `cmd /c exit 0` exited 0.

## 2026-10-25: Old terminal variables removed after a rename (#67)

- Decided by the owner: a renamed build removes, from its child
  environment, the `GHOSTTY_*` variables that Ghostty itself sets for its
  shell (`RESOURCES_DIR`, `BIN_DIR`, `SURFACE_ID`, `SHELL_FEATURES`,
  `SHELL_INTEGRATION_POWERSHELL`/`_XDG_DIR`, `BASH_*`, `ZSH_ZDOTDIR`,
  `SAVE_PS`, `QUICK_TERMINAL`). Variables a user sets for the old product,
  such as `GHOSTTY_LOG` and `GHOSTTY_PAGER`, are kept.
- `src/brand_env.zig` holds the list and does nothing while
  `brand.env_prefix` is still `GHOSTTY_`; `src/Surface.zig` calls it on
  Windows next to the existing `LOG` removal.
- Verification from a shell inside the installed Ghostty, whose environment
  had `GHOSTTY_BIN_DIR`, `_RESOURCES_DIR`, `_SHELL_FEATURES`,
  `_SHELL_INTEGRATION_POWERSHELL` and `_SURFACE_ID`: a scratch build with
  the Gooztty values in `brand.zig` started `pwsh -Command` through `-e`,
  exited 0, and its child had only `GOOZTTY_*`, `TERM=xterm-gooztty` and
  `TERM_PROGRAM=gooztty`, with no `GHOSTTY_*` variable. The Debug build
  with unchanged names still passed its own `GHOSTTY_*` variables. Unit
  tests cover both cases.

## 2026-10-25: Branch cutover to gooztty (rename step 8, #31)

- Before the cutover, `windows` and `origin/windows` were both at
  `842825597` with a clean working tree. `gooztty` was created from that
  commit and pushed, and the GitHub default branch was switched from
  `windows` to `gooztty` (`gh repo view` reports `gooztty`).
- Decided by the owner on 2026-10-25: no pull requests (changes are
  committed directly to the owning branch; pull-request creation is limited
  to collaborators), and no emergency distribution while the rename is being
  implemented.
- From this point `windows` publishes nothing and edits only this log among
  the documentation; `AGENTS.md` on `windows` describes that role. The
  provisional local `rebrand/gozitty` branch is kept until its deletion is
  requested.

## 2026-10-25: Pre-cutover upstream synchronization through b58ef1d67 (rename step 8, #31)

- Upstream state on 2026-10-25: `upstream/main` at `cec8b92f1` was 263
  commits ahead of `main` (`6d53bafb1`). Upstream moved to Zig 0.17 with
  `3d07ef9e2` "Update to Zig 0.17 (#14519)" (2026-10-20); its first parent
  `b58ef1d67` "Update VOUCHED list (#14772)" is the last first-parent commit
  that still requires Zig 0.16.0. The owner chose to integrate through
  `b58ef1d67` (142 commits) before branch cutover and to do the Zig 0.17
  migration (#50) separately on `windows`; the remaining 121 commits follow
  with it.
- Local `main` was fast-forwarded to `b58ef1d67` and merged into
  `windows`. Conflicts: eleven `.github` files deleted on `windows` and
  changed upstream stay deleted, as in earlier synchronizations;
  `src/build/SharedDeps.zig` keeps the Win32 system libraries with
  upstream's `addGtkNg` -> `addGtk` rename; `src/renderer/generic.zig`
  keeps `recoverGpuResources` with upstream's rewritten display-link
  comment.
- Upstream `2d2ceb0f8` made the render device lazily created from the first
  surface (`rt_surface.renderDeviceOptions()`, `Device.init(alloc,
  options) !*Device`, `deinit(self, alloc)`). The D3D11 `Device` follows
  that shape with empty `Options`, and the Win32 surface returns empty
  options, as the embedded runtime does for Metal; each D3D11 surface still
  creates its own device.
- Verification: Debug build with all name-rewrite guards passing on the new
  upstream help strings and shell integration; full Zig suite 95/95 steps,
  4119 passed, 64 skipped; `-Demit-lib-vt` build; hook-enabled Win32 tests
  197 passed, 1 skipped; ReleaseFast `build-release.ps1 -OutputDirectory
  zig-out\release-sync` (1.3.2.16, 771 theme files). Window state, modal
  actions, context menu and lifecycle passed. Configuration diagnostics
  failed only the known `OwnerCloseWithOtherWindow` (#66).
- Two intermittent failures occur with and without the merge. Parity's
  "typing hides pointer" timed out: alternating runs gave 0/2 passes for
  the pre-merge ReleaseFast build (`b24899a8e`) and 1/2 for the post-merge
  one, after one earlier pre-merge pass. A temporary log showed the core
  already treating the pointer as hidden (`hidden=true`) when the typed key
  arrived while the pointer was visible on screen. Window state with
  `-TestOverlayScrollbar -TestCommandPalette` timed out waiting for the
  temporary pane scrollbar in 1 of 2 runs for each build. Without
  `-Executable`, `test-windows-parity.ps1` runs the 2026-09-22 build in
  `zig-out\parity-d3d11`, so a default run does not test the current
  source.

## 2026-10-25: Name indirection verification and rename rehearsal (rename step 8, #31)

- Unchanged values at `b24899a8e`: the full Zig suite passed (95/95 steps,
  4075 passed, 62 skipped). `build-release.ps1 -OutputDirectory
  zig-out\release-step8-final` produced the same 756 files as the release
  tree built at `fec97795c` (only `ghostty-vt.dll` and the prefix-bearing
  pkg-config files differ) with an identical `brand.json`, and byte-
  identical `+help`, `+version`, `+explain-config font-family`,
  `+show-config --default --docs`, `+list-actions --docs`, `+ssh --help`
  and `+edit-config` output. On that release executable the window-state
  regression passed (exit 0, no forced termination) and the soak run
  passed 20 of 20 in 114.6 seconds.
- Rehearsal of the rename: a copy of `b24899a8e` from `git archive`, with
  only `src/brand.zig` changed (display name `Testterm`, identifier
  `testterm`, prefix `TESTTERM_`, another AppId, no `+version` link), built
  with all rewrite guards passing. (A copy under the scratch directory
  failed in the uucode generator with FileNotFound, presumably from path
  length; at `D:\tmp\gr` it built.) The install tree had `bin\testterm.exe`,
  `share\testterm`, `share\terminfo\testterm.terminfo` with entry
  `xterm-testterm|testterm|Testterm` and its compiled `74\` directory, and a
  matching `brand.json`. Product names left in file names were only
  `ghostty-vt.dll`/`.pdb` and its pkg-config files, and the upstream theme
  `Ghostty Default Style Dark`; in installed text only the kept cases
  (window-theme value, upstream URLs, Vim attribution, the bash-preexec
  marker, fish descriptions of platform-only options). `--version`,
  `+help`, `+explain-config` and `+edit-config` printed the new names (the
  macOS `open -na Ghostty.app` line kept). A GUI run exited 0 with
  `TERM=xterm-testterm`, `TERM_PROGRAM=testterm`, `TESTTERM_*` variables and
  `testterm version=` in the log; `run-windows-diagnostics.ps1` used
  `TESTTERM_LOG` from that prefix's `brand.json`. The child also received
  `GHOSTTY_*` variables inherited from the Ghostty that ran the check.
  The copy was deleted afterwards.
- Open for the rename (step 9): the handling of `GHOSTTY_*` variables
  inherited from an old Ghostty, and the file name of `ghostty-vt.dll`,
  which the release tree contains but the installer does not ship.

## 2026-10-25: CLI output from brand.zig (rename step 8, #31)

- An inventory of the generated help strings found 302 product-name
  occurrences (178 to rename, 124 kept) and about 30 runtime messages; it
  also found that `+help` prints its own text from `src/cli/help.zig`, not
  the help strings, and that `src/cli/ssh_cache.zig` still passed
  `"ghostty"` as the cache name while `+ssh` already used
  `brand.identifier`. Codex reviewed it read-only: keep platform statements
  per phrase rather than whole entries, guard by explained residuals,
  kept-list staleness and required patterns rather than a count, and
  separate the fish descriptions from the fish guard. Owner decisions on
  2026-10-25: rewrite `+help` separately (macOS `open -na Ghostty.app`
  kept); keep platform statements per phrase and rename entries that work
  on Windows (`new-tab`, `freetype-load-flags`, `window-titlebar-*`); keep
  upstream version history ("since Ghostty 1.3.0") and the Ghostty website;
  rename the Vim `keyprotocol=ghostty:` example; follow the configuration
  extension for `+list-themes`' `theme.ghostty`; make the `+version` OSC 8
  link prefix a brand value (`version_commit_url`, upstream URL on
  `windows`); use the identifier for the `ghostty version=` log keys; leave
  man pages and webgen out; fix the SSH cache name (an existing Ghostty
  cache is not carried over when the value changes).
- `src/build/brand_rewrite_help.zig` adds the `help` profile, which
  `src/build/HelpStrings.zig` applies to the helpgen output (two lines in
  that upstream file). It rewrites only `\\` string lines, keeps whole
  entries of platform-only options and actions and listed phrases (platform
  statements, version history, website, `window-theme` value, macOS and GTK
  identifiers, URLs), and renames commands, paths, environment variables,
  the terminfo name and the display name. Its guard fails on any Ghostty
  name outside kept text, on a kept entry or phrase that no longer matches,
  and on a missing renamed form. The rewrite steps moved to the fork-owned
  `src/build/BrandRewriteStep.zig`; `brand_rewrite.Names` gained the
  resources directory and terminfo name; the fish guard now skips the
  ` -d "..."` descriptions (expected residual 1).
- `src/brand_text.zig` rewrites multi-line messages at compile time
  (`+help`, `+ssh` usage, the Windows `+edit-config` message, the terminal
  error texts in `termio/Thread.zig`); single-line messages in
  `main_ghostty.zig`, `explain_config.zig`, `list_themes.zig`,
  `show_face.zig`, `ssh.zig`, `ssh_cache.zig`, `version.zig`, `global.zig`,
  `termio/Exec.zig` and `Surface.zig` concatenate brand values. Messages
  that cannot appear on Windows (`list_fonts`/`show_face` without font
  discovery, the `$EDITOR` text) stay as upstream has them.
- Verification: `zig fmt --check`, Debug build (95 steps); tests for
  brand, brand_text, the help and other rewrite profiles, ssh and Win32
  (197 passed, 1 skipped). Rewriting the real generated help strings with
  the Ghostty names is byte-identical; with substitute names it renamed
  commands, paths, environment and terminfo names and kept the macOS
  statements, version history, website, `window-theme` value and the
  whole `new-window` entry; an added unexplained `ghostty` failed the
  guard. Compared with the ReleaseFast executable from `fec97795c`, the new
  Debug executable printed identical `+help`, `+explain-config`,
  `+list-actions --docs`, `+ssh --help` and `+show-config --default --docs`
  output except the build mode and the Debug-dependent
  `gtk-opengl-debug` default. A fresh install tree is unchanged.

## 2026-10-25: Diagnostic and test scripts read brand.json (rename step 8, #31)

- Twelve diagnostic and test scripts take the default executable, the
  Win32 window class names (Window, TabBar, SplitDivider,
  OverlayScrollbar), the `LOG`, `SURFACE_ID` and `TEST_*` environment
  variable names, the configuration file name and the process name from
  `brand.json`. Embedded C# receives class names through static fields set
  from PowerShell. `scripts/windows-brand.ps1` adds
  `Get-GhosttyBrandForPrefix` and `Get-GhosttyBrandForExecutable`: an
  executable under `<prefix>\bin` uses that prefix's `brand.json`, and
  falls back to the repository's `zig-out\brand.json`. C# type names,
  script function names, messages, help and script-chosen fixture names are
  unchanged; `test-windows-soak.ps1`, `test-windows-html-clipboard.ps1` and
  `fetch-conpty.ps1` needed no change. A PowerShell session that already
  loaded an older C# type skips `Add-Type`; run the scripts in a fresh
  `pwsh`.
- Verification, each script in a fresh `pwsh` against the Debug build:
  window-state passed (exit 0, no forced termination), and with
  `-TestOverlayScrollbar -TestCommandPalette` passed on a rerun after one
  timeout waiting for the temporary pane scrollbar (the unchanged script
  also passed). Modal actions, context menu, parity and lifecycle (37
  cases, ordinary build) passed. Configuration diagnostics failed
  `OwnerCloseWithOtherWindow` ("Stale diagnostic survived its owner"); the
  unchanged script from `fec97795c` failed the same case (and
  `RepeatedReload` with a window-text timeout), so the failure predates
  this change and remains open. Parse checks and compilation of the
  edited C# definitions passed.

## 2026-10-25: Release and installer scripts read brand.json (rename step 8, #31)

- `scripts/build-release.ps1` reads `brand.json` from the prefix it just
  built and takes the executable, resource directory, terminfo source and
  entry names, and the display name that starts the `--version` line from
  it. `scripts/build-installer.ps1` reads `brand.json` from the release
  tree for the same names, the staged executable and resources, the user
  terminfo directory (hex of the terminfo name's first letter) and the
  default output file name; it stops when the executable's ProductName
  differs from `brand.json`, and passes the display name, executable name,
  resource directory, AppId (without braces) and AUMID to ISCC.
- `dist/windows/ghostty.iss` takes those five values as required defines
  (`#error` when missing) for AppId, AppName, version-info names, install
  directory, group, uninstall name and icon, PATH message, files, shortcuts,
  the notification registry keys and the launch entry. URLs, the
  upstream-shared `ghostty.ico` file name and the internal sign-tool name
  are unchanged.
- Verification: `build-release.ps1 -OutputDirectory zig-out\release-step8`
  exited 0 with version 1.3.2-windows.16 (numeric 1.3.2.16), compiled
  terminfo detected and 8 shell-integration files. ISCC 6 compiled
  `ghostty.iss` with `/O-` and the values from that tree's `brand.json`;
  without the new defines it stopped with "GhosttyAppName must be
  defined". `build-installer.ps1` itself was not run, because it produces
  a distribution package.
- `/O-` does not protect the output directory: ISCC still deleted the
  same-named `ghostty-1.3.2-windows.16-x64-setup.exe` from the default
  `zig-out\installer`. That file is the owner's published package; the
  owner chose not to restore it. Script compile checks must pass a scratch
  `GhosttyOutputDir`.

## 2026-10-25: Content rewrite of installed files (rename step 8, #31)

- An inventory of the installed contents found 606 product-name
  occurrences: 271 in the shell integration, 327 in the generated
  completions and editor files and 8 in the configuration template. Codex
  reviewed it read-only; its findings (linked names across files and Zig,
  further test literals, a semantic guard instead of a bare count, and a
  test with substitute names) were applied. Owner decisions on 2026-10-25:
  keep the Vim `Maintainer: Ghostty <...ghostty-org/ghostty>` line and the
  template line pointing at ghostty.org verbatim; rename internal shell
  identifiers; rename the elvish module with a migration note at the rename
  (step 9); apply the CLI-help rewrite where the help strings are generated
  (the CLI-output package), which the fish descriptions follow; ship the
  same generated files as now; require `exe_name == identifier`, enforced
  at compile time in `src/brand.zig`.
- `src/build/brand_rewrite.zig` (fork-owned, std only) holds the rules per
  profile: shell integration (env prefix, the `+ssh` executable paths, then
  every remaining name; `bash-preexec.sh` copied verbatim; `.md` skipped;
  path components renamed), bash/zsh/fish completions (anchored rules only,
  so the `window-theme` value `ghostty` and URLs stay), Vim (attribution
  line kept, file-type patterns follow the configuration directory and
  extension) and Sublime. The build runs it as a host tool on every
  generator output and on the shell-integration tree. A guard rewrites each
  file with substitute names and fails the build unless the number of
  Ghostty names left equals the profile's kept count (shell 0, bash 3,
  zsh 1, fish 19 until the help rewrite, each Vim file 3, Sublime 0).
- The configuration template is rewritten at compile time by
  `src/config/config_template.zig`; `Config.zig` changes one line to use it.
  `src/termio/shell_integration.zig` takes the bash script, nushell module
  and PowerShell script names from `brand.identifier`, including tests.
- Verification: `zig fmt --check`, Debug build with all 93 steps; tests for
  the rewrite rules (identity with Ghostty names, substitute names, kept
  values, guard, paths), the template (identity, substitute names, kept
  line, `{[path]s}`), brand, `shell_integration` and Win32 (196 passed,
  1 skipped) passed. A fresh install prefix matched the baseline inventory
  file for file: shell integration, completions, Vim and Sublime files have
  identical hashes; only `ghostty-vt.dll` and the prefix-bearing pkg-config
  files differ. Running the tool on `src/shell-integration` with substitute
  names left no Ghostty name except in the verbatim `bash-preexec.sh` and
  renamed the files, the environment variables, the `+ssh` paths, the
  nushell module and the elvish prompt-state variable.

## 2026-10-25: Build and resource name indirection (rename step 8, #31)

- The build takes installed names from `src/brand.zig`, values unchanged:
  the Windows executable name (`src/build/GhosttyExe.zig`; other targets
  keep `ghostty`), the `share/<resources>` directory for shell integration,
  themes and the notification icon (`src/build/GhosttyResources.zig`,
  `build.zig`), the terminfo and termcap source file names, and the file
  names of the generated fish, zsh and bash completions, Vim files and
  Sublime syntax. Resource lookup (`src/os/resourcesdir.zig`) uses the same
  directory name and the Windows terminfo sentinel; the toast icon path
  (`Notifications.zig`) uses the resource directory name.
- `dist/windows/ghostty.rc` reads ProductName, FileDescription and
  OriginalFilename from macros in the generated `ghostty-version.h`.
  `WindowsVersionResource.zig` is also compiled alone for its tests, outside
  the module that contains `brand.zig`, so it receives the names from
  `GhosttyExe.zig` as a `Names` argument; its tests pass Ghostty names and
  check the new macros. A first version imported `brand.zig` directly and
  failed that test build with "import of file outside module path".
- Not changed: file contents (shell integration, completions, editor files,
  configuration template) are a separate package; man pages and webdata are
  not built for Windows; the upstream-shared `ghostty.rc`, `ghostty.manifest`
  and `ghostty.ico` keep their file names.
- Verification: the Debug install tree of `09a09c0bd` (`zig-out`) was
  inventoried (relative path and SHA-256 of every file under `bin\` and
  `share\`, executable version fields). The changed source was installed
  into an empty prefix (`zig-out\step8-after`): all 757 files exist under
  the same names; only `ghostty-vt.dll` (rebuilt code) and the two
  pkg-config files (which embed the prefix) differ. FileDescription,
  OriginalFilename and ProductName are unchanged. A run of that executable
  found its resources directory and terminfo there (`GHOSTTY_RESOURCES_DIR`,
  `TERMINFO`) and exited 0. `zig fmt --check`, Debug build, the version
  resource, `resourcesdir` and brand tests, and Win32 tests (195 passed,
  1 skipped) passed with all 91 build steps succeeding.

## 2026-10-25: Configuration and terminal identity indirection (rename step 8, #31)

- Shared files now take the configuration, terminal and environment names
  from `src/brand.zig`, one reference per site plus one import per file,
  with every value unchanged:
  - configuration lookup (`config/file_load.zig`: XDG/`%LOCALAPPDATA%`
    `ghostty/config.ghostty`, legacy `ghostty/config`, macOS application
    support) and user themes (`config/theme.zig`);
  - the terminfo entry names (`terminfo/ghostty.zig`), the `term` default
    and its fallback (`config/Config.zig`), the Windows user terminfo entry
    (`os/terminfo.zig`), `TERM_PROGRAM` (`termio/Exec.zig`) and the XTVERSION
    name (`termio/stream_handler.zig`);
  - `+ssh`: the terminfo name, its progress message, the cache directory
    name, the control-socket prefix (`cli/ssh.zig`) and the cache entry
    default (`cli/ssh-cache/Entry.zig`);
  - the `GHOSTTY_*` variables the terminal produces or reads: `LOG`,
    `PAGER`, `SURFACE_ID`, `RESOURCES_DIR`, `BIN_DIR`, `SHELL_FEATURES`, the
    Bash and zsh injection variables, `SHELL_INTEGRATION_XDG_DIR` and
    `SHELL_INTEGRATION_POWERSHELL` with the injected PowerShell command.
- Tests in `termio/shell_integration.zig` that read those variables use the
  same references, so changing the values on `gooztty` does not require
  editing them. Tests that build their own terminfo sources or cache lines
  keep their literals. Comments, log text and other runtime messages are
  left to the CLI-output package; `GHOSTTY_MAC_LAUNCH_SOURCE` (macOS only)
  and the `GHOSTTY_LZ4_SLOW` test switch are not product interfaces on
  Windows and stay as upstream has them. The Win32 runtime already used
  `brand.env_prefix`.
- Verification: `zig fmt --check src`; Debug `zig build` and
  `zig build -Demit-lib-vt` (exit 0); filtered Zig tests for
  `shell_integration`, `ssh`, `Entry`, `terminfo`, `resourcesdir`, `theme`
  and `Config` passed; Win32 tests 195 passed, 1 skipped. A Debug run with
  `--config-default-files=false -e pwsh -File <dump>` exited 0 and gave the
  child `TERM=xterm-ghostty`, `TERM_PROGRAM=ghostty`,
  `GHOSTTY_RESOURCES_DIR`, `GHOSTTY_BIN_DIR`, `GHOSTTY_SHELL_FEATURES` and
  `GHOSTTY_SURFACE_ID` under their unchanged names. XTVERSION, `+ssh` and
  theme lookup were not exercised at runtime.

## 2026-10-25: Name indirection foundation (rename step 8, #31)

- Codex reviewed the step 8 plan read-only. It found that the plan omitted
  the configuration lookup, user themes, terminfo/`TERM`/`TERM_PROGRAM`/
  XTVERSION, `+ssh` and its cache, `GHOSTTY_*` producers and consumers, and
  window class names hard-coded in test scripts; these became a separate
  package. It also asked for a precise handoff contract for the PowerShell
  scripts. The owner chose a build-generated manifest over a checked-in
  copy of the values.
- `src/brand.zig` adds the executable, resource directory, configuration
  directory and file, terminfo, `TERM_PROGRAM` and installer AppId values,
  all unchanged, and a `Manifest` of the values the scripts need (schema 1).
  Its test asserts every value.
- Every Windows build writes the manifest to `brand.json` at the root of the
  install prefix (`zig-out\brand.json`, and `zig-out\release\brand.json` for
  the release script, whose release tree the installer script consumes).
  The path carries no product name. `scripts/windows-brand.ps1` reads it,
  rejects a missing file, a different schema or an empty field, and builds
  the executable path. Scripts are switched to it in a later package.
- Verification: `zig fmt --check`, Debug `zig build` (exit 0) wrote the
  expected manifest; the reader returned the values and the executable path
  and rejected a prefix without `brand.json`; the brand test passed.

## 2026-10-17: Desktop and command-finished notifications (F8, #21)

- Codex reviewed the proposed specification (amend before implementation).
  Two pre-implementation probes settled its blockers:
  - ConPTY transport, measured with a pseudoconsole harness and a child
    writing marked sequences: the Windows ConPTY passed OSC 133 C/D but
    dropped BEL, OSC 9 and OSC 777; the bundled `conpty.dll` passed all
    five. Ghostty prefers the bundled host (`src/os/conpty.zig`).
  - Unpackaged toasts, with a C# probe and an owner click: before HKCU
    `Software\Classes\AppUserModelId\<id>` existed, the notifier setting
    failed with 0x80070490; after registration it was Enabled, the toast
    showed, and the in-process `Activated` event fired for a banner click and
    for a Notification Center click, on a worker thread. No Start Menu
    shortcut was needed. Windows created per-app notification settings under
    `...\Notifications\Settings\<id>`; the probe keys were removed.
- Owner decisions on 2026-10-17: no process or shortcut AUMID (taskbar
  grouping and pins unchanged); AUMID `fukuyori.Ghostty` in `brand.zig`,
  registered on first notification; the installer deletes the registration
  and notification settings on uninstall; notifications grouped by surface,
  removed when it closes and cleared on exit; default toast sound; GTK's
  one-shot next-command option excluded; bell `attention` flashes until
  foreground and `title` clears on focus or typing; the kernel32 ConPTY
  limitation documented.
- `Notifications.zig` drives `ToastNotificationManager` through WinRT COM
  interfaces whose IIDs and method order were read from the system metadata.
  The Activated handler is an agile, atomically counted COM object that only
  posts the surface ID to the wakeup window; the UI thread resolves it by ID
  and presents the surface. XML text is escaped and control characters are
  replaced. Setup failures are logged once and disable toasts for the
  session.
- Actions: OSC notifications are suppressed when the pane has focus in the
  foreground window (macOS); `command_finished` applies the policy with an
  inclusive threshold and does not apply that suppression, so `always` works;
  `ring_bell` uses `Bell.zig`. `share/ghostty/ghostty.ico` is installed for
  the toast icon.
- Verification: `zig build`; Win32 tests 195 passed, 1 skipped (new: XML
  escaping, policy matrix, titles/bodies, group IDs, bell prefix); brand test;
  installer script compiled with `/O-` (no output). A controlled run with a
  second window taking focus registered `fukuyori.Ghostty` with display name
  and icon path, logged no notification error, showed the core duplicate
  suppression for the second window, and exited 0. In a repeated run the
  owner saw both toasts (OSC 9 and OSC 777) with the Ghostty icon.
- Codex implementation review follow-up: a click clears a split zoom that
  hides its pane; each process tracks the groups it showed and removes only
  those on exit (another process can share the AUMID); the notifier setting
  is read before showing and a disabled state is logged once, the `Failed`
  event logs its error code, and registry and history-removal failures log
  their codes; activation posting runs under an SRW-locked gate that
  teardown closes before the wakeup window is destroyed. Uninstall cleanup
  applies to the uninstalling user only, as now documented.
- Second Codex implementation review: all five fixes confirmed. Follow-up:
  a group stays tracked until its removal succeeds, so exit retries a
  failed close-time removal; teardown leaves toasts permanently unavailable,
  so the activation gate is never reopened for handlers of the same
  process. Win32 tests 195 passed, 1 skipped (normal and hook-enabled).
- Owner-run acceptance on 2026-10-18 with the Debug build (uncommitted F8
  work on `6e1cf6357`), pwsh in the bundled ConPTY, a helper script writing
  OSC 9, OSC 777, OSC 133 C/D and BEL, and command-line options
  `notify-on-command-finish=unfocused` (later `always`),
  `notify-on-command-finish-action=bell,notify`,
  `notify-on-command-finish-after=10s` and
  `bell-features=system,attention,title`; all passed:
  - OSC 9 showed a toast with the Ghostty name and icon, the title
    "Ghostty" and the body; OSC 777 showed its title and body; neither was
    shown while the pane had focus in the foreground window.
  - A banner click and a Notification Center click presented the pane; a
    click selected the notifying tab from another tab, and cleared a split
    zoom that hid the notifying pane.
  - With `unfocused`, 12 s commands showed "Command Succeeded" (exit 0) and
    "Command Failed" (exit 3) with the duration, plus the bell; a 5 s
    command and a focused 12 s command showed nothing. With `always`, a
    focused 12 s command showed the toast and rang the bell. OSC 133 D
    without an exit code arrives as exit code 0 from the core stream handler
    and showed "Command Succeeded"; the user guide no longer lists
    "Command Finished".
  - BEL in an unfocused window played the default sound, flashed the
    taskbar button until the window came to the front, and showed the bell
    title prefix until then. BEL in an unfocused split of the foreground
    window showed the prefix without flashing, and clicking that pane
    removed it.
  - XML-special characters and quotes were shown literally (the test
    string's `;` split the OSC 777 title as specified).
  - Closing a pane removed only its notifications from Notification Center.
  - With Ghostty's notifications turned off in Settings, two notifications
    showed nothing and the log recorded the disabled state once.
  - Exit removed the remaining notifications of the process; the run with
    `always` exited 0 with no leftover process and no warnings beyond the
    known startup ones.
  - One earlier `n9` attempt in the first run showed no toast and left no
    log entry; the cause was not determined and later attempts succeeded.
- Owner-run check of the installer cleanup on 2026-10-18 with the installed
  `1.3.2-windows.16` (per-user, `%LOCALAPPDATA%\Programs\Ghostty`): an OSC 9
  toast from the installed executable rewrote `IconUri` of the existing
  registration to the installed `share\ghostty\ghostty.ico`, which exists;
  after uninstallation both `HKCU\Software\Classes\AppUserModelId\fukuyori.Ghostty`
  and `...\Notifications\Settings\fukuyori.Ghostty` were absent.

## 2026-10-17: Quick terminal and global keybindings (F7, #24)

- The specification was decided by a read-only Codex review of upstream
  macOS/GTK behavior and the Win32 runtime, then spot-checked against the
  source (macOS autohide on same-app focus changes and the `calculate()`
  centered-axis behavior were confirmed). Two additions or differences: a
  hidden quick terminal with no other window and no registered global
  keybinding is unreachable, so the application quits through the `quit`
  confirmation path (owner decision on 2026-10-17; declining shows the quick
  terminal again); and unicode triggers that need Shift or AltGr are rejected
  instead of registered with those modifiers (owner decision on 2026-10-17:
  the registered keys must match the written binding).
- Owner decision on 2026-10-17: a `global:` binding that cannot be registered
  is disabled entirely and reported. `GlobalHotkeys.register` removes every
  rejected trigger (invalid translation, multiple actions, chord collision,
  `RegisterHotKey` failure, missing message window) from the configuration
  before the core receives it and appends a `keybind` diagnostic, so the
  existing configuration error dialog shows it at startup and reload; a
  layout change that disables bindings reapplies the configuration and shows
  only the new diagnostics. Single-surface reloads drop global bindings that
  are not registered. Win32 never changes the conditional configuration state
  at runtime, so a configuration replay cannot restore a removed binding.
  Verified with a unit test (removal, untouched ordinary bindings, diagnostic
  text), Win32 tests (190 passed, 1 skipped), and a run with
  `global:ctrl+numpad_enter` whose startup dialog was captured listing the
  binding as disabled while the valid bindings registered; exit code 0.
- `GlobalHotkeys.zig` registers every single-action `global:` leaf of the root
  keybinding set with `RegisterHotKey` (`MOD_NOREPEAT`) on the message-only
  wakeup window, like GTK's selection. Physical triggers map through the
  Windows scan code and `MapVirtualKeyExW`; unicode triggers through
  `VkKeyScanExW`, rejecting characters that need modifiers (a trigger must
  name the pressed keys). Lock modifiers, modifier-only keys, `catch_all`, and
  triggers that collapse to the same native chord are rejected. Every
  rejected or failed binding is removed from the configuration and reported
  (see the owner decision above); the first implementation's focused fallback
  no longer exists.
  Identifiers carry a registration generation, so a queued `WM_HOTKEY` from a
  replaced configuration is ignored; actions are cloned into the registration
  and again before dispatch through `performAllAction`. Re-registration runs
  on app config changes and `WM_INPUTLANGCHANGE`; unregistration precedes
  wakeup-window destruction.
- `QuickTerminal.zig` creates one `WS_POPUP` tool window with `WS_EX_TOPMOST`
  (and `WS_EX_NOACTIVATE` for `keyboard-interactivity = none`) and no tab bar.
  Window close, `close_window`, single-tab `close_tab`, and closing the last
  running pane hide it; shell exit destroys it; close-all marks surfaces for
  forced destruction. It is filtered from session save (including the active
  index and the terminate/last-window save paths), `toggle_visibility`, and
  `goto_window`; `new_tab` and geometry actions are rejected. The confirmation
  for closing everything prefers a visible owner.
- `quit_timer` no longer quits when a global keybinding is registered and
  `quit-after-last-window-closed` is false. A hidden quick terminal with no
  other window and no registration quits the app, since it would be
  unreachable.
- Verification on 2026-10-17: `zig build`, `zig build test -Dtest-filter=Win32`
  (189 passed, 1 skipped) and the hook-enabled equivalent (same counts); five
  new tests cover modifier translation, layout-independent physical keys,
  rejected triggers, chord collisions, and work-area geometry including
  negative coordinates, clamping and the centered axis. Synthetic
  `keybd_event` input from the agent shell did not trigger any registered
  hotkey, including one registered by a standalone test process, so the
  controlled GUI run posted `WM_HOTKEY` to the instance's own wakeup window
  instead. It confirmed registration of both test bindings, a topmost tool
  popup at the work-area top edge with 40% height, hide, reuse of the same
  window, `GHOSTTY_QUICK_TERMINAL=1` in the quick shell only (captured), that a
  stale identifier is ignored, and a `quit` exit code 0 with no leftover child
  process. Foreground activation could not be observed because the process
  was started from a background shell.
- Codex review follow-up (2026-10-17): surface-scoped global actions now
  snapshot surface IDs before dispatch, because `CoreApp.performAllAction`
  iterates its surface list while synchronous Win32 splits can grow it;
  `persistSession` no longer saves (and clears) an empty session when only the
  quick terminal remains; `WM_INPUTLANGCHANGE` is handled on terminal children
  and re-registers only when the layout differs; physical triggers whose VK is
  shared with another key (numpad Enter) or NumLock-dependent (numpad digits)
  are rejected, while navigation keys are accepted; reload to
  `keyboard-interactivity = none` releases focus and new splits do not take
  it; a changed `quick-terminal-screen` reselects the monitor; and explicit
  hide restores any previous foreground window, including another Ghostty
  window. Not changed: suppression of ordinary key messages for registered
  chords, pending real-key evidence of whether Windows delivers them.
  Re-verification: `zig build`, Win32 tests (189 passed, 1 skipped) in normal
  and hook-enabled configurations, the posted-`WM_HOTKEY` run again (show,
  hide, reuse, stale identifier, exit 0, no leftover process), and a global
  `new_split:right` posted three times that grew the quick terminal from one
  to eight panes, each splitting only the panes present at dispatch, with
  `GHOSTTY_QUICK_TERMINAL=1` in every pane (captured).
- Second Codex review follow-up (2026-10-17): reachability is reevaluated
  after an app reload and after layout re-registration, so removing the last
  global keybinding quits a windowless application or routes a hidden quick
  terminal through the quit confirmation; `keyboard-interactivity = none` now
  guards every programmatic focus path (pane close, split navigation,
  scrollbar and search controls, top-level focus forwarding); app-wide
  configuration diagnostics use a visible window or an ownerless foreground
  dialog instead of being dropped when no window is visible; and the message
  loop compares the keyboard layout each iteration because
  `WM_INPUTLANGCHANGE` does not reach search, command-palette, or dialog
  controls. A binding removed for one layout returns only on configuration
  reload. Re-verification: Win32 tests (190 passed, 1 skipped) in normal and
  hook-enabled configurations; the posted-`WM_HOTKEY` run (show, hide, reuse,
  global split from one to eight panes, stale identifier, exit 0, no
  leftover process), in which the foreground moved to the quick terminal on
  show and back to the previously active normal Ghostty window on hide; and
  the invalid-binding run (startup dialog, exit 0).
- The unreachable-quit confirmation was built and passes the Win32 tests (189
  passed, 1 skipped); it was not exercised at runtime because opening the
  quick terminal without a registered global keybinding needs real key input.
- Owner-run acceptance on 2026-10-17 with the Debug build, an isolated
  configuration, and real keys (Ctrl+Shift+F12 toggle, Ctrl+Shift+F11 quit,
  Ctrl+Shift+F10 reload), all passed: show over another application with
  typing; holding the chord toggles once; explicit hide returns to the
  previous application and, from a normal Ghostty window, to that window; no
  taskbar button or Alt+Tab entry; split right, `new_tab` ignored, Alt+F4
  hides and keeps the splits, `exit` closes one pane, the last `exit`
  destroys the window and the next toggle starts a new shell; the process
  stays after the last normal window closes and the toggle still works;
  global `quit` exits with no leftover child process. With a helper process
  holding Ctrl+Shift+F9, the startup dialog listed `global:ctrl+shift+f9`
  (already used) and `global:ctrl+numpad_enter` (indistinguishable) as
  disabled, and neither opened a window when pressed in Ghostty. Autohide
  hid the quick terminal for another application and for a normal Ghostty
  window. Reload moved a shown quick terminal from top/40% to bottom/30%,
  switching to `keyboard-interactivity = none` returned typing to the
  previous application, and neither clicking nor re-showing took keyboard
  focus; reverting and reloading restored top placement and focus.
  `quick-terminal-screen = mouse` placed it across the top of the pointer's
  monitor, including the 125% monitor with correctly scaled text, without
  following the pointer while shown, and clear of the taskbar. Switching
  virtual desktops left it on the desktop where it was shown. With every
  normal window closed, reloading a configuration with no global keybinding
  and an unknown setting showed an ownerless foreground error dialog and
  then the unreachable-quit confirmation; declining showed the quick
  terminal, and Alt+F4 followed by confirming quit exited Ghostty.
  Keyboard-layout switching was omitted by the owner.
- Fix from acceptance step 19: reloading to `keyboard-interactivity = none`
  with autohide enabled hid the quick terminal, because returning the focus
  to the previous application deactivated it. Focus released by Ghostty
  itself no longer triggers autohide; the repeated step passed.
- Not verified: keyboard-layout switching (omitted by the owner), a
  physical monitor disconnect while shown, Release-build behavior, and
  Windows 10.

## 2026-10-17: Windows session save and restore (F6, #35)

- Added opt-in `window-save-state = always` support. The Windows default
  (`default`) and `never` do not persist state. Closing windows atomically
  updates versioned JSON under the Ghostty XDG state directory before the
  final window is removed; shutdown also saves any windows still open;
  `-e`, `--command`, and explicitly configured or CLI `working-directory`
  startup overrides bypass both restore and save.
- State includes window placement and maximized status, tab order and active
  tab, split directions and ratios, focused panes, tab/surface titles, and
  working directories reported through OSC 7. In the initial acceptance run,
  the owner confirmed that restored tabs and splits appeared, but all pane
  directories were the home directory because PowerShell did not yet report
  `cd` changes. Automatic PowerShell integration now reports native drive
  locations before each prompt; OSC 7 output and preservation of the prior
  prompt were verified under PowerShell 7 and Windows PowerShell 5.1. On
  2026-10-17, two real-machine normal-exit/relaunch checks confirmed distinct
  split-pane directories were saved and restored (`C:\tmp` with `D:\home`,
  then `D:\home\source\go` with `D:\home\source\rust`).
  Shell detection, interactive argument construction, and non-interactive-mode
  exclusions passed targeted tests. The alternate-prefix Debug build passed
  and installed the integration script with the shell resources at
  `zig-out/powershell-integration-check`.
  In a later check with the rebuilt executable, the owner saved two windows
  with different working directories (`C:\Users\n_fuk\Dropbox` and
  `D:\home`) and confirmed that both were restored after relaunch. This
  completes the real-machine multi-window save/relaunch check.
  Relaunch starts new terminal processes; terminal contents, scrollback, and
  process state are not persisted. If a saved directory is unavailable, the
  shell starts in its normal startup directory. Windows are clamped to an
  available monitor work area.
- Added state validation for schema version, dimensions, tree depth, node and
  tab limits, ratios, and string sizes; invalid or incompatible state falls
  back to a regular initial window. The fallback now reinitializes the window
  list after teardown. Restored surface titles are seeded as dynamic titles,
  and malformed or non-absolute saved paths are rejected before filesystem
  access. Writes use an atomic replacement. Unit tests for nested split/Unicode
  round trips, invalid input, file save/load, and invalid directory paths
  passed. The filtered Win32 test suite passed.
- The alternate-prefix Debug build and the default `zig build` passed. The
  `session`, `directoryExists`, and filtered Win32 test runs passed, as did
  `git diff --check`. Additional isolated Windows runtime checks with the
  rebuilt Debug executable confirmed:
  - Invalid JSON logs a restore failure, opens the default window, exits
    normally, and replaces the invalid state with a valid saved session.
  - An unavailable saved directory falls back to the shell's startup
    directory. The restored focused pane (index 1), active tab (index 1), and
    tab title were observed. The active top-level window was not verified.
  - A saved window rectangle at `(100000, 100000)` is clamped inside the
    current monitor work area. This exercises the missing-monitor placement
    fallback with an off-screen saved position; a physical monitor disconnect
    was not performed.
  - Configured and CLI `working-directory`, and CLI `--command`, each log
    that restoration is skipped. For the CLI `working-directory` and
    `--command` checks, saved-state SHA-256 remained unchanged after exit.
- F6 acceptance is complete for the scoped Windows behavior. The off-screen
  placement fixture covers restoration when saved coordinates are outside
  available monitor work areas; physical monitor hot-unplug was not tested.
- There is no dedicated session-history clearing option. With Ghostty fully
  closed, remove `%LOCALAPPDATA%\ghostty\windows\session.json` (or
  `$env:XDG_STATE_HOME\ghostty\windows\session.json` when
  `XDG_STATE_HOME` is set). `window-save-state = never` disables future
  saving and restoration but does not delete an existing state file.

## 2026-10-17: Taskbar progress (F4, #33) acceptance status

- The owner confirms F4's real-taskbar acceptance was completed earlier. The
  roadmap's pending runtime-acceptance status was stale. No new F4 runtime test
  was performed in this update.

## 2026-10-17: HTML clipboard output (F5, #34)

- The shared core provides only `text/html` for `copy_to_clipboard:html` and
  both `text/plain` and `text/html` for `mixed`. The macOS write path
  registers the supplied MIME representations, so the Windows port follows
  that behavior and does not synthesize a plain-text fallback.
- Implemented Windows `HTML Format` (CF_HTML) registration with UTF-8 byte
  offsets. The offset test covers Japanese text, a non-BMP character, and
  literal LF bytes. `zig build test '-Dtest-filter=CF_HTML'` passed after
  adding LF coverage; the MIME-selection test, Debug `zig build`, `zig fmt`,
  and `git diff --check` also passed.
- Added `scripts/test-windows-html-clipboard.ps1` as a repeatable manual
  fixture. Running it under Windows PowerShell 5.1 printed the three test
  lines with Japanese text and red foreground as intended. Its `-TestOsc52`
  option sends a known OSC 52 clipboard-write value for the remaining
  regression check.
- Claude Code reviewed the supplied working-tree diff. It found no
  high-severity defect and identified inconsistent F5 status text and a test
  description that claimed newline coverage before the test contained a
  literal newline; these documentation and test records are now aligned.
- The owner tested rich-text paste in Word; the visible paste retained
  Japanese text, line breaks, and red terminal text styling. Direct clipboard
  inspection after the HTML-only binding returned only `HTML Format`, no
  `UnicodeText`; after `mixed`, both formats were present. Both CF_HTML
  payloads had a Version 1.0 header, four valid offsets, and fragments
  containing the Japanese sample, red-text sample, second line, and literal
  LF. The mixed plain-text representation contained the same sample lines.
  The owner pasted the mixed copy into Notepad and confirmed all three lines.
- Ran `scripts/test-windows-html-clipboard.ps1 -TestOsc52` inside Ghostty via
  its `-e` command path. The clipboard contained exactly
  `OSC52 clipboard regression` as Unicode text and did not contain
  `HTML Format`, confirming the existing OSC 52 plain-text write path.
- Partial registration remains possible: if `CF_UNICODETEXT` is accepted
  and the subsequent HTML registration fails, text stays on the clipboard
  while the operation reports an error. This failure path was not injected.

## 2026-10-16: IME review follow-up (#48)

Claude Code CLI reviewed `604034f7a`. It reported six P3 findings about
test/report precision and coverage, no confirmed P1/P2 defect, and two
unverified runtime hypotheses. This follow-up changes test tooling and
documentation; the application sources under `src/` remain at `604034f7a`.

- Clarified which earlier checks preceded the final diagnostic-dispatch
  exclusion. The earlier main-PID absence check is identified explicitly;
  it was not a child-process-tree check or a field in the old session JSON.
- Renamed the cancellation test to describe synchronous timer dispatch.
  It verifies the inactive guard; it does not establish OS timer removal
  or actual queued-message delivery. No synthetic flag is treated as proof
  that `KillTimer` removed an OS timer.
- Added composing split/tab closure with the original pane retained and
  responsive. Successful window closure is recorded only after exit and
  crash/leak checks. Probe process records include start times; the runner
  retains process handles and reports observed probe exits and leftovers.
  On a close timeout it force-terminates only its own recorded processes,
  reports `ForcedTermination`, and keeps the overall test failed.
- Added `verify-windows-ime.ps1` and listed both IME checks in AGENTS and
  roadmap section 9. The runner saves HEAD, working-tree patch/changed-file
  hashes, commands, exit codes and executable hashes. The unchanged
  application source was rebuilt and retested with the updated scripts:
  `zig-out/logs/ime-verification-20261016-195608-194/summary.json` records all
  seven stages passing, with `AutomatedPassed=true`. Normal and hook Debug
  builds passed 128/128 steps; both Win32 test configurations passed 182
  tests with one skipped (91/91 steps). Both window-state regressions exited
  0 without forced termination. Documentation result entries were added
  after this run; the recorded script hashes identify what was executed.
- The expanded placement regression passed all eight check groups:
  `zig-out/test-fixtures/ime-position-20261016-195901-768/result.json`, exit
  0, no forced termination, no crash/leak marker and no observed survivors
  among the main process and three probes. Diagnostic executable SHA-256:
  `0DAA9277BB8E705C3B536F6EBF19F87EB5E9FD4594BA66D3E3E2D2137FA128E3`.
- Failure-cleanup verification on the final script used
  `-SimulateCloseTimeout`. The run intentionally failed, recorded one
  forced termination and no observed survivors, and did not list window
  closure as successful. Evidence:
  `zig-out/test-fixtures/ime-position-20261016-195945-018/result.json`.
- An input-free launch/close check of `test-windows-ime.ps1` saved
  `MainProcessExited=true`, `ProbeExited=true`, no observed survivors and
  exit 0 in `zig-out/test-fixtures/ime-20261016-195935-398/session.json`.
  It tests the new lifecycle records, not physical IME input; no trace was
  expected without composition. The earlier owner-operated visual result
  below remains the physical partial-commit acceptance evidence.
- During script development, a first run incorrectly treated a matching
  probe PID as reused: `ConvertFrom-Json` already returned a DateTime, and
  reparsing its string representation lost time/zone precision. Preserving
  the DateTime value fixed the comparison; later successful and forced-exit
  runs above exercised it. The failed run is retained at
  `zig-out/test-fixtures/ime-position-20261016-195446-472/result.json`.

Focus loss/return with a retained native composition and output-heavy/TUI
composition remain unverified hypotheses, not confirmed defects. Physical
focus-resume, resize/DPI and other-IME scenarios are now explicit separate
manual checks. The synthetic lifecycle cases do not establish those native
IME behaviors, and no speculative application change was made for them.

## 2026-10-16: Partial IME commit diagnostics (#48)

- Started schedule step 1 on the owner's instruction. Before correction,
  the code set
  the composition position only at `WM_IME_STARTCOMPOSITION`; saved input
  evidence contains the correct final `庭にはにわ` despite the reported
  overlap. This establishes the observed symptom, not its cause.
- `ImeDiagnostics.zig` observes start/composition/end, `WM_CHAR`, focus
  loss and cursor changes sampled during composition. Each record includes
  `GetTickCount64`, the terminal child handle, flags, cursor coordinates,
  the expected cell origin, the IMM composition form and string lengths.
  The IMM form is configuration readback, not proof of the actual drawn
  position; visual inspection is still required. The trace does not log
  input text and never changes IME placement or consumes IME messages.
- Tracing requires both `-Dwin32-test-hooks=true` and
  `GHOSTTY_TEST_IME_TRACE=1`. The observation timer stops on composition
  end, focus loss and surface destruction. Normal builds disable tracing.
- `scripts/test-windows-ime.ps1` launches a dedicated recorder, saves
  completed lines/UTF-8 bytes separately, and captures the executable hash,
  stderr and exit status. Typed input is not executed as shell commands.
  Build with `zig build -Dwin32-test-hooks=true --prefix zig-out/ime-diagnostics`,
  then run `./scripts/test-windows-ime.ps1` and reproduce the partial commit.
- Diagnostic Debug build: 128/128 steps passed. Win32 tests with hooks:
  182 passed, one skipped, 91/91 steps passed. Window-state regression with
  tracing enabled passed terminal input, IME process-key suppression,
  startup grid, split focus, config reload, multi-window/monitor and window
  lifecycle checks; exit 0, no forced termination or remaining test process.
  Logs: `zig-out/logs/ime-diagnostics-build.log`,
  `ime-diagnostics-tests.log`, `ime-diagnostics-window-state.log` and
  `window-state-20261016-151127-560-3d1cb264.stderr.log` in the same directory.
- The owner reproduced the overlap with the diagnostic executable
  (`3CC3F0E906172943AEEE1D923F9C8D70E8D590EA5DC75ABE86AD2A0DAB3F2E2C`).
  Evidence: `zig-out/test-fixtures/ime-20261016-164646-305/`.
  At tick 88407875, a `WM_IME_COMPOSITION` notification with flags `0x1db8`
  had six result bytes and four remaining composition bytes. The following
  three `WM_CHAR` notifications still saw cursor column 7 and point (72,86).
  At tick 88407906, the cursor was at column 13 and point (132,86), but IMM
  still reported (72,86). It remained there until the next commit more than
  eight seconds later. This confirms the missing position update after
  asynchronous terminal output. Exit was 0, with no crash/leak marker.
  This run did not save an Enter-terminated line; the earlier final-text
  evidence above is a separate run.
- `Keyboard.zig` now follows the cursor on the UI thread throughout native
  composition, updating `CFS_POINT` only when the cell-origin coordinates
  change. A 16 ms window timer observes later terminal output; it does not
  assume that output completes within a fixed delay. Composition end,
  focus loss and surface destruction cancel tracking. All composition
  messages still reach `DefWindowProc`, preserving the native clause UI
  and the existing committed-character delivery.
- `scripts/test-windows-ime-position.ps1` exercises two delayed PTY cursor
  moves during one composition, end/focus cancellation (including synchronous
  timer-message dispatch after cancellation), restart and close while composing.
  This checks the inactive guard, not OS timer removal or queued delivery.
  The opt-in diagnostic
  query (`WM_USER + 113`, integer correlation ID only) records IMM readback
  and tracking state. All six check groups passed with exit 0 and no
  crash/leak marker; evidence is in
  `zig-out/test-fixtures/ime-position-20261016-165235-107/`. After excluding
  the diagnostic dispatch from normal builds, all six groups passed again
  in `zig-out/test-fixtures/ime-position-20261016-165446-667/`; the diagnostic
  executable hash is `59116E1B21218C43BD9FAA36901317068964DC49FC556E3835528BA641947DC8`.
  Before the final diagnostic-dispatch exclusion, the corrected code passed
  Win32 tests (182 passed, one skipped) and the diagnostic executable passed
  window-state regression (exit 0, no forced termination); logs are
  `zig-out/logs/ime-fix-tests.log` and `ime-fix-window-state.log`.
- Final normal and diagnostic Debug builds passed 128/128 steps each
  (`ime-fix-normal-build.log` and `ime-fix-build.log` in `zig-out/logs`).
  The normal build passed window-state regression with exit 0 and no forced
  termination (`ime-fix-normal-window-state.log`). Even with the trace
  environment variable set, its stderr contained no `win32_ime_trace`
  records, confirming that diagnostics were disabled.
- Physical Japanese IME acceptance passed on 2026-10-16. The owner confirmed
  that the remaining composition no longer overlaps the partially committed
  text. Evidence: `zig-out/test-fixtures/ime-20261016-165519-925/`, using the
  corrected executable hash above. At tick 92990453 the partial commit
  arrived with six result bytes and four remaining composition bytes; at
  tick 92990484 the terminal point and IMM form both read (132,86). After
  composition end, subsequent character records show `tracking=false`.
  The probe saved `庭にはにわ` with UTF-8
  `E5BAADE381ABE381AFE381ABE3828F`. The process exited with code 0, no
  crash/leak marker. A separate `Get-Process -Id 19164 -ErrorAction SilentlyContinue`
  check returned no process; this checked the main test PID, not its child
  process tree, and was not saved in `session.json`. Schedule step 1 is Done.
- On the owner's instruction, issue #48 was closed as completed on
  2026-10-16 after this acceptance. The correction and documentation were
  still local working-tree changes at closure; no commit or push was
  performed as part of the closure request.

## 2026-10-16: Roadmap review and pre-cutover prerequisites

Claude Code CLI reviewed `7b2c255fb`; a follow-up covered the initially unread
roadmap sections and reassessed the findings. This entry records documentation
changes only, not implementation or newly executed runtime verification.

- The current sequence is #48 and F4-F8 on `windows`, followed by branch
  cutover immediately before the rename. Earlier entries' "next rebranding
  phase" or "next step" describe the plan at those checkpoints; use the
  [current schedule](windows-roadmap.md#schedule-before-and-after-the-rename)
  for execution order.
- Runtime name indirection exists, but the build/distribution/output scope
  remains a separate task on `windows` with unchanged `ghostty` values.
  The executable build name and PowerShell release paths still use literal
  product names. This task and upstream synchronization with verification
  are explicit pre-cutover prerequisites; the completed Win32 file
  restructuring stays complete.
- F8 acceptance uses the current product identity. New-name registration
  and activation are revalidated after renaming. F6 links to the #43 mode-bit
  compatibility review if its design adopts persistent terminal snapshots.
- Verification rows now reference the later physical mouse, tab and
  high-contrast reports without asserting unrecorded component coverage.
  Windows 10 and other environment-dependent gaps remain pending. The
  emergency-distribution route during rename implementation remains an
  owner decision; no release policy was changed.
- Feature status labels and the current action-dispatch reference were
  reconciled. Historical evidence and withdrawn review claims were not
  rewritten as current defects.

## 2026-10-16: Preview .15 verification reconciliation

- The saved `zig-out/logs/windows15-full-zig-test.log` reports 91/91 steps
  succeeded, 4040/4102 tests passed and 62 skipped; the accompanying
  `windows15-full-zig-test-exit.txt` records exit 0. This `.15` preparation
  run includes the final fallback-layout correction and supersedes the
  earlier full-suite verification gap in the lifecycle entry below.
- #12 is closed. #49 remains open despite its completed controlled-failure
  verification; #48 remains the separately tracked partial IME commit defect.
- Upstream synchronization through `6d53bafb1` and Win32 restructuring are
  complete. `gooztty` is absent locally and on `origin`; the next rebranding
  phase is the branch workflow described in the
  [rebranding plan](windows-rebranding-plan.md#5-work-sequence-and-exit-criteria).
- This was a documentation reconciliation using saved logs and current
  Git/GitHub metadata. No tests were rerun.

## 2026-10-15: Creation rollback and IPC UI timeout (#49)

Follow-up on `windows`, verified as working-tree changes based on `653033b4c`.
This is separate from the restructuring acceptance at `92d3a5d25` below.
Issue #49 remains open as of 2026-10-16. The later full-suite result is
recorded above.

Verification is complete for the controlled rollback and IPC timeout scope
described below, including the final fallback-layout correction.

| Check | Final recorded result |
|---|---|
| Ordinary and hook-enabled Debug builds | Both 128/128 steps, exit 0 |
| Creation rollback/fallback and IPC timeout | 33 creation cases plus four IPC cases passed; all app exits 0 and no observed leftover processes |
| Ordinary-build hook rejection | Passed |
| Representative display checks | Four captures inspected; the 32-pixel fallback strip is resolved |
| Win32 tests after the layout correction | Hooks enabled: 182 passed, one skipped, 91/91 steps, exit 0 |
| Unfiltered Zig suite | Before the layout correction: 4039 passed, 63 skipped, 91/91 steps, exit 0. Subsequently, `.15` preparation included the correction: 4040 passed, 62 skipped, 91/91 steps, exit 0 (see the 2026-10-16 entry above) |

Final desktop evidence is `lifecycle-acceptance-20261015-185443-952.json`
and its separate `*-visual-review.json`. The original completion judgment
used the post-correction Win32 tests and desktop checks; the full-suite run
on the final source followed during `.15` preparation. Saved failures and
earlier test results are retained below to distinguish them from final
acceptance.

### Reproduction and fixes

- With injection added to the otherwise unchanged lifecycle code, a tab
  failure after core registration (`core_config`) exited 3: rollback called
  `App.deleteSurface`, which unwrapped a still-null `Surface.core_surface`.
  A failure immediately after successful core initialization (`core_ready`)
  also exited 3: `initCoreSurface` freed the core before the outer
  `Surface.deinit` used it. Saved reproduction results are
  `zig-out/logs/lifecycle-20261015-180306-844.json` and
  `lifecycle-20261015-180323-670.json`, with their matching stderr files;
  injection-only executable SHA-256
  `E7E35EC56C2C6B8698C3504486E8C31E077DB3AC06C673403743C4EC1C1D4B42`.
- Win32 unregister now compares the optional core pointer without unwrapping
  it. Before core initialization succeeds, `initCoreSurface` owns its
  allocation and registration; afterwards, `Surface.deinit` owns both.
  Later failures therefore use the fully initialized surface's destructor
  exactly once.
- Failed tab/split creation now restores the previous active tab and native
  focus; split rollback also restores the logical focused pane and zoom.
  `lifecycle-20261015-180330-610.json` detected changed split state, and
  `lifecycle-20261015-180551-901.json` isolated a changed logical focused
  pane despite an unchanged native focus HWND. The final fixture starts
  with three tabs, selects the first, and creates two panes with one zoomed.
- Keep `removeTabAt(...) catch unreachable` in tab rollback: the successful
  insertion guarantees an existing new tab and a surviving original tab,
  and removal cannot allocate. The injected post-insertion failures exercise
  this invariant. Do not suppress an ownership violation as a recoverable
  creation failure.

### Regression controls and scope

`LifecycleTestHooks.zig` requires both `-Dwin32-test-hooks=true` and
`GHOSTTY_TEST_LIFECYCLE=1`. The private message accepts numeric operations,
not caller pointers. Failure injection is one-shot. The ordinary build
ignores these controls even when the environment variable is set.

`scripts/test-windows-lifecycle.ps1` uses isolated configs and dedicated
processes. Its 17 checkpoints cover parent/child/tab-bar HWND creation,
runtime surface/window initialization, window-list append, tab/split
insertion and ownership, core allocation/registration/configuration,
before/after core initialization, and after scrollbar configuration.
There are 33 action/checkpoint combinations: 13 window, 10 tab, 10 split.
For rollback it compares native HWND sets, core/window/tab counts, and a
fingerprint of registration, ordered tabs/surfaces, split structure/ratios,
focus, zoom and parent USERDATA; it also checks live ownership and retries
creation. Tab-bar failure instead checks the supported fallback: a usable
new window without a tab bar, then a subsequent window with a tab bar.
Every case checks normal exit and absence of crash/allocator-leak diagnostics.
A final process scan checks for leftover observed descendants and fixture
shells across the run.

IPC controls hold the UI-owned request while leaving the message loop
responsive. Four real `+new-tab` client cases cover the existing five-second
timeout followed by late success, late creation failure, shutdown before
timeout, and shutdown after timeout. They check the client error, retained
request counts, later completion/release, subsequent IPC where applicable,
and zero live requests at shutdown. The timeout remains "completion unknown;
the tab may be created later"; it does not cancel the request. Unit tests
also check either owner releasing the request first. No production IPC
timeout or protocol behavior was changed.

These are controlled boundary failures, not exhaustive allocator-failure
enumeration or physical GPU/USER-resource exhaustion. In particular,
`core_init` fails before entering `CoreSurface.init`; it does not inject
every partial initialization inside the core or renderer. Physical input,
OpenGL, and the separate partial IME commit defect (#48) are outside this
follow-up.

### Build and verification evidence

- Debug executable SHA-256 before the fallback-layout correction below:
  Hook build:
  `FE7BD86F22AD12E895F02B6602455002DD312708F8BC4C3BDD3B0430C5715465`.
  Ordinary Debug executable SHA-256:
  `17EAE28106FA694EC3FC12C56EE90AE4B2C7DAEE115BE1C62C8D154D1BB5B786`.
- `zig build test -Dtest-filter=Win32 -Dwin32-test-hooks=true`: 91/91
  steps, 182 passed, one skipped, exit 0
  (`zig-out/logs/lifecycle-win32-tests-final.log`). This includes three new
  tests for uninitialized unregister, request ownership and one-shot opt-in.
- Unfiltered `zig build test --summary all` before the fallback-layout
  correction: 91/91 steps, 4039 of
  4102 tests passed, 63 skipped, exit 0
  (`lifecycle-full-zig-test.log`). The main test run reports 4034 passed and
  63 skipped; the build-helper tests contribute the other five passes.
  The log again prints `failed command:` after two formatter roundtrip
  `equal=true` messages, despite a successful step and command exit. See
  the runner-source explanation below; the line is preserved in the log.
- The same Win32 filter without test hooks also passed 182 tests, one
  skipped, 91/91 steps, exit 0 (`lifecycle-normal-win32-tests.log`).
- Initial complete automated lifecycle run: 37/37 cases passed (33 creation cases and
  four IPC cases), all server exits 0, no forced termination or crash/leak
  diagnostic, empty `Leftovers`, 246 observed child processes across the
  run (`lifecycle-20261015-181717-486.json`). Three timeout cases took
  5.16-5.32 seconds including client startup; pre-timeout shutdown was
  requested after 0.060 seconds. All four held-request clients exited 1.
  The ordinary-build control rejection check passed with normal tab creation,
  exit 0 and empty leftovers (`lifecycle-20261015-181900-096.json`).
  All 32 rollback cases also logged the expected failed binding action
  (`lifecycle-action-error-check.json`); the tab-bar case is the intentional
  successful fallback. The script now asserts that failure report as well.
  A `tab-core_ready` rerun with that assertion passed, with empty leftovers
  (`lifecycle-20261015-182226-150.json`).
- Existing ordinary-build regressions passed: window-state (input,
  process-key suppression, startup grid, split focus, multi-window lifetime,
  reload, four-monitor layout and minimize/maximize/restore), exit 0 without
  forced termination (`lifecycle-window-state.json`, underlying log prefix
  `window-state-20261015-181911-001-c3b0c86f`); and all four modal-action
  cases, exit 0 without forced termination
  (`modal-actions-20261015-181922-040.json`). Palette/overlay/recovery options
  were not enabled in this window-state run.
- In the sandbox, both executable compilations and installations succeeded, but both
  complete build commands exited 1: 125/128 steps succeeded, with the only
  failing step being Git's `tic.exe` (`couldn't create signal pipe, Win32
  error 5`). See `lifecycle-hooks-build-final.log` and
  `lifecycle-normal-build.log`. Commands set `ZIG_GLOBAL_CACHE_DIR` to
  `.zig-cache/global`; without that override, resource-manifest creation
  failed with `AccessDenied`. These attempts were not successful full builds;
  the subsequent desktop builds below passed. No release package was checked.
- Screenshot attempts failed with `CopyFromScreen` Win32 error 6
  (`invalid handle`), also reproduced by a standalone 32x32 desktop capture
  (`lifecycle-desktop-capture-error.log`). The later desktop captures below
  succeeded. `-CaptureWindows` enables strict capture
  checks when a desktop capture can be obtained.

### Final review and environment diagnostics

- The installed Zig 0.16.0 runner explains the misleading `failed command:`
  line. `lib/std/Build/Step/Run.zig:1541` records the command before spawning;
  its successful test-completion path retains buffered stderr at line 1746
  and uses `test_results.isSuccess()` at line 1385 to decide failure.
  `lib/compiler/build_runner.zig:1381` displays diagnostics regardless of
  step success, and its printer at line 1518 labels the recorded command
  `failed command:`. Here the stderr comes from the unconditional
  `std.debug.print` in `src/benchmark/TerminalFormatter.zig:470`, not a failed
  equality assertion. This source inspection explains the current log;
  no runner/library source or benchmark output was modified.
- `tic.exe -V`, without any terminfo input, independently failed with
  `couldn't create signal pipe, Win32 error 5`
  (`lifecycle-tic-version.log`, exit recorded in
  `lifecycle-tic-version-exit.txt`). The corresponding diagnostic in the
  [MSYS runtime](https://github.com/msys2/msys2-runtime/blob/master/winsup/cygwin/sigproc.cc)
  belongs to signal-thread initialization. This narrows the failure to
  runtime startup, before Ghostty's terminfo data is processed; it does not
  establish the precise ACL responsible. No terminfo build step was skipped
  or changed to turn the failed build into a success.
- The environment probe (`zig-out/test-fixtures/lifecycle-environment/probe.ps1`)
  recorded a restricted process token and a `CodexSandboxDesktop-*` thread
  desktop. A direct GDI `BitBlt`, using source and destination DCs whose object
  types were valid (3 and 10), failed with error 6
  (`lifecycle-environment.json`). Thus the capture failure also occurs below
  the .NET wrapper. The sandbox/token/desktop configuration was not changed;
  the normal interactive PowerShell comparison is recorded below.
- Final script review corrected the capture timing: `-CaptureWindows` now
  captures the restored state immediately after rollback, before retrying
  creation. The tab-bar fallback capture targets the newly created window
  without a bar, rather than the original window after the successful retry.
  `CaptureStage` records which state was requested, and pane text identifies
  the fixture. A capture error still fails the case.
- The revised fixture passed all 37 automated cases again, with empty
  leftovers (`lifecycle-20261015-182851-451.json`). Capture-enabled checks
  reached `rollback-before-retry` and `tab-bar-fallback-before-retry`, then
  failed with the same `CopyFromScreen` error. These are failed capture runs,
  not visual acceptance (`lifecycle-20261015-183044-362.json` and
  `lifecycle-20261015-183047-955.json`); both app processes exited 0 without
  a crash/leak diagnostic or forced termination.
- The first capture failure's immediate process scan still saw an OpenConsole
  child, which had exited by the later inspection. The script now waits up
  to `TimeoutSeconds` for observed children to exit, saving `InitialLeftovers`,
  `CleanupSeconds` and final `Leftovers`; it does not kill those children.
  A capture-failure rerun observed one OpenConsole initially and none after
  2.47 seconds (`lifecycle-20261015-183149-830.json`). A normal
  `tab-core_ready` rerun passed with empty final leftovers
  (`lifecycle-20261015-183205-728.json`).

`scripts/verify-windows-lifecycle.ps1` now runs both full builds, the
ordinary-build control-rejection check, and all 37 cases with captures in
sequence. It stops on a failed step and saves its exit code and log path in
`zig-out/logs/lifecycle-acceptance-<timestamp>.json`. On success it collects
the executable hashes and four image paths; its raw `VisualInspection` stays
`Pending`, with completed inspection recorded in a separate review JSON.
The script restores the
calling process's cache environment setting on exit.

The runner's failure path was exercised here: `normal-build` exited 1 on
`tic.exe`, and no later step was run
(`lifecycle-acceptance-20261015-184228-998.json`). The test script's new
explicit summary-path option was separately verified through child `pwsh`
processes: ordinary-build control rejection and `tab-core_ready` both passed,
with empty leftovers (`lifecycle-summarypath-normal.json` and
`lifecycle-summarypath-hook.json`).

### Owner-run desktop acceptance and fallback-layout correction

The owner ran the acceptance script in an interactive PowerShell:
`zig-out/logs/lifecycle-acceptance-20261015-184520-800.json`. Both full Debug
builds passed 128/128 steps, exit 0, including `tic` (93 ms normal, 53 ms
hooks); executable hashes match those above. Control rejection and all 37
capture-enabled cases passed, all app exits were 0, with no forced exit,
crash/leak diagnostic or initial/final leftovers. The raw runner summary
correctly leaves `VisualInspection` as `Pending`.
The separate `lifecycle-acceptance-20261015-184520-800-visual-review.json`
records the image inspection below without changing that raw summary.

Inspection of `lifecycle-20261015-184525-247-{window,tab,split}-core_ready.png`
confirmed three tabs with the first selected, the restored zoomed pane and
readable fixture text. However, `*-window-tab_bar_hwnd.png` exposed an
unpainted strip above the fallback terminal containing another pane's text.
`WindowLayout.tabBarVisible` considered configuration and tab state but not
the missing tab-bar HWND, so layout still reserved the bar's height.

The fixture now checks the fallback pane's four native insets relative to
the parent client rectangle, even without screenshots. Against the desktop
run's executable it failed with `[0, 32, 0, 0]` (left, top, right, bottom),
exit 0 and no leftovers (`lifecycle-fallback-layout-before.json`). The fix
makes a missing tab-bar HWND invisible to layout, so the terminal can fill
the client area. The previous 37/37 result did not assert this geometry and
must not be treated as successful fallback visual acceptance.

The corrected hook executable compiled and installed successfully, SHA-256
`CD7B3192D9EEDD94998F710256AE9F1A0654923FF90AA066F505DDDAC2DC393F`.
The sandbox full build still exited 1 solely at `tic` (125/128 steps;
`lifecycle-fallback-layout-build.log`). Targeted Win32 tests with hooks
passed 182 tests, one skipped, 91/91 steps, exit 0
(`lifecycle-fallback-layout-win32-tests.log`). The unfiltered full-suite
result above predates this three-line layout correction.
All 37 cases passed again on the corrected hook executable, with zero
fallback insets `[0, 0, 0, 0]`, no forced exit or crash/leak diagnostic and
no final leftovers (`lifecycle-fallback-layout-after.json`). This rerun did
not capture images; the subsequent desktop run below supplies that evidence.

The owner reran the corrected version with the same command from an ordinary
interactive PowerShell:

```powershell
./scripts/verify-windows-lifecycle.ps1
```

Final summary: `lifecycle-acceptance-20261015-185443-952.json` (18:54-18:57).
Both Debug builds passed 128/128 steps, exit 0, including `tic` (16 ms normal,
29 ms hooks). The normal executable SHA-256 is
`1140B33FB6B6E57B8CE9461B660E485811AD20C08DFD0ED828AA5D6471BCCFCA`;
the hook executable retains `CD7B3192D9EEDD94998F710256AE9F1A0654923FF90AA066F505DDDAC2DC393F`.
Both on-disk hashes were checked against the summary. The associated
`*-hooks-disabled.json` confirms ordinary-build controls are ignored;
`*-cases.json` records 37/37 passes, zero fallback insets, all app exits 0,
no forced termination or crash/leak diagnostics, and empty initial/final
leftovers.

All four `lifecycle-20261015-185533-242-*.png` captures were inspected. The
three `core_ready` images show the first of three tabs selected, the restored
zoomed pane and readable fixture output. The fallback image shows readable
terminal output directly below the title bar, without the former unpainted
strip or another pane's text inside the client area. Capture stages remain
before retry. The separate
`lifecycle-acceptance-20261015-185443-952-visual-review.json` records this
successful inspection; the raw automated summary retains its original
`VisualInspection: Pending`. Desktop acceptance of the correction is now
complete for the documented injection scope. No release, commit or issue
closure is recorded by this verification.

## 2026-10-15: Win32 apprt restructuring final verification (#12)

Final pass required by roadmap Section 7 (goal 4), on `windows` at
`92d3a5d25`, Debug executable SHA-256
`E4424F4A62809F407B79B1447203B2A3F018D60E6328BC0E4A1985B9A1FEA2B9`.

- Full Zig test suite (`zig build test`, no filter): 91/91 steps, 4037 of
  4099 tests passed, 62 skipped, exit 0, about 10 minutes
  (`zig-out/logs/final-pass-zig-test.log`). The log contains a
  `failed command:` line for the `ghostty-test` run directly after two
  `terminal-formatter roundtrip ... equal=true` stderr lines; the same step is
  reported as `success` (4032 pass, 62 skip) and no test failure is recorded.
  Why the build runner printed that line was not investigated in that pass;
  the later lifecycle follow-up above records a Zig runner source inspection.
- `test-windows-window-state.ps1 -TestCommandPalette` passed: input, IME
  process keys, initial grid, split click focus, multi-window navigation,
  hide/restore together, individual close and close-all, config reload,
  palette, four monitors, minimize/restore, exit 0 without forced termination
  (`window-state-20261015-143859-311-07e54627`).
- `test-windows-parity.ps1` passed (search, Unicode matches, input after
  search, mouse shape/visibility, cwd inheritance), exit 0
  (`parity-20261015-143905-820.png`). `test-windows-context-menu.ps1` passed
  (blank rows, word and existing selections), exit 0
  (`blank-context-20261015-143914-113`).
- `test-windows-soak.ps1 -Iterations 20` against `zig-out\bin\ghostty.exe`:
  20 of 20 runs passed with graceful exit, config reload, window navigation
  and visibility toggle on four monitors, 129 seconds
  (`windows-soak-20261015-143925-339.json`). The script prints "Windows
  Release regression" as a fixed label; it forwards `-Executable` to each run.
- Owner-operated GUI check with the physical keyboard, mouse and Japanese IME
  (`zig-out/test-fixtures/final-pass-manual/`, `session-20261015-144233.json`):
  tabs (F2 new tab, tab-bar selection, drag reorder), splits (F3, click focus,
  divider drag), IME commit of `日本語` in the terminal (UTF-8
  `E697A5E69CACE8AA9E`) and in the tab-title dialog, a move between a 96 DPI
  and a 120 DPI (125%) monitor, and IPC `+new-tab` sent from this session
  (client exit 0, fallback window reported, `created Win32 tab tabs=3`). The
  owner reported every item as OK; the log records the tab and split creation,
  the 120 DPI scale and the IME placement. The process exited 0 with no crash
  or leak markers. The rename-dialog input and drag reorder are owner-confirmed
  only.
- After each run, a process query for `ghostty.exe` under `zig-out` returned
  no remaining test processes. These queries were made from the session and
  their output was not saved; the soak summary records a graceful exit for
  each of its runs.
- Overlay scrollbar: the unmodified script with `-TestOverlayScrollbar`
  failed on both this build and the previous executable because another
  application's window covered the scrollbar area being measured (capture
  `window-state-20261015-143750-271-6440e803.scrollbar.png`). It was then run
  with the existing topmost copy
  `zig-out/test-fixtures/config-actions-split/window-state-topmost.ps1`, which
  differs from the current script only in the repository-root lookup and two
  `SetWindowPos(HWND_TOPMOST)` calls for the test window and the measured
  scrollbar (the script is unchanged since 2026-09-26). With
  `-TestCommandPalette -TestOverlayScrollbar` it passed: reveal and hide
  after delay, `never`/`system` reload, split independence, resize tracking,
  alternate-screen hiding, exact drag (delta -3 px within 4), output and pane
  close during drag, key/wheel/search position sync, and scrollback history
  limits; exit 0 without forced termination. The first topmost run
  (`window-state-20261015-145044-722-828f8b25`) returned these values only to
  the console, so it was rerun with the returned object saved:
  `zig-out/logs/final-pass-overlay-topmost.json`
  (`window-state-20261015-150647-789-158fb3b0`), with the same results,
  exact drag expected 364 / actual 361 (delta -3, tolerance 4), exit 0, no
  forced termination. Single and split scrollbar captures of both runs were
  inspected.
- Known issue #48 (partial IME commit) is tracked separately.
- Items left unexercised by the individual extraction steps were then checked
  against the same executable:
  - File drop (`zig-out/test-fixtures/file-drop-extraction/run-final-pass.ps1`,
    a copy of the review-fixes fixture pointed at `zig-out/bin`): PowerShell,
    cmd and unsupported-shell cases passed, covering exact quoting with
    Unicode, the target pane, no automatic Enter, invalid-path rejection and
    cmd `%`/`!` rejection; all exit 0 (`file-drop-20261015-145354-866.json`).
  - Command palette (`palette-extraction/actions.ps1`, run in a fresh
    PowerShell process because the shared native type was already loaded):
    nested request ignored, palette action created a tab, jump to the other
    tab focused it, a jump to a closed pane was ignored, and the close action
    exited 0 (`palette-actions-20261015-145411-195.json`).
  - New fixture `zig-out/test-fixtures/final-pass-extra/check.ps1`
    (`final-pass-extra-20261015-150622-280.json`), all cases exit 0 without
    forced termination or crash/leak markers:
    `toggle_window_float_on_top` set and cleared `WS_EX_TOPMOST`;
    `reset_window_size` returned a 920x568 window resized to 1120x688 to
    920x568; `open_config:new_window` used `VISUAL` ahead of an invalid
    `EDITOR`, passed the isolated configuration path containing a space and
    Japanese, and titled the window `Editing configuration file ...`;
    `maximize = true` started zoomed; `fullscreen = true` covered the
    2560x1440 monitor without a caption; IPC `+new-tab --title=...
    --working-directory=... -e ...` with `GHOSTTY_SURFACE_ID=0` exited 0
    without a fallback message and created the second tab, titled it, and
    ran the `-e` command in the requested working directory (a path with a
    space and Japanese). The `-e` command is a separate probe script that
    writes its own marker; the configured default shell ran only in the
    first tab.
  - The first run of this fixture (`final-pass-extra-20261015-145600-573`)
    used the same probe script for the default shell and the `-e` command, so
    it could not show that `-e` was applied, and it did not record leftover
    processes. The Codex review found both gaps; the fixture was corrected and
    rerun as above. The rerun's summary records leftover processes after
    the cases: no fixture shells, mock editors or Ghostty processes remained
    (`Leftovers` in the JSON). The leftover query was checked against a dummy
    process carrying the fixture path, which it detected.
  - `present_terminal` has no Win32 binding path: the core sends it only for
    the `present_surface` message (`src/Surface.zig:1127`), which only the GTK
    runtime posts. Its presentation code (`WindowState.presentSurface`) is
    exercised by `goto_window` and palette jumps above.
  - Not exercised: an IPC request exceeding the 5 s UI timeout and injected
    creation failures (rollback paths), which need fault injection not
    present in the build (the rollback work is tracked as
    [#49](https://github.com/fukuyori/gooztty/issues/49)).
  - Grouped manual checks (roadmap Section 7, "Verification": input,
    display and IPC, batched by area). Covered in this pass: keyboard and
    Japanese IME, AltGr (below), divider and tab-bar dragging (owner-reported),
    the 96/120 DPI move and layout, GPU recovery and power resume (hook
    build, during the WndProc step), and real `+new-tab` requests.
  - The remaining grouped areas, physical mouse input and appearance, were
    then checked by the owner with the same executable
    (`zig-out/test-fixtures/grouped-manual/`, `session-20261015-172856.json`,
    `keys-25632.jsonl`, `zig-out/logs/grouped-manual-20261015-172856.stderr.log`).
    The owner reported every item as OK; the process exited 0 with no crash
    or leak markers. Evidenced by the records: drag selection, context-menu
    Copy and Paste delivering `two-words-here` to the recorder; two splits
    created (context menu and F3); 19 configuration reloads; the Gaussian
    backdrop blur applied (`standard_deviation=20`) after
    `background-blur = true`; and `window-theme = light` as the final
    configuration. Owner-confirmed only: double- and triple-click selection,
    wheel scrolling, click focus between panes, background opacity and the
    `window-theme = ghostty` title-bar colors at startup, the `dark` theme,
    and high contrast on and off (no log entry is written for these).
  - AltGr: after the owner added the German (de-DE, `0407:00000407`) layout,
    an owner-operated check with the same executable passed in the key
    recorder (`zig-out/test-fixtures/altgr-manual/keys-37572.jsonl`,
    `session-20261015-155733.json`). AltGr+Q/E/7/8/9/0/ß/+ produced
    `@€{[]}\~` (UTF-8 `40E282AC7B5B5D7D5C7E`), each delivered with
    Ctrl+Alt modifiers; left Ctrl+Alt+Q also produced `@`; unmodified keys
    produced `öäüßz`; the `^` and `´` dead keys composed `âé` (UTF-8
    `C3A2C3A9`); Ctrl+C arrived as Control+C (U+0003) without ending the
    shell; left Alt+Q produced `q` with Alt. Retyped keystrokes in the record
    (a mistyped `ß`, and an accent followed by a non-composing key emitting
    both characters) match standard Windows dead-key behavior. The process
    exited 0 with no crash or leak markers. The ISO-only AltGr+< (`|`) was
    not tested because the physical keyboard has no ISO 102nd key.

With every group in the layout table in its own file and this pass recorded,
the Phase 1 restructuring on `windows` is complete. Creating `gooztty`
(rebranding plan Phase 2) is the next step and is done only when requested.

## 2026-10-15: IPC handler extraction (#12)

- Add `IpcHandler.zig` for the CLI entry point body (`performIpc`), the UI
  request (`IpcUiRequest`) with its reference counting, the transport
  callback (`ipcHandler`), window-thread processing (`processIpcRequest`),
  `WM_IPC_REQUEST` dispatch from the wakeup window (`dispatch`), and
  shutdown discard of posted requests. App keeps `performIpc` as the apprt
  entry point the CLI calls, the wakeup window procedure (which forwards
  `WM_IPC_REQUEST` in one line), and the server lifetime in `init` and
  `terminate`. App no longer imports `Overrides`. The pipe transport stays in
  `IpcTransport.zig`.
- The 213 moved lines are identical to `HEAD:src/apprt/win32/App.zig` apart
  from `pub`, the `processIpcRequest(app, request)` call form, and the new
  `dispatch` signature and doc comment.

### Verification

- Debug build: 128/128 steps (`zig-out/logs/ipc-handler-build.log`). Win32
  hook tests: 91/91 steps, 179 passed, one skipped
  (`ipc-handler-win32-tests.log`).
- IPC `+new-tab` against a dedicated Debug instance matched the previous
  `zig-out/review-fixes-v2/bin/ghostty.exe`: the tab was created, the client
  exited 0 and reported the fallback window, the server logged the
  pre-existing `OverlappedIoFailed` warning, and WM_CLOSE showed
  `Close Terminal?`. Both test servers were then ended by their own PID.
  Logs: `zig-out/logs/window-lifecycle-ipc-ipchandler*`.
- With no server running, the client printed `No running Ghostty instance was
  found.` and exited 1 in four alternating runs of both executables
  (`ipchandler-noserver2-*`). An earlier single run of the previous
  executable, started immediately after a test server was force-ended,
  printed `Ghostty IPC failed: error.OverlappedIoFailed` instead; its state was
  not recorded, so the cause is not established.
- `test-windows-window-state.ps1 -TestCommandPalette` passed, exit 0 without
  forced termination (`window-state-20261015-140558-567-aa803993`). The four
  modal-action cases and eight config-diagnostic cases passed with exit 0.
- Parity first failed three times at `OSC 22 hand cursor` with
  `CURSORINFO.flags = 2` (`CURSOR_SUPPRESSED`) and cursor 0, on both this
  build and the previous executable, so it is not a regression of this
  change. After the owner moved the physical mouse, parity passed in full,
  exit 0 (`parity-20261015-140912-663.png`, inspected). No test processes
  remained after any run (process query from the session; its output was not saved).
- Tested executable SHA-256
  `E4424F4A62809F407B79B1447203B2A3F018D60E6328BC0E4A1985B9A1FEA2B9`.
- Not exercised: an IPC request timing out, `+new-tab` arguments
  (`--command`, `--working-directory`, `--title`) in this run, and grouped
  manual acceptance.

### Handoff

- Every group in the layout table now has its own file. Run the final
  verification pass in roadmap Section 7 before creating `gooztty`.

## 2026-10-15: Window procedure extraction (#12)

- Add `WndProc.zig` for the parent and terminal window procedure and the
  userdata lookup (`getSurface`). The 251 moved lines are identical to
  `HEAD:src/apprt/win32/App.zig` apart from `pub` on `wndProc`.
  `WM_CLOSE_SURFACE` is referenced from `WindowLifecycle`. App registers
  `WndProc.wndProc` through `registerWindowClass` and keeps the wakeup
  window procedure with the message loop.
- Keyboard, Recovery, WindowAppearance and WindowLayout call
  `WndProc.getSurface`; Keyboard no longer imports App.

### Verification

- Debug build: 128/128 steps (`zig-out/logs/wndproc-build.log`). Win32 hook
  tests: 91/91 steps, 179 passed, one skipped (`wndproc-win32-tests.log`).
  A separate hook-enabled build (`zig-out/wndproc-hooks`, 128/128 steps)
  was used only for the recovery checks.
- `test-windows-window-state.ps1 -TestCommandPalette` passed: input, IME
  process keys, initial grid, split click focus, multi-window navigation,
  hide/restore together, individual close and close-all, config reload,
  palette checks, four-monitor layouts, minimize/restore, exit 0 without
  forced termination (`window-state-20261015-134738-527-40d4d135`).
- With the hook build, `-TestGpuRecovery -TestPowerResume` passed: resources
  recreated with the session preserved, suspend/resume notifications, all
  three renderers recovered, duplicate resume suppressed, exit 0
  (`window-state-20261015-134746-296-2c289296`).
- The split/tab command check matched the previous run at every step with
  the window in the foreground (10/10), exit 0
  (`window-commands-wndproc-*.json`). Parity, the four modal-action cases,
  the eight config-diagnostic cases and the context-menu check (blank rows,
  word and existing selections) passed with exit 0 and no forced
  termination. Parity and context-menu captures inspected. No test processes
  remained (process query from the session; its output was not saved).
- Tested executables SHA-256: normal
  `5C7B661CE2EAB6849B31469384F8B2E7FB102CDCDEFDB2984EF8357787F782AE`, hook
  build `B7E8589AB70E7C16C3170D36EE8AF1DDA5E3B462D631817A35F675654CAA7080`.
- Not exercised: file drop (`WM_DROPFILES`) in this run, physical input, and
  grouped manual acceptance.

### Handoff

- `IpcHandler.zig` is still listed in the layout table and not yet split
  (the IPC entry point, UI request ownership and results remain in App).
  After it, run the final verification pass in roadmap Section 7.

## 2026-10-15: Action dispatch extraction (#12)

- Add `Actions.zig` holding the body of `performAction` as `perform`; the
  dispatch switch is moved unchanged, including the small inline `.quit_timer`
  and `.scrollbar` cases. `App.performAction` stays as the apprt entry point
  and forwards in one line. App no longer imports `SearchBar`, which only the
  dispatch used.
- Compared with `HEAD:src/apprt/win32/App.zig`, the dispatch body differs only
  in the function name (`targetSurface` qualified as `App.targetSurface`).

### Verification

- Debug build: 128/128 steps (`zig-out/logs/actions-build.log`). Win32 hook
  tests: 91/91 steps, 179 passed, one skipped (`actions-win32-tests.log`).
- `test-windows-window-state.ps1 -TestCommandPalette` passed (terminal input,
  IME process keys, splits and click focus, multi-window navigation,
  hide/restore together, config reload, close-all, palette), exit 0 without
  forced termination (`window-state-20261015-133913-278-b812ac74`).
- The split/tab command check matched the earlier results at every step, exit
  0 (`window-commands-actions-20261015-133920-183.json`). In this run the test
  window was not the foreground window at any step, unlike the previous
  run (10/10); the focused pane was still resolved at every step, so keys
  reached the intended pane.
- Parity (search, mouse shape/visibility, cwd inheritance) passed, capture
  inspected. The four modal-action cases and all eight config-diagnostic
  cases (startup/reload diagnostics, owner close, palette reload) passed with
  exit 0 and no forced termination. No test processes remained (process query from the session; its output was not saved).
- Tested executable SHA-256
  `709E729C6FD5E936250533D5A267247E2B02EBFD5057B02C33EB2102A723342E`.
- Not exercised: actions without a regression path (`present_terminal`,
  `float_window`, `reset_window_size`, `open_config` editor launch in this
  run), and grouped manual acceptance.

### Handoff

- Continue with `WndProc.zig`, the last planned group, followed by the final
  verification pass listed in roadmap Section 7.

## 2026-10-15: Window-state additions (#12)

- Move the startup show (`showWindow`), `present_terminal` and
  `presentSurface`, `toggle_visibility`, and `transferWindowState` from App
  into `WindowState.zig`, as the layout table assigns them. App action
  dispatch, CommandPalette, WindowCommands, TabBarController and
  WindowLifecycle call the module. `windowStateSurface` stays in App as an
  ownership lookup used across modules.
- A normalized comparison with `HEAD:src/apprt/win32/App.zig` (ignoring
  indentation, blank lines, `App.` qualification and `pub`) matches all 105
  moved lines.

### Verification

- Debug build: 128/128 steps (`zig-out/logs/window-state-additions-build.log`).
  Win32 hook tests: 91/91 steps, 179 passed, one skipped
  (`window-state-additions-win32-tests.log`).
- `test-windows-window-state.ps1 -TestCommandPalette` passed: startup
  placement, maximize, minimize/restore to maximized and restore,
  multi-window `goto_window`, hide/restore together through
  `toggle_visibility` (including across config reload), close/recreate,
  palette checks, and exit 0 without forced termination
  (`window-state-20261015-133145-974-eb430030`).
- The ad-hoc split/tab command check
  (`zig-out/test-fixtures/window-commands-check.ps1`) matched the earlier
  results at every step, including state transfer on `move_tab`, with the
  window in the foreground and exit 0. Parity passed (capture inspected), and
  the four modal-action cases, which transfer state when tabs close, passed
  with exit 0. No test processes remained (process query from the session; its output was not saved).
- Tested executable SHA-256
  `E7DEE3177E62EABCEFA6723745D900A6A1803D22BAB5D992816D60603411A782`.
- Not exercised: `present_terminal` from a key binding, configured
  `maximize`/`fullscreen` at startup, and grouped manual acceptance.

### Handoff

- Continue with `Actions.zig`, then `WndProc.zig`.

## 2026-10-15: Keyboard extraction (#12)

- Add `Keyboard.zig` for modifier state, key translation (scan code,
  virtual key, layout-unshifted codepoint, Win32 key and text metadata), the
  `WM_KEYDOWN`/`WM_SYSKEYDOWN`, `WM_KEYUP`/`WM_SYSKEYUP` and
  `WM_CHAR`/`WM_SYSCHAR` handling, VK_PROCESSKEY rejection, character
  suppression and pending text-key state with its reset on focus loss
  (`handleFocus`), and IME composition-window placement. The ten keyboard
  tests move with the code and are registered in `src/apprt/win32.zig`.
- App's window procedure forwards those messages in one line each, as for
  the earlier layout and recovery extractions, and calls
  `Keyboard.handleFocus`. Mouse and the window procedure's mouse cases use
  `Keyboard.getModifiers`.
- A normalized comparison with `HEAD:src/apprt/win32/App.zig` (ignoring
  indentation, blank lines and the `App.getSurface` qualification) differs
  only in the four new forwarding signatures and their closing braces.

### Verification

- Debug build: 128/128 steps (`zig-out/logs/keyboard-build.log`). Win32 hook
  tests: 91/91 steps, 179 passed, one skipped, unchanged; all ten moved test
  names contain `Win32` and remain within the filter
  (`keyboard-win32-tests.log`).
- `test-windows-window-state.ps1 -TestCommandPalette` passed: text, Enter and
  command execution reached the shell, IME process Enter/Backspace were
  suppressed, the palette suppressed IME process Enter, function-key bindings
  drove splits/windows, and the process exited 0 without forced termination
  (`window-state-20261015-124426-277-75bc4ae9`).
- Parity passed, including search text entry, Unicode matches and input after
  search, exit 0 (`parity-20261015-124432-973.png`, inspected). The four
  modal-action cases, which use key bindings, passed with exit 0 and no forced
  termination (`modal-actions-20261015-124441-149`). No test processes
  remained (process query from the session; its output was not saved).
- Tested executable SHA-256
  `D626AA3A99243A6741C6623B915D26049B12ADB110FE6E36A03E6413B6825B16`.
- The checks above post synthetic messages. The owner then operated the same
  executable with the physical keyboard and the Microsoft Japanese IME in a
  dedicated key recorder (`zig-out/test-fixtures/keyboard-manual/`,
  `keys-25620.jsonl`, `session-20261015-125759.json`). IME conversion and
  commit of `日本語` produced UTF-8 `E697A5E69CACE8AA9E`, and the committing
  Enter did not submit the line. On the US layout, `Hello, World!` and
  `{}[]"@` arrived as typed; the four arrow keys arrived as arrow keys; Ctrl+C
  arrived as `C` with Control (U+0003) without ending the shell. The process
  exited 0 with no crash or leak markers.
- The owner found that committing only part of a composition (`にわにはにわ`,
  committing `庭には`) leaves the remaining `にわ` drawn over the committed
  text; the committed result `庭にはにわ` was correct. The composition window
  is positioned only at composition start, and the moved code is unchanged,
  but the previous executable was not run with the same steps. The cause is
  not yet confirmed. Tracked separately as
  [#48](https://github.com/fukuyori/gooztty/issues/48).
- Grouped manual acceptance has not been exercised. AltGr on the German
  layout was checked later in the final verification pass (see that entry).

### Handoff

- Continue with `Actions.zig`, then `WndProc.zig`. The WindowState additions
  (`showWindow`, `transferWindowState`, `presentSurface`,
  `toggleVisibility`) also remain.

## 2026-10-15: Window commands extraction (#12)

- Add `WindowCommands.zig` for `goto_window`, `goto_tab`, `move_tab`,
  `goto_split`, `resize_split`, `equalize_splits`, `toggle_split_zoom`, and
  tab activation (`activateWindowTab`). App action dispatch calls the module;
  CommandPalette, TabBarController and WindowLifecycle call
  `WindowCommands.activateWindowTab`. Code is moved unchanged apart from App
  helpers (`targetSurface`, `transferWindowState`, `presentSurface`) becoming
  qualified calls.
- `focusSearchPane` stays in App as the SearchBar entry point; the layout
  table assigns it to no module. `presentSurface`, `toggleVisibility`,
  `transferWindowState` and `showWindow` remain for the WindowState step.

### Verification

- Debug build: 128/128 steps (`zig-out/logs/window-commands-build.log`).
  Win32 hook tests: 91/91 steps, 179 passed, one skipped, unchanged
  (`window-commands-win32-tests.log`).
- No tracked script exercises `move_tab`, `goto_split`, `resize_split`,
  `equalize_splits` or `toggle_split_zoom`. An ad-hoc check
  (`zig-out/test-fixtures/window-commands-check.ps1`, untracked) launches a
  dedicated process with its own config and function-key bindings, posts
  key messages to the focused pane, and records visible pane widths, the
  focused pane, foreground state and the tab-bar accessible name after split
  right, `goto_split:left`, `resize_split:right,40`, `equalize_splits`,
  `toggle_split_zoom` twice, `new_tab`, `move_tab:-1` and `goto_tab:2`, then
  quits. Compared with the previous `zig-out/review-fixes-v2/bin/ghostty.exe`,
  two alternating runs of each matched at every step (widths 601/602 →
  641/562 → 601/602, zoom 1204, tab order and active tab), all exit 0
  without forced termination or crash/leak markers. Results:
  `zig-out/logs/window-commands-*-20261015-1230*.json` and `-1231*.json`.
- Retain the first comparison run: the new build recorded no focused pane
  during the split steps, so keys went to the left pane and the final focus
  differed (`window-commands-commands-20261015-123034-308.json`). Foreground
  was not recorded in that run, so its cause is not established; after
  adding foreground recording, all four runs had the window in the
  foreground and matched.
- `test-windows-window-state.ps1` passed, including `goto_window`
  navigation, multi-window close/recreate and split click focus
  (`window-state-20261015-123121-114-fc578e2e`); with `-TestCommandPalette`
  the palette checks passed (`window-state-20261015-123145-786-1c19c122`).
  Parity (including `goto_tab` cwd inheritance) and the four modal-action
  cases passed; all exits 0 without forced termination. Parity and palette
  captures inspected. No test processes remained (process query from the session; its output was not saved).
- Tested executable SHA-256
  `3A6FDC1B53FBBB93ECB60EB1D607A71ED3531DB663E37114669AA482F5F586AE`.
- Not exercised: command palette jump to another tab, physical input, and
  grouped manual acceptance.

### Handoff

- Continue with `Keyboard.zig`. The WindowState additions (`showWindow`,
  `transferWindowState`, `presentSurface`, `toggleVisibility`) also remain.

## 2026-10-15: Window lifecycle extraction (#12)

- Add `WindowLifecycle.zig` for window, tab, and split creation, core
  surface initialization and its rollback, `WM_CLOSE_SURFACE` close requests,
  surface/tab/window/all-window closure and confirmation, tab and window
  removal, and shutdown window teardown (`destroyAll`, called from
  `App.terminate` at the same point as the former inline loop). The close-tab
  mode test moves with `tabSelectedForClose` and is registered in
  `src/apprt/win32.zig`.
- App keeps `requestSurfaceClose` as the apprt entry point used by Surface and
  DeferredActions, and forwards to the module. Action dispatch, IPC request
  processing, the window procedure, ConfigActions (editor window) and
  TabBarController (tab close/new) call the module directly. Code is moved
  unchanged apart from `self.` calls becoming module calls.
- `showWindow` (the startup show), `transferWindowState`, `presentSurface`,
  `toggleVisibility` and `activateWindowTab` stay in App. The layout table
  assigns the first four to `WindowState.zig` and the last to
  `WindowCommands.zig`; they move in those steps.

### Verification

- Debug build: 128/128 steps (`zig-out/logs/window-lifecycle-build.log`,
  written by a rerun with `--summary all` because the first silent build left
  no log; the executable hash was unchanged). Win32
  hook tests: 91/91 steps, 179 passed, one skipped — the same count as before
  the move (`window-lifecycle-win32-tests.log`).
- `test-windows-window-state.ps1 -Executable zig-out\bin\ghostty.exe` passed,
  including multi-window create/close/recreate/close-all, splits, input, IME
  process keys and exit 0 without forced termination
  (`window-state-20261015-122011-569-0ae695bf`). A first run without
  `-Executable` exercised the default `zig-out\release` executable and is not
  evidence for this change.
- `test-windows-modal-actions.ps1`: RenameShellExit, CloseTabIndexShift,
  CloseAllShellExit and QuitShellExit passed, all exit 0 without forced
  termination (`modal-actions-20261015-122022-055`).
- `test-windows-config-diagnostics.ps1`: all eight cases passed, exit 0
  without forced termination.
- `test-windows-parity.ps1 -Executable zig-out\bin\ghostty.exe`: search,
  resize, input, mouse shape and window/tab/split cwd inheritance passed, exit
  0 (`parity-20261015-122100-930.png`).
- IPC `+new-tab` against a dedicated Debug instance, compared with the
  previous `zig-out/review-fixes-v2/bin/ghostty.exe`: both created the tab
  with client exit 0 and reported the fallback window, both logged
  `IPC client failed after response: error.OverlappedIoFailed` on the server,
  and both showed `Close Terminal?` on WM_CLOSE. The behavior is identical; the
  warning predates this change. Both test servers were ended by their own PID
  after the dialog check. Logs: `zig-out/logs/window-lifecycle-ipc-*`.
- No test processes from `zig-out` remained (process query from the session; its output was not saved). Tested executable SHA-256
  `BC13A3462FEC07D1CC87DD366BF095D0874AD3831FE53395E4A2CD0A7E86689A`.
- Not exercised: physical input, injected creation failures (rollback
  paths, tracked as [#49](https://github.com/fukuyori/gooztty/issues/49)),
  and grouped manual acceptance.

### Handoff

- Continue with `WindowCommands.zig` (navigation, reordering,
  resize/equalize/zoom, tab activation).

## 2026-10-14: Review fixes for modal lifetime and accessibility

- Investigate the Claude Code review against the working tree. The old
  terminal child HWND had no accessible name: Computer Use reported the
  focused element as only `ウィンドウ`, while the parent and tab had titles.
  This is a confirmed name omission, not proof of the cause of every Narrator
  announcement. Do not treat the initial review's speech-cause claim as proven.
- Reproduce a separate lifetime failure: open tab rename with F4, then let
  that terminal's probe shell exit through a marker file. The pre-fix binary
  crashed with a segmentation fault and exit 3. The corrected binary exited 0
  on the same native-input sequence. The tracked synthetic regression also
  reproduces baseline exit 3 (`modal-actions-20261014-193012-767.json`).
- Add `DeferredActions.zig`. Close confirmations, rename and file-drop
  dialogs run only from the outer App loop. Requests own text and close
  selections, using core surface IDs instead of retained pointers or tab
  indexes. Resolve live targets again after a modal loop; discard pending
  owned requests at quit. Confirmation-free closure still posts immediately
  so shells and owners can close inside other modal loops.
- Name terminal child HWNDs, synchronize effective shell/tab titles (including
  background panes), and suppress redundant child-name updates. Mouse drag
  reorder now synchronizes accessible names and sends REORDER; new-tab and
  combined reorder/selection notifications put REORDER first.
- Keep the intentional config-diagnostic owner-discard policy unchanged.
  Correct the summary documents to include the owner's failed title-speech
  check separately from earlier recap observations. Clarify the rebranding
  plan's original decision dates versus the 2026-10-13 Gooztty spelling.

### Verification

- Final Debug build: 128/128 steps; Win32 hook tests: 179 passed, one skipped
  (91/91 steps). Logs: `zig-out/logs/review-fixes-build-v2.log` and
  `review-fixes-win32-tests-v2.log`.
- `scripts/test-windows-modal-actions.ps1` covers rename/shell exit,
  close-target identity after an earlier tab exits during confirmation,
  close-all/shell exit and quit/shell exit. All four pass on the corrected
  binary; all exit 0 without forced termination. These are synthetic-message
  checks, separate from the native-input checks below. Final result:
  `zig-out/logs/modal-actions-20261014-193150-681.json`.
- Existing config-diagnostic scenarios: eight passed
  (`config-diagnostics-20261014-192433-593.json`). Normal window-state
  regression passed (`window-state-20261014-192511-025-c48b073f`), including
  input, IME process keys, splits, reload, multi-window and normal exit.
  These monitor observations all reported 96 DPI; they are not a new mixed-DPI
  acceptance result. File-drop fixtures passed PowerShell, cmd and unsupported
  shell cases (`file-drop-20261014-193015-482.json`), including quoting,
  Unicode, target pane, no automatic Enter, and warnings. Captures inspected.
- Native Computer Use key/pointer checks: three tabs, drag active third tab
  into second position, open its close confirmation, exit the first probe
  shell, then accept. Only the originally selected terminal closed; the other
  terminal remained. The reordered accessible name said `Active tab 2` and
  matched visible order. Renaming the survivor updated the tab, parent and
  focused terminal name. Reopening rename and exiting its shell ended with
  code 0. No dedicated Ghostty processes remained after successful runs.
- Name evidence and manual exit records are under
  `zig-out/test-fixtures/review-fixes/`: `baseline-accessibility.json`,
  `fixed-accessibility.json`, `new-tab-name.json`,
  `reorder-accessibility.json`, `close-selection-after-exit.json`,
  `renamed-focus-name.json`, and `selection-fixed-exit.json`.
  Computer Use screenshots were inspected. The tool could not target cached
  dialog element indexes; refreshed screenshot-based clicks worked.
- Retain intermediate failures: the first implementation delayed even
  confirmation-free closure, preventing owner closure inside config dialogs.
  That run was interrupted and corrected; its prefix is
  `config-diagnostics-20261014-192247-726`. The first modal test fixture failed
  its visibility precondition because it launched hidden; explicitly showing
  its dedicated window fixed the fixture (`modal-actions-20261014-192932-153`).
  These are not passing final results.
- The owner confirmed post-fix Narrator title speech: `一番ウインドウ` and
  `読み上げ確認ウインドウ`. When asked whether the final new-tab title was
  announced automatically after F2 without an additional action, the owner
  replied `指示された操作のみで`. Title speech and the automatic new-tab
  final-title announcement are therefore confirmed by owner report. Audio was
  not independently captured, and no separate per-step speech transcript was
  supplied. The fixture and executable identity are recorded in
  `zig-out/test-fixtures/narrator-owner-20261014-195930/session.json`.
  This does not establish tab-role/ordinal speech, broad COM lifetime/threading
  behavior, or full terminal-content accessibility.
- File-drop unsafe confirmation was hardened by target revalidation; the
  normal formatter already rejects the
  control characters that trigger unsafe paste, so that branch was not reproduced.
- Final tested executable: `zig-out/review-fixes-v2/bin/ghostty.exe`, SHA-256
  `E6AC659E43CCF3BBFDF663D0A0E2B16A08B74C01D13398771C5BC3183954EED5`.
  Verification used a dedicated Debug build; no release package was created.

### Handoff

- The changes cover FileDrop, Mouse, TabBarAccessibility, NativeWindow,
  WindowLayout, SplitDivider and TabBarController extraction, plus the modal
  lifetime and accessible-title fixes above. Verification results are recorded
  per stage below; the final build results and owner speech confirmation are
  recorded above.
- Continue with `WindowLifecycle.zig`, followed by `WindowCommands.zig`.
  Preserve deferred modal execution and stable surface-ID target validation
  while moving creation, closure and teardown out of App.

## 2026-10-14: Tab-bar controller extraction (#12)

- Add `TabBarController.zig` for paint preparation, click/double-click,
  pointer hover and tracking, drag reorder, wheel selection, viewport,
  invalidation, and the tab-bar window procedure, including accessibility
  object retrieval and posted selection. Keep drawing/geometry and their
  existing tests in TabBar; Window retains tab and pointer state.
- Update App, WindowLayout, WindowAppearance and TabTitles callers. Register
  the module in App's comptime block and the existing Win32 test imports.
  Expose App's existing newTab, closeTab and transferWindowState helpers for
  the controller; their bodies remain unchanged pending lifecycle extraction.
- Preserve selection/focus on button down, capture release before button-up
  actions, double-click rename, drag thresholds, state transfer after reorder,
  overflow wheel directions, and accessibility dispatch. App is 401 lines
  shorter than the pre-move working tree.

### Verification

- Compare the three moved source blocks after reversing function names,
  qualification and method-call syntax and ignoring indentation. Compare
  the remaining App source after reversing imports, caller qualification and
  helper visibility changes. All comparisons matched:
  `zig-out/logs/tab-bar-controller-extraction-source-comparison.log`.
- Debug build: 128/128 steps succeeded
  (`zig-out/logs/tab-bar-controller-extraction-build.log`). Formatting and
  `git diff --check` passed. No test cases or tracked test scripts were added.
- The initial extraction recorded build-only evidence. On the subsequent
  explicit test request, Win32 tests with hooks passed: 91/91 steps succeeded,
  178 passed and one skipped
  (`zig-out/logs/tab-bar-controller-extraction-win32-tests.log`).
- The unmodified window-state regression passed, including input, synthetic
  IME process keys, split focus, config reload, multiple windows, four-monitor
  layout, maximize/minimize/restore and normal exit. Evidence:
  `zig-out/logs/tab-bar-controller-extraction-window-state.json`, prefix
  `window-state-20261014-174436-192-61cae162`. All monitors used 96 DPI.
- The existing title fixture passed OSC title/override/clear, double-click
  rename with Japanese text, cancel, and title restoration across tabs.
  Dialog and renamed-window captures were inspected. Evidence:
  `zig-out/logs/tab-bar-controller-extraction-titles.json`, capture/log prefix
  `tab-titles-20261014-174447`.
- A temporary controller fixture passed 11 synthetic-message checks: plus
  creation, selection/focus, ignoring wheel input without overflow,
  mismatched close-button release, drag reorder and release, native capture
  transfer to the terminal cancelling a pending reorder, closing the intended
  tab, both overflow wheel directions, previous/next buttons, posted
  accessibility selection with invalid-index guards, and resize/viewport
  restoration. Reordered and overflow captures were inspected. Evidence:
  `zig-out/logs/tab-bar-controller-extraction-interaction.json`, prefix
  `tab-controller-20261014-174648`; fixture:
  `zig-out/test-fixtures/tab-bar-controller-extraction/check-interaction.ps1`.
- The first controller-fixture run stopped at a premature visible-child
  assertion during second-tab creation. The native child is created before
  core initialization and layout. Update the fixture to wait for the expected
  child count, one visible terminal, and synchronized accessible tab count.
  The subsequent full run passed without product-code changes. Retain the
  first failure and stderr under `tab-controller-20261014-174613`.
- Successful GUI runs exited 0 without forced termination; no dedicated test
  processes remained. Human-operated physical devices, mixed-DPI
  transitions and screen-reader/COM client behavior remain unverified. The
  posted selection check is not COM-provider or WinEvent delivery evidence.
  Grouped manual acceptance remains due.
- After reconnecting Computer Use, native SendInput checks passed for plus
  creation, tab drag reorder/selection, split-divider dragging and click focus.
  Screenshots showed the divider move from x=502 to x=645 and the active-pane
  title change. These are injected pointer/key checks, not human-device evidence.
- IME checks used individual romaji key presses, not Unicode text injection.
  Both the rename dialog and terminal showed composition and the Japanese
  candidate list. Enter committed `日本語`; in the dialog it did not submit
  the form. Clicking OK applied the Japanese tab title. The terminal recorder
  captured exactly `日本語`, UTF-8 `E697A5E69CACE8AA9E`:
  `zig-out/test-fixtures/tab-bar-controller-manual/input-15416.jsonl`.
  Screenshots were inspected in the Computer Use transcript. Run summary:
  `zig-out/logs/tab-controller-native-20261014-180554-result.json`.
- In the first native-input run, mixed-DPI movement was not attempted: SystemSettings ran but was absent
  from the tool's targetable windows; no display setting was changed. Narrator
  started, then exposed an update window and reported higher-integrity
  accessibility restrictions. Audio was not captured, so screen-reader
  acceptance was initially pending. The user subsequently confirmed audible
  reading (「読み上げされた」). Record speech output as user-confirmed;
  the spoken content, target element and per-action announcements were not
  specified, so detailed screen-reader acceptance remains open.
  A close-button attempt while Narrator was active
  did not close the tab; this is inconclusive, not a controller failure verdict.
  Narrator cleanup was denied access and its normal exit chord did not stop it;
  manual exit is required. The dedicated Ghostty exited normally with code 0
  and no remaining recorder processes (`zig-out/logs/tab-controller-native-exit.json`).
- A subsequent run used the owner's existing display 1 (100%, 2560x1440)
  and display 2 (125%, 1920x1080), with no display-setting changes. Computer
  Use title-bar drags moved the same dedicated Ghostty to display 2 and back.
  Read-only `GetDpiForWindow` observations measured 120 DPI on display 2 and
  96 DPI after return. At 125%, divider dragging, pane focus, direct `1`/Enter
  input and plus-button tab creation passed. After return, the two tabs,
  adjusted split ratio and recorded input remained visible. Screenshots were
  inspected; intermediate cross-monitor captures were clipped by the tool.
  Evidence: `zig-out/logs/dpi-reader-observations.jsonl`,
  `zig-out/test-fixtures/tab-bar-controller-manual/input-23740.jsonl`, and
  `zig-out/logs/dpi-reader-20261014-182336-result.json`.
  A separate `type_text` attempt recorded `v` instead of the requested string;
  it is not counted as a passing text-entry test. Direct key input passed.
- With Narrator running, exercise rename to `1`, Tab navigation through
  OK/Cancel/edit, selection of `Ghostty input check 12820`, addition of
  `Ghostty input check 25820` and closure back to `Ghostty input check 12820`.
  Visual and accessibility-tree state matched these operations; the close
  button worked in this run. Spoken content initially awaited speech-recap review.
  Both Caps Lock+Alt+X and Insert+Alt+X through Computer Use failed to open
  recap; the first sent `x` to the recorder. The dedicated window and Narrator
  were left open for the user's physical recap shortcut and subsequent review.
- After the user opened speech recap, replay and compare actual Narrator
  history with the dedicated application's visible state. Selecting tab `1`
  produced `1 ウィンドウ`. The rename dialog announced `Change Tab Title`,
  the edit label and value `1`; Tab navigation announced `OK, ボタン`,
  `Cancel, ボタン`, and the edit value `2`. Commit produced `2 ウィンドウ`.
  Closing the newly added tab returned to the existing tab and announced
  `Ghostty input check 12820 ウィンドウ`. These scoped checks passed.
- New-tab announcement has a finding: creation announced `Ghostty ウィンドウ`,
  but after the shell changed its title to `Ghostty input check 39848`, that
  updated title was absent from speech recap, including a later observation.
  Record this as an observed missing automatic updated-title announcement;
  its cause and required behavior are not established. Tab selection/rename
  were announced as window titles; tab role, ordinal and explicit selected
  state were not confirmed in speech. This is not blanket screen-reader or
  COM/WinEvent acceptance. No product fix was made in this test task.
  Speech-recap screenshots were inspected in the tool transcript, and the
  observed phrases are in `zig-out/logs/dpi-reader-20261014-182336-result.json`.
  The dedicated Ghostty exited 0 without forced termination
  (`zig-out/logs/dpi-reader-exit.json`).
- In the subsequent owner-operated new-tab check, the user reported only
  `ウインドウ` being spoken. The owner did not hear the title. Keep this
  separate from the earlier automated recap observation (`Ghostty ウィンドウ`):
  both runs lacked an announcement of the final new-tab title. The requested
  owner check is complete with a failed title-announcement result; the cause
  remains uninvestigated and no product fix has been made. Dedicated process
  28584 was launched for this check; evidence is in
  `zig-out/test-fixtures/tab-bar-controller-manual/owner-session.json` and
  `zig-out/logs/reader-owner-check-20261014-185519-result.json`.
- Built `zig-out/bin/ghostty.exe`, working tree based on `61010d533`, SHA-256:
  `CA55637745D3C2F924F4C47213550EB2D8EFEF85AE05FEF4B302E0B3B9660B9E`.
  Earlier extractions remain in the working tree; pre-move snapshots are
  under `zig-out/test-fixtures/tab-bar-controller-extraction/`.

## 2026-10-14: Split divider extraction (#12)

- Add `SplitDivider.zig` for divider placement, gap sizing, painting/colors,
  invalidation, hit testing, drag/capture, cursor, and the divider window
  procedure. Window retains geometry and drag state. Update App,
  WindowLayout and WindowAppearance callers; move the existing DPI and
  high-contrast thickness test and register the module in Win32 tests.
- Preserve divider handling before terminal mouse input, minimum pane size,
  capture reset before tab switches and pane teardown, and layout order.
  Six extracted source blocks, including the existing test, compare equal
  after helper naming/visibility normalization:
  `zig-out/logs/split-divider-extraction-source-comparison.log`.

### Verification

- Debug build: 128/128 steps succeeded
  (`zig-out/logs/split-divider-extraction-build.log`). Win32 tests with hooks:
  91/91 steps succeeded, 178 passed and one skipped
  (`zig-out/logs/split-divider-extraction-win32-tests.log`).
- Unmodified window-state regression passed: initial divider placement,
  split click-to-focus, four-monitor layout, maximize/minimize/restore,
  config reload, multiple windows, and clean exit. Evidence:
  `zig-out/logs/split-divider-extraction-window-state.json`, log prefix
  `window-state-20261014-161131-712-9fe0c34b`.
- Reuse the temporary visible-window fixture from the layout extraction,
  including its explicit show/raise of the separate history window. Overlay
  search/wheel tracking, pane independence, resize, scrollbar drag, pane
  close during scrollbar drag, and history-boundary checks passed. Evidence:
  `zig-out/logs/split-divider-extraction-overlay-scrollbar.json`, prefix
  `window-state-20261014-161156-696-c8a053a2`. The split capture was inspected;
  the divider and both panes were visible. These drag checks exercise the
  scrollbar, not the split divider.
- Main/history exits were 0 without forced termination; no dedicated test
  processes remained. Formatting and `git diff --check` passed. All four
  monitor layouts used 96 DPI. Physical divider dragging, divider capture
  loss, mixed-DPI transitions, and grouped manual acceptance remain due.
  No tracked test scripts or test cases were added.
- Tested `zig-out/bin/ghostty.exe`, working tree based on `61010d533`, SHA-256:
  `D94799905377405559251316B9CFFF6E4434C9D46552F16A0BCAC0B74AF7BB78`.
  Earlier extractions remain in the working tree; pre-move snapshots are
  under `zig-out/test-fixtures/split-divider-extraction/`.

## 2026-10-14: Window layout extraction (#12)

- Add `WindowLayout.zig` for tab-bar, search, pane and scrollbar placement,
  tab-bar visibility policy, content bounds, DPI lookup/decoding, and native
  size/move/DPI handlers. Move the two existing visibility/DPI tests and
  register the module in Win32 tests and App's comptime block. Update App,
  ConfigActions, SearchBar, WindowAppearance and WindowState callers.
- Divider layout/gap and tab-bar viewport helpers remain in App, exposed for
  this module until their controllers are split. Preserve child visibility,
  search-space reservation, scrollbar placement, inactive-pane hiding,
  divider layout last, per-surface DPI callback order, and suggested-rectangle
  application. Source comparison confirms the moved functions, tests, and
  three message-handler bodies are unchanged after qualification/indentation:
  `zig-out/logs/window-layout-extraction-source-comparison.log`.

### Verification

- Debug build: 128/128 steps succeeded
  (`zig-out/logs/window-layout-extraction-build.log`). Win32 tests with hooks:
  91/91 steps succeeded, 178 passed and one skipped
  (`zig-out/logs/window-layout-extraction-win32-tests.log`).
- Unmodified window-state regression passed with exit 0 and no forced
  termination (`zig-out/logs/window-layout-extraction-window-state.json`).
  The four monitored layouts all used 96 DPI; this is not mixed-DPI evidence.
- Two initial parity runs stopped at `typing hides pointer`. The first
  diagnostic recorded the pointer over `MozillaWindowClass`; the second
  recorded it over the expected surface with visibility flag 1. Their logs
  and captures use prefixes `parity-20261014-155805-009` and
  `parity-20261014-155854-681`. Earlier search, eight resize cycles, and exact
  input-after-search checks had completed, but later pane/cwd checks had not.
- Compare against the cached pre-layout executable (SHA-256
  `BE1C8DA7DAA722BF940972F3673D24FE5EE9C16E7780879A32D2D4017260EEB8`),
  copied beside the same runtime dependencies as `ghostty-layout-baseline.exe`.
  The unchanged full parity script subsequently passed both baseline and
  current binaries, exit 0, with cwd inheritance enabled. Evidence:
  `zig-out/logs/window-layout-extraction-parity-baseline.log` and
  `zig-out/logs/window-layout-extraction-parity-final.log`; current result:
  `zig-out/logs/parity-20261014-160246-677.json`. Its search capture was
  inspected. The two earlier cursor failures are not treated as root-caused
  or fixed by this extraction.
- The existing visible-window overlay fixture initially failed to locate the
  reached-history-limit thumb in its separate history window (log prefix
  `window-state-20261014-160107-088-b8ce3eee`). A temporary copy also explicitly
  shows and raises that dedicated history window. The complete rerun passed
  search/wheel position tracking, pane independence, resize, drag, pane close
  during drag, and history-boundary checks. Main/history exits were 0 without
  forced termination; the split capture was inspected. Evidence:
  `zig-out/logs/window-layout-extraction-overlay-scrollbar-final.json`, prefix
  `window-state-20261014-160402-070-5e25ad72`; temporary fixture:
  `zig-out/test-fixtures/window-layout-extraction/window-state-visible.ps1`.
- Observed initial failure diagnostics are retained in
  `zig-out/logs/window-layout-extraction-initial-failures.json`. Tracked test
  scripts are unchanged. No dedicated processes remained; formatting and
  `git diff --check` passed. Physical input, mixed-DPI monitor transitions,
  and grouped manual acceptance remain due.
- Tested `zig-out/bin/ghostty.exe`, working tree based on `61010d533`, SHA-256:
  `A4379F34F8EDAD8EA13DDC9185C8661E0DC2246EDEA14F79F5C7BFB6B5D0FA3F`.
  Previous extractions remain in the working tree; pre-move snapshots are
  under `zig-out/test-fixtures/window-layout-extraction/`.

## 2026-10-14: Native window extraction (#12)

- Add `NativeWindow.zig` for the four class registrations, large/small icon
  loading and fallback, creation styles, and parent/surface/tab-bar/divider/
  message-only HWND creation. App passes its existing window procedures
  through a `Procedures` value; the new module does not import App.
- App retains userdata assignment, Window/Surface initialization and ownership,
  optional tab-bar/wakeup fallbacks, and cleanup ordering. Its existing native
  fullscreen/rendering integration test calls the new creation helper. Move
  the existing D3D11 extended-style and icon-resource fallback tests into the
  new module and register it in the Win32 test imports and App's comptime block.
- Source comparison against the pre-move working tree confirms unchanged
  registration, icon, style, HWND creation, and test bodies after naming,
  visibility, and explicit procedure-parameter normalization. The message-only
  creation body is unchanged, with userdata still attached immediately by App.
  Evidence: `zig-out/logs/native-window-extraction-source-comparison.log`;
  baseline: `zig-out/test-fixtures/native-window-extraction/App.before.zig`.

### Verification

- Debug build: 128/128 steps succeeded
  (`zig-out/logs/native-window-extraction-build.log`). Win32 tests with hooks:
  91/91 steps succeeded, 178 passed and one skipped
  (`zig-out/logs/native-window-extraction-win32-tests.log`).
- Unmodified window-state regression passed: class icons, native styles,
  initial grid and input, split focus, tab-bar/divider layout on four monitors,
  multiple windows, config reload, maximize/minimize/restore and clean exit.
  Evidence: `zig-out/logs/native-window-extraction-window-state.json`.
- Existing title fixture passed unchanged, including double-click rename,
  Japanese text, override/clear/cancel, and tab switching; the renamed-window
  capture was inspected. Evidence: `zig-out/logs/native-window-extraction-titles.json`,
  with capture/log prefix `tab-titles-20261014-155050`.
- All eight configuration-diagnostic lifecycle cases passed, including queued
  requests, owner/shell closure, another surviving window, and reload from a
  palette. The palette-reload diagnostic capture was inspected. Evidence:
  `zig-out/logs/native-window-extraction-config-diagnostics.json`, with
  capture/log prefix `config-diagnostics-20261014-155111-004`.
- All successful GUI processes exited 0 without forced termination; no
  dedicated test processes remained. Formatting and `git diff --check` passed.
  These are D3D11 Debug checks with synthetic input. OpenGL runtime, injected
  HWND/class-registration failures, physical shell/input behavior, and grouped
  manual acceptance were not exercised.
- Tested `zig-out/bin/ghostty.exe`, working tree based on `61010d533`, SHA-256:
  `BE1C8DA7DAA722BF940972F3673D24FE5EE9C16E7780879A32D2D4017260EEB8`.
  FileDrop, Mouse, and TabBarAccessibility extractions remain in the working tree.

## 2026-10-14: Tab accessibility extraction (#12)

- Move six App-side helpers into `TabBarAccessibility.zig`: accessible-name
  formatting and synchronization, list/child WinEvent notification, provider
  lookup, and window detachment. Move the name-format test and shared event
  identifiers too. App and TabTitles call the module directly; register it
  in the Win32 test imports and App's comptime block.
- Keep provider creation at the window-creation call site and `WM_GETOBJECT`
  and posted selection dispatch in App. Existing COM methods are unchanged.
  Name/selection/reorder notification order, child IDs, title fallback,
  allocator cleanup, and detachment before window/surface destruction are
  preserved. Source comparison against the saved pre-move working tree
  confirms the six functions and moved test are unchanged after naming,
  type qualification, and visibility normalization:
  `zig-out/logs/tab-accessibility-extraction-source-comparison.log`.

### Verification

- Debug build: 128/128 steps succeeded
  (`zig-out/logs/tab-accessibility-extraction-build.log`). Win32 tests with
  hooks: 91/91 steps succeeded, 178 passed and one skipped
  (`zig-out/logs/tab-accessibility-extraction-win32-tests.log`).
- Unmodified window-state regression passed, including input, synthetic IME
  process keys, split focus, monitor/layout checks and window lifecycle:
  `zig-out/logs/tab-accessibility-extraction-window-state.json`.
- The existing `zig-out/test-fixtures/tab-titles-split/check.ps1` passed
  unchanged: OSC title updates, setting/clearing overrides, override retention,
  Japanese rename, cancel, and tab switching. It checks the window title and
  tab-bar HWND text used as the accessible name. The dialog and renamed-window
  captures were inspected. Evidence:
  `zig-out/logs/tab-accessibility-extraction-titles.json`, with capture/log
  prefix `tab-titles-20261014-154213`.
- Both GUI runs exited 0 without forced termination and left no dedicated
  test processes. Formatting and `git diff --check` passed. This run does
  not establish screen-reader acceptance, WinEvent delivery to a client,
  or retained COM-reference behavior after window closure; those were not
  exercised. Grouped manual and screen-reader checks remain due.
- Tested `zig-out/bin/ghostty.exe`, working tree based on `61010d533`, SHA-256:
  `DC84CA5431160C6EA61130C77FCA238AB62F543283928F306307BC4D8729DB1B`.
  The preceding FileDrop and Mouse extractions remain in the working tree;
  pre-move snapshots are under `zig-out/test-fixtures/tab-accessibility-extraction/`.

## 2026-10-14: Terminal mouse extraction (#12)

- Move terminal button decoding and delivery, coordinate helpers, mouse-leave
  tracking, cursor-position callbacks, capture release, and vertical/horizontal
  wheel handling into the existing `Mouse.zig`. Move cursor shape/visibility
  actions and the three existing unit tests too; register Mouse in the Win32
  test imports and App's comptime block.
- App retains window-procedure dispatch and divider arbitration in their
  existing order. Shared keyboard/mouse modifier collection stays in App as
  `pub fn getModifiers`. The focus-before-capture sequence, button bitmask,
  right-release menu, no surface access after the modal menu, fractional
  vertical scrolling, and accumulated horizontal ticks are unchanged.
- Source comparison against the saved pre-move working tree confirms the
  moved bodies and action bodies are unchanged after module qualification
  and visibility changes. Evidence: `zig-out/logs/mouse-extraction-source-comparison.log`;
  baseline: `zig-out/test-fixtures/mouse-extraction/App.before.zig`. The preceding
  FileDrop extraction remains in the same working tree.

### Verification

- Debug build: 128/128 steps succeeded (`zig-out/logs/mouse-extraction-build.log`).
  Win32 tests with hooks: 91/91 steps succeeded, 178 passed and one skipped
  (`zig-out/logs/mouse-extraction-win32-tests.log`).
- Unmodified window-state regression passed, including input, synthetic IME
  process keys, split click-to-focus, monitor/layout and lifecycle checks:
  `zig-out/logs/mouse-extraction-window-state.json`. Exit 0, no forced termination.
- Unmodified parity regression passed with cwd inheritance enabled, including
  cursor shape/visibility and input after search; its search capture was
  inspected. Evidence: `zig-out/logs/mouse-extraction-parity.json` and
  `zig-out/logs/parity-20261014-153132-567.png`.
- The first context-menu run stopped before clicking because another window
  obscured the target; the failure capture confirms the obstruction
  (`zig-out/logs/blank-context-20261014-153145-501-failure.png`). A temporary
  copy raises only the dedicated test window. All blank-row, word-selection,
  drag-selection, and selection-preservation checks then passed through
  SendInput; the existing-selection/menu capture was inspected. Evidence:
  `zig-out/logs/mouse-extraction-context-menu-visible.json`, with screenshot
  prefix `blank-context-20261014-153216-127`.
- A temporary window-state copy explicitly shows and raises its dedicated
  window for the overlay-scrollbar pixel checks. Vertical wheel position,
  reveal/hide, reload, drag, pane independence, and pane closure during a
  scrollbar drag passed. The split capture was inspected. Evidence:
  `zig-out/logs/mouse-extraction-overlay-scrollbar.json`, with log/capture
  prefix `window-state-20261014-153245-501-ab99cd1a`.
- Temporary copies are under `zig-out/test-fixtures/mouse-extraction/`;
  tracked test scripts are unchanged. Successful GUI runs exited 0, with
  no dedicated test processes remaining. Formatting and `git diff --check`
  passed. Horizontal partial ticks and extra-button decoding are unit-test
  evidence; physical mouse/IME, terminal capture-loss acceptance, and grouped
  manual checks remain due.
- Tested `zig-out/bin/ghostty.exe`, working tree based on `61010d533`, SHA-256:
  `47FF4712AB5CE1394700A3735BAF7D42FCB632129136D30942F0109D6D6FACD7`.

## 2026-10-14: Native file-drop extraction (#12)

- Move `handleFileDrop` and `showFileDropWarning` from App into the existing
  `FileDrop.zig` as `handleDrop` and `showWarning`. App's window procedure
  retains the target-HWND guard, error logging/message selection, and the
  deferred `DragFinish`. Startup shell classification stays at its existing
  call site. Register FileDrop in the Win32 test imports and App's comptime
  block; its existing quoting and shell-classification tests are unchanged.
- Source comparison against `61010d533` confirms both function bodies are
  unchanged after module qualification and whitespace normalization. The
  arena, UTF-16 conversion, formatting, paste safety check, confirmation,
  warning text allocation, and cleanup ordering are preserved.

### Verification

- Debug build: 128/128 steps succeeded
  (`zig-out/logs/file-drop-extraction-build.log`). Win32 tests with hooks:
  91/91 steps succeeded, 178 passed and one skipped
  (`zig-out/logs/file-drop-extraction-win32-tests.log`). The `file drop`
  filtered run passed 78/78 tests
  (`zig-out/logs/file-drop-extraction-unit-tests.log`).
- The unmodified window-state regression passed with exit 0 and no forced
  termination (`zig-out/logs/file-drop-extraction-window-state.json`), with
  underlying logs prefixed `window-state-20261014-152346-801-4d48c359`.
- A dedicated native-message fixture posts UTF-16 `HDROP` payloads to child
  panes, transferring ownership only after a successful post. PowerShell
  and cmd startup configurations produced exact quoted text for multiple
  paths containing Japanese, spaces, apostrophes, ampersands, and parentheses.
  The two panes received only their own payloads, with no automatic Enter.
  Rejected control characters produced no input; cmd `%` and `!` paths and
  an unsupported startup executable displayed their expected warnings.
- The receiver records `Console.ReadLine` text; cmd mode starts that recorder
  through cmd. This verifies the shell-classified formatting and delivered
  text, not a fresh shell argument-parsing acceptance test. The fixture uses
  synthetic drops, not Explorer or a physical pointer. Unsafe-paste
  confirmation and closing an owner while a warning is open were not exercised.
- Initial native checks passed but their hidden main-window captures showed
  the desktop. The fixture now explicitly shows the dedicated main window
  and raises it for capture. The final run passed all three startup modes,
  each exiting 0 without forced termination:
  `zig-out/logs/file-drop-20261014-152441-862.json`. PowerShell/cmd pane
  captures and rejection-dialog captures were inspected. Earlier run:
  `zig-out/logs/file-drop-20261014-152357-055.json`.
- Fixture: `zig-out/test-fixtures/file-drop-extraction/run.ps1`, with its
  native helper and reader beside it. No dedicated Ghostty processes remained.
  Formatting and `git diff --check` passed. Grouped manual Explorer/drop and
  release acceptance remain due.
- Tested `zig-out/bin/ghostty.exe`, working tree based on `61010d533`, SHA-256:
  `0904002394CCF9E576529982E6AD70C6DD69648BC50EEE6F67A2E9CB251FA1C5`.

## 2026-10-14: Command-palette App-side extraction (#12)

- Move the toggle action's posted request and `showCommandPalette` into
  `CommandPalette.requestShow` and `CommandPalette.showForSurface`.
  The module owns the unchanged `WM_USER + 5` message constant; App's
  window procedure forwards that message to it. App retains the palette
  owner field and the surface/window models.
- Preserve the single-palette guard, action/title snapshots, source ownership
  and core ID checks after the modal loop, focus restoration, and the jump
  ownership/ID check before activation. Make App's existing tab-activation
  and surface-presentation helpers public for the moved code. Source
  comparison against `2471c0c19` confirms both extracted bodies are unchanged
  after qualification, parameter naming, and whitespace normalization.
- Register the existing palette module/test in the Win32 test imports and
  App's comptime block. No shared-core or dialog-control behavior changes.

### Verification

- Debug build: 128/128 steps succeeded
  (`zig-out/logs/palette-extraction-build.log`). Win32 tests with hooks:
  91/91 steps succeeded, 178 passed and one skipped
  (`zig-out/logs/palette-extraction-win32-tests.log`). The `palette query`
  filtered run succeeded with 77/77 tests
  (`zig-out/logs/palette-extraction-query-tests.log`).
- The unmodified window-state script with `-TestCommandPalette` passed:
  76 entries, arrow selection, dismissal/focus restoration, synthetic IME
  process-Enter suppression, snapshot retention during config reload, and
  owner closure with another surviving window. Exit 0, no forced termination.
  Summary: `zig-out/logs/palette-extraction-window-state.json`; underlying
  logs use `window-state-20261014-151604-398-d7db11c0`. Its palette capture
  was partly obscured by another window; use the unobscured capture below.
- The `PaletteReloadClose` diagnostic regression passed with exit 0 and no
  forced termination (`zig-out/logs/palette-extraction-diagnostics.json`),
  retaining deferred diagnostics when reload happens inside the modal loop.
- A dedicated action check passed duplicate-open suppression, filtered
  command execution creating a tab, a jump back to the original tab,
  ignoring a snapshot jump after its target closed, reopening the palette,
  and a selected close-source action. Exit 0, no forced termination.
  Summary and inspected capture:
  `zig-out/logs/palette-actions-20261014-151709-225.json` and `.png`.
  The retained fixture is `zig-out/test-fixtures/palette-extraction/actions.ps1`.
- Earlier fixture attempts assumed labels omitted shortcut suffixes and
  split panes had distinct palette labels. The existing UI includes the
  shortcut and uses the tab title for each split. The check now accepts the
  shortcut suffix and creates separate tabs for distinct jump labels. Those
  fixture failures exited 0 during cleanup; no product fix was required.
- No dedicated Ghostty process remained. Formatting and `git diff --check`
  passed. These are controlled Debug checks using synthetic input; physical
  keyboard/IME and grouped manual checks remain due.
- Tested `zig-out/bin/ghostty.exe`, working tree based on `2471c0c19`, SHA-256:
  `60F731360CC5B819C06B6FE670A4C3E58B0F6E126F460F2F1D3BEDFCCF0E9E96`.

## 2026-10-14: Parity fixture key releases and full regression

- Apply the diagnosed fixture correction to `scripts/test-windows-parity.ps1`:
  pair every synthetic `WM_CHAR` with a `WM_KEYUP`, mapping the virtual key
  with the target thread's keyboard layout. Check message-posting failures.
  No character delay is added. The post-search marker now checks the exact
  repeated-character payload `ok::All-ghostty-aaa-bbbb-1111`.
- Keep the .NET diagnosis separate: the fixture avoids coalesced key-down
  records for synthetic typing; it does not change the managed reader or
  Ghostty's product input code. Physical auto-repeat and IME remain outside
  this automated check.
- Both initial full runs passed, with cwd inheritance enabled and disabled
  (`parity-20261014-150555-733` and `parity-20261014-150612-089` under
  `zig-out/logs`). Their captures were partly covered by another window.
  The script now makes only its dedicated window topmost during capture,
  without activation, and removes topmost status in `finally`.
- Final full runs both passed, exit 0, without forced termination:
  - Inheritance enabled: `zig-out/logs/parity-20261014-150656-413.json`.
  - Inheritance disabled: `zig-out/logs/parity-20261014-150710-788.json`.
  - Copies: `zig-out/logs/parity-keyup-enabled.json` and
    `zig-out/logs/parity-keyup-disabled.json`.
- The full checks include search navigation, Unicode, empty/no-match queries,
  refocus/reopen, eight resize cycles, exact post-search terminal input,
  cursor shape and hide/restore, tab/split search isolation and close, and
  cwd behavior for new windows/tabs/splits. Both final PNGs were inspected:
  the search controls and highlighted matches are unobscured. No dedicated
  Ghostty process remained; the existing installed instance was preserved.
- PowerShell parsing and `git diff --check` passed. No executable rebuild was
  needed for this script-only follow-up. Tests used the prior SearchBar
  extraction's Debug executable, SHA-256
  `8691C466EDE7DDB65E3B14C02C6C1926BF5C8C4CA9D39FA0B3D62D615322C5E0`.
  The build/Win32/window-state results for that executable are below. This
  completes the automated parity checks for the extraction; grouped physical
  input/IME and release acceptance remain separate.

## 2026-10-14: Synthetic-input duplication diagnosis

- Environment: PowerShell 7.6.6, .NET 10.0.12; the same Debug executable
  used for the SearchBar extraction below. No search bar is needed for the
  minimal reproduction. The fixture sends a known string as rapid `WM_CHAR`
  messages, then lets the child consume the buffered input.
- `ReadConsoleInputW` receives the exact string when each record is expanded
  by `RepeatCount`. Adjacent identical key-down records are coalesced (for
  example, two colons become one record with count 2). `Console.ReadKey`
  returns one extra character for each coalesced run: `::` becomes `:::`,
  `All` becomes `Alll`, and `ghostty` becomes `ghosttty`.
- The .NET source confirms an off-by-one in the cached-repeat path: the
  zero-count cached event is still returned before the cache is cleared.
  See [ConsolePal.Windows.cs at v10.0.12, lines 328-401](https://github.com/dotnet/runtime/blob/v10.0.12/src/libraries/System.Console/src/System/ConsolePal.Windows.cs#L328-L401).
  A child-local `WriteConsoleInputW` injection of one colon record with count
  2 plus a sentinel also yields three colons through `Console.ReadKey`,
  without sending any Ghostty input messages. This isolates the extra
  character to the managed reader in this environment.
- The parity fixture sends character messages without key releases. A
  candidate fixture change appends a matching `WM_KEYUP` after each
  character, using the target thread's keyboard layout to map the virtual
  key. With no pacing, both raw and managed readers then return the exact
  string. This avoids the coalesced-repeat case for synthetic typing; it
  does not fix .NET or establish physical auto-repeat behavior.
- Evidence is retained under `zig-out/test-fixtures/input-duplication/`:
  `20261014-145930-857-{Raw,ReadKey}.json` (original comparison),
  `20261014-150053-066-keyup-True-{Raw,ReadKey}.json` (release-paired input),
  and `20261014-150207-376-keyup-False-InjectedReadKey.json` (direct injection).
  The reader, native declarations, and runners are in that directory.
  All completed comparisons exited 0. The first direct-injection probe
  timed out because its PowerShell value-type records were not assigned
  back to the array; the corrected probe above completed.
- The candidate change also passed the search-focused parity copy, without
  character delays: `zig-out/test-fixtures/search-actions-search-keyup.ps1`.
  See `zig-out/logs/search-actions-search-keyup.log` and its referenced JSON
  for search, resize, post-search command, tab/split isolation, and close.
  Exit was 0; no dedicated Ghostty process remained. Cursor checks were
  omitted as in the previous search-focused copy, so this is not a full
  parity pass. The tracked test script and product input code have not been
  changed by this investigation. The subsequent entry above records the
  tracked fixture correction and the completed full parity checks.

## 2026-10-14: Search-action extraction (#12)

- Move `start_search`, `end_search`, `search_total`, and `search_selected`
  handling from `App.performAction` to the existing `SearchBar.zig`.
  App forwards to `startSearch`, `endSearch`, and `updateResults`.
- Preserve lazy allocation and its failure cleanup, Surface ownership,
  start/layout/focus and stop/layout order, and result/status updates.
  A source comparison against `02a5816a3` found the three extracted bodies
  identical after module/type/parameter qualification and whitespace
  normalization. Existing native controls, message filtering, pane layout,
  focus helpers, and core search behavior are unchanged.

### Verification

- Debug build: 128/128 steps succeeded
  (`zig-out/logs/search-actions-build.log`). Win32 tests with hooks:
  91/91 steps succeeded, 178 passed and one skipped
  (`zig-out/logs/search-actions-win32-tests.log`).
- The unmodified window-state regression passed with exit 0 and no forced
  termination (`zig-out/logs/search-actions-window-state.json`).
- The unmodified parity regression reached search navigation, Unicode,
  empty/no-match queries, eight resize cycles, and Escape dismissal, then
  timed out waiting for the post-search command's output file. Run prefix:
  `zig-out/logs/parity-20261014-144805-494`. Its search capture was inspected.
- A diagnostic copy captured the failed command: repeated characters in
  synthetic terminal input caused a PowerShell ParserError. Increasing the
  timeout to 30 seconds did not resolve it. Failure capture:
  `zig-out/logs/parity-20261014-144854-660.failure.png`; cleanup exited 0.
  The saved pre-extraction recovery-hook executable reproduced the same
  failure, also exiting 0 during cleanup:
  `zig-out/logs/parity-20261014-144946-797.failure.png`. That executable's
  SHA-256 is
  `05A26A6ADDC6BDB77F21E3D22026F4481A8644D0C7B3E52C0568DF8FDD9D8CA5`.
  At this stage the cause remained unconfirmed; the subsequent diagnosis
  above isolates it to .NET's cached repeat handling.
- A temporary copy with 25 ms between synthetic characters passed the
  post-search input check, then failed the pointer-hide check. Its diagnostic
  reported the pointer over `MozillaWindowClass`, outside the test surface;
  the capture was partly obscured. See
  `zig-out/logs/search-actions-parity-paced.log`; cleanup exited 0.
- A search-focused copy retained that pacing and omitted cursor checks and
  pointer movement. Search navigation, Unicode (two matches), scrollback
  (three matches), empty/no-match queries, refocusing/reopening, eight
  resize cycles, post-search terminal input, independent tab/split queries,
  tab visibility, and closing a searching pane passed. Cwd inheritance for
  windows/tabs/splits also passed. Summary:
  `zig-out/logs/parity-20261014-145122-364.json`; the temporary script is
  `zig-out/test-fixtures/search-actions-search-check.ps1`. The dedicated
  process exited 0 without forced termination.
- These are Debug checks using synthetic input. They do not establish a
  pass for the unmodified full parity script, physical IME/input, or release
  acceptance. The rapid-input failure is investigated in the later entry
  above; grouped manual checks remain due.
- Tested `zig-out/bin/ghostty.exe`, working tree based on `02a5816a3`, SHA-256:
  `8691C466EDE7DDB65E3B14C02C6C1926BF5C8C4CA9D39FA0B3D62D615322C5E0`.

## 2026-10-14: Defer configuration diagnostics past core callbacks

- **Reproduction:** start with a valid configuration, change `font-size` to
  an invalid value, trigger `reload_config`, then close the parent window
  while its error dialog is open. No split, blur, or high-contrast operation
  is required. The normal Debug executable used for the WindowAppearance
  checks exited 3; its log shows the Surface closing before a segmentation
  fault in `Surface.endKeySequence`.
- **Cause:** `ConfigActions.reloadConfig` called `MessageBoxW` synchronously
  inside `Surface.keyCallback`. The modal loop dispatched the owner-close
  request and freed the Surface, then returned into key processing that
  still accessed it. The core treats `reload_config` as a non-closing action,
  so its usual early return for a closing binding could not protect it.
- **Fix:** queue an owned UTF-16 diagnostic snapshot and its parent HWND.
  `App.run` drains the queue outside core callbacks; a wakeup-window timer,
  following the existing ShellOpen pattern, ensures that requests queued
  in another modal loop reach the outer loop. Repeated reloads append
  requests instead of nesting message boxes. Closed owners and quit discard
  pending diagnostics; termination frees remaining text and cancels the
  timer. No Surface/core pointer is retained and shared core code is unchanged.
- The saved pre-WindowAppearance recovery-hook executable also failed the
  minimal regression with exit 3. Thus the diagnostic lifetime defect was
  present before that extraction. Its hash and run are recorded below.

### Verification

- Baseline normal Debug SHA-256:
  `60CB4D5C6C7E2489B61960EBAADC1C11D639A86E5E56B76D2DE76F2AF819FA72`.
  Reproduction summary:
  `zig-out/logs/config-diagnostics-close-20261014-142931.json`.
  The corresponding `.stderr.log` contains the crash stack.
- Saved pre-WindowAppearance Debug with hooks, SHA-256
  `05A26A6ADDC6BDB77F21E3D22026F4481A8644D0C7B3E52C0568DF8FDD9D8CA5`,
  failed `ReloadClose` with exit 3 and no forced termination. Summary:
  `zig-out/logs/config-diagnostics-20261014-143658-121.json`.
- Final Debug build: 128/128 steps succeeded
  (`zig-out/logs/config-diagnostics-build.log`). Win32 tests with hooks:
  91/91 steps succeeded, 178 passed and one skipped
  (`zig-out/logs/config-diagnostics-win32-tests.log`). Four added unit tests
  cover owned text/FIFO order, discard and reuse, invalid UTF-8, and every
  allocation failure when queuing the first diagnostic.
- Added `scripts/test-windows-config-diagnostics.ps1`. All eight scenarios
  passed: startup close, reload close, dismissal and valid reload, repeated
  reloads with distinct diagnostic snapshots, queued-owner close, owner
  close with a surviving second window, child-shell exit, and reload while
  the command palette is open. Each exited 0 with no forced termination.
  Summary: `zig-out/logs/config-diagnostics-20261014-143819-380.json` (also
  `zig-out/logs/config-diagnostics-regression.json`). Startup, reload, and
  palette-followup dialog captures with that prefix were inspected.
- During test development, posting a dialog command or assuming button ID 1
  failed to dismiss the system message box. The script now enumerates its
  single native button and posts a button click. These harness failures
  exited cleanly during cleanup; the final run above uses the corrected
  dismissal. This is separate from the baseline exit-3 product failure.
- The unmodified window-state regression also passed, exit 0 and no forced
  termination (`zig-out/logs/config-diagnostics-window-state.json`). No
  dedicated Ghostty processes remained. The regression uses synthetic
  messages and controlled shell exit; it does not establish physical-input
  or release-build acceptance.
- Final tested `zig-out/bin/ghostty.exe`, Debug working tree based on
  `44d5b1059`, SHA-256:
  `D7E4A6EBDB9973230A741A793ADA0FAFD57289C5BC9197D53B77C6607C3CFD20`.

## 2026-10-14: Window-appearance extraction (#12)

- Move background-blur policy, cleanup and fallback, high-contrast detection,
  and the setting/system-color/theme-change handler from App to
  `WindowAppearance.zig`. App and ConfigActions call the extracted entry
  points. Composition objects stay in Backdrop, and App/Window/Surface keep
  their state and teardown order.
- Expose App's existing window lookup and divider invalidation helpers for
  the extracted theme handler. Preserve its parent-window guard and refresh
  order: high-contrast state, titlebar, scrollbars, layout, tab bar, dividers.
- Move the existing blur-policy test unchanged and register the module in
  the Win32 test imports and App's comptime block.

### Verification

- Debug `zig build --summary all`: 128/128 steps succeeded. Log:
  `zig-out/logs/window-appearance-build.log`.
- Comparison against
  `zig-out/test-fixtures/window-appearance-split/App.before.zig` confirmed
  all eight extracted function bodies and the existing test body are
  unchanged. The theme handler differs only in module qualification and
  indentation. Formatting and `git diff --check` completed successfully.
- Win32 tests with hooks: 91/91 steps succeeded, 174 passed and one skipped.
  Log: `zig-out/logs/window-appearance-win32-tests.log`. The unmodified
  window-state regression passed on the normal Debug executable, exit 0,
  no forced termination. Summary:
  `zig-out/logs/window-appearance-window-state.json`.
- Dedicated fixture `zig-out/test-fixtures/window-appearance-split/check.ps1`
  uses an isolated config and a checkerboard window behind the terminal.
  Valid-config runs passed blur off, radius 12, radius 40, disable, opacity
  1, re-enable, and split-pane appearance. The larger 160-pixel checkerboard
  distinguishes the two radii visually. Its text-free sample's red-channel
  standard deviation was 33.00 without blur, 18.08 at radius 12, and 10.50
  at radius 40; the disabled sample matched the initial sample exactly.
  At opacity 1 the sample was uniformly RGB(16, 32, 48), the configured
  background. Measurements:
  `zig-out/logs/window-appearance-20261014-142442.pixels.json`.
- Setting-change, system-color-change, and theme-change messages each
  restored the configured caption color after a deliberate native-color
  change on the test window. Enabling Windows high contrast changed divider
  width from 1 to 2 pixels and changed titlebar, tab-bar, and scrollbar
  appearance; restoring it returned the divider to 1 pixel and restored the
  configured appearance. Original and final system contrast flags were both
  126; settings were not persisted to the user profile.
- Final run explicitly revealed both overlay scrollbars for capture.
  Summary: `zig-out/logs/window-appearance-20261014-142542.json`. Inspected
  split, high-contrast, and restored captures with that prefix show the
  scrollbars, tab bar, and divider. Blur/opaque captures from the preceding
  successful runs at `142322` and `142442` were also inspected. Successful
  fixture runs exited 0 without forced termination; no dedicated test
  processes remained. The Acrylic fallback was not forced; grouped manual
  checks remain due.
- Fixture corrections: DWM attribute reads for host backdrop and caption/text
  color returned `E_INVALIDARG`, so caption verification uses captured pixels.
  The pixel helper required integer promotion before RGB shifts, and divider
  lookup needed owned top-level windows rather than child-window enumeration.
  These corrections changed only the temporary fixture.
- Built executable: `zig-out/bin/ghostty.exe`, Debug working tree based on
  `b115fb108`, SHA-256
  `60CB4D5C6C7E2489B61960EBAADC1C11D639A86E5E56B76D2DE76F2AF819FA72`.

### Finding requiring investigation

- The initial fixture incorrectly used `scrollbar = always` (supported
  values are `system` and `never`). It sent repeated reloads, created a split,
  and sent `close_all_windows` while configuration diagnostics were still
  open. The run at `20261014-142221` exited 3 with a segmentation fault in
  `Surface.endKeySequence`; its stack includes nested
  `ConfigActions.showConfigDiagnostics`/`MessageBoxW` calls. Preserve
  `zig-out/logs/window-appearance-20261014-142221.stderr.log` and captures
  with that prefix as the failed-run evidence. The fixture now validates
  every configuration with `+validate-config`, uses `scrollbar = system`,
  and rejects an unexpected modal dialog before each capture.
- Correcting the fixture yielded the successful valid-config runs above;
  it does not establish that the invalid-config/modal-close crash is fixed.
  The cause and regression status were unproven at this stage. The subsequent
  investigation and diagnostic queue fix are recorded in the entry above,
  separately from this extraction.

## 2026-10-14: Recovery extraction (#12)

- Move GPU recovery scheduling and its cycle budget, power suspend/resume
  handling, and the recovery test-message IDs and handlers to `Recovery.zig`.
  App keeps action/window-message dispatch, startup hook settings, and its
  state fields; Surface keeps its counters. Expose App's existing HWND lookup
  for the extracted handlers without changing it.
- Move the power-event classification test unchanged and register the module
  in the Win32 test imports and App's comptime block. Comparison against the
  pre-extraction snapshot confirmed that function and handler bodies differ
  only in qualification, public declarations, and indentation. Preserve the
  compile-time hook gate, runtime opt-in, `DefWindowProcW` fallback, and
  parent-window-only power dispatch.
- The restructuring remains in progress; `WindowAppearance.zig` is next.

### Verification

- Normal Debug and `-Dwin32-test-hooks=true --prefix zig-out/recovery-hooks`
  builds each passed 128/128 steps. Logs: `zig-out/logs/recovery-build.log`
  and `zig-out/logs/recovery-hooks-build.log`.
- Win32 tests with hooks: 91/91 steps succeeded, 174 passed and one skipped
  (`zig-out/logs/recovery-win32-tests.log`). The unmodified window-state
  regression passed on `zig-out/bin/ghostty.exe`, exit code 0, no forced
  termination (`zig-out/logs/recovery-window-state.json`).
- The hook build passed window-state regression with `-TestGpuRecovery
  -GpuRecoveryIterations 3 -GpuRecoveryFailures 2 -TestPowerResume`: three
  GPU recoveries, terminal continuity, all three surfaces after power
  resume, and duplicate-resume suppression. Logs show the injected failures
  retrying after 100 ms and 250 ms. The temporary copy at
  `zig-out/test-fixtures/recovery-split/window-state-capture.ps1` changes
  the repository-root lookup and adds a topmost-window capture after the
  single-surface GPU/power recovery stage; its regression checks are unchanged.
  Summary: `zig-out/logs/recovery-hooks-window-state.json`; inspected capture:
  `zig-out/logs/window-state-20261014-140627-756-a68677bb.recovery.png`.
- Dedicated disabled-hook probes returned zero for both the enable probe
  and the status after a recovery request: normal build with the environment
  opt-in set to 1, and hook build with it set to 0. Summaries:
  `zig-out/logs/recovery-normal-disabled.json` and
  `zig-out/logs/recovery-hooks-disabled.json`.
- Every successful GUI run exited 0 without forced termination; no dedicated
  test processes remained. These are injected GPU failures and synthetic
  power notifications, not actual device loss or system suspend. Grouped
  manual checks remain due.
- Executables are Debug working trees based on `c4671a659` with all three
  extractions. Normal SHA-256:
  `10E73BF49F3F5AB839949142FDF800F3EC9F923A7413824B4104C26AA60B0DD1`.
  Hook-enabled SHA-256:
  `05A26A6ADDC6BDB77F21E3D22026F4481A8644D0C7B3E52C0568DF8FDD9D8CA5`.
  The hook-enabled executable is for regression use only.

## 2026-10-14: Configuration-action extraction (#12)

- Move configuration reload and update, `config_change`, startup/reload
  diagnostics, configuration editor launch, and scrollbar configuration from
  `App.zig` to `ConfigActions.zig`. App retains configuration ownership and
  dispatches to the module. Window creation, layout, and background-blur
  helpers stay in App and are exposed until their planned extraction.
- Move all four existing diagnostics and editor-command tests unchanged and
  register the module in the Win32 test imports and App's comptime block.
  Comparing the extracted bodies with the pre-extraction working-tree snapshot
  confirmed only module qualification, public entry declarations, and
  indentation changed. The preceding `TabTitles.zig` extraction is retained.
- The restructuring remains in progress; `Recovery.zig` is next.

### Verification

- Debug build: 128/128 steps succeeded
  (`zig-out/logs/config-actions-build.log`). Win32 tests with hooks: 91/91
  steps succeeded, 174 passed and one skipped
  (`zig-out/logs/config-actions-win32-tests.log`).
- Unmodified `scripts/test-windows-window-state.ps1`, using
  `-Executable zig-out/bin/ghostty.exe`: passed, exit code 0, no forced
  termination. Summary: `zig-out/logs/config-actions-window-state.json`.
- The first extended run with `-TestCommandPalette -TestOverlayScrollbar`
  could not measure the bottom scrollbar position. Its saved screenshot
  showed another app covering the test window. A temporary copy,
  `zig-out/test-fixtures/config-actions-split/window-state-topmost.ps1`,
  adjusts the repository-root lookup and makes the dedicated test window
  and measured scrollbars topmost. The checks themselves are unchanged.
  This run passed, including palette reload, scrollbar removal/recreation
  across `never`/`system`, position synchronization, split independence,
  and drag races. Exit code 0, no forced termination. Summary:
  `zig-out/logs/config-actions-window-state-topmost.json`. Palette and
  single/split scrollbar PNGs under
  `zig-out/logs/window-state-20261014-135936-521-82269d57` were inspected.
- Dedicated fixture `zig-out/test-fixtures/config-actions-split/check.ps1`:
  startup and reload diagnostics were displayed and dismissed; a valid
  reload showed no diagnostic. `open_config:new_window` used `VISUAL`
  ahead of an invalid `EDITOR` fallback and passed the exact Japanese,
  space-containing configuration path to a mock editor. The child process
  used an isolated `XDG_CONFIG_HOME` inside the fixture. Summary:
  `zig-out/logs/config-actions-20261014-135906.json`; the startup/reload
  diagnostic and valid-config captures with that prefix were inspected.
  Exit code 0, no forced termination. The OS-associated editor route was
  not exercised. These are controlled checks, not physical input acceptance;
  the planned grouped manual checks remain due.
- Tested executable: `zig-out/bin/ghostty.exe`, Debug working tree based on
  `c4671a659` with both extractions, SHA-256
  `BE26546A1B935C096A424359CFFFED429F8BFAE0EDCA2220B338FFCFBCDF7617`.

## 2026-10-14: Tab-title extraction (#12)

- Move title actions, the tab-title dialog and its constants, focused-window
  title synchronization, and title-change notification from `App.zig` into
  `TabTitles.zig`. App retains forwarding entry points for the surface API;
  action dispatch and tab-bar double-click handling call the module directly.
- Preserve allocation, error handling, dialog results, ownership lookups,
  title precedence, and the order of repaint and accessibility notifications.
  The shared tab-bar helpers remain in App and are exposed for this module
  until their planned extraction. Register the new module in App's comptime
  block and the Win32 test imports. Existing title-model tests remain with
  `Tab.zig`.
- The restructuring is still in progress. `ConfigActions.zig` is the next
  group; the final cross-module and grouped manual checks remain due.

### Verification

- Debug `zig build --summary all`: 128/128 steps succeeded.
- `zig build test -Dtest-filter=Win32 -Dwin32-test-hooks=true --summary all`:
  91/91 steps succeeded; 174 tests passed and one skipped. Log:
  `zig-out/logs/tab-titles-win32-tests.log`.
- `scripts/test-windows-window-state.ps1 -Executable zig-out/bin/ghostty.exe`:
  passed, exit code 0, no forced termination. Summary:
  `zig-out/logs/tab-titles-window-state.json`.
- A dedicated fixture, `zig-out/test-fixtures/tab-titles-split/check.ps1`,
  exercised OSC window titles, `set_tab_title`, override retention across OSC
  updates, clearing an override, the tab-bar double-click dialog, accepting a
  Japanese title, opening the dialog through `prompt_tab_title` and cancelling,
  and title restoration across two tabs. It checked the window title and
  tab-bar accessible name, exited 0, and required no forced termination.
  Final summary: `zig-out/logs/tab-titles-20261014-135111.json`. The `.dialog.png`
  and `.renamed.png` captures with the same prefix were inspected and show
  the Japanese text in the dialog, tab bar, and window title. Input was
  synthetic; this is not physical keyboard/IME acceptance evidence.
- Tested executable: `zig-out/bin/ghostty.exe`, Debug working tree based on
  `c4671a659`, SHA-256
  `E4545914F48BF9D914039D860EB5D2506F71E341B2FE98DD0D9EA9A23CF09C49`.

## 2026-10-12: Debug panic on plain-text URLs (#47)

- **Defect:** `Surface.resolvePathForOpening` joins plain-text link text to
  the pwd and calls `accessAbsolute`. A joined URL contains `:` past the
  drive, NT returns `OBJECT_NAME_INVALID`, and Zig's std panics in Debug.
  Reproduced by automated input and by hand on a Debug build; a ReleaseFast
  build of the same commit opened the URL without a panic.
- **Fix:** shared core, Windows only. `src/os/windows_path.zig` (fork-only)
  adds `isCheckable` (forbidden characters including `:`, components over 255
  UTF-16 units, paths over 32000 units, invalid WTF-8);
  `resolvePathForOpening` returns null for a path it rejects or one that
  stays relative after `resolve`. `src/os/main.zig` exports the module and
  references it in its Windows test block.
- **Review:** Codex found that the first version let a 256-unit component
  (`OBJECT_NAME_INVALID`, checked with an attribute query), a path longer
  than std's 32767-unit buffer (from source), and a drive-relative path on
  another drive through; all three are now rejected. Alternate data streams
  are no longer resolved against the pwd.

### Verification

By hand on the Debug build: the plain-text `http://127.0.0.1:65530/` opened
the browser and the log has no panic; `./notes.txt` printed in a terminal
started in its directory opened in Notepad. Unit tests for valid and invalid
paths pass.

## 2026-10-12: Link opening deadlock (#36)

- **Split commit:** `openUrl`, the OSC 8 link policy and its dialogs, and
  `shellOpen` moved from `App.zig` to `ShellOpen.zig` without behavior
  changes, the second incremental split for #12. Verified with
  `zig build test` and `scripts/test-windows-window-state.ps1`.
- **Reproduction:** a fresh Debug instance showing an OSC 8 link to
  `http://127.0.0.1:9/`; two quick Ctrl+clicks left the window not
  responding, with the process alive at 0.75 s of CPU time. Reproduced by
  automated input and by hand. Two `open_config` calls (OpenWith dialog) did
  not hang in four runs.
- **Root cause:** `cdb -pv` stack of the UI thread: `mouseButtonCallback` →
  `processLinks` (renderer state mutex held) → `openUrl` → `shellOpen` →
  `ShellExecuteW` → USER32 dispatch → `wndProc` → `keyCallback` →
  `modsChanged` → `lockUncancelable` on the same mutex.
- **Fix:** `open_url` queues the request and arms a 50 ms timer on the wakeup
  window; `App.run` drains the queue at the top of its outermost loop, where
  the UI thread holds no core lock, and stops the timer. The policy dialogs
  run there; `ShellExecuteW` runs on a detached worker (COM STA with OLE1DDE
  disabled, no owner window, page allocator, failures logged with a job id
  and `GetLastError`). Queued requests are dropped once `WM_QUIT` is pending.
  Two Codex reviews shaped the design: the first found the same deadlock
  through the `MessageBoxW` dialogs (`WM_KILLFOCUS` → `focusCallback`), the
  second the worker's allocator lifetime at exit, a wakeup consumed by a
  modal loop entered from `GetMessageW`, and opens running after a quit
  request.

### Verification

- By hand on the queue revision: double Ctrl+click on an OSC 8 web link, a
  custom-scheme link with its confirmation dialog, and a `file:` link with
  the blocked dialog; the window stayed responsive and the log showed three
  shell opens without failures.
- By hand on the final revision (drain timer, quit check, worker
  allocator), with the same three links: the web link opened the browser
  twice (shell opens id 1 and 2 in the log), and both dialogs returned to a
  responsive window.
- `zig build test -Dtest-filter=Win32` and
  `scripts/test-windows-window-state.ps1` pass on the final revision.
- Separate finding: Ctrl+clicking a plain-text URL panics a Debug build in
  `Surface.resolvePathForOpening` (`OBJECT_NAME_INVALID` treated as a
  programmer bug by Zig's std).

## 2026-10-12: ConPTY size after `CSI 8 t` (#46)

- **Defect:** the bundled OpenConsole resizes its console for
  `CSI 8 ; rows ; cols t` and passes the sequence on. When Ghostty does not
  resize, the shell keeps the requested size.
- **Investigation:** nudging the window by 1px (grid unchanged) made termio
  resend the same grid with `ResizePseudoConsole`, and the console returned
  to Ghostty's size.
- **Fix:** shared core, Windows only. `Surface.resizeWindow` queues a
  `conpty_resync` IO message on every return; `termio/Thread.zig` coalesces
  it with resizes and, when no resize is pending, resizes only the backend
  to the current grid.

### Verification

Debug build, PowerShell child writing the sequence and reading
`[Console]::WindowWidth`/`WindowHeight` and the buffer size 2.5 s later, no
window nudge:

| Case | Bundled OpenConsole: shell / Ghostty | Inbox conhost: shell |
|---|---|---|
| Disabled, `CSI 8;30;100 t` | 80×24 / 80×24 | 100×30 |
| Allowed, `CSI 8;30;100 t` | 100×30 / 100×30 | 100×30 |
| Allowed, maximized | 250×67 / 250×67 | 100×30 |
| Allowed, `CSI 8;20 t` | 80×20 / 80×20 | 80×24 |
| Allowed, `CSI 8;200;400 t` | 249×66 / 249×66 (work area) | 400×200 |

With the inbox conhost the sequence did not reach Ghostty (no
`resize_window` in the log, three of three disabled runs), so nothing
triggers a resync. In the earlier #45 measurement a `resize_window` was
logged for the inbox host only after the window nudge; where it came from
was not determined. Releases ship OpenConsole, so the inbox host is used only
when `conpty.dll` and `OpenConsole.exe` are missing.

`zig build test` and `scripts/test-windows-window-state.ps1` pass. Real TUIs
and Vim were not checked.

## 2026-10-12: `resize_window` on Win32 (#45)

- **Split commit:** window state handling (maximize, fullscreen, decorations,
  always-on-top, sizing) moved from `App.zig` to `WindowState.zig` without
  behavior changes, the first incremental split for
  [#12](https://github.com/fukuyori/gooztty/issues/12). Verified with
  `zig build test` (exit 0) and `scripts/test-windows-window-state.ps1`.
- **Change:** `WindowState.resizeWindow` handles `.resize_window`. It resizes
  the window by the difference between the requested size and the surface's
  current size in device pixels and keeps the position. Only the requested
  dimensions are limited to the monitor's work area; an omitted or zero
  dimension keeps its size even when it exceeds the work area. It ignores the
  request while the window is maximized, minimized, fullscreen, or snapped,
  and when the window has more than one surface.
- **Snap detection:** `IsWindowArranged` is looked up in `user32.dll` at run
  time, because not every supported Windows 10 release exports it. Without
  it, a window whose size differs from the restore size in
  `GetWindowPlacement` is treated as snapped; that fallback misses a window
  snapped into a zone of exactly its restore size.
- **Review:** a Codex review found that the first version compared sizes
  only, missing a window snapped into a zone of its restore size, and limited
  both dimensions to the work area, shrinking an omitted dimension. Both were
  fixed before push.

### Verification

Debug build, cells 10×21 px, padding 2 px, starting at 80×24 (804×508 px):

| Case | Surface after the request |
|---|---|
| `vt-window-resize-allowed = true`, `CSI 8;30;100 t` | 1004×634 px = 100×30 |
| Default config, `CSI 8;30;100 t` | Unchanged; core logs that the request is disabled |
| Allowed, `CSI 8;20 t` | 804×424 px = 80×20, width kept |
| Allowed, started maximized | Unchanged, still maximized |
| Allowed, window widened to 3000 px (work area 2512 px), `CSI 8;20 t` | 2984×424 px: width kept, 20 rows |

`zig build test -Dtest-filter=Win32` and
`scripts/test-windows-window-state.ps1` pass. `IsWindowArranged` resolves
on the Windows 11 test machine.

Checked by hand on 2026-10-12 at `4985657fb` (Debug build, with the #46 resync
in place), alternating `CSI 8;30;100 t` and `CSI 8;24;80 t`: a single window
resized; a window snapped with Win+Left kept its snapped size; with two tabs
and with a split (made from the context menu) the window kept its size; after
closing the extra tab or pane the window resized again. Every request queued
one ConPTY resync.

ConPTY applies `CSI 8 t` to its own buffer as well: `[Console]::WindowWidth`
and `WindowHeight` inside the shell reported 100×30 in every case, including
the ones where Ghostty kept its size. When the request is ignored, the
console size the shell sees can therefore differ from Ghostty's grid until
the next resize. Tracked as
[#46](https://github.com/fukuyori/gooztty/issues/46).

## 2026-10-12: Upstream synchronization (rebranding plan Phase 0)

- **Branch:** `sync/upstream-20261012`, merged into `windows`.
- **Upstream range:** `bd1c82bc5` (2026-09-22) to `6d53bafb1` (2026-10-11),
  238 commits. `main` was fast-forwarded to `6d53bafb1`.
- **Toolchain:** Zig 0.16.0.

### Conflicts and resolutions

Upstream moved the renderer to an app-scoped `renderer.Device`, initialized
once in the core `App`, and removed the WebGL renderer.

- `src/renderer.zig`: dropped the WebGL import, kept `D3D11`, and selects
  `GraphicsAPI` from `opengl`, `metal`, and `d3d11`. `renderer.Device` is
  `GraphicsAPI.Device`.
- `src/renderer/backend.zig`: the backend enum is `opengl`, `metal`, and
  `d3d11`; Windows still defaults to `d3d11`.
- `src/renderer/D3D11.zig` and new `src/renderer/d3d11/Device.zig`: D3D11
  gets a stateless `Device` that only satisfies the interface. Each surface
  still creates its own D3D11 device and DirectComposition presenter, so
  device-loss recovery is unchanged. Sharing one D3D11 device across
  surfaces is left for a separate change.
- `src/renderer/opengl/Device.zig`: on Windows `init` leaves the device
  undefined, because Win32 uses one WGL context per surface and no EGL
  display.
- `src/renderer/OpenGL.zig`: takes the device pointer; the Windows branches
  of `init`, `deinit`, `threadEnter`, and `threadExit` never read the EGL
  fields. `present` takes upstream's new presentation-health argument and
  keeps the Windows blit path.
- `src/renderer/opengl/Frame.zig`: the Windows present call passes the
  renderer's presentation health.
- `.github/VOUCHED.td` and the flatpak, release-tag, release-tip, snap, and
  `test.yml` workflows remain deleted, as on `windows` before the merge.

The fork's ConPTY shutdown and resize handling, DEC private mode 9001,
`PageList` trailing-blank handling, and render health notifications are
preserved.

### Verification

| Check | Result |
|---|---|
| `zig build` (Debug, D3D11) | Pass; `+version` runs |
| `zig build -Drenderer=opengl` | Pass |
| `zig fmt --check`, `git diff --check` | Pass |
| `zig build test` | Pass: 4023 passed, 62 skipped, 0 failed. The runner prints "failed command" because the upstream `TerminalFormatter` benchmark test writes to stderr; the test itself passes |
| `scripts/test-windows-window-state.ps1` | Pass: input, IME process keys, initial grid, splits and click focus, config reload, four monitors, multiple windows, maximize/minimize/restore; exit code 0, no forced termination, no leftover process |
| Codex CLI review of the merge | No regression found; one upstream feature gap (below) |

### Upstream features not yet handled on Win32

- `resize_window` (`CSI 8 ; rows ; cols t`, upstream `714fe9b90`,
  `219cca932`, `3175f6733`, `211149dbc`): the Win32 `performAction` does not
  handle it, so the request is ignored. It is gated by
  `vt-window-resize-allowed`, which defaults to `false`, so default behavior
  is unchanged. To be implemented on `windows`
  ([#45](https://github.com/fukuyori/gooztty/issues/45)).


