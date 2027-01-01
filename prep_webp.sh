#!/bin/sh
# SPDX-License-Identifier: ISC
WEBP_INC=$(pkg-config --cflags libwebp | tr ' ' '\n' | grep "/webp")

c3ls --strip-prefix web_p_ --bindgen "${WEBP_INC#-I}" > lib/webp.c3l/webp.c3i
