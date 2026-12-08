# CI と自動更新

## ワークフロー

| ファイル | 名前 | きっかけ | 内容 |
|---|---|---|---|
| `.github/workflows/ci.yaml` | CI | PR、main への push（`chezmoi/**` を除く） | 書式、lint、スクリプトのテスト、Nix の評価、actionlint |
| `.github/workflows/nix-build.yaml` | CI: Nix build | PR、main への push、手動 | Tirith と Build |
| `.github/workflows/gitleaks.yaml` | Gitleaks | PR、main への push | 秘密情報のスキャン |
| `.github/workflows/update-flake.yaml` | Update flake inputs (stable) | 定期実行、手動、ワークフローか CI スクリプトの変更 PR | flake input の更新 PR |
| `.github/workflows/update-flake-frequent.yaml` | Update flake inputs (frequent) | 定期実行、手動、ワークフローか CI スクリプトの変更 PR | 待たない flake input の更新 PR |
| `.github/workflows/update-packages.yaml` | Update packages | 定期実行、手動、ワークフローか CI スクリプトの変更 PR | 自作パッケージの更新 PR |
| `.github/workflows/_update-flake.yaml` | Update flake inputs | `workflow_call` だけ | 更新の検出と更新案の作成 |
| `.github/workflows/_publish-updates.yaml` | Publish updates | `workflow_call` だけ | 更新案から PR を作る |
| `.github/workflows/auto-rebase.yaml` | Rebase update PRs | main への push、手動 | 開いている更新 PR の rebase |
| `.github/workflows/dependabot-auto-merge.yaml` | Dependabot auto-merge | PR | Dependabot の PR に auto-merge を設定 |
| `.github/workflows/hestia-gc.yaml` | Hestia cache GC | 定期実行、手動 | 共有キャッシュの GC |
| `.github/workflows/sync-external-skills.yaml` | Sync external skills | 定期実行、手動、ワークフローか同期スクリプトの変更 PR | `skills/external/` を元の gist に合わせる PR |

`_` で始まるファイルは reusable workflow である。`workflow_call` だけで動き、直接の trigger を持たない。
更新系の workflow は、自分の変更 PR では検出と更新案の作成までを行い、PR は作らない。

## スケジュール

schedule の時刻は workflow の `cron` と `timezone` で決まる。
JST に換算した時刻も示す。

| ワークフロー | cron | timezone | 実行時刻 |
|---|---|---|---|
| `update-flake.yaml` | `7 6 * * *` | `Asia/Tokyo` | 毎日 06:07 JST |
| `update-flake-frequent.yaml` | `17 */3 * * *` | `Asia/Tokyo` | 3 時間ごとの 17 分（00:17、03:17、…） |
| `update-packages.yaml` | `30 6 * * 1` | `Asia/Tokyo` | 毎週月曜 06:30 JST |
| `hestia-gc.yaml` | `41 4 * * *` | なし（UTC） | 毎日 04:41 UTC（13:41 JST） |
| `sync-external-skills.yaml` | `18 3 * * *` | なし（UTC） | 毎日 03:18 UTC（12:18 JST） |

GitHub Actions の schedule は指定した時刻より遅れて動くことがある。

## 必須チェックと Build の扱い

main の ruleset が必須にするのは Build、Lint、Tirith の 3 つである。Actionlint と Gitleaks は走るが必須ではない。
`nix-build.yaml` は paths で workflow を止めない。Nix に関係する変更がない PR では Build のステップだけを飛ばし、
check は成功させる。必須チェックが来ないまま auto-merge が止まるのを防ぐためである。

## 更新の流れ

### flake input

- 更新の検出は flake の入力から行う。`follows` の入力は参照先の更新に任せるので対象外にする。
- stable は 3 日より古いコミットまで上げる。frequent は待たずに最新まで上げる。
- 更新は input ごとに分ける。frequent で扱うのは `llm-agents` と `rex` の 2 つで、残りは stable で扱う。
- 更新がある input ごとに、タイトル、本文、差分の 3 つを更新案として作る。
- publish は main のときだけ動く。更新案ごとに GitHub App の名前で PR を 1 本作り、squash の auto-merge を有効にする。
- PR の作者を App にするのは、`GITHUB_TOKEN` で作った PR では CI が動かず、必須チェックを待つ auto-merge が進まないためである。
- 同じ内容で、ブランチの親が現在の main と同じ PR が既にあるときは push せず、タイトルと本文だけを更新する。
  main が進んでいる場合は、更新が同じでも新しい main を親にして force-push する。
- 更新案の差分は、flake input なら `flake.lock` だけ、パッケージなら `version` と `rev`、ハッシュの行だけに限る。
  それ以外の差分、バイナリ、Issue を閉じるキーワードを含む更新案は PR にしない。

### パッケージ

