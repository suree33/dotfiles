{ config, lib, ... }:
{
  options.dotfiles.homebrew.enableThaw = lib.mkEnableOption "Thaw on this Mac (requires macOS 27 or later)";

  config.homebrew = {
    enable = true;
    enableFishIntegration = true;
    enableZshIntegration = true;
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
      "coteditor"
    ] ++ lib.optional config.dotfiles.homebrew.enableThaw "thaw";
    masApps = {
      "RunCat Neo" = 6757801838;
      Keka = 470158793;
      Amphetamine = 937984704;
      Xcode = 497799835;
    };
  };
}
