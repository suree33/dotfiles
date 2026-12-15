const REFERENCES = 'plugins/skill-authoring/skills/skill-authoring/references'
const ROOT = path self ../..

# checkout せず、既存の配布物と同じ構成のテキストファイルだけを読み込む。
def blob [repo: path, object: string] {
    let file = ^git -C $repo cat-file blob $object | complete
    if $file.exit_code != 0 or ($file.stdout | describe) != 'string' {
        error make {msg: $"cannot read ($object) as text: ($file.stderr)"}
    }
    $file.stdout
}

# 未使用の通知に透明な要素が残り、ほかの表示切替と合わせて Tirith が警告する。
# 上流で使われ始めた場合は、呼び出し元を残したまま配布しない。
def adapt-viewer [html: string] {
    let viewer = $html
        | str replace --regex '(?m)^    /\* ---- Toast ---- \*/\n    \.toast \{[^}]*\}\n    \.toast\.visible \{[^}]*\}\n' ''
        | str replace "  <!-- Toast -->\n  <div class=\"toast\" id=\"toast\"></div>\n\n" ''
        | str replace --regex '(?m)^    // ---- Toast ----\n    function showToast\(message\) \{[^}]*\}\n\n' ''
    if $viewer =~ '(?i)\b(?:show)?toast\b' {
        error make {msg: 'review upstream toast usage in eval-viewer/viewer.html'}
    }
    if $viewer == $html { return $html }
    $viewer | str replace '<!DOCTYPE html>' "<!DOCTYPE html>\n<!-- Modified by suree33: removed the unused toast styles, element and function. -->"
}

export def changes [repo: path, source: record, dest: path] {
    let license = $dest | path join ($source.license | path basename)
    if (blob $repo $"HEAD:($source.license)") != (open --raw $license) {
        error make {msg: $"($source.repo) license changed; review before redistributing"}
    }

    let files = ^git -C $repo ls-tree -r '--format=%(objectmode) %(objectname) %(path)' $"HEAD:($source.path)"
        | lines
        | parse '{mode} {hash} {path}'
    let expected = glob -D $"($dest)/**/*"
        | where {|file| $file != $license or ($source.license | path dirname) == $source.path }
        | each {|file| $file | path relative-to $dest }
        | each {|name| if $name == 'guide.md' { 'SKILL.md' } else { $name } }
        | sort
    if ($files.path | sort) != $expected or ($files | any {|f| $f.mode not-in ['100644' '100755'] }) {
        error make {msg: $"($source.repo) file list or type changed; review before redistributing"}
    }

    $files | each {|file|
        let name = if $file.path == 'SKILL.md' { 'guide.md' } else { $file.path }
        let upstream = blob $repo $file.hash
        let content = if $name == 'SKILL-MECHANICS.md' {
            $upstream | str replace --all 'SKILL.md' 'guide.md'
        } else if $name == 'eval-viewer/viewer.html' {
            adapt-viewer $upstream
        } else { $upstream }
        if $content != (open --raw ($dest | path join $name)) {
            {
                target: ($REFERENCES | path join ($source.path | path basename) $name)
                content: $content
                executable: ($file.mode == '100755')
            }
        }
    }
}

export def main [] {
    let manifest = $REFERENCES | path join sources.json
    let sources = open ($ROOT | path join $manifest)
    mut updates = []
    mut revisions = []
    for source in $sources {
        let repo = mktemp --directory
        let result = try {
            ^git clone --quiet --bare --depth 1 --no-tags --branch main $"https://github.com/($source.repo).git" $repo
            let dest = $ROOT | path join $REFERENCES ($source.path | path basename)
            {files: (changes $repo $source $dest), revision: (^git -C $repo rev-parse HEAD | str trim)}
        } catch {|err|
            rm -r $repo
            error make $err
        }
        rm -r $repo
        # 対象外のスキルだけが更新された場合は revision を動かさない。
        if ($result.files | is-empty) {
            $revisions ++= [$source]
        } else {
            $updates ++= $result.files
            $revisions ++= [($source | update revision $result.revision)]
        }
    }
    if ($updates | is-not-empty) {
        $updates ++= [{target: $manifest, content: (($revisions | to json --indent 2) + "\n")}]
    }
    $updates
}
