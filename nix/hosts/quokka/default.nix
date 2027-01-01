{
  pkgs,
  inputs,
  ...
}:
let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [
    ../../modules/home
    inputs.rex.homeManagerModules.default
    ./firecrawl-local
    ./den
    ./dsh
    ./rclone-dropbox
  ];

  home = {
    username = "suree";
    homeDirectory = "/home/suree";

    packages = with pkgs; [
      wrangler
      himalaya
      gws
      rclone
      cloudflared
      cf
      llmAgents.firecrawl-local

      llmAgents.dsh

      ghostty.terminfo
    ];
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
  };

  programs.t3code = {
    enable = true;
    package = llmAgents.t3code;
    server.enable = true;
  };

  services.rex.enable = true;

  systemd.user.services.t3code.Service = {
    StandardOutput = "null";
    StandardError = "journal";
  };
}
