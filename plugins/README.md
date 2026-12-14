# Agent Skills

## ask-agents

- [ask-claude](ask-agents/skills/ask-claude/SKILL.md)
- [ask-codex](ask-agents/skills/ask-codex/SKILL.md)

## ja-writing

- [japanese-tech-writing](ja-writing/skills/japanese-tech-writing/SKILL.md)
- [cognitive-rhythm-writing](ja-writing/skills/cognitive-rhythm-writing/SKILL.md)

## 外部由来のスキル

`ja-writing` の 2 つのスキルは k16shikano の public gist を [Unlicense](ja-writing/LICENSE) に基づいて再配布している。
原本の URL は [同期元の一覧](../scripts/ci/external-skills.yml) と各 `SKILL.md` の frontmatter にある。
[GitHub Actions](../.github/workflows/sync-external-skills.yaml) で毎日 [同期スクリプト](../scripts/ci/sync-external-skills.nu) を実行し、変更があれば PR を作成する。
