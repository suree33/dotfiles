# 全ホスト共通の Agent Skills。
# 追加するときは、リポジトリを flake.nix の inputs に（flake = false で）足し、ここに 1 行足す。
# ホスト固有のスキルは各ホストの home.nix で my.agentSkills に追加する。
{ inputs }:
{
  ask-codex.source = "${inputs.agent-skills}/skills/ask-codex";
  cognitive-rhythm-writing.source = "${inputs.agent-skills}/skills/external/cognitive-rhythm-writing";
  japanese-tech-writing.source = "${inputs.agent-skills}/skills/external/japanese-tech-writing";
  knowledge.source = "${inputs.agent-skills}/skills/knowledge";

  contextual-commit.source = "${inputs.contextual-commits}/skills/contextual-commit";
  recall.source = "${inputs.contextual-commits}/skills/recall";

  modern-web-guidance.source = "${inputs.modern-web-guidance}/skills/modern-web-guidance";
  yeet.source = "${inputs.openai-skills}/skills/.curated/yeet";
  imozuru.source = "${inputs.imozuru}/skills/imozuru";
  yomiyasu.source = "${inputs.yomiyasu}/skills/yomiyasu";

  # pstack が参照する cursor-team-kit のスキル。cursor-team-kit は Claude Code 向けに配布されていないため個別に置く
  deslop.source = "${inputs.cursor-plugins}/cursor-team-kit/skills/deslop";
  control-ui.source = "${inputs.cursor-plugins}/cursor-team-kit/skills/control-ui";
  control-cli.source = "${inputs.cursor-plugins}/cursor-team-kit/skills/control-cli";
}
