use std/assert
use agent-rules.nu [
    check-darwin
    check-emails
    check-docs
    check-fish
    check-fish-bashisms
    check-fish-behavior
    check-fish-functions
    check-fish-interactive
    check-fish-path
    check-fish-syntax
    check-justfile
]

def write [file: path, content: string] {
    mkdir ($file | path dirname)
    $content | save --force --raw $file
}

def expect-clean [violations: list<string>] {
    assert ($violations | is-empty)
}

def expect-fail [violations: list<string>, needle: string] {
    assert (not ($violations | is-empty))
    assert ($violations | any {|violation| $violation | str contains $needle })
}

def with-fixture [test: closure] {
    let root = (mktemp -d)
    try {
        do $test $root
    } catch {|err|
        rm -rf $root | ignore
        error make $err
    }
    rm -rf $root | ignore
}

def test-fish [] {
    with-fixture {|root|
        write ($root | path join config.fish) "set -gx EDITOR nvim\n\nif status is-interactive\n    abbr -a lg lazygit\nend\n\nfish_add_path \"$HOME/.local/bin\"\n"
        write ($root | path join conf.d/env.fish) "set -gx PAGER less\n"
        write ($root | path join functions/hello.fish) "function hello\n    echo hi\nend\n"

        expect-clean (check-fish $root)

        write ($root | path join conf.d/syntax.fish) "if true\n"
        expect-fail (check-fish-syntax $root) 'fish --no-execute'
        rm -f ($root | path join conf.d/syntax.fish)

        write ($root | path join functions/wrong.fish) "function other\nend\n"
        expect-fail (check-fish-functions $root) "must define 'function wrong'"
        rm -f ($root | path join functions/wrong.fish)

        write ($root | path join functions/nofunc.fish) "echo nothing\n"
        expect-fail (check-fish-functions $root) "must define 'function nofunc'"
        rm -f ($root | path join functions/nofunc.fish)

        write ($root | path join conf.d/path.fish) "set -gx PATH /usr/bin $PATH\n"
        expect-fail (check-fish-path $root) 'use fish_add_path'
        rm -f ($root | path join conf.d/path.fish)

        write ($root | path join conf.d/interactive.fish) "abbr -a dc docker compose\n"
        expect-fail (check-fish-interactive $root) 'status is-interactive'
        rm -f ($root | path join conf.d/interactive.fish)

        write ($root | path join conf.d/bash.fish) "export FOO=bar\n[[ -n $FOO ]]\n"
        expect-fail (check-fish-bashisms $root) "'export' is bash syntax"
        expect-fail (check-fish-bashisms $root) "'[[' is bash syntax"
        rm -f ($root | path join conf.d/bash.fish)

        write ($root | path join conf.d/noise.fish) "echo startup noise\n"
        expect-fail (check-fish-behavior $root) 'wrote to stdout'
        rm -f ($root | path join conf.d/noise.fish)

        expect-clean (check-fish-behavior $root)
    }
}

def test-docs [] {
    with-fixture {|root|
        write ($root | path join justfile) "# Build\nbuild:\n  true\n"
        write ($root | path join nix/modules/home/default.nix) "{ }\n"
        write ($root | path join README.md) "# Test\n\nRun `just build` and see `nix/modules/home/default.nix`.\n\n```sh\njust build\n```\n"
        expect-clean (check-docs $root ['README.md'])

        write ($root | path join README.md) 'Prompt: `"I just sent a file"`. Run `just build`.'
        expect-clean (check-docs $root ['README.md'])

        write ($root | path join README.md) 'Prompt: `"just kidding"`. Run `bash -c "just missing"`.'
        let errors = check-docs $root ['README.md']
        assert equal ($errors | length) 1
        expect-fail $errors "just recipe 'missing' does not exist"

        write ($root | path join README.md) 'The `just` tool prints `"build complete"` to `stdout`.'
        expect-clean (check-docs $root ['README.md'])

        write ($root | path join README.md) 'Pass `"just deploy"` to `bash -c`.'
        expect-fail (check-docs $root ['README.md']) "just recipe 'deploy' does not exist"

        write ($root | path join README.md) 'Run `"$SHELL" -c "just deploy"`.'
        expect-fail (check-docs $root ['README.md']) "just recipe 'deploy' does not exist"

        write ($root | path join README.md) "# Test\n\nRun `just deploy` and see `docs/missing.md`.\n\n```sh\njust nope\n```\n"
        let violations = (check-docs $root ['README.md'])
        expect-fail $violations "just recipe 'deploy' does not exist"
        expect-fail $violations "just recipe 'nope' does not exist"
        expect-fail $violations 'docs/missing.md does not exist'
        assert ($violations | any {|violation| $violation | str contains 'README.md:3' })
    }
}

def test-justfile [] {
    with-fixture {|root|
        let justfile = ($root | path join justfile)
        write $justfile "# Build\nbuild:\n  true\n\n[private]\nhidden:\n  true\n"
        expect-clean (check-justfile $justfile)

        write $justfile "# Build\nbuild:\n  true\n\n[private]\nhidden:\n  true\n\nnodoc:\n  true\n"
        expect-fail (check-justfile $justfile) "recipe 'nodoc' has no doc comment"
    }
}

def test-darwin [] {
    with-fixture {|root|
        write ($root | path join default.nix) "{ pkgs, config, ... }:\n{\n  users.users.${config.system.primaryUser}.shell = pkgs.fish;\n}\n"
        expect-clean (check-darwin $root)

        write ($root | path join system.nix) "{\n  homeDirectory = \"/Users/example\";\n}\n"
        expect-fail (check-darwin $root) 'the consuming flake sets user and host'
    }
}

def test-emails [] {
    with-fixture {|root|
        write ($root | path join home.nix) "user.email = \"d@sur33.com\";\n"
        expect-clean (check-emails $root ['home.nix'])

        write ($root | path join pi.txt) 'Co-authored-by: Pi <noreply@pi.dev>'
        expect-clean (check-emails $root ['pi.txt'])

        let private = (['someone' 'pi.dev'] | str join '@')
        write ($root | path join pi.txt) $private
        expect-fail (check-emails $root ['pi.txt']) $"($private) is not a public address"

        let work = (['someone' 'corp.co.jp'] | str join '@')
        write ($root | path join work.nix) $"contents.user.email = \"($work)\";\n"
        expect-fail (check-emails $root ['work.nix']) $"($work) is not a public address"
    }
}

def main [] {
    test-fish
    test-docs
    test-justfile
    test-darwin
    test-emails
    print 'Agent rule regression checks passed'
}
