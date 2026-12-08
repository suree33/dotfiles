function dot --description 'Run dotfiles just recipes from anywhere'
    just --justfile "$HOME/dotfiles/justfile" $argv
end
