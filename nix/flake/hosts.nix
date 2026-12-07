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
        users.${user}.imports = [ ../hosts/mac/home.nix ];
      };
    };
in
{
  flake = {
    darwinModules.mac = mac;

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
