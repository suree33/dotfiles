{ inputs }:
let
  # self 全体を展開すると、リポジトリのどの変更でも全スキルの store path が変わる
  local = ../../../../../skills;
in
{
  ask-claude.source = "${local}/ask-claude";
  ask-codex.source = "${local}/ask-codex";
  cognitive-rhythm-writing.source = "${local}/external/cognitive-rhythm-writing";
  japanese-tech-writing.source = "${local}/external/japanese-tech-writing";

  contextual-commit.source = "${inputs.contextual-commits}/skills/contextual-commit";
  recall.source = "${inputs.contextual-commits}/skills/recall";

  modern-web-guidance.source = "${inputs.modern-web-guidance}/skills/modern-web-guidance";
  yeet.source = "${inputs.openai-skills}/skills/.curated/yeet";
  imozuru.source = "${inputs.imozuru}/skills/imozuru";
  imogui.source = "${inputs.imozuru}/skills/imogui";
  yomiyasu.source = "${inputs.yomiyasu}/skills/yomiyasu";

  deslop.source = "${inputs.cursor-plugins}/cursor-team-kit/skills/deslop";
  control-ui.source = "${inputs.cursor-plugins}/cursor-team-kit/skills/control-ui";
  control-cli.source = "${inputs.cursor-plugins}/cursor-team-kit/skills/control-cli";
}
