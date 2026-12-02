#!/bin/sh
set -eu
cd "$(dirname "$0")"
OUT=$(mktemp -d); trap 'rm -rf "$OUT"' EXIT
${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Sources/AresCore.c Sources/AresFeedPolicy.c Tests/test_core.c -o "$OUT/test"
"$OUT/test"

${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Sources/AresImageGuard.c Tests/test_image_guard.c -o "$OUT/test-image"
"$OUT/test-image"

${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Tests/test_transfer_budget.c -o "$OUT/test-budget"
"$OUT/test-budget"

${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Tests/test_tab_order.c -o "$OUT/test-tab-order"
"$OUT/test-tab-order"

${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Tests/test_video_boxes.c -o "$OUT/test-video-boxes"
"$OUT/test-video-boxes"

${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Sources/AresOggOpus.c Tests/test_ogg_opus.c -o "$OUT/test-ogg-opus"
"$OUT/test-ogg-opus"

${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Tests/test_bounded_copy.c -o "$OUT/test-bounded-copy"
"$OUT/test-bounded-copy"

${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Tests/test_bounded_read.c -o "$OUT/test-bounded-read"
"$OUT/test-bounded-read"

${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Tests/test_stream_byte_policy.c -o "$OUT/test-stream-byte-policy"
"$OUT/test-stream-byte-policy"

${CC:-clang} -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -ISources Tests/test_feed_marker.c -o "$OUT/test-feed-marker"
"$OUT/test-feed-marker"
