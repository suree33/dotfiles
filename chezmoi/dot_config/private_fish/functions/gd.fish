function gd --description 'cd into a ghq-managed repository'
    set -l dirs (ghq list --full-path -- $argv[1]); or return 1
    switch (count $dirs)
        case 0
            echo "gd: no repositories match '$argv[1]'" >&2
            return 1
        case 1
            cd $dirs[1]
        case '*'
            set -l dir (printf '%s\n' $dirs | fzf --height=40% --layout=reverse --border)
            test -z "$dir"; and return 1
            cd $dir
    end
end
