# 2026-12開始の計画の事前確認（N48、2026-12-23）

[2026-12開始の計画](windows-plan-2026-12.md)のN48（P0）の作業記録。
固定した上流の依存パッケージ、ライセンス、Zig 0.17.0でのビルド設定、比較基準を確認した。
上流のマージと、Windowsアプリのビルド・受入は、後続のフェーズで行う。

## 固定した上流

| 段階 | 固定SHA | zonの版 | minimum_zig_version |
|---|---|---|---|
| 比較元（2026-11の計画の固定点C） | `fbed180a5f181915c92a8f2f561903a6e4645b5a` | `1.4.1-dev` | `0.17.0` |
| D1 | `ef85c9cad` | `1.4.1-dev` | `0.17.0` |
| D2 | `980756549` | `1.4.1-dev` | `0.17.0` |
| D3 | `d898337d17433100ae042a47a91934160f80c758` | `1.4.1-dev` | `0.17.0` |

作業場所はリポジトリ内の`.worktrees/upstream-preflight-d1`、`-d2`、`-d3`（detached HEAD）。
確認の後も3つとも変更はない。`main`、`windows`、`gooztty`のブランチには何もマージしていない。

## 依存の差分

`build.zig.zon`と`pkg/*/build.zig.zon`を固定SHAの間で比べた。

| 区間 | 変更 |
|---|---|
| 比較元→D1 | `aro`を`build.zig.zon`に明記（hashは`translate_c`の指定と同じ）。`vaxis`、`zigimg`、`uucode`を新しいコミットへ更新。`z2d`は取得URLだけをミラーへ変更（hashは同じ）。`zf`の推移依存3件（`zf_vaxis`、`zf_vaxis_zigimg`、`zf_vaxis_uucode`）を追加。上流の説明では、どのビルドも取得しない。iTerm2テーマを20261116版へ更新。`build.zig.zon.json`を削除し、`deps/`に生成ファイルを置く形へ変更。各パッケージに`third_party`（ライセンスと版）を追記 |
| D1→D2 | iTerm2テーマを20261123版へ更新 |
| D2→D3 | `aro`を非lazyに変更（`d5f983e2e`）。iTerm2テーマを20261214版へ更新 |

`pkg/`に同梱されたソースの変更はない。`pkg/simdutf`は版の表記を`5.2.8`から`9.0.0`へ直し、ライセンス本文2件を追加しただけで、`vendor/`のコードは変わっていない。
`pkg/fontconfig`も版の表記を`2.18.3`へ直しただけで、取得URLとhashは同じである。

## ツールと実行結果

Zigは取得済みの`zig-out/toolchains/zig-x86_64-windows-0.17.0/zig.exe`を絶対パスで使った。
`version`は`0.17.0`、SHA256は`F54B14F02A4D7D8AC62A94A0663486EB166BBA3745D85B466238C1B93E723D46`で、`1.4.1-windows.1`の候補台帳の値と一致する。
PATH上の`zig`は`0.17.1`（WinGet）だったが、この確認では使っていない。

| 対象 | 実行 | 結果・ログ（`zig-out/`配下） |
|---|---|---|
| 変更された依存5件（`aro`、`vaxis`、`zigimg`、`z2d`、`uucode`） | `zig fetch <固定URL>` | すべてexit 0。出力されたpackage hashは定義と一致。`n48-dependency-audit/results.json` |
| iTerm2テーマ3件（D1、D2、D3の版） | 同上 | すべてexit 1。`unable to unpack tarball`、`unable to create file 'Paper Crane': PathAlreadyExists`（D2とD3では`'Analog Heartbeat'`）。同じファイル |
| D1、D2、D3 | `build --help -Dapp-runtime=none -Demit-exe=false`（`zig fetch`で使ったキャッシュ） | すべてexit 1。5件の依存でhash不一致。`n48-{d1,d2,d3}-isolated-build-help.log` |
| D1、D2、D3 | 同上（未使用のキャッシュ） | すべてexit 0、`fast`を確認。作業ツリーの変更なし。`n48-{d1,d2,d3}-build-help-run2.log` |

### `zig fetch`が作るキャッシュ

`zig fetch <URL>`は5件ともhashを正しく出力したが、同時に`failed to delete temporary directory ...: DirNotEmpty`の警告を出した。
そのキャッシュ（`zig-out/n48-clean-cache`）を使った`zig build`は、同じ5件を`hash mismatch`で拒否した。
未使用のキャッシュ（`zig-out/n48-build-cache`）で`zig build`に取得させると、同じ5件を含むすべての依存が通った。

