#!/usr/bin/env bash
# Only move forward to stable tags. Nix locks the sources and the transitive inputs.
set -euo pipefail

latest_tag() {
  timeout 60 git ls-remote --tags --refs "https://github.com/$1.git" |
    sed -nE 's@^.*refs/tags/(v[0-9]+\.[0-9]+\.[0-9]+)$@\1@p' |
    sort -V | tail -1
}

for repo in mw00/project-maya gufo-org/gufo peonist-ai/halogen-flash-server; do
  case $repo in
    mw00/*) input=maya ;;
    gufo-org/*) input=gufo ;;
    peonist-ai/*) input=halogen ;;
  esac
  if [[ $input == halogen ]]; then
    current=$(nix eval --raw --file nix/catalog.nix halogen.version)
  else
    current=$(jq -er --arg input "$input" '.nodes[.nodes.root.inputs[$input]].original.ref' flake.lock)
  fi
  latest=$(latest_tag "$repo")
  [[ -n $latest ]] || { echo "No stable tags for $repo" >&2; exit 1; }
  echo "$repo $current -> $latest" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
  [[ $current != "$latest" ]] || continue
  printf '%s\n' "$current" "$latest" | sort -VC || { echo "Refusing downgrade" >&2; exit 1; }
  if [[ $input == halogen ]]; then
    hash=$(curl -fsSL --retry 3 "https://raw.githubusercontent.com/$repo/$latest/deploy/host/halogen-fabric-clock" | sha256sum | cut -d' ' -f1)
    sed -i -E "s/version = \"$current\"/version = \"$latest\"/; s/fabricSha256 = \"[a-f0-9]+\"/fabricSha256 = \"$hash\"/" nix/catalog.nix
  else
    sed -i "s|github:$repo/$current\"|github:$repo/$latest\"|" flake.nix
  fi
done

nix flake update nixpkgs
nix flake check --no-update-lock-file --print-build-logs
