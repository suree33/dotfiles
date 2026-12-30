{ modulesPath, pkgs, ... }:
{
  imports = [ (modulesPath + "/virtualisation/qemu-vm.nix") ];
  virtualisation.graphics = false;
  virtualisation.memorySize = 3072;
  services.getty.autologinUser = "suree";
  environment.systemPackages = with pkgs; [
    cowsay
    lolcat
  ];
}
