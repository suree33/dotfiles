{
  imports = [ ../../modules/darwin ];

  nixpkgs = {
    hostPlatform = "aarch64-darwin";
    config.allowUnfree = true;
  };
  system.stateVersion = 6;
  nix.enable = false;
}
