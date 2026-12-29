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
      validateAtBuild = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "SKILL.md の name 検証をビルド時に移すか。source がパッケージ由来のときに使う。";
      };
    };
  };

  linksUnder =
    dir: skills:
    lib.mapAttrs' (name: skill: lib.nameValuePair "${dir}/${name}" { inherit (skill) source; }) skills;

  skillName =
    skill:
    let
      lines = lib.splitString "\n" (builtins.readFile "${skill.source}/SKILL.md");
      nameLines = builtins.filter (l: lib.hasPrefix "name:" l) lines;
    in
    if nameLines == [ ] then
      null
    else
      lib.trim (
        builtins.replaceStrings [ "\"" "'" ] [ "" "" ] (lib.removePrefix "name:" (builtins.head nameLines))
      );

  checkSkillName =
    name: skill:
    pkgs.runCommand "check-skill-name-${name}" { } ''
      name="$(sed -n '/^name:/{s/^name://;p;q;}' "${skill.source}/SKILL.md" | sed -e 's/"//g' -e "s/'//g" -e 's/^[ \t\r]*//' -e 's/[ \t\r]*$//')"
      if [ -z "$name" ] || [ "$name" != "${name}" ]; then
        echo "my.agentSkills.${name}: SKILL.md の name ($name) がキーと一致しません" >&2
        exit 1
      fi
      touch "$out"
    '';

  evalSkills = lib.filterAttrs (_: skill: !skill.validateAtBuild) cfg;
  buildCheckSkills = lib.filterAttrs (_: skill: skill.validateAtBuild) cfg;
in
{
  options.my.agentSkills = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule skillModule);
    default = { };
    description = "配置する Agent Skills。キーはスキルの name と一致させる。";
  };

  config = {
    my.agentSkills = lib.mapAttrs (_: lib.mapAttrs (_: lib.mkDefault)) (
      import ./skills.nix { inherit inputs; }
    );

    assertions = lib.mapAttrsToList (name: skill: {
      assertion = skillName skill == name;
      message = "my.agentSkills.${name}: SKILL.md の name (${toString (skillName skill)}) がキーと一致しません";
    }) evalSkills;

    home.checks = lib.mapAttrsToList checkSkillName buildCheckSkills;

    home.file =
      linksUnder ".agents/skills" cfg
      // linksUnder "${claudeDir}/skills" (lib.filterAttrs (_: skill: skill.claude) cfg);
  };
}
