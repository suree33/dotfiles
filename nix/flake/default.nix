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
      # 自作パッケージ: nix/packages/<name>/default.nix を自動で読み込む。
      # meta.platforms に合わないものはそのシステムでは公開しない（just update-packages の対象からも外れる）。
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
      # ホストの home-manager と同じ nixpkgs 設定にそろえる
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };

      packages = localPackages;

      devShells.default = pkgs.mkShell {
        packages = with pkgs; [
          just
          nushell
          nixfmt-rfc-style
          statix
          deadnix
          inputs.home-manager.packages.${system}.default
        ];
      };
    };
}
