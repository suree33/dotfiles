# CI と自動更新

ワークフローは `.github/workflows/` にある。きっかけと時刻は各ファイルに書いてある。

## 必須チェック

main の ruleset はリポジトリの外で設定している。必須にするのは Build、Lint、Tirith の 3 つで、Actionlint と Gitleaks は必須ではない。
ruleset は必須チェックをジョブの `name` で照合する。ジョブ名を変えるときは ruleset も合わせて変える。
Nix に関係しない PR でも Build のチェックを成功させる。その理由は `nix-build.yaml` の冒頭のコメントにある。

## 更新 PR の流れ

1. 更新を探し、更新案（タイトル、本文、差分）を artifact として保存する。flake input では、`update-flake.yaml` と `update-flake-frequent.yaml` から呼ばれる `_update-flake.yaml` がこれを行う。パッケージでは `update-packages.yaml` が行う。
2. `_publish-updates.yaml` が更新案を受け取り、`scripts/ci/publish-updates.sh` で検査してから PR を作り、auto-merge を有効にする。main 以外で動いたときは PR を作らない。
3. 更新 PR に限らず PR が main にマージされると、`auto-rebase.yaml` が残りの更新 PR を main に rebase する。

待たずに上げる flake input は、`scripts/ci/discover-flake-inputs.nu` の `FREQUENT_INPUTS` と、`nix/modules/home/programs/agent-skills/skills.nix` が参照している input（スキル）で決まる。残りの input が待つ日数は `_update-flake.yaml` の `MIN_AGE_DAYS` で決まる。

## 手元で更新する場合

通常は CI に任せ、手元での更新は緊急時だけにする。手元で更新したときは、作業ブランチでコミットして PR にする。
`just update` は `MIN_AGE_DAYS` の日数を待たずに input を最新にする。引数がなければすべての input が対象になる。
`just update-packages` は、更新かビルドに失敗したパッケージの `nix/packages/<名前>/` を HEAD に戻す。
そこにある未コミットの変更は失われるので、実行前にコミットか stash をする。

## ローカルの git hook

[hk](https://hk.jdx.dev) で、CI の検査のうち Build 以外を git hook から実行する。検査の中身は `hk.pkl` にある。

- 手元で CI 相当の検査をするときは `hk check --all` を使う。`just ci` は書式を直して lint するだけで、CI と同じではない。
- pre-commit はステージしていない変更と未追跡のファイルを退避し、インデックスの内容を検査する。
  退避先は hk の `refs/hk/stash/` で、`git stash` のスタックは使わない。
- `git rebase` と `git pull --rebase` は pre-commit を実行しない。rebase したあとの内容は `hk check --all` で確かめる。

### 導入

hk は Home Manager の設定で入る。クローンごとに 1 回、リポジトリで `hk install` を実行する。
hk は hook を git config（`hook.hk-<event>.command`）に登録するので、同じクローンのすべての worktree で hook が動く。
`.git/hooks/` には書かないので、グローバルの `core.hooksPath` で設定した hook と hk の hook の両方が動く。どちらも Git 2.54 以降の動作である。

## GitHub App

更新 PR と外部スキルの同期 PR の作成、更新 PR の rebase には、GitHub App のトークンを使う。
`GITHUB_TOKEN` で作った PR では CI が動かず、必須チェックを待つ auto-merge が進まないためである。
App の client ID と秘密鍵はリポジトリの secrets の `UPGRADE_APP_CLIENT_ID` と `UPGRADE_APP_PRIVATE_KEY` に置く。
App には Contents と Pull requests の read/write だけを付ける。
