use std/xml

export def latest-release []: record -> record {
    $in
    | xml xaccess [rss channel item {|item| 'channel' not-in $item.content.tag } enclosure]
    | get attributes.url
    | parse -r '^https://paco-assets\.kiok\.jp/releases/Paco-(?<version>[0-9]+(?:\.[0-9]+)+)-(?<rev>[0-9]+)\.dmg$'
    | sort-by --natural --reverse rev
    | get 0
}

def main [current_rev: int] {
    let release = (http get --raw https://paco-assets.kiok.jp/appcast.xml | from xml | latest-release)
    if ($release.rev | into int) <= $current_rev { return }

    let name = $"Paco-($release.version)-($release.rev)"
    let dmg = (nix store prefetch-file --json $"https://paco-assets.kiok.jp/releases/($name).dmg" | from json)
    # ハッシュを更新する前に、DMG の署名が配布元と対象の版に一致することを確かめる。
    let requirement = $'=identifier "($name)" and anchor apple generic and certificate leaf[subject.OU] = "564X7RU5D4"'
    /usr/bin/codesign --verify --strict -R $requirement $dmg.storePath

    let file = 'nix/packages/paco/default.nix'
    open --raw $file
    | str replace --regex 'version = "[0-9.]+";' $'version = "($release.version)";'
    | str replace --regex 'rev = "[0-9]+";' $'rev = "($release.rev)";'
    | str replace --regex 'hash = "sha256-[^"]+";' $'hash = "($dmg.hash)";'
    | save --force $file
}
