# Agent Skills

[`dotfiles` プラグイン](../plugins/dotfiles/) で次の 4 つの [Agent Skills](https://agentskills.io/specification) をまとめてインストールできる。

| スキル | 用途 |
| --- | --- |
| [ask-claude](../plugins/dotfiles/skills/ask-claude/SKILL.md) | Claude Code にレビューや調査を依頼する |
| [ask-codex](../plugins/dotfiles/skills/ask-codex/SKILL.md) | Codex にレビューや調査を依頼する |
| [japanese-tech-writing](../plugins/dotfiles/skills/japanese-tech-writing/SKILL.md) | 日本語の技術文書を執筆・推敲する |
| [cognitive-rhythm-writing](../plugins/dotfiles/skills/cognitive-rhythm-writing/SKILL.md) | 説明文の緩急を整える。japanese-tech-writing と併用する |

`ask-claude` には認証済みの `claude` CLI、`ask-codex` には認証済みの `codex` CLI が必要。
Home Manager で導入済みなら、プラグインの追加は不要。

## プラグインとしてインストールする

### Codex

```sh
codex plugin marketplace add suree33/dotfiles
codex plugin add dotfiles@suree33
```

### Claude Code

```sh
claude plugin marketplace add suree33/dotfiles
claude plugin install dotfiles@suree33
```

インストール後は `/dotfiles:ask-codex` のように呼び出せる。

### Cursor

このリポジトリを clone し、そのルートで次を実行する。

```sh
mkdir -p ~/.cursor/plugins/local
cp -R plugins/dotfiles ~/.cursor/plugins/local/
```

**Developer: Reload Window** を実行する。
チームのマーケットプレイスを使う場合は、[`suree33/dotfiles` をリポジトリからインポートする](https://cursor.com/docs/plugins)。

### Hermes Agent

```sh
hermes plugins install suree33/dotfiles/plugins/dotfiles --enable
```

### その他の Agent Plugins 対応クライアント

[クライアントごとの手順](https://agent-plugins.org/compatible-clients) に従い、リポジトリに `suree33/dotfiles`、サブディレクトリに `plugins/dotfiles` を指定する。
`#` でサブディレクトリを指定できる場合は `suree33/dotfiles#plugins/dotfiles` を使う。

プラグイン直下の `AGENTS.md` を全セッションに適用するクライアントがある。
リポジトリの開発用ルールを配布対象から外すため、[`plugin.json`](../plugins/dotfiles/plugin.json) とスキルを `plugins/dotfiles` にまとめている。

## 個別にインストールする

[`npx skills`](https://github.com/vercel-labs/skills) で一覧を確認し、必要なスキルを選ぶ。

```sh
npx skills add suree33/dotfiles --list
npx skills add suree33/dotfiles --skill ask-codex
```

プロジェクトに入る。`--global` でユーザー全体に入れる。

Home Manager では [`skills.nix`](../nix/modules/home/programs/agent-skills/skills.nix) に載せたスキルが `~/.agents/skills/` と Claude Code の `skills/` に配置される。

## 外部由来のスキル

`japanese-tech-writing` と `cognitive-rhythm-writing` は k16shikano の public gist を Unlicense に基づいて再配布している。
原本の URL は [external/sources.yml](external/sources.yml) と各 `SKILL.md` の frontmatter にある。
元の gist との同期は `scripts/ci/sync-external-skills.nu` が行い、`.github/workflows/sync-external-skills.yaml` が毎日 PR にする。
