# Image

Image loaders written in C3 with the goal possibly being part of C3's stdlib.

## Details

This library is mostly a port of [stb_image](https://github.com/nothings/stb/blob/master/stb_image.h).
But contains custom decoders as well + with the ability to create and register your own.

## AI / LLM Usage

All library code under `src/` is written and maintained by hand. LLMs are used
primarily to generate edge-case tests and binary fixtures under `test/` to help
uncover parser bugs.
