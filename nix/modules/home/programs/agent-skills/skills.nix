{ inputs }:
let
  # self 全体を展開すると、リポジトリのどの変更でも全スキルの store path が変わる
  ask-agents = ../../../../../plugins/ask-agents/skills;
  ja-writing = ../../../../../plugins/ja-writing/skills;
  skill-authoring = ../../../../../plugins/skill-authoring/skills;
in
{
  ask-claude.source = "${ask-agents}/ask-claude";
  ask-codex.source = "${ask-agents}/ask-codex";
  cognitive-rhythm-writing.source = "${ja-writing}/cognitive-rhythm-writing";
  japanese-tech-writing.source = "${ja-writing}/japanese-tech-writing";
  skill-authoring.source = "${skill-authoring}/skill-authoring";

  contextual-commit.source = "${inputs.contextual-commits}/skills/contextual-commit";
  recall.source = "${inputs.contextual-commits}/skills/recall";

  gh-stack.source = "${inputs.gh-stack}/skills/gh-stack";
  modern-web-guidance.source = "${inputs.modern-web-guidance}/skills/modern-web-guidance";
  yeet.source = "${inputs.openai-skills}/skills/.curated/yeet";
  imozuru.source = "${inputs.imozuru}/skills/imozuru";
  imogui.source = "${inputs.imozuru}/skills/imogui";
  yomiyasu.source = "${inputs.yomiyasu}/skills/yomiyasu";

  deslop.source = "${inputs.cursor-plugins}/cursor-team-kit/skills/deslop";
  control-ui.source = "${inputs.cursor-plugins}/cursor-team-kit/skills/control-ui";
  control-cli.source = "${inputs.cursor-plugins}/cursor-team-kit/skills/control-cli";
}
