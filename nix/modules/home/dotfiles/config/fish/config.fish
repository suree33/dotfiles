set -gx EDITOR nvim
set -gx VISUAL nvim

if status is-interactive
    if type -q starship
        starship init fish | source
    end

    abbr -a lg lazygit
end

fish_add_path "$HOME/.local/bin"
