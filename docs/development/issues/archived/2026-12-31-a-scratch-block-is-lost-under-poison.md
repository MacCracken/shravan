# A scratch block is lost under `CYRIUS_POISON` when there is no memory for its note

**Status:** ✅ **RESOLVED** in 2.12.10 (2026-12-31). See Resolution at the end.
**Placement:** `src/keep.cyr`, `_shr_arena_alloc`.
**Discovered:** 2026-12-31, by kiran's fuzzer for films with other beginnings than its own.
**Severity:** Low: a build without `CYRIUS_POISON` loses nothing.
**Affects:** shravan 2.12.9.
**Needed by:** whoever runs fuzzers with `--poison` and refused allocations over a decoder, and counts what is left.

## Summary

In poison mode each request of a scratch arena is a block of its own, and a node of 16 bytes remembers it for the reset. When there is no memory for the node, the block is returned all the same (`if (node == 0) { return p; }`), and nobody gives it back.

## What kiran does

`tests/media/films.fcyr` lets one block be missing for each time that memory has ended. `tests/media/films.tcyr` goes through each refusal exactly, without poison, and allows none.

## What would do

```cyrius
if (node == 0) { fl_free(p); return alloc(size); }
```

With that, kiran's four beginnings that failed pass.

## Resolution

2.12.10, as proposed. A block that is only without its node goes back, and `alloc()` serves the request, as it did already when there was no memory for the block itself. Poison still refuses nothing that a chunk with room would have given.

The frame arenas of AAC and of Opus both take their scratch from this function, so both are repaired. The only other code for poison that takes a block, `_shr_arena_room`, gives it back.

`test_scratch_without_a_note` in `src/keep_tests.cyr` refuses each of the first calls in an arena, then each of the first 200 of an AAC decode, and counts what is left by `fl_live_count()`. With the old line it fails 9 of its 22 assertions: 99 of the 200 decodes lost a block. It is in builds of the suite with `-D CYRIUS_POISON` alone.
