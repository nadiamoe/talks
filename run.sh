#!/usr/bin/env bash

DIR="$(realpath "$(dirname "${BASH_SOURCE[0]}")")"

args=("$@")
if [[ -z $1 ]]; then
  args=("--html" "-s" ".")
fi

docker run --rm --init -v "$DIR":/home/marp/app -e "LANG=$LANG" -e MARP_USER="$(id -u):$(id -g)" -p 8080:8080 -p 37717:37717 marpteam/marp-cli "${args[@]}"