- そのシステムで使える `nix/packages` のパッケージを列挙し、パッケージごとに更新案を作る。
- 更新には `nix-update` を使う。バージョンが変わらなければ何もしない。
- 新しい版のビルドに失敗したら元の版に戻し、その更新案は作らない。

### auto-merge と rebase

- auto-merge は必須チェック（Build、Lint、Tirith）が通ってから GitHub がマージする。
- 更新 PR が main に入るたびに `auto-rebase.yaml` が残りの更新 PR を main に rebase する。衝突した PR は飛ばす。
- Dependabot は Actions を毎日確認し、公開から 3 日経った版だけを上げる。同時に開く PR は 1 本まで。
- `dependabot-auto-merge.yaml` が Dependabot の PR に auto-merge を設定する。

### 手元で更新する場合

`just update` と `just update-packages` は待機日数を守らない。
通常は CI に任せ、手元で使うのは緊急時だけにする。手元で更新したときは、作業ブランチでコミットして PR にする。
`just update-packages` は、更新やビルドに失敗するとそのパッケージの変更を HEAD に戻す。
未コミットの変更があると失われるので、実行前にコミットか stash をする。

## ローカルの git hook

[hk](https://hk.jdx.dev) で、PR の CI の検査のうち Build 以外を git hook から実行する。設定はリポジトリ直下の `hk.pkl` にある。
push する前に、手元で検査を終えておくためである。

| CI のジョブ / ステップ | hk のステップ | hook |
|---|---|---|
| Lint / Check format | `fmt` | pre-commit |
| Lint / Lint | `lint` | pre-commit |
| Lint / Test CI scripts | `test` | pre-commit |
| Lint / Eval quokka | `eval-linux` | pre-commit |
| Lint / Eval mac (nix-darwin) | `eval-darwin` | pre-commit |
| Actionlint | `actionlint` | pre-commit |
| Tirith | `tirith` | pre-commit |
| Gitleaks | `gitleaks` | pre-push |
| Build | なし | CI だけ |

- 各ステップは CI と同じコマンドを実行する。`nix eval` 以外は `nix develop -c` から実行し、ツールの版を `flake.lock` に合わせる。
  `NIX_CONFIG` も CI と同じく `accept-flake-config = true` にする。
- ステップは変更したファイルに絞らず、CI と同じくリポジトリ全体を検査する。
- pre-commit はステージしていない変更と未追跡のファイルを退避し、インデックスの内容を検査する。
  退避先は hk の `refs/hk/stash/` で、`git stash` のスタックは使わない。
- CI と同じ引数の `gitleaks git` はコミット済みの履歴を検査するので、pre-commit ではなく pre-push で実行する。
- Build は x86_64-linux の Home Manager 設定を `nix build` する。Linux のビルダーがない macOS では実行できないので、
  CI だけで行う。設定の評価は `eval-linux` で確かめる。
- `test` だけは、hook が渡す `GIT_DIR` と `GIT_INDEX_FILE` を外してから実行する。残すと、テストが一時リポジトリに向けた `git` が
  このリポジトリを書き換える。
- `git rebase` と `git pull --rebase` は pre-commit を実行しない。rebase したあとの内容は `hk check --all` で確かめる。
- pre-push は名前の付いた remote への push を前提にする。パスや URL を直接指定した push では、hk が比較元の ref を解決できずに失敗する。
- `hk check --all` は表のステップのうち Build 以外をすべて実行する。

### 導入

hk は Home Manager の設定で入る。クローンごとに 1 回、リポジトリで `hk install` を実行する。
hk は hook を git config（`hook.hk-<event>.command`）に登録するので、同じクローンのすべての worktree で hook が動く。
`.git/hooks/` には書かないので、グローバルの `core.hooksPath` で設定した hook と hk の hook の両方が動く。どちらも Git 2.54 以降の動作である。

### 飛ばす

- `HK=0 git commit` で hook 全体を飛ばす。
- `HK_SKIP_STEPS=<step> git commit` で指定したステップだけを飛ばす。複数のときはカンマで区切る。

### hk の更新

`hk.pkl` の `amends` の URL は hk の版を含む。hk を上げたら、URL の版も合わせて上げる。

## ローカルと CI の違い

- `just ci` は書式を直す `fmt` と `lint` だけを実行する。CI の検査のうち Build 以外は `hk check --all` で実行する。
- `just test` は CI の Lint が実行するスクリプトのテストを実行する。
- hook と `hk check --all` は Build を実行しない。Build は CI だけで行う。
- CI の Gitleaks は `nix run nixpkgs#gitleaks` で、`flake.lock` に固定されない nixpkgs の gitleaks を使う。
  hk は devShell の gitleaks を使うので、版が CI と異なることがある。

## GitHub App

更新 PR の作成と rebase は GitHub App を使う。リポジトリの secrets に `UPGRADE_APP_CLIENT_ID` と
`UPGRADE_APP_PRIVATE_KEY` を置く。App には Contents と Pull requests の read/write だけを付ける。
