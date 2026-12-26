# Project Rules (Testing & Bug Hunting)

- Language: C3 (`c3c test` to run tests; `c3c test --build-env` to inspect compiler/stdlib config).
- Scope: Test authoring, fixture generation, and bug reproduction only.

## Repository & Architecture Conventions
- Layout: decoders in `src/decoders/<format>.c3`, encoders in `src/encoders/`, shared types/faults in `src/common.c3`, shared helpers in `src/util.c3`.
- Decoders output the format's **native `image::Channel`** without in-decoder channel conversion (conversion belongs in a higher-level generic loader API).
- Prefer shared faults from `std::gfx::image` (`INVALID_HEADER`, `INVALID_DIMENSIONS`, `DIMENSIONS_TOO_LARGE`, `UNSUPPORTED_DEPTH`, `UNSUPPORTED_COMPRESSION`, `INVALID_PALETTE`, `INVALID_MASK`, `CORRUPT_DATA`); keep per-format excuses minimal.

## Boundaries & Filesystem
- `src/` is **read-only**. Do not edit, reformat, or add files under `src/`.
- Write tests and fixtures only under `test/<format>/` (for example, `test/bmp/`, `test/png/`).
- Put minimal binary fixtures in `test/<format>/data/` rather than large inline byte arrays; keep any fixture-generator scripts outside the repo (e.g. scratch directory).
- Embed fixtures with `char[] data = $embed("data/...");` (`$embed` resolves relative to the `.c3` test file and supports 0-byte files; spec: https://c3-lang.org/generic-programming/compiletime/#embed).

## Test & Bug-Hunt Workflow
- Organize tests by concern under `test/<format>/` (e.g. `headers.c3`, `dimensions.c3`, `stride_padding.c3`, `color_depth.c3`, `bugs.c3`), following `test/bmp/` as the reference layout.
- Name test modules `module test::<format>::<area>;` (avoid `module test::<format>;` so `<format>::decode` does not shadow the decoder module).
- `c3c test` enables `SAFE_MODE` and leak checking by default: always `defer alloc::free(mem, img.raw);` on decoded images (including before failing when an expected-error test unexpectedly succeeds).
- Reproduce confirmed `src/` bugs with minimal deterministic fixtures in `test/<format>/data/` and spec-compliant (red-to-green) tests in `test/<format>/bugs.c3`; report `src/` findings as prose/diffs only.
- Audit checklist for every decoder (especially `stb_image`-inspired code):
  - Truncated headers/chunks/palettes/padding (watch for `(void)`-discarded reads hiding `io::EOF` before allocation).
  - Malformed dimensions (`0`, negative, `int::min`, `> MAX_DIMENSIONS`, `width * height * pixel_sz` / 32-bit `int` index overflow).
  - Signed vs. unsigned fields (`bpp`, compression, offsets), palette/mask bounds, and out-of-range indices.
  - Row stride/padding moduli, odd widths/heights, `vertical_flip` rows `> 2048` bytes, trailing bytes.
  - `@noinit` structs leaving `Image.info` bitstruct flags uninitialized, `test_<format>` cursor restoration, and `<format>::read` file closing.
- Run `c3c test` after changes and report exact pass/fail counts.

## Version Control (Game of Trees / `got`)
- Never run `got commit`, `got import`, `got histedit`, `got rebase`, or `got backout`.
- Do not stage/unstage state changes (`got add`, `got remove`, `got stage`, `got revert`) unless explicitly asked in the prompt.
- Leave all commits and history management to the user.
