set -l github_token ''

if set -q GITHUB_TOKEN
    set github_token $GITHUB_TOKEN
else if set -q GITHUB_PERSONAL_ACCESS_TOKEN
    set github_token $GITHUB_PERSONAL_ACCESS_TOKEN
else if type -q gh; and gh auth status >/dev/null 2>&1
    set github_token (gh auth token)
end

if test -n "$github_token"
    set -gx GITHUB_TOKEN $github_token
    set -gx GITHUB_PERSONAL_ACCESS_TOKEN $github_token
end
