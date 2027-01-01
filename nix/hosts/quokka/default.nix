{
  pkgs,
  inputs,
  llmAgents,
  ...
}:
{
  imports = [
    ../../modules/home
    ../../modules/home/programs/t3code.nix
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
  services.rex.enable = true;
}
