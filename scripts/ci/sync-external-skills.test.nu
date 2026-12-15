use std/assert
use authoring-guides.nu changes
use sync-external-skills.nu [render raw-skill-url]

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

def test-guides [] {
    let tmp = mktemp -d
    try {
        let repo = $tmp | path join repo
        let dest = $tmp | path join copy
        let source = {repo: 'example/skills', path: 'skills/example-skill', license: 'LICENSE'}
        let skill = $repo | path join $source.path
        mkdir $skill $dest
        'MIT' | save ($repo | path join LICENSE)
        $ORIGINAL | save ($skill | path join SKILL.md)
        '[guide](SKILL.md)' | save ($skill | path join SKILL-MECHANICS.md)
        ^git init --quiet $repo
        ^git -C $repo config core.hooksPath /dev/null
        ^git -C $repo add .
        ^git -C $repo -c user.email=test@example.invalid -c user.name=Test -c commit.gpgsign=false commit --quiet -m fixture

        'MIT' | save ($dest | path join LICENSE)
        $ORIGINAL | save ($dest | path join guide.md)
        '[guide](guide.md)' | save ($dest | path join SKILL-MECHANICS.md)
        assert equal (changes $repo $source $dest) []
        'previous' | save --force ($dest | path join guide.md)
        let update = changes $repo $source $dest
        assert equal ($update | length) 1
        assert equal $update.0.content $ORIGINAL
        assert ($update.0.target | str ends-with '/example-skill/guide.md')

        mkdir ($skill | path join eval-viewer) ($dest | path join eval-viewer)
        let viewer = 'eval-viewer/viewer.html'
        let html = "<!DOCTYPE html>\n    // ---- Toast ----\n    function showToast(message) {\n    }\n\n"
        $html | save ($skill | path join $viewer)
        'previous' | save ($dest | path join $viewer)
        ^git -C $repo add .
        ^git -C $repo -c user.email=test@example.invalid -c user.name=Test -c commit.gpgsign=false commit --quiet -m viewer
        let adapted = changes $repo $source $dest | where target ends-with $viewer | first
        assert str contains $adapted.content 'Modified by suree33'
        assert not ($adapted.content | str contains 'showToast')
        'showToast("Saved")' | save --append ($skill | path join $viewer)
        ^git -C $repo -c user.email=test@example.invalid -c user.name=Test -c commit.gpgsign=false commit --quiet -am usage
        let used = try { changes $repo $source $dest; null } catch {|err| $err.msg }
        assert str contains $used 'review upstream toast usage'

        'other' | save ($dest | path join extra.md)
        let extra = try { changes $repo $source $dest; null } catch {|err| $err.msg }
        assert str contains $extra 'file list'
        'other' | save --force ($dest | path join LICENSE)
        let changed = try { changes $repo $source $dest; null } catch {|err| $err.msg }
        assert str contains $changed 'license changed'
    } catch {|err|
        rm -r $tmp
        error make $err
    }
    rm -r $tmp
}

def main [] {
    test-guides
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
