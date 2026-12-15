# Agent Skills

## ask-agents

- [ask-claude](ask-agents/skills/ask-claude/SKILL.md)
- [ask-codex](ask-agents/skills/ask-codex/SKILL.md)

## ja-writing

- [japanese-tech-writing](ja-writing/skills/japanese-tech-writing/SKILL.md)
- [cognitive-rhythm-writing](ja-writing/skills/cognitive-rhythm-writing/SKILL.md)

## skill-authoring

[`skill-authoring`](skill-authoring/skills/skill-authoring/SKILL.md) は、スキルを作成・改善する。たとえば `$skill-authoring 箇条書きの読書メモを整理するスキルを作って` と依頼する。

初稿と評価には Anthropic の `skill-creator`、初稿・改稿のレビューには Matt Pocock の `writing-for-agents` を使う。両方を同梱しているので、追加のインストールは不要。評価用のスクリプトを使う場合は[実行環境と結果の配置](skill-authoring/skills/skill-authoring/references/evaluation.md)を参照する。

## 外部由来のスキル

`ja-writing` の 2 つのスキルは k16shikano の public gist を [Unlicense](ja-writing/LICENSE) に基づいて再配布している。
原本の URL は [同期元の一覧](../scripts/ci/external-skills.yml) と各 `SKILL.md` の frontmatter にある。

`skill-authoring` の[本体](skill-authoring/skills/skill-authoring/LICENSE)は MIT。次の 2 つは[同期元とコミット](skill-authoring/skills/skill-authoring/references/sources.json)を記録し、それぞれのライセンスで再配布している。

- [anthropics/skills](https://github.com/anthropics/skills/tree/main/skills/skill-creator) の `skill-creator`（[Apache-2.0](skill-authoring/skills/skill-authoring/references/skill-creator/LICENSE.txt)）
- [mattpocock/skills](https://github.com/mattpocock/skills/tree/main/skills/productivity/writing-for-agents) の `writing-for-agents`（[MIT](skill-authoring/skills/skill-authoring/references/writing-for-agents/LICENSE)）

個別のスキルとして検出されないよう、同梱する各 `SKILL.md` を `guide.md` に改名し、`SKILL-MECHANICS.md` からの参照も合わせている。
評価画面の `viewer.html` からは、使われていない通知用の要素とその CSS・JavaScript を除いている。

[GitHub Actions](../.github/workflows/sync-external-skills.yaml) が毎日[同期スクリプト](../scripts/ci/sync-external-skills.nu)を実行し、変更があれば PR を作成する。`skill-authoring` では、前回記録したコミットと上流の `main` を比較し、通常のテキストファイルの追加・変更・削除・改名を反映する。同期元にない独自ファイルは残す。

ライセンスや権利表示の変更、シンボリックリンクやバイナリの追加、独自ファイルとの衝突を検出した場合は同期を止める。上流のファイルが移動・削除された場合は、更新 PR でスキル本体からのリンクも確認する。
