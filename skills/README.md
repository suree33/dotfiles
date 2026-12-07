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

## 外部由来のスキル

- [japanese-tech-writing](external/japanese-tech-writing/SKILL.md): 日本語の技術文書や書籍原稿を、論理構成、読み手の負荷、演出の抑制、翻訳調の比喩・擬人化の排除から執筆・推敲する。
- [cognitive-rhythm-writing](external/cognitive-rhythm-writing/SKILL.md): 説明文の認知モードと緊張を管理し、密度を保ちながら読み進めやすい緩急を設計する。

`japanese-tech-writing` と `cognitive-rhythm-writing` は k16shikano の public gist を Unlicense に基づいて再配布している。
原本の URL は各 `SKILL.md` の frontmatter にある。
元の gist との同期は `scripts/ci/sync-external-skills.nu` が行い、`.github/workflows/sync-external-skills.yaml` が毎日 PR にする。
