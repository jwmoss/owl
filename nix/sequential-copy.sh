# Called after hf cache verify, before Owl stamps the source revision.
set -euo pipefail

for file in "$@"; do
  # Keep the download usable on small disks and avoid replacing symlinks.
  if [[ -L "$file" ]]; then
    echo "Skipping sequential copy of symlink $file" >&2
    continue
  fi
  available=$(df -B1 --output=avail "$file" | tail -1)
  size=$(stat -c %s "$file")
  if (( available < size + 1073741824 )); then
    echo "Skipping sequential copy of $file (need file size plus 1 GiB free)" >&2
    continue
  fi

  echo "Writing $file sequentially"
  tmp=$(mktemp "$(dirname "$file")/.owl-copy.XXXXXXXX")
  trap 'rm -f -- "$tmp"' EXIT
  dd if="$file" of="$tmp" bs=16M conv=fsync status=none
  original=$(sha256sum < "$file")
  copy=$(sha256sum < "$tmp")
  if [[ "$original" != "$copy" ]]; then
    echo "SHA-256 mismatch copying $file" >&2
    exit 1
  fi
  chmod --reference="$file" "$tmp"
  mv -T -- "$tmp" "$file"
  trap - EXIT
done
