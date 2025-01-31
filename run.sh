#!/usr/bin/env bash

DIR="$(realpath "$(dirname "${BASH_SOURCE[0]}")")"

if [[ -z $1 ]]; then
  docker run --rm --init -v "$DIR":/home/marp/app:ro -e "LANG=$LANG" -p 8080:8080 -p 37717:37717 marpteam/marp-cli --html -s .
  exit 0
fi

docker run --rm --init -v "$DIR":/home/marp/app -e "LANG=$LANG" -e MARP_USER="$(id -u):$(id -g)" -p 8080:8080 -p 37717:37717 marpteam/marp-cli "$@"
