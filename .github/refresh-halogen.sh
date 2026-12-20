#!/usr/bin/env bash
set -euo pipefail

version=$(nix eval --raw --file nix/catalog.nix halogen.version)
[[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
repo=peonist-ai/halogen-flash-server
hash=$(curl -fsSL --retry 3 "https://raw.githubusercontent.com/$repo/$version/deploy/host/halogen-fabric-clock" |
  sha256sum | cut -d' ' -f1)
sed -i -E "s/fabricSha256 = \"[a-f0-9]{64}\"/fabricSha256 = \"$hash\"/" nix/catalog.nix
grep -qF "fabricSha256 = \"$hash\"" nix/catalog.nix
