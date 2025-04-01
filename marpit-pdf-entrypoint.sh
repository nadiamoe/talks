#!/usr/bin/env bash

set -eo pipefail

function needs-rebuild() {
  local pdf
  pdf=$(find "$1" -iname '*.pdf' | head -1)

  if test -z "$pdf"; then
    echo "No PDF build found for $1, rebuilding"
    return 0
  fi

  local newer
  newer=$(find "$1" -type f -newer "$pdf")
  if test -n "$newer"; then
    echo "Found files newer than PDF build, rebuilding"
    return 0
  fi

  return 1
}

find . -type f -iname 'index.md' | while read -r index; do
  deckdir=$(dirname "$index")
  deckname=$(basename "$deckdir")
  if ! needs-rebuild "$deckdir"; then
    continue
  fi

  echo "Processing $deckdir"
  marp-cli.js --allow-local-files --html --pdf -I "$deckdir"
  mv "$deckdir/index.pdf" "$deckdir/$deckname.pdf" || true
done
