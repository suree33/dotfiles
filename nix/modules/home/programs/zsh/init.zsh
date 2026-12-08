export LANG=ja_JP.UTF-8
export KCODE=u
export LC_TIME=C

zstyle ':completion:*' menu select

eval "$(fnm env --use-on-cd --shell zsh --version-file-strategy=recursive --corepack-enabled)"

export GITHUB_TOKEN=$(gh auth token)

export GITHUB_PERSONAL_ACCESS_TOKEN=$GITHUB_TOKEN

[[ -f "$HOME/.config/zsh/secrets.zsh" ]] && source "$HOME/.config/zsh/secrets.zsh"
[[ -f "$HOME/.config/zsh/local.zsh" ]] && source "$HOME/.config/zsh/local.zsh"

eval "$(codex completion zsh)"

# pnpm
export PNPM_HOME="$HOME/Library/pnpm"
case ":$PATH:" in
*":$PNPM_HOME:"*) ;;
*) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

eval "$(git wt --init zsh)"

case ":$PATH:" in
*":$HOME/.agents/bin:"*) ;;
*) export PATH="$HOME/.agents/bin:$PATH" ;;
esac
