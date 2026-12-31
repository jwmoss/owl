#!/usr/bin/env bash
# Print the manifest digest of a peonist-ai/halogen-flash-server tag. Needs curl and jq.
set -euo pipefail
[[ $# -eq 1 && $1 =~ ^[0-9A-Za-z._-]+$ ]] || { echo "usage: $0 <tag>" >&2; exit 2; }
repo=peonist-ai/halogen-flash-server
accept='application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json'
token=$(curl -fsS --retry 3 "https://ghcr.io/token?scope=repository:$repo:pull" | jq -r .token)
curl -fsS --retry 3 -o /dev/null -D - -H "Authorization: Bearer $token" -H "Accept: $accept" \
  "https://ghcr.io/v2/$repo/manifests/$1" | tr -d '\r' |
  sed -n 's/^docker-content-digest: //Ip'
