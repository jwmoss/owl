#!/usr/bin/env bash
set -euo pipefail

# Ignore reruns, older queued commits, and documentation-only changes.
previous=$(git tag --list --sort=-v:refname 'v1.0.[0-9]*' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sed -n '1p' || true)
if [[ -z "$previous" ]]; then
  gh release create v1.0.0 --target "$GITHUB_SHA" --title v1.0.0 \
    --notes 'Owl for NixOS. Run Maya, gufo and Halogen on Strix Halo. See the README for setup and migration.'
else
  git merge-base --is-ancestor "$previous" "$GITHUB_SHA" || exit 0
  if git diff --quiet "$previous" "$GITHUB_SHA" -- flake.nix flake.lock nix bench; then exit 0; fi
  next="${previous%.*}.$(( ${previous##*.} + 1 ))"
  gh release create "$next" --target "$GITHUB_SHA" --title "$next" \
    --generate-notes --notes-start-tag "$previous"
fi
