# Report for the Plan Started in 2026-12 (N60)

Report for the [plan started in 2026-12](windows-plan-2026-12.md), task N60
(tque #1657). Written on 2026-12-25, when every task of the plan had finished.

## Outcome

- Upstream was synchronized in three stages, through `ef85c9cad`,
  `980756549` and `d898337d1` (2026-12-22, version `1.4.1-dev`): 694 commits.
- `1.4.1-windows.2` was released on 2026-12-24 from tag `v1.4.1-windows.2`
  (`70a82d8b0`), with the synchronization and the new upstream features.
- `1.4.1-windows.3` was released on 2026-12-25 from tag `v1.4.1-windows.3`
  (`36a996956`), with the work on the issues.
- Both candidates passed the automated checks, the owner's physical checks, a
  180-minute soak and the acceptance of the signed artifacts.
- The owner renamed the repository to `fukuyori/gooztty` on 2026-12-25.
- One fix came after the release and will be in the next version: N76 (#78).

| Version | Candidate | Soak | Ledgers |
|---|---|---|---|
| `1.4.1-windows.2` | `391ad3016` | 1764 of 1764 runs | [candidate](windows-december-candidate-391ad30.json), [artifacts](windows-december-n59-artifacts.json) |
| `1.4.1-windows.3` | `5f939c360` | 1734 of 1734 runs | [candidate](windows-december-candidate-5f939c3.json), [artifacts](windows-december-n67-artifacts.json) |

## Tasks

| ID | Task | Result |
|---|---|---|
| N48 | Dependencies, licenses and Zig version | Done |
| N50 | Synchronization D1, `ef85c9cad` | Done |
| N49 | Themes are no longer bundled: user documentation | Done |
| N51 | Synchronization D2, `980756549` | Done |
| N68 | Synchronization D3, `d898337d1`, with upstream's win32-input-mode encoder | Done; added on 2026-12-23 |
| N53 | `window-close-tab-focus` and `set_window_theme` (#76) | Done |
| N54 | Color glyph decoding in D3D11 | Done |
| N55 | Scope of Kitty drag and drop (OSC 72) | Investigated; starts after upstream connects it to the shared application layer |
| N56-N59 | Candidate, acceptance, soak and artifacts of `1.4.1-windows.2` | Done |
| N22 | `+validate-config` with a pipe (#73) | Done |
| N26 | Transparent window after a GPU reset (#74) | Done |
| N27 | `+edit-config` (#27) | Done |
| N28 | Title actions and minimum window size (part of #25) | Done |
| N29 | `window-position-x` and `window-position-y` (part of #56) | Done |
| N30 | `initial-window` and the quit delay (#63) | Done |
| N31 | Divider color and dimming of unfocused panes (#55) | Done |
| N32 | Link previews (#65) | Done |
| N33 | Precision scroll multiplier (#53) | Done |
| N39 | Rearranging panes within a tab (#62) | Done |
| N61 | `focus-follows-mouse` (#61) | Done |
| N62 | Bell sound (part of #51) | Done |
| N63 | Resize overlay (#60) | Done |
| N64-N67 | Candidate, acceptance, soak and artifacts of `1.4.1-windows.3` | Done |
| N60 | This report | Done |

Added while the plan ran:

| ID | Task | Result |
|---|---|---|
| N69 | Intermittent failures of the window-state script | Done; another window, or the test window itself, covered the scrollbar |
| N70 | Scrollbar check on OpenGL builds | Done; the script scrolled before the output had finished |
| N71 | `>>` replaced the text already in a file | Done |
| N72 | Links refused in a window started by the installer | Done; the installer no longer starts Gooztty |
| N73 | Symbolic link test and build outside such a window | Done |
| N74 | Text scrolled out of view after a click and a resize | Done |
| N75 | Window size on scaled monitors | Done; the first `1.4.1-windows.3` candidate was replaced for it |
| N76 | Messages left when a window closes early (#78) | Done after `1.4.1-windows.3` |

## Failures and Corrections

- The first candidate of `1.4.1-windows.3`, `846adb1f7`, was dropped because
  N65 found N75. The second one, `5f939c360`, repeated the checks.
- N76 was found just before that second candidate was fixed. It was put off
  without asking the owner, and neither the release notes nor the reports
  before the release named it as a known defect. From now on a defect found
  while a candidate is checked is put to the owner before the candidate is
  fixed. The release notes in this repository now list it.
- The first soak of `5f939c360` was stopped at the owner's request after two
  minutes and does not count; the full run followed on 2026-12-25.
- After the repository rename, GitHub redirects old URLs of the repository,
  releases and files, but not those of single issues. The issue links in the
  current documents and records were changed; the 2026-11 plan and its reviews
  keep the old ones.

## Issues

Closed: #27, #53, #55, #60, #61, #62, #63, #65, #73, #74, #76 and #78.

Partly done and open:

| Issue | Remaining |
|---|---|
| #25 | `move_tab_to_new_window`, `toggle_tab_overview`, the readonly, key sequence and key table indicators, `export_terminal_io`, the on-screen keyboard |
| #51 | The bell border |
| #56 | `window-step-resize` |

New and open: #77, "Notify on Next Command Finish" in the context menu.

Open and outside the plan: #11, #13, #14, #18, #26, #28, #29, #44, #54, #58,
#59, #64, #66, #69, #72 and #75.

## Documentation Consistency

Checked for this report on 2026-12-25:

- [Configuration support](windows-config-support.md): the English and Japanese
  tables list the same 214 options with the same status as
  `src/config/Config.zig` has options (◎60 ○95 △6 ✕8 -45). The README counts
  match. The Japanese table now says that themes are not bundled, and both name
  DECCOLM for `vt-window-resize-allowed`.
  DECCOLM was measured on the candidate build `5f939c360`: a window of 70
  columns went to 132 with `CSI ? 40 h` and `CSI ? 3 h`, and to 80 with
  `CSI ? 3 l`; with the option off it stayed at 70.
- [Changelog](windows-changelog.md): every commit since `v1.4.1-windows.2` that
  changes the product is listed. The five that are not listed change test
  scripts or the version number.
- [Release notes](windows-release-notes.md): N76 was added to the known issues
  of `1.4.1-windows.3`.
- [User guide](windows.md): the known limitations name N76, #77 and the checks
  of the later versions, and list only the issues that are still open.
- [Roadmap](windows-roadmap.md) and [handoff](windows-handoff.md): the current
  state, next steps and verification matrix were brought up to
  `1.4.1-windows.3`.

## Not Checked

- Password and keyboard-interactive prompts through `+ssh`. Carried over from
  the 2026-11 plan; relevant when #72 is taken up.
- The signature of the uninstaller was not read, because installers are not run
  to inspect them. The build signs it with the same tool as the installer.
- A single failure of `scripts/test-windows-lifetime.ps1` beside the full Zig
  tests has no known cause. It has passed in every recorded run since; keep
  the log if it fails again.
- Whether the situations behind upstream's crash fixes of D3 occurred in the
  fork. The fixes are included and the full tests pass, so this needs no work.

## For the Next Plan

- On 2026-12-25 upstream was two commits past `d898337d1`, both to its list of
  vouched contributors. There is no release after `v1.4.0`, so nothing calls
  for a synchronization yet.
- The next version already has one fix, N76.
- Undecided: whether the `zig` on `PATH` (0.17.1) should return to 0.17.0.
  Builds use `zig-out\toolchains` and do not depend on it.
