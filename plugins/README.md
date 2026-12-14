# Agent Skills

[Agent Skills](https://agentskills.io/specification) を用途別に 2 つのプラグインで配布している。

## ask-agents

レビューや調査を別のエージェントに依頼する。使う CLI には事前にログインしておく。

- [ask-claude](ask-agents/skills/ask-claude/SKILL.md) は Claude Code（`claude`）に依頼する。
- [ask-codex](ask-agents/skills/ask-codex/SKILL.md) は Codex（`codex`）に依頼する。

## ja-writing

- [japanese-tech-writing](ja-writing/skills/japanese-tech-writing/SKILL.md) は日本語の技術文書を執筆・推敲する。
- [cognitive-rhythm-writing](ja-writing/skills/cognitive-rhythm-writing/SKILL.md) は `japanese-tech-writing` と併用し、説明文の緩急を整える。

## プラグインとしてインストールする

必要なプラグインだけを選んでインストールできる。Codex と Claude Code では、初回に `marketplace add` で配布元を登録する。
Home Manager で導入済みなら、プラグインの追加は不要。

### Codex

```sh
codex plugin marketplace add suree33/dotfiles
codex plugin add ask-agents@suree33
codex plugin add ja-writing@suree33
```

### Claude Code

```sh
claude plugin marketplace add suree33/dotfiles
claude plugin install ask-agents@suree33
claude plugin install ja-writing@suree33
```

インストール後は `/ask-agents:ask-codex` や `/ja-writing:japanese-tech-writing` のように呼び出せる。

### Hermes Agent

```sh
hermes plugins install suree33/dotfiles/plugins/ask-agents --enable
hermes plugins install suree33/dotfiles/plugins/ja-writing --enable
```

### その他の Agent Plugins 対応クライアント

[クライアントごとの手順](https://agent-plugins.org/compatible-clients) に従い、リポジトリに `suree33/dotfiles`、サブディレクトリに `plugins/ask-agents` または `plugins/ja-writing` を指定する。
`#` でサブディレクトリを指定できる場合は、次のいずれかを使う。

- `suree33/dotfiles#plugins/ask-agents`
- `suree33/dotfiles#plugins/ja-writing`

プラグイン直下の `AGENTS.md` を全セッションに適用するクライアントがある。リポジトリの開発用ルールを配布対象から外すため、各プラグインを専用のディレクトリに置いている。

## スキル単位でインストールする

[`npx skills`](https://github.com/vercel-labs/skills) で一覧を確認し、必要なスキルを選ぶ。

```sh
npx skills add suree33/dotfiles --list
npx skills add suree33/dotfiles --skill ask-codex
```

既定ではプロジェクトにインストールする。ユーザー全体で使うには `--global` を付ける。

Home Manager では [`skills.nix`](../nix/modules/home/programs/agent-skills/skills.nix) に載せたスキルが `~/.agents/skills/` と Claude Code の `skills/` に配置される。

## 外部由来のスキル

`ja-writing` の 2 つのスキルは k16shikano の public gist を [Unlicense](ja-writing/LICENSE) に基づいて再配布している。
原本の URL は [同期元の一覧](../scripts/ci/external-skills.yml) と各 `SKILL.md` の frontmatter にある。
[GitHub Actions](../.github/workflows/sync-external-skills.yaml) で毎日 [同期スクリプト](../scripts/ci/sync-external-skills.nu) を実行し、変更があれば PR を作成する。
