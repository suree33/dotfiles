{ inputs, ... }:
let
  mac =
    { config, ... }:
    let
      user = config.system.primaryUser;
    in
    {
      imports = [
        inputs.home-manager.darwinModules.home-manager
        ../hosts/mac
      ];

      # Home Manager はホームディレクトリをここから読む（nix-darwin の既定は null）
      users.users.${user}.home = "/Users/${user}";

      home-manager = {
        useGlobalPkgs = true;
        backupFileExtension = "hm-backup";
        extraSpecialArgs = { inherit inputs; };
        users.${user}.imports = [ ../hosts/mac/home ];
      };
    };
in
{
  flake = {
    darwinModules.mac = mac;

    nixosConfigurations.quokka = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ({ modulesPath, ... }: {
          imports = [ (modulesPath + "/virtualisation/qemu-vm.nix") ];
          virtualisation.graphics = false;
          virtualisation.memorySize = 3072;
          services.getty.autologinUser = "suree";
        })
        inputs.home-manager.nixosModules.home-manager
        ../hosts/quokka/configuration.nix
        {
          nixpkgs.config.allowUnfree = true;
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            extraSpecialArgs = { inherit inputs; };
            users.suree.imports = [ ../hosts/quokka ];
          };
        }
      ];
    };

    homeConfigurations."suree" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "x86_64-linux";
        config.allowUnfree = true;
      };
      extraSpecialArgs = { inherit inputs; };
      modules = [ ../hosts/quokka ];
    };

    darwinConfigurations."ci-mac" = inputs.nix-darwin.lib.darwinSystem {
      modules = [
        mac
        { system.primaryUser = "runner"; }
      ];
    };
  };
}
