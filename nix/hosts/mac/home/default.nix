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
    localPkgs.paco
    (callPackage ./container { inherit (localPkgs) container-compose; })
  ];

  # copyApps が適用時に Nix の版へ戻すため、Paco の自動更新を止める。
  targets.darwin.defaults."jp.kiok.paco" = {
    SUEnableAutomaticChecks = false;
    SUAutomaticallyUpdate = false;
  };
}
