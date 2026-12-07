{
  system.defaults = {
    # システム設定のスライダー最速値（単位 15ms）
    NSGlobalDomain = {
      KeyRepeat = 2;
      InitialKeyRepeat = 15;
    };
    # 長押しのアクセント候補を止め、Vim キーバインドでキーリピートを効かせる
    CustomUserPreferences."com.exafunction.windsurf".ApplePressAndHoldEnabled = false;
    dock = {
      autohide = true;
      autohide-delay = 0.0;
      expose-group-apps = true;
    };
  };

  security.pam.services.sudo_local.touchIdAuth = true;
}
