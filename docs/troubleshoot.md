# トラブルシューティング

## `ignoring untrusted substituter` でキャッシュが利用できない

### 症状

`just switch` 実行時に以下のような警告が出て、バイナリキャッシュが使われずビルドが走る。

```plaintext
ignoring untrusted substituter 'https://cache.numtide.com', you are not a trusted user
```

### 原因

`flake.nix` の `nixConfig.extra-substituters` で追加した substituter は、Nix デーモンから **trusted user** と認識されているユーザーでないと利用できない。
デフォルトでは `root` のみが trusted user のため、一般ユーザーが `nix` コマンドを実行しても追加の substituter が無視される。

### 解決策

`/etc/nix/nix.conf` に自分のユーザー名を `trusted-users` へ追加する。

```sh
sudo vim /etc/nix/nix.conf
```

```ini
# /etc/nix/nix.conf
trusted-users = root <username>
```

設定を反映するため、Nix デーモンを再起動する。

```sh
sudo launchctl kickstart -k system/org.nixos.nix-daemon
```

その後 `just switch` を再実行すると、キャッシュが利用されてビルドがスキップされるようになる。
