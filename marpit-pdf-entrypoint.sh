#!/usr/bin/env bash

set -eo pipefail

function needs-rebuild() {
  local pdf
  pdf=$(find "$1" -iname '*.pdf' | head -1)

  if test -z "$pdf"; then
    echo "No PDF build found for $1, rebuilding"
    return 0
  fi

  if ! (find "$1" -newer "$pdf" | grep -qe .); then
    echo "Found files newer than PDF build, rebuilding"
    return 0
  fi

  return 1
}

find . -type f -iname 'index.md' | while read -r index; do
  deckdir=$(dirname "$index")
  deckname=$(basename "$deckdir")
  needs-rebuild "$deckdir" || continue

  echo "Processing $deckdir"
  marp-cli.js --allow-local-files --html --pdf -I "$deckdir"
  mv "$deckdir/index.pdf" "$deckdir/$deckname.pdf" || true
done
