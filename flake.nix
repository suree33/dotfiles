{
  description = "Home Manager configuration of suree";

  nixConfig = {
    extra-substituters = [
      "https://cache.numtide.com"
      "https://nix-community.cachix.org"
      "https://devenv.cachix.org"
      "https://nix-darwin.cachix.org"
    ];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
      "nix-darwin.cachix.org-1:LxMyKzQk7Uqkc1Pfq5uhm9GSn07xkERpy+7cpwc006A="
    ];
  };

  inputs = {
    # Specify the source of Home Manager and Nixpkgs.
    flake-parts.url = "github:hercules-ci/flake-parts";
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
    };
    op-shell-plugins = {
      url = "github:1Password/shell-plugins";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Agent Skills のソース（一覧は .config/nix/home-manager/modules/agent-skills/skills.nix）
    agent-skills = {
      url = "github:Suree33/agent-skills";
      flake = false;
    };
    contextual-commits = {
      url = "github:berserkdisruptors/contextual-commits";
      flake = false;
    };
    openai-skills = {
      url = "github:openai/skills";
      flake = false;
    };
    imozuru = {
      url = "github:MaryCache/imozuru";
      flake = false;
    };
    yomiyasu = {
      url = "github:nanaism/yomiyasu";
      flake = false;
    };
    modern-web-guidance = {
      url = "github:GoogleChrome/modern-web-guidance";
      flake = false;
    };
    cursor-plugins = {
      url = "github:cursor/plugins";
      flake = false;
    };
  };

  outputs =
    { flake-parts, ... }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
      perSystem =
        { pkgs, system, ... }:
        let
          inherit (inputs.nixpkgs) lib;
          # 自作パッケージ: .config/nix/packages/<name>/default.nix を自動で読み込む。
          # meta.platforms に合わないものはそのシステムでは公開しない（just update-packages の対象からも外れる）。
          packageDir = ./.config/nix/packages;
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
              nixfmt-rfc-style
              statix
              deadnix
              inputs.home-manager.packages.${system}.default
            ];
          };
        };
      flake =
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
          # 他の flake から使う部品
          lib = { inherit mkHome; };
          homeModules.mac = ./.config/nix/profiles/mac/home.nix;
          darwinModules.mac = ./.config/nix/profiles/mac/darwin.nix;

          homeConfigurations = {
            "suree" = mkHome {
              system = "x86_64-linux";
              modules = [ ./.config/nix/hosts/quokka/home.nix ];
            };
            # CI で mac プロファイルを build するためだけの構成
            "ci-mac" = mkHome {
              system = "aarch64-darwin";
              modules = [
                ./.config/nix/profiles/mac/home.nix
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
              ./.config/nix/profiles/mac/darwin.nix
              { system.primaryUser = "runner"; }
            ];
          };
        };
    };
}
