# Two wrong answers when memory runs out

**Status:** open.
**Placement:** unpinned. Both are repairs of a few lines each, for a patch release.
**Discovered:** 2027-01-01, while nidhi 2.3.2 and dhvani 2.12.10 took shravan 2.12.11.
**Severity:** Low. Both need a program that has no memory left.
**Affects:** 2.12.7 to 2.12.11, the second probably since the kept blocks came in 2.12.7.

## An MP3 that loads as an empty one

`mp3_decode_a` (`src/mp3.cyr`) decodes, and when that gives any error it goes on to the answer for a file that it cannot decode: the
format, with no samples, as a success. So a refused allocation is a success too. A minute of stereo under a limit of 30 to 70 MB
loads with 0 frames, and nidhi's `n_load_wav` returns an empty sample and no error. The entry of 2.12.8 promises `ERR_DECODE`.

`src/allocator_tests.cyr` does not see it: its allocator refuses the n-th request *and all after it*, so the second answer fails as
well. One that refuses the n-th request alone, or all above a size, does.

**Ask:** `_mp3_decode_pcm_a` tells "refused" from "no Layer III here", and the first one is returned. A case in `allocator_tests.cyr` that refuses one
request alone, for every decoder.

## A kept block that was refused

`_shr_keep` (`src/keep.cyr`) returns what the stdlib's freelist gives, and its callers do not look whether that is 0. At a decoder's first
use they take tables and scratch that way: one block for WAV, 57 for an MP3. Refused one at a time, 647 of 656 such blocks ended
in a segfault. They come from mapped memory and not from `alloc()`'s heap, so a limit on the heap alone does not reach them.

**Ask:** each decoder's first use answers `ERR_DECODE` when a block is missing, and begins again at the next call. Until then it is a
known limit, and `docs/development/roadmap.md` should name it beside the encoders' own objects.

## Around it

nidhi names both under "Known hazards" in its `docs/development/state.md`, with the numbers above.
