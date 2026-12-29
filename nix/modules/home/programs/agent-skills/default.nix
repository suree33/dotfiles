{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = lib.filterAttrs (_: skill: skill.enable) config.my.agentSkills;

  claudeDir =
    if config.programs.claude-code.enable then
      lib.removePrefix "${config.home.homeDirectory}/" config.programs.claude-code.configDir
    else
      ".claude";

  skillModule = {
    options = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "配置するか。共通スキルをホストで外すときは false にする。";
      };
      source = lib.mkOption {
        type = lib.types.path;
        description = "SKILL.md を含むスキルのディレクトリ。";
      };
      claude = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Claude Code 側にも配置するか。Claude Code のプラグインで入る場合は false にする。";
      };
    };
  };

  linksUnder =
    dir: skills:
    lib.mapAttrs' (name: skill: lib.nameValuePair "${dir}/${name}" { inherit (skill) source; }) skills;
in
{
  options.my.agentSkills = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule skillModule);
    default = { };
    description = "配置する Agent Skills。キーは配置先のディレクトリ名。";
  };

  config = {
    my.agentSkills = lib.mapAttrs (_: lib.mapAttrs (_: lib.mkDefault)) (
      import ./skills.nix { inherit inputs; }
    );

    home.file =
      linksUnder ".agents/skills" cfg
      // linksUnder "${claudeDir}/skills" (lib.filterAttrs (_: skill: skill.claude) cfg);

    home.checks = [
      (pkgs.runCommandLocal "check-agent-skills" { } ''
        for name in ${lib.escapeShellArgs (lib.attrNames cfg)}; do
          if [[ ! -f "${config.home-files}/.agents/skills/$name/SKILL.md" ]]; then
            echo "my.agentSkills.$name: SKILL.md が見つかりません" >&2
            exit 1
          fi
        done
        touch "$out"
      '')
    ];
  };
}
