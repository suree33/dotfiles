{ inputs, ... }:
let
  mkHome =
    { system, modules }:
    inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
      extraSpecialArgs = { inherit inputs; };
      inherit modules;
    };
in
{
  flake = {
    # 他の flake から使う部品
    lib = { inherit mkHome; };
    homeModules.mac = ../modules/darwin;
    darwinModules.mac = ../modules/darwin/system.nix;

    homeConfigurations = {
      "suree" = mkHome {
        system = "x86_64-linux";
        modules = [ ../modules/linux/quokka.nix ];
      };
      # CI で mac プロファイルを build するためだけの構成
      "ci-mac" = mkHome {
        system = "aarch64-darwin";
        modules = [
          ../modules/darwin
          {
            home.username = "runner";
            home.homeDirectory = "/Users/runner";
          }
        ];
      };
    };
    # CI で darwinModules.mac を評価するためだけの構成
    darwinConfigurations."ci-mac" = inputs.nix-darwin.lib.darwinSystem {
      modules = [
        ../modules/darwin/system.nix
        { system.primaryUser = "runner"; }
      ];
    };
  };
}
