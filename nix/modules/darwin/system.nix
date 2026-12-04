{ pkgs, config, ... }:
{
  nixpkgs = {
    hostPlatform = "aarch64-darwin";
    config.allowUnfree = true;
  };
  system = {
    stateVersion = 6;
    defaults = {
      # システム設定のスライダー最速値（単位 15ms）
      NSGlobalDomain = {
        KeyRepeat = 2;
        InitialKeyRepeat = 15;
      };
      # 長押しのアクセント候補を止め、Vim キーバインドでキーリピートを効かせる
      CustomUserPreferences."com.exafunction.windsurf".ApplePressAndHoldEnabled = false;
      dock = {
        autohide = true;
        autohide-delay = 0.0;
        expose-group-apps = true;
      };
    };
  };
  nix.enable = false;

  homebrew = {
    enable = true;
    enableFishIntegration = true;
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      cleanup = "zap";
    };
    taps = [
      "detachhead/tap"
      "anomalyco/tap"
    ];
    casks = [
      "detachhead/tap/rebased"
      "openlogi"
      "loop"
      "anomalyco/tap/hex"
      "zed-delta"
      "orchard"
      "tinycast"
    ];
    masApps = {
      "RunCat Neo" = 6757801838;
      Keka = 470158793;
      Amphetamine = 937984704;
      Xcode = 497799835;
    };
  };

  environment.shells = [ pkgs.fish ];
  programs.fish.enable = true;
  users.users.${config.system.primaryUser}.shell = pkgs.fish;

  security.pam.services.sudo_local.touchIdAuth = true;
}
