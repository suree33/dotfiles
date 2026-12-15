use std/assert
use sync-external-skills.nu [render raw-skill-url]

const CI = path self .
const REFERENCES = 'plugins/skill-authoring/skills/skill-authoring/references'
const ENTRY = {
    name: example-skill
    gist: 'https://gist.github.com/example/0123456789abcdef'
    author: example
    license: Unlicense
}
const ORIGINAL = "---\nname: example-skill\ndescription: Example\n---\n\n# Body\n"

def assert-error [text: string, expected: string] {
    let message = try { render $ENTRY $text; null } catch {|error| $error.msg }
    assert ($message != null) $"render must reject ($expected)"
    assert str contains $message $expected
}

def commit [repo: path, message: string] {
    ^git -C $repo add .
    ^git -C $repo -c user.email=test@example.invalid -c user.name=Test -c commit.gpgsign=false commit --quiet -m $message
}

def sync-guides [] {
    ^$nu.current-exe --no-config-file scripts/ci/sync-external-skills.nu | complete
}

def assert-rejected [reason: string, expected: string] {
    commit upstream $reason
    let result = sync-guides
    assert ($result.exit_code != 0) $"sync accepted ($reason)"
    assert str contains $result.stderr $expected
    assert equal (^git -C $REFERENCES status --porcelain) ''
}

def test-guides [tmp: path] {
    cd $tmp
    mkdir scripts/ci
    cp ($CI | path join sync-external-skills.nu) ($CI | path join authoring-guides.nu) scripts/ci
    'sources: []' | save scripts/ci/external-skills.yml

    $env.GIT_ALLOW_PROTOCOL = 'file'
    $env.GIT_CONFIG_NOSYSTEM = '1'
    $env.GIT_CONFIG_GLOBAL = $tmp | path join gitconfig
    ^git config --file $env.GIT_CONFIG_GLOBAL $"url.file://($tmp)/upstream.insteadOf" https://github.com/example/skills.git
    ^git init --quiet -b main upstream
    mkdir upstream/skills/example-skill upstream/skills/other
    'MIT' | save upstream/LICENSE
    'previous' | save upstream/skills/example-skill/SKILL.md
    'removed' | save upstream/skills/example-skill/old.md
    'moved' | save upstream/skills/example-skill/move.md
    'Apache' | save upstream/skills/other/LICENSE.txt
    'other' | save upstream/skills/other/SKILL.md
    commit upstream fixture
    let revision = ^git -C upstream rev-parse HEAD | str trim

    ^git init --quiet -b main $REFERENCES
    cp -r upstream/skills/example-skill upstream/skills/other $REFERENCES
    let dest = $REFERENCES | path join example-skill
    cp upstream/LICENSE $dest
    for name in [example-skill other] {
        mv ($REFERENCES | path join $name SKILL.md) ($REFERENCES | path join $name guide.md)
    }
    'local' | save ($dest | path join local.md)
    let manifest = $REFERENCES | path join sources.json
    [
        {repo: 'example/skills', path: 'skills/example-skill', license: LICENSE, revision: $revision}
        {repo: 'example/skills', path: 'skills/other', license: 'skills/other/LICENSE.txt', revision: $revision}
    ] | save $manifest

    $ORIGINAL | save --force upstream/skills/example-skill/SKILL.md
    rm upstream/skills/example-skill/old.md
    mkdir upstream/skills/example-skill/docs upstream/skills/example-skill/eval-viewer
    mv upstream/skills/example-skill/move.md 'upstream/skills/example-skill/docs/移動 先.md'
    '[guide](SKILL.md)' | save upstream/skills/example-skill/SKILL-MECHANICS.md
    let viewer = 'upstream/skills/example-skill/eval-viewer/viewer.html'
    "<!doctype html>\n    // ---- Toast ----\n    function showToast(message) {\n    }\n\n" | save $viewer
    'added' | save upstream/skills/other/new.md
    ^chmod +x upstream/skills/other/new.md
    commit upstream update
    let head = ^git -C upstream rev-parse HEAD | str trim
    let result = sync-guides
    assert equal $result.exit_code 0 $result.stderr
    assert equal (open $manifest | get revision) [$head $head]
    assert equal (open --raw ($dest | path join guide.md)) $ORIGINAL
    assert equal (open --raw ($dest | path join SKILL-MECHANICS.md)) '[guide](guide.md)'
    assert equal (open --raw ($dest | path join 'docs/移動 先.md')) 'moved'
    assert equal (open --raw ($REFERENCES | path join other/new.md)) 'added'
    ^test -x ($REFERENCES | path join other/new.md)
    for name in [SKILL.md old.md move.md] { assert not ($dest | path join $name | path exists) }
    assert equal (open --raw ($dest | path join LICENSE)) 'MIT'
    assert equal (open --raw ($REFERENCES | path join other/LICENSE.txt)) 'Apache'
    assert equal (open --raw ($dest | path join local.md)) 'local'
    let adapted = open --raw ($dest | path join eval-viewer/viewer.html)
    assert str contains $adapted 'Modified by suree33'
    assert not ($adapted | str contains 'showToast')

    commit $REFERENCES synced
    mkdir upstream/skills/license-checker/LICENSES
    'MIT' | save upstream/skills/license-checker/LICENSES/MIT.txt
    'readme' | save upstream/README.md
    commit upstream unrelated
    let again = sync-guides
    assert equal $again.exit_code 0 $again.stderr
    assert not ($again.stdout | str contains 'updated:')
    assert equal (^git -C $REFERENCES status --porcelain) ''

    let executable = $REFERENCES | path join other/new.md
    ^chmod -x $executable
    commit $REFERENCES local-mode
    rm upstream/skills/other/new.md
    assert-rejected mode 'local changes would be lost'
    ^chmod +x $executable
    commit $REFERENCES restore-mode

    'pending' | save --force upstream/skills/example-skill/SKILL.md
    'collision' | save upstream/skills/example-skill/local.md
    assert-rejected collision 'local changes would be lost'
    rm upstream/skills/example-skill/local.md
    for notice in [
        NOTICE
        LICENSES/MIT.txt
        THIRD_PARTY_NOTICES/MIT.txt
        skills/LICENSES/MIT.txt
        skills/example-skill/docs/LICENSES/MIT.txt
    ] {
        let file = 'upstream' | path join $notice
        mkdir ($file | path dirname)
        'notice' | save $file
        assert-rejected $notice 'notice change'
        rm $file
    }
    'Copyright 2026 Example' | save upstream/skills/other/header.md
    assert-rejected copyright 'rights notice'
    rm upstream/skills/other/header.md
    'duplicate' | save upstream/skills/other/guide.md
    assert-rejected duplicate 'skill entry point'
    rm upstream/skills/other/guide.md
    ^ln -s SKILL.md upstream/skills/other/link
    assert-rejected symlink 'special file'
    rm upstream/skills/other/link
    0x[00ff] | save upstream/skills/other/data.bin
    assert-rejected binary 'as text'
    rm upstream/skills/other/data.bin
    'changed' | save --force upstream/skills/other/LICENSE.txt
    assert-rejected license 'license changed'
    'Apache' | save --force upstream/skills/other/LICENSE.txt
    'showToast("Saved")' | save --append $viewer
    assert-rejected usage 'review upstream toast usage'
}

