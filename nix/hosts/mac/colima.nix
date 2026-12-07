{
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
