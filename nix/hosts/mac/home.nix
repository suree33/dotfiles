{ pkgs, inputs, ... }:
let
  localPkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [
    ../../modules/home
    ../../modules/home/programs/claude-code
    ../../modules/home/programs/evlat
    ../../modules/home/programs/ghostty
    ./colima.nix
    ./opencode-server.nix
  ];

  my.agentSkills.yomiyasu.claude = false;

  home.packages = with pkgs; [
    appcleaner
    mas
    (callPackage ./container.nix { inherit (localPkgs) container-compose; })
  ];
}
