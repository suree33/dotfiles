{
  pkgs,
  inputs,
  ...
}:
let
  localPkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [
    ../../modules/home
    inputs.rex.homeManagerModules.default
    ./firecrawl-local.nix
    ./den.nix
    ./rclone-dropbox.nix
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
      localPkgs.firecrawl-local

      llmAgents.dsh

      ghostty.terminfo
    ];
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
  };
  services.rex.enable = true;
}
