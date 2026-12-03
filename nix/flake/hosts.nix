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
        ../modules/darwin/system.nix
      ];

      # Home Manager はホームディレクトリをここから読む（nix-darwin の既定は null）
      users.users.${user}.home = "/Users/${user}";

      home-manager = {
        useGlobalPkgs = true;
        backupFileExtension = "hm-backup";
        extraSpecialArgs = { inherit inputs; };
        users.${user}.imports = [ ../modules/darwin ];
      };
    };
in
{
  flake = {
    # 他の flake から使う部品
    darwinModules.mac = mac;

    homeConfigurations."suree" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "x86_64-linux";
        config.allowUnfree = true;
      };
      extraSpecialArgs = { inherit inputs; };
      modules = [ ../modules/linux/quokka.nix ];
    };

    darwinConfigurations."ci-mac" = inputs.nix-darwin.lib.darwinSystem {
      modules = [
        mac
        { system.primaryUser = "runner"; }
      ];
    };
  };
}
