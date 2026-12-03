#!/bin/sh
# Imports Mealie and its compiled modules from IMAGE on an emulated
# pre-SSE4.2 CPU and fails unless the imports exit with EXPECTED, 0 for
# a working image and 132 for one that dies on an illegal instruction.
#
# Usage: test/cpu.sh IMAGE EXPECTED
set -eu

image=$1
expected=$2
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

docker build --file "$(dirname "$0")/cpu.Dockerfile" --build-arg BASE="$image" \
    --output "type=local,dest=$out" "$(dirname "$0")"

actual=$(cat "$out/exit-code")
echo "$image: import exited $actual, expected $expected"
[ "$actual" = "$expected" ]
