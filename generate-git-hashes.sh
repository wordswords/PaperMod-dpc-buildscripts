#!/usr/bin/env bash
# Generate the build metadata the site footer links to:
#   hugo-site/static/git_hashes.json   - commits/tags/branches for the site, theme and build scripts
#   hugo-site/static/github-repo.json  - the GitHub repository that owns the site commit
#
# The repository identity cannot be derived from the site itself: the site title
# ("DavidCraddockTutor.com") and the repo name ("davidcraddocktutor.github.io")
# are different, so the site hash can only be linked using the real origin repo.
#
# A commit hash does not encode a branch, so the branch is looked up separately
# by branch_for() below; it is omitted when it cannot be determined.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(git rev-parse --show-toplevel)
site_dir="$repo_root/hugo-site"
output_dir="$site_dir/static"

mkdir -p "$output_dir"

# Owner/repo of the deployed site, used to build commit URLs in the footer.
# Written by github-repo.sh; a failure here only degrades the hash to plain text,
# so warn instead of breaking the build.
if ! "$here/github-repo.sh" >/dev/null; then
    printf 'Warning: could not determine the GitHub repository; the site hash will not be linked.\n' >&2
    rm -f "$output_dir/github-repo.json"
fi

# Escape a value for use inside a JSON string.
json_escape() {
    local value=$1
    value=${value//\\/\\\\}
    value=${value//\"/\\\"}
    printf '%s' "$value"
}

# Print the branch the checked-out commit belongs to, or nothing when unknown.
#
# 1. A normal checkout (and the site repo under actions/checkout) has HEAD on a
#    local branch.
# 2. actions/checkout leaves submodules in detached HEAD, so fall back to the
#    branches that contain the commit, preferring the repository's default
#    branch, then main/master, then any other branch (sorted, so it is stable).
# 3. A detached local checkout that has no branch refs at all is resolved with
#    `git describe --all`, which names the local branch at the commit.
# A tag says nothing about which branch a commit is on, so tags are ignored.
# A commit on an unpushed, undeclared branch has no discoverable branch name and
# gets an empty branch, which the footer renders as plain hash + tag.
branch_for() {
    local dir=$1 branch default candidates candidate

    branch=$(git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null || true)
    if [[ -n $branch ]]; then
        printf '%s' "$branch"
        return 0
    fi

    default=$(git -C "$dir" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || true)
    default=${default#origin/}

    candidates=$(
        {
            git -C "$dir" for-each-ref --contains HEAD --format='%(refname:lstrip=2)' refs/heads 2>/dev/null
            git -C "$dir" for-each-ref --contains HEAD --format='%(refname:lstrip=3)' refs/remotes/origin 2>/dev/null
        } | grep -vx -e 'HEAD' | sort -u || true
    )

    for candidate in "$default" main master; do
        [[ -n $candidate ]] || continue
        if grep -qxF -- "$candidate" <<<"$candidates"; then
            printf '%s' "$candidate"
            return 0
        fi
    done

    while IFS= read -r candidate; do
        if [[ -n $candidate ]]; then
            printf '%s' "$candidate"
            return 0
        fi
    done <<<"$candidates"

    candidate=$(git -C "$dir" describe --all --exact-match HEAD 2>/dev/null || true)
    case $candidate in
        heads/*) printf '%s' "${candidate#heads/}" ;;
        remotes/origin/*) printf '%s' "${candidate#remotes/origin/}" ;;
    esac
}

hash_entry() {
    local dir="$1" commit tag branch
    commit=$(git -C "$dir" rev-parse --short=7 HEAD 2>/dev/null || echo 'unknown')
    tag=$(git -C "$dir" describe --tags --abbrev=0 2>/dev/null || echo '')
    branch=$(branch_for "$dir")
    printf '{"commit": "%s", "tag": "%s", "branch": "%s"}' \
        "$(json_escape "$commit")" "$(json_escape "$tag")" "$(json_escape "$branch")"
}

cat > "$output_dir/git_hashes.json" <<EOF
{
  "theme": $(hash_entry "$site_dir/themes/PaperMod-dpc"),
  "site": $(hash_entry "$repo_root"),
  "buildscripts": $(hash_entry "$site_dir/buildscripts")
}
EOF

cat "$output_dir/git_hashes.json"
if [[ -f "$output_dir/github-repo.json" ]]; then
    cat "$output_dir/github-repo.json"
fi
