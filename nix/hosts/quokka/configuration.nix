{
  imports = [
    ./network.nix
    ./runtime.nix
    ./containers.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  networking.hostName = "quokka";

  users.users.suree = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
  };

  time.timeZone = "Asia/Tokyo";
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  system.stateVersion = "26.11";
}
