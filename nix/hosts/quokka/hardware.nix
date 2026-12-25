{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [ ./backup.nix ];
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware = {
    enableRedistributableFirmware = true;
    cpu.intel.updateMicrocode = true;
    graphics = {
      enable = true;
      extraPackages = [ pkgs.intel-media-driver ];
    };
  };

  assertions = [
    {
      assertion =
        config.users.users.suree.openssh.authorizedKeys.keys != [ ]
        && config.users.users.suree.hashedPasswordFile != null;
      message = "Provide suree's SSH public key and a local password hash file outside this flake.";
    }
    {
      assertion = config.services.getty.autologinUser == null;
      message = "Do not enable console autologin on the physical host.";
    }
  ];

  boot = {
    initrd = {
      availableKernelModules = [
        "nvme"
        "xhci_pci"
        "ahci"
        "usbhid"
        "usb_storage"
        "uas"
        "sd_mod"
      ];
      services.lvm.enable = true;
    };
    kernelModules = [
      "kvm-intel"
      "i915"
    ];

    loader = {
      efi.efiSysMountPoint = "/boot/efi";
    };
  };

  # private flake で各マウント先の device に既存の /dev/disk/by-uuid/... を指定する。
  fileSystems = {
    "/".fsType = "ext4";
    "/boot".fsType = "ext4";
    "/boot/efi" = {
      fsType = "vfat";
      options = [ "umask=0077" ];
    };
    "/mnt/restic" = {
      fsType = "ext4";
      options = [
        "nofail"
        "x-systemd.device-timeout=15s"
      ];
    };
  };

  # size を指定すると NixOS がスワップファイルを作り直すことがある。
  swapDevices = [ { device = "/swap.img"; } ];

  networking.useNetworkd = true;
  networking.useDHCP = false;
  systemd.network.networks."10-wired" = {
    matchConfig.Driver = "igc";
    networkConfig = {
      DHCP = "ipv4";
      IPv6AcceptRA = true;
    };
  };
}
