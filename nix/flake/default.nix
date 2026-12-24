{ inputs, lib, ... }:
{
  imports = [ ./hosts.nix ];

  systems = [
    "x86_64-linux"
    "aarch64-darwin"
  ];

  perSystem =
    { pkgs, system, ... }:
    let
      packageDir = ../packages;
      packageNames = builtins.attrNames (
        lib.filterAttrs (
          name: type: type == "directory" && builtins.pathExists (packageDir + "/${name}/default.nix")
        ) (builtins.readDir packageDir)
      );
      localPackages = lib.filterAttrs (_: lib.meta.availableOn pkgs.stdenv.hostPlatform) (
        lib.genAttrs packageNames (name: pkgs.callPackage (packageDir + "/${name}") { })
      );
    in
    {
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };

      packages = localPackages;

      formatter = pkgs.nixfmt-tree;

      devShells.default = pkgs.mkShell {
        packages = with pkgs; [
          just
          git
          python3
          ruff
          nushell
          fish
          coreutils
          nixfmt
          statix
          deadnix
          actionlint
          gitleaks
          tirith
          shellcheck
          zip
          unzip
          inputs.home-manager.packages.${system}.default
        ];
      };
    };
}
