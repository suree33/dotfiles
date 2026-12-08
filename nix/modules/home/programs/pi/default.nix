{
  lib,
  pkgs,
  inputs,
  ...
}:
{
  programs.pi-coding-agent = {
    enable = true;
    package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi;
    # pi は起動時に lastChangelogVersion などを settings.json へ書き込む
    mutableSettings = true;
    settings = lib.importJSON ./agent/settings.json;
    context = ./agent/AGENTS.md;
    appendSystem = ./agent/APPEND_SYSTEM.md;
  };

  home.file = {
    ".pi/agent/extensions" = {
      source = ./agent/extensions;
      recursive = true;
    };
    ".pi/agent/prompts" = {
      source = ./agent/prompts;
      recursive = true;
    };
  };
}
