# Agent Skills

[Agent Skills](https://agentskills.io/specification.md) の形式で書いたスキル。
`nix/modules/home/programs/agent-skills/skills.nix` に載せたものが `~/.agents/skills/` と Claude Code の `skills/` に配置される。

## インストール

dotfiles を使わない環境では [`npx skills`](https://github.com/vercel-labs/skills) で入れられる。

```sh
npx skills add suree33/dotfiles --list
npx skills add suree33/dotfiles --skill ask-codex
```

プロジェクトに入る。`--global` でユーザー全体に入れる。

## スキル一覧

- [ask-codex](ask-codex/SKILL.md): Codex を使って第二の意見・設計/実装アドバイス・根本原因の深掘り調査・変更のコードレビューを依頼する。主に Claude Code などから呼び出されることを想定している。[Amp](https://ampcode.com) の Oracle をイメージして作成した。
- [ask-claude](ask-claude/SKILL.md): Claude Code を使って独立した第二の意見、コードレビュー、バグ調査、設計判断を依頼する。
- [knowledge](knowledge/SKILL.md): Obsidian Vault を使ってノートを検索・読み込み・追加する。

### 外部由来のスキル

- [japanese-tech-writing](external/japanese-tech-writing/SKILL.md): 日本語の技術文書や書籍原稿を、論理構成、読み手の負荷、演出の抑制、翻訳調の比喩・擬人化の排除から執筆・推敲する。
- [cognitive-rhythm-writing](external/cognitive-rhythm-writing/SKILL.md): 説明文の認知モードと緊張を管理し、密度を保ちながら読み進めやすい緩急を設計する。

`japanese-tech-writing` と `cognitive-rhythm-writing` は k16shikano の public gist を Unlicense に基づいて再配布している。
原本の URL は各 `SKILL.md` の frontmatter にある。
元の gist との同期は `scripts/sync-external-skills` が行い、`.github/workflows/sync-external-skills.yaml` が毎日 PR にする。

## 編集するとき

- 自作スキルは `skills/<name>/SKILL.md`、外部から再配布するスキルは `skills/external/<name>/SKILL.md` に置く。`name` は親ディレクトリ名と同じにする。
- スキルを足したら `skills.nix` とこの一覧に載せる。どちらも手で更新する。
- スキル本文の CLI フラグやコマンドの仕様は、記憶で書かずに一次情報で確かめる。
- 外部スキルは手で直さない。同期で上書きされる。
