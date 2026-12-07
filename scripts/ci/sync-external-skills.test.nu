use std/assert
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

def main [] {
    let out = render $ENTRY $ORIGINAL
    assert equal $out.target 'skills/external/example-skill/SKILL.md'
    assert equal $out.content "---\nname: example-skill\ndescription: Example\nlicense: Unlicense\nmetadata:\n  author: example\n  source: https://gist.github.com/example/0123456789abcdef\n---\n\n# Body\n"
    assert equal (render $ENTRY $out.content) $out

    let crlf = render $ENTRY ($ORIGINAL | str replace --all "\n" "\r\n")
    assert equal $crlf.content ($out.content | str replace --all "\n" "\r\n")

    # 足りない metadata のキーは、metadata ブロックの直後（次のトップレベルのキーの前）に足す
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
