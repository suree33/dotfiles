use std/assert

const ROOT = path self ../..
const PLUGIN = path self ../../plugins/dotfiles

def plugin-entry [file: path, name: string] {
    let marketplace = open $file
    assert equal $marketplace.name 'suree33'
    $marketplace.plugins | where name == $name | first
}

def main [] {
    cd $ROOT
    let manifest = open ($PLUGIN | path join plugin.json)
    assert equal ($manifest | get '$schema') 'https://agent-plugins.org/schemas/1.0.0/plugin.schema.json'
    assert equal $manifest.name 'dotfiles'

    # プラグイン直下の AGENTS.md を全セッションに適用するクライアントがある。
    assert not ('plugin.json' | path exists) 'Keep the repository AGENTS.md outside the plugin'
    assert not ($PLUGIN | path join AGENTS.md | path exists) 'The plugin must not add an always-on rule'

    let codex = plugin-entry .agents/plugins/marketplace.json $manifest.name
    assert equal $codex.source.source 'local'
    assert equal ($codex.source.path | path expand) $PLUGIN

    let claude = plugin-entry .claude-plugin/marketplace.json $manifest.name
    assert equal ($claude.source | path expand) $PLUGIN
    assert equal $claude.description $manifest.description

    # Agent Plugins 1.0 は skills/ の直下だけを探索する。
    let external = open skills/external/sources.yml | get sources.name
    let skills = glob $"($PLUGIN)/skills/*/SKILL.md"
    assert equal ($skills | path dirname | path basename | sort) ([ask-claude ask-codex] ++ $external | sort)
    for skill in $skills {
        assert equal ($skill | path type) 'file'
        assert equal ($skill | path expand) $skill $'($skill) must ship with the plugin'
    }
    print 'Agent plugin checks passed'
}
