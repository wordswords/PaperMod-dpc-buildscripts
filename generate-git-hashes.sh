#!/usr/bin/env bash
# Generate the build metadata the site footer links to:
#   hugo-site/static/git_hashes.json   - commits/tags for the site, theme and build scripts
#   hugo-site/static/github-repo.json  - the GitHub repository that owns the site commit
#
# The repository identity cannot be derived from the site itself: the site title
# ("DavidCraddockTutor.com") and the repo name ("davidcraddocktutor.github.io")
# are different, so the site hash can only be linked using the real origin repo.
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

hash_entry() {
    local dir="$1" commit tag
    commit=$(git -C "$dir" rev-parse --short=7 HEAD 2>/dev/null || echo 'unknown')
    tag=$(git -C "$dir" describe --tags --abbrev=0 2>/dev/null || echo '')
    printf '{"commit": "%s", "tag": "%s"}' "$commit" "$tag"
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
