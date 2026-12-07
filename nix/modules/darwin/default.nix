{ pkgs, inputs, ... }:

let
  localPkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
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
  imports = [
    ../home
    ../home/programs/claude-code
    ../home/programs/ghostty
  ];

  my.agentSkills.yomiyasu.claude = false;

  home = {
    packages = with pkgs; [
      appcleaner
      mas
      containerWithCompose
      localPkgs.evlat
    ];
  };

  # Evlat は Sparkle で自分を更新するが、copyApps が `dot switch` のたびに nix の版へ戻すため止める。
  # 更新は update-packages ワークフローの PR で受け取る
  targets.darwin.defaults."dev.kalaomer.evlat" = {
    SUEnableAutomaticChecks = false;
    SUAutomaticallyUpdate = false;
  };

  launchd.agents.opencode-server-for-hex = {
    enable = true;
    config = {
      ProgramArguments = [
        "${llmAgents.opencode2}/bin/opencode2"
        "service"
        "start"
      ];
      RunAtLoad = true;
      StartInterval = 600;
    };
  };

  services.colima = {
    enable = true;
    # profiles を定義するとモジュール既定の default プロファイルが丸ごと置き換わるため、既定値も再指定する
    profiles.default = {
      isActive = true;
      isService = true;
      setDockerHost = true;
      mutableSettings = true;
      settings = {
        cpu = 4;
        memory = 8;
        # rosetta は vmType = "vz" が必須
        vmType = "vz";
        rosetta = true;
      };
    };
  };
}