2026-11の計画のN03でも、既存の共有キャッシュでhash不一致が出て、作成経緯は未特定のままだった。
今回の結果から、Zig 0.17.0の`zig fetch <URL>`がWindowsで作るキャッシュを`zig build`が使えない、と推測される（※推測です。`0.17.1`での再現と、キャッシュ内のtarの構造は確認していない）。
今後の検証では、依存の取得を`zig build`に任せ、`zig fetch <URL>`で使ったキャッシュをビルドに使わない。

### テーマ

テーマのパッケージは、3つの版ともWindowsでは展開できなかった。エラーは同名ファイルの作成失敗で、大文字と小文字だけが違う名前の重複が原因と推測される（※推測です。アーカイブの中身は確認していない）。
上流の`32d1c698b`はWindowsでテーマを既定でインストールしない理由にコロンを含む名前を挙げているが、今回のエラーは別の内容である。
`-Dapp-runtime=none -Demit-exe=false`の確認では、テーマは3つの段階とも取得されなかった。
Win32アプリのビルドがテーマを取得しないことは、N50で`windows`にマージした後に確かめる。

## ライセンス

D3で取得されたパッケージのライセンス本文を、2026-11の計画の記録（`zig-out/n03-dependency-audit/license-evidence.json`）とSHA256で比べた。
今回の本文とhashは`zig-out/n48-dependency-audit/license-evidence.json`に保存した。

| 依存 | 上流の`third_party`の表記 | 本文 | 前回との比較 |
|---|---|---|---|
| aro | MIT AND Unicode-3.0 | `LICENSE`、`LICENSE-UNICODE` | `LICENSE`は一致。`LICENSE-UNICODE`は前回の記録にない。パッケージのhashは前回と同じなので、ファイルは前回もあり、記録から漏れていた |
| vaxis | 表記なし | `LICENSE`（MIT） | コミットは変わったが本文は一致 |
| zigimg | MIT | `LICENSE`（MIT） | コミットは変わったが本文は一致 |
| uucode | MIT AND Unicode-3.0 | `LICENSE.md` | コミットは変わったが本文は一致。参照先の追加本文がパッケージにない点も前回と同じ |
| z2d | 表記なし | `COPYING`（MPL-2.0）、`LICENSE` | パッケージも本文も一致 |
| iTerm2テーマ | MIT | 取得できず未確認 | Windowsでは同梱しない（2026-12-05の決定） |
| simdutf（`pkg/simdutf/vendor`） | Apache-2.0 OR MIT | `LICENSE-APACHE`、`LICENSE-MIT`を上流が追加 | コードは変わっていない。本文が加わった |

ライセンスの種類が変わった依存はない。
この表はソースの表記と本文の照合であり、配布物の監査ではない。
配布物の`THIRD-PARTY-NOTICES.md`と同梱する本文の照合はN56で行う。`vaxis`、`zigimg`、`uucode`のコミットが変わったので、固定コミットを参照している記載があればN56で直す。

## 比較基準

`1.4.1-windows.1`の受入記録を比較基準に使う。

- [候補台帳](windows-november-final-candidate-dfe142a.json)（候補`dfe142a76`、Zig 0.17.0、`-Dcpu=baseline -Doptimize=fast -Demit-docs=false`）
- [N18の台帳](windows-november-n18-artifacts.json)
- [2026-11の報告](windows-november-report.md)と[release notes](windows-release-notes.md)

基準に使えない項目は、2026-11の報告が未確認として挙げる次のものである。必要になった段階で測る。

- `+ssh`のパスワードとkeyboard-interactiveのプロンプト、認証中のterminfo転送（N50とN51の確認対象）
- 混在DPI、ポインターの非表示、N09、N10（候補の実行ファイルそのものでは確認していない。N57で確認する）

ビルドは前回と同じく、検証用のキャッシュを分ける（`ZIG_GLOBAL_CACHE_DIR`と`ZIG_LOCAL_PKG_DIR`）。
前回のキャッシュ（`zig-out/n03-clean-cache`）を今回の段階に使えるかは確認していない。

## 結果

- D1、D2、D3の依存は、Zig 0.17.0の`zig build`ですべて取得でき、ビルド設定のコンパイルが通った。
- ライセンスの種類の変更はない。記録の追加は`aro`の`LICENSE-UNICODE`と`simdutf`の本文2件。
- テーマのパッケージはWindowsで展開できない。同梱しない決定と矛盾しないが、Win32アプリのビルドが取得しないことはN50で確かめる。
- これはビルド設定と依存解決の確認であり、Win32とD3D11のコードがD1〜D3でビルドできることの確認ではない。固定した上流にはこのforkのWin32実装がないため、`app-runtime=none`を指定した。
