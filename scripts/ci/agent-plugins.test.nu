use std/assert

const ROOT = path self ../..
const PLUGIN = path self ../../plugins/dotfiles

def main [] {
    cd $ROOT
    let manifest = open ($PLUGIN | path join plugin.json)
    assert equal ($manifest | get '$schema') 'https://agent-plugins.org/schemas/1.0.0/plugin.schema.json'
    assert equal $manifest.name 'dotfiles'
    assert equal (open ($PLUGIN | path join .cursor-plugin/plugin.json) | get name) $manifest.name

    # プラグイン直下の AGENTS.md を全セッションに適用するクライアントがある。
    assert not ('plugin.json' | path exists) 'Keep the repository AGENTS.md outside the plugin'
    assert not ($PLUGIN | path join AGENTS.md | path exists) 'The plugin must not add an always-on rule'
    for file in [.agents/plugins/marketplace.json .claude-plugin/marketplace.json .cursor-plugin/marketplace.json] {
        let marketplace = open $file
        assert equal $marketplace.name 'suree33'
        let entry = $marketplace.plugins | where name == $manifest.name | first
        let source = if $file == '.agents/plugins/marketplace.json' {
            assert equal $entry.source.source 'local'
            $entry.source.path
        } else { $entry.source }
        assert equal ($source | path expand) $PLUGIN $'($file) must point to the plugin directory'
    }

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
