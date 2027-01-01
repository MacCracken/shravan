# Contributing to shravan

Thank you for your interest in contributing to shravan.

## Development Workflow

1. Fork and clone the repository
2. Create a feature branch from `main`
3. Make your changes
4. Run the cleanliness check (see below)
5. Open a pull request

## Prerequisites

- Cyrius 6.7.24 (`cyrius --version`; pinned in `cyrius.cyml [package].cyrius`)
- Linux x86_64, with wine and qemu-user for the other two targets

## Cleanliness Check

Every change must pass:

```sh
# Build
cyrius build src/main.cyr build/shravan

# Test (must show "0 failed")
./build/shravan

# Both, and the same on Windows (wine) and aarch64 (qemu): before a release
./scripts/test-all.sh --win --aarch64

# Build benchmarks
cyrius build src/bench.cyr build/bench
./build/bench

# After a change in src/: write dist/shravan.cyr anew. CI compares it with src/
cyrius distlib
```

## Code Conventions

- All samples are f64 internally (Cyrius native, higher precision than f32)
- Error handling via packed Result (negative = error)
- Write f64 constants as float literals (`32768.0`), never as bit patterns, and never as 0 with a call that sets them later: a program that forgets the call hears silence
- `>>` is logical (unsigned) shift -- use conditional subtraction for sign extension
- Entry point is top-level statements, not `fn main()`
- Large buffers via `alloc()`, not stack arrays (code buffer limit)
- Tables and scratch that a global holds between calls via `_shr_keep()` (`src/keep.cyr`), never `alloc()`: a caller may take that memory back (`alloc_push`, `alloc_reset`)
- A decoder allocates through the `Allocator` it was given (`..._a(al, ...)`, `alloc_via`, `vec_push_a`), and answers `ERR_DECODE` when that gives nothing. The name without `_a` passes `default_alloc()`
- A name from the stdlib's `syscalls` has to exist on Linux and Windows
- Prefix all public functions: `wav_`, `flac_`, `aac_`, `tag_`, etc.
- Do not use reserved keywords as variable names (`match`, `default`, `shared`, `in`, `secret`)

## Adding a New Codec

1. Create `src/mycodec.cyr` with encode/decode functions (all shravan source lives in `src/`; `lib/` holds ONLY the vendored stdlib snapshot)
2. Add `include "src/mycodec.cyr"` in `src/main.cyr` (after `src/shravan.cyr`)
3. Add format detection in `detect_format()` and dispatch in `codec_open()`
4. Add tests (encode/decode roundtrip, error handling), one that builds its tables to the list in `src/keep_tests.cyr`, and its `_a` form to `src/allocator_tests.cyr`
5. Add benchmarks in `src/bench.cyr`
6. Update CHANGELOG.md and docs/development/roadmap.md

## Scope

shravan is an audio codec library. It handles:
- Audio format encode/decode (WAV, FLAC, AIFF, Ogg/Opus, AAC, ALAC, MP3)
- PCM sample format conversion
- Audio metadata (ID3v2, Vorbis Comment)
- Signal processing primitives (FFT, MDCT, resampling, dithering)

It does NOT handle:
- Audio I/O (playback, recording) -- that's dhvani
- Media containers (MKV, general muxing) -- that's tarang (shravan does demux MP4/M4A in src/mp4.cyr for AAC extraction)
- Audio effects (reverb, EQ) -- that's dhvani

## License

By contributing, you agree that your contributions will be licensed under GPL-3.0-only.

If you port code or copy a table from another project, say so in `LICENSE-THIRD-PARTY` and in the head of the source,
with its copyright lines and its license, then run `./scripts/gen-notices.sh` and `cyrius distlib`. A license has to fit
GPL-3.0-only.
