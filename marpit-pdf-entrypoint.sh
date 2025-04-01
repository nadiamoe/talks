#!/usr/bin/env bash

set -eo pipefail

function needs-rebuild() {
  local out="$1/$1.pdf"
  test -f "$out" || return 0
  find "$1" -newer "$out" | grep -qe .
}

find . private/ -type d -maxdepth 1 | while read -r deck; do
  test -f "$deck/index.md" || continue
  needs-rebuild "$deck" || continue

  echo "Processing $deck"
  marp-cli.js --allow-local-files --html --pdf -I "$deck"
  mv "$deck/index.pdf" "$deck/$deck.pdf" || true
done
