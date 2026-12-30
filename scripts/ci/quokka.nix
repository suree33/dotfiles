flake:
let
  vm = flake.nixosConfigurations.quokka.config;
  host =
    (flake.inputs.nixpkgs.lib.nixosSystem {
      modules = [
        flake.nixosModules.quokkaHost
        {
          users.users.suree = {
            openssh.authorizedKeys.keys = [ "ssh-ed25519 evaluation-only" ];
            hashedPasswordFile = "/run/secrets/evaluation-only";
          };
          fileSystems = {
            "/".device = "/dev/test/root";
            "/boot".device = "/dev/test/boot";
            "/boot/efi".device = "/dev/test/efi";
            "/mnt/restic".device = "/dev/test/backup";
          };
        }
      ];
    }).config;
in
assert vm.services.getty.autologinUser == "suree";
assert !vm.virtualisation.graphics;
assert !(vm.fileSystems ? "/mnt/restic");
assert host.services.getty.autologinUser == null;
assert !host.services.openssh.settings.PasswordAuthentication;
assert !(host.systemd.timers ? restic-hdd-backup);
assert builtins.elem 8420 host.networking.firewall.interfaces.tailscale0.allowedTCPPorts;
assert vm.virtualisation.docker.daemon.settings.ip == "127.0.0.1";
assert !(host.virtualisation.docker.daemon.settings ? ip);
assert host.virtualisation.docker.enable;
{
  vm = vm.system.build.vm.drvPath;
  physical = host.system.build.toplevel.drvPath;
}
