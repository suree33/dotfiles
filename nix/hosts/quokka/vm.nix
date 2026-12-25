{ modulesPath, pkgs, ... }:
{
  imports = [ (modulesPath + "/virtualisation/qemu-vm.nix") ];
  virtualisation = {
    graphics = false;
    memorySize = 3072;
    cores = 2;
    diskSize = 8192;
  };
  # Without KVM, udev can take longer than 90 seconds to expose the serial console.
  boot.kernelParams = [ "systemd.default_device_timeout_sec=400s" ];
  systemd.services.docker.after = [ "home-manager-suree.service" ];
  home-manager.users.suree.systemd.user.services = {
    den.Unit.ConditionPathExists = [
      "%h/.config/den/env"
      "%h/services/den/server.ts"
    ];
    dsh.Unit.ConditionPathExists = "%h/.config/dsh/env";
    rclone-dropbox.Unit.ConditionPathExists = "%h/.config/rclone/rclone.conf";
  };
  services.getty.autologinUser = "suree";
  environment.systemPackages = with pkgs; [
    cowsay
    lolcat
  ];
}
