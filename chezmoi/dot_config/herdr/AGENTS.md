# ~/.config/herdr

Before changing herdr's config or answering questions about how herdr behaves, read the official agent guide: <https://herdr.dev/agent-guide.md>

After changing herdr's config, run `chezmoi re-add .`, stage the changes with `git add` in the dotfiles repo, check `git diff --cached` (new files do not show up in `git diff`) for work information or secrets, then commit on a branch and open a PR. Do not push to `main` directly.
