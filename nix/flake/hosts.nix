{ inputs, ... }:
let
  quokka = {
    imports = [
      inputs.home-manager.nixosModules.home-manager
      ../hosts/quokka/configuration.nix
    ];
    nixpkgs.config.allowUnfree = true;
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      extraSpecialArgs = { inherit inputs; };
      users.suree.imports = [ ../hosts/quokka ];
    };
  };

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

    nixosModules = {
      inherit quokka;
      quokkaHost.imports = [
        quokka
        ../hosts/quokka/hardware.nix
      ];
    };

    nixosConfigurations.quokka = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        quokka
        ../hosts/quokka/vm.nix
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
