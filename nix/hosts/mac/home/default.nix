{ pkgs, inputs, ... }:
let
  localPkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [
    ../../../modules/home
    ./colima
    ./opencode-server
  ];

  programs.claude-code.enable = true;
  programs.ghostty.enable = true;
  my.evlat.enable = true;
  my.agentSkills.yomiyasu.claude = false;

  home.packages = with pkgs; [
    appcleaner
    mas
    (callPackage ./container { inherit (localPkgs) container-compose; })
  ];
}