def main [] {
    let tmp = mktemp -d
    try { test-guides $tmp } finally { rm -r $tmp }

    let out = render $ENTRY $ORIGINAL
    assert equal $out.target 'plugins/ja-writing/skills/example-skill/SKILL.md'
    assert equal $out.content "---\nname: example-skill\ndescription: Example\nlicense: Unlicense\nmetadata:\n  author: example\n  source: https://gist.github.com/example/0123456789abcdef\n---\n\n# Body\n"
    assert equal (render $ENTRY $out.content) $out

    let crlf = render $ENTRY ($ORIGINAL | str replace --all "\n" "\r\n")
    assert equal $crlf.content ($out.content | str replace --all "\n" "\r\n")

    let partial = render $ENTRY "---\nname: example-skill\nlicense: Unlicense\nmetadata:\n  author: example\ndescription: x\n---\n"
    assert equal $partial.content "---\nname: example-skill\nlicense: Unlicense\nmetadata:\n  author: example\n  source: https://gist.github.com/example/0123456789abcdef\ndescription: x\n---\n"

    assert-error ($ORIGINAL | str replace 'name: example-skill' 'name: renamed-skill') 'name'
    assert-error ($ORIGINAL | str replace "description: Example\n" "description: Example\nlicense: MIT\n") 'license'
    assert-error ($ORIGINAL | str replace "description: Example\n" "description: Example\nlicense: MIT\nlicense: Unlicense\n") 'Duplicate'
    assert-error "---\nname: example-skill\nmetadata: {author: example}\n---\n" 'block-style'
    assert-error "---\nname: example-skill\nmetadata:\n  author: other\n---\n" 'metadata.author'
    assert-error '<!DOCTYPE html>' 'HTML'
    assert-error "---\nname: example-skill\n" 'unterminated'

    let invalid = try { render ($ENTRY | update name Example) $ORIGINAL; null } catch {|error| $error.msg }
    assert str contains $invalid 'invalid skill name'

    assert equal (raw-skill-url 'https://gist.github.com/a/b/') 'https://gist.githubusercontent.com/a/b/raw/SKILL.md'
    for url in ['http://gist.github.com/a/b' 'https://example.com/a/b' 'https://gist.github.com/a/b/c'] {
        let message = try { raw-skill-url $url; null } catch {|error| $error.msg }
        assert str contains $message 'unsupported gist URL'
    }
    print 'sync-external-skills regression checks passed'
}
