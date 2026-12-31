#!/usr/bin/env bash
# Verify the Halogen pins in nix/catalog.nix against the registries: the image digest
# for the pinned version, and the stock checkpoint checksums for the pinned revision.
set -euo pipefail

version=$(nix eval --raw --file nix/catalog.nix halogen.version)
[[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
digest=$(bash .github/ghcr-digest.sh "${version#v}")
actual=$(nix eval --raw --file nix/catalog.nix halogen.imageDigest)
if [[ $actual != "$digest" ]]; then
  echo "halogen.imageDigest is stale: catalog has $actual, ${version#v} is $digest" >&2
  exit 1
fi

repo=$(nix eval --raw --file nix/catalog.nix halogen.models.stock.repo)
revision=$(nix eval --raw --file nix/catalog.nix halogen.models.stock.revision)
tree=$(curl -fsS --retry 3 "https://huggingface.co/api/models/$repo/tree/$revision?recursive=true")
nix eval --json --file nix/catalog.nix halogen.models.stock.checksums |
  jq -r 'to_entries[] | [.key, .value] | @tsv' |
  while IFS=$'\t' read -r file want; do
    have=$(jq -r --arg f "$file" '[.[] | select(.path == $f)][0] | .lfs.oid // .sha' <<<"$tree")
    if [[ $have != "$want" ]]; then
      echo "halogen checksum is stale for $file: catalog has $want, $revision has $have" >&2
      exit 1
    fi
  done
