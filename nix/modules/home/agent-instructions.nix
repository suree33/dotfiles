{ config, lib, ... }:
let
  common = config.my.agentInstructions.common;
  withCommon = file: common + "\n" + builtins.readFile file;
in
{
  options.my.agentInstructions.common = lib.mkOption {
    type = lib.types.lines;
    description = "全エージェントが読む指示。環境ごとの共通指示もここに追記する。";
  };

  config = {
    my.agentInstructions.common = lib.mkBefore (builtins.readFile ../../../agents/AGENTS.base.md);

    programs = {
      codex.context = withCommon ../../../agents/codex.md;
      claude-code.context = withCommon ../../../agents/claude-code.md;
      pi-coding-agent.context = common;
    };
  };
}
