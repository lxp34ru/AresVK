#!/bin/sh
set -eu
cd "$(dirname "$0")"
OUT=$(mktemp -d); trap 'rm -rf "$OUT"' EXIT
${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Sources/AresCore.c Tests/test_core.c -o "$OUT/test"
"$OUT/test"
