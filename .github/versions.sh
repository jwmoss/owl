#!/usr/bin/env bash
# Compare stable tags with the exact commits (including peeled annotated tags) or image tag.
set -euo pipefail

check_engine() {
  local repo=$1 pin=$2 tags current latest
  tags=$(git ls-remote --tags "https://github.com/$repo.git" |
    sed -nE 's@^([a-f0-9]+)[[:space:]]+refs/tags/(v[0-9]+\.[0-9]+\.[0-9]+)(\^\{\})?$@\1 \2@p' |
    sort -k2V)
  current=$(awk -v pin="$pin" '$1 == pin || $2 == pin { print $2; exit }' <<<"$tags")
  latest=$(awk 'END {print $2}' <<<"$tags")
  if [[ -z $current ]]; then echo "::error::No stable tag for $repo at $pin"; exit 1; fi
  echo "| [$repo](https://github.com/$repo/tags) | $current | $latest |" >> "$GITHUB_STEP_SUMMARY"
  if [[ $current != "$latest" ]]; then echo "::notice::$repo has $latest (Owl uses $current)"; fi
}

echo -e '| Engine | Owl | Latest stable |\n|---|---|---|' >> "$GITHUB_STEP_SUMMARY"
check_engine mw00/project-maya "$(jq -er .maya.commit <<<"$CATALOG")"
check_engine gufo-org/gufo "$(jq -er .nodes.gufo.locked.rev flake.lock)"
check_engine peonist-ai/halogen-flash-server "v$(jq -er '.halogen.image | split(":")[-1]' <<<"$CATALOG")"
