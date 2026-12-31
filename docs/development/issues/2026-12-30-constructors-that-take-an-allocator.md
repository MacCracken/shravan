# Memory that can be given back: constructors that take an Allocator

**Status:** partly repaired in 2.12.8 (2026-12-30): the decoders, the streams, the packet decoder and the resampler. See below for what is left.
**Placement:** unpinned. garjan has the same on its roadmap for 3.0.0 ("Allocator ownership in the API").
**Discovered:** 2026-12-30, sound in kiran (phase 7.1).
**Severity:** Medium for a program that runs for hours and has threads.
**Affects:** shravan 2.12.7 (tag `2.12.7`) and `main`.
**Needed by:** kiran 2.0.0. It has a stand-in (`src/mix.cyr`, `_kiran_heap_open`, `UPSTREAM(L33)`).

## Summary

Reading a file takes several times the size of its samples for what is worked out on the way. All of it comes from `alloc()`, which keeps everything until the program ends. A game makes such things all the time.

kiran leads `alloc()` into an arena for each sound with `alloc_push`, and gives the arena back at the end of the sound. That works until the program starts its first thread: from then on `alloc_push` refuses for good, by the stdlib's design, and every sound stays in memory. kiran has a job pool, so a game that uses it is in that state from its first second.

## What would do

An `_a` form of the constructors, `..._new_a(al, ...)`, that draws all it needs from `al`, as the stdlib, hisab and shabda have it. The present ones would call it with `default_alloc()`. What a synth or a buffer takes later, while it runs, has to come from the same one.

## In 2.12.8

`codec_open_a(al, data, len)` and an `_a` form of each decoder behind it (WAV, AIFF, FLAC, ALAC, MP3, Ogg Opus, AAC, MP4), `decode_file_a`, the `mp4_*` calls, `resample_a`, `resample_mono_a`, `decode_reader_a` and the three `..._stream_new_a`. Everything they allocate comes from `al`, at once and later. The full list is in the CHANGELOG, an example in the README.

- `al` is handed on from function to function. A setting for the whole library would lend one thread's arena to another's call.
- Scratch that has a largest size is kept by the library as before (`src/keep.cyr`) and comes from no allocator. So the library is still for one thread at a time.
- `test_allocators` (`src/allocator_tests.cyr`) runs each form with memory that is junk: `alloc_used()` stands still, the samples are those of the form without `_a`, and nothing the library keeps points into it afterwards. Then the allocator refuses one request after the other, and each time the call has to return an error.

## Left

- `flac_encode`: a few small blocks for each file. `opus_encoder_new`, `silk_encoder_new*`, `celt_encoder_new`: the encoder, once. (The WAV, AIFF and AAC encoders allocate nothing.)
- The tags, `ogg_build_page` and `ogg_mux_packets`, dithering, JSON, and the PCM converters that return a vec.
- A stream takes its events and samples from the allocator it was made with, so a long one through an arena keeps all it ever gave. An allocator for each feed would end that.
