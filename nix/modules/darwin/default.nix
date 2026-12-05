{ pkgs, inputs, ... }:

let
  localPkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
  # container はプラグインを CONTAINER_INSTALL_ROOT（既定は自分の store path）の libexec からしか探さない。
  # store は書き換えられないので、compose プラグインと合成した prefix を作り、install root をそこへ向ける。
  containerWithCompose = pkgs.symlinkJoin {
    name = "container-with-compose-${pkgs.container.version}";
    paths = [
      pkgs.container
      localPkgs.container-compose
    ];
    nativeBuildInputs = [ pkgs.makeBinaryWrapper ];
    # `container system start` は環境変数を見ず、実行中のバイナリのパスから install root と
    # apiserver の場所を決める。そのため実体をこの prefix にコピーして、そこから起動させる
    postBuild = ''
      for bin in container container-apiserver; do
        rm "$out/bin/$bin" "$out/bin/.$bin-wrapped"
        cp ${pkgs.container}/bin/.$bin-wrapped "$out/bin/.$bin-wrapped"
        makeWrapper "$out/bin/.$bin-wrapped" "$out/bin/$bin" \
          --inherit-argv0 --set CONTAINER_INSTALL_ROOT "$out"
      done
    '';
  };
in
{
  my.agentSkills.yomiyasu.claude = false;

  home = {
    packages = with pkgs; [
      appcleaner
      mas
      containerWithCompose
    ];
  };

  programs = {
    _1password-shell-plugins = {
      enable = true;
      plugins = with pkgs; [ gh ];
    };
  };

  imports = [
    inputs.op-shell-plugins.hmModules.default
    ../home
    ../home/programs/claude-code
  ];
}
