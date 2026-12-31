#!/bin/bash
# Shared helpers. Sourced by the numbered scripts, not run directly.

# Print the latest release tag of a GitHub repository, for example v2.4.4.
# Fails with an explanation instead of returning "null": GitHub limits anonymous
# API calls to 60 per hour per public IP, and a classroom behind one address
# reaches that limit quickly. The fix is to set the version in inventory.env.
latest_release() { # <owner/repository>
  local tag
  tag=$(curl -fsSL --retry 2 "https://api.github.com/repos/$1/releases/latest" 2>/dev/null \
        | jq -r '.tag_name // empty' 2>/dev/null) || true
  if [ -z "$tag" ]; then
    {
      echo "ERROR: could not read the latest release of $1 from api.github.com."
      echo "       GitHub allows 60 anonymous API calls per hour per public IP."
      echo "       Set the version in cluster-setup/config/inventory.env and run this script again."
    } >&2
    return 1
  fi
  echo "$tag"
}

# Download a URL to a file, replacing any copy left by an earlier run, and stop the
# script when it fails: installing a missing or half-downloaded file breaks the node.
download() { # <url> <file>
  if ! wget -O "$2" "$1" || [ ! -s "$2" ]; then
    echo "ERROR: could not download $1" >&2
    rm -f "$2"
    exit 1
  fi
}
