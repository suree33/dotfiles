type -q fnm; or return

set -l fnm_args \
    --shell fish \
    --version-file-strategy=recursive \
    --corepack-enabled \
    --log-level=quiet

if status is-interactive
    fnm env --use-on-cd $fnm_args | source
else
    fnm env $fnm_args | source
end
