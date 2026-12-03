# Agent Skills を ~/.agents/skills と Claude Code のスキルディレクトリに配置する。
# ~/.agents/skills は Codex・Gemini CLI・OpenCode・Cursor・Copilot・Hermes が読む共通の置き場。
# Claude Code はそこを読まない（2026-11 時点）ため、Claude Code 側にも同じスキルを置く。
# ソースのバージョンは flake.lock で固定し、`just update <input>` で更新する。
#
# npx skills からの移行時は、switch の前に既存の ~/.agents/skills/<name>、
# ~/.claude/skills/<name>（相対 symlink を含む）、~/.agents/.skill-lock.json を退避・削除する。
# 管理外の symlink は `-b hm-backup` でも退避されず switch が止まり、
# 実体ディレクトリは <name>.hm-backup として残って重複スキルとして読まれるため。
{
  config,
  lib,
  inputs,
  ...
}:
let
  cfg = lib.filterAttrs (_: skill: skill.enable) config.my.agentSkills;

  # programs.claude-code が有効なら CLAUDE_CONFIG_DIR と同じ場所、無効なら Claude Code の既定の場所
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

  # SKILL.md のフロントマターから name を取り出す（クォートは外す）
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
in
{
  options.my.agentSkills = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule skillModule);
    default = { };
    description = "配置する Agent Skills。キーはスキルの name と一致させる。";
  };

  config = {
    # 共通スキルは値ごとに mkDefault にして、ホストで source の上書きや enable = false ができるようにする
    my.agentSkills = lib.mapAttrs (_: lib.mapAttrs (_: lib.mkDefault)) (
      import ./skills.nix { inherit inputs; }
    );

    assertions = lib.mapAttrsToList (name: skill: {
      assertion = skillName skill == name;
      message = "my.agentSkills.${name}: SKILL.md の name (${toString (skillName skill)}) がキーと一致しません";
    }) cfg;

    home.file =
      linksUnder ".agents/skills" cfg
      // linksUnder "${claudeDir}/skills" (lib.filterAttrs (_: skill: skill.claude) cfg);
  };
}
