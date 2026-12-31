# Until `shravan_init_constants()` is called, WAV and FLAC are read and written as silence, and it says that all is well

**Status:** ✅ **RESOLVED** in 2.12.8 (2026-12-30). See Resolution at the end.
**Placement:** unpinned.
**Discovered:** 2026-12-30, sound files in kiran (phase 7.1).
**Severity:** Medium: nothing says what is wrong, and every sample is 0.
**Affects:** shravan 2.12.7 (tag `2.12.7`) and `main`.
**Needed by:** nobody urgently: kiran calls it.

## Summary

`F64_32768` and the others are plain variables that begin as 0 and get their values from `shravan_init_constants()`. Without that call a decoder multiplies every sample by 0 and returns success, with the right number of frames. The overview says that one has to call it, but whoever forgets it hears nothing and looks for the mistake elsewhere. The codecs' tables are made when they are first needed; only these aren't.

## What would do

Their values in the source, as bit patterns such as `var F64_32768 = 0x40E0000000000000;`, which is how svara and prani write theirs. `shravan_init_constants()` can stay and do nothing.

## Resolution

2.12.8. All sixteen of `src/shravan.cyr` have their values in the source, and so have `F64_TWO_PI` and `F64_NEG_TWO_PI` in `src/fft.cyr`, which waited for `fft_init()` in the same way. They are written as float literals and not as bit patterns, by this repository's rule. `shravan_init_constants()` and `fft_init()` do nothing.

The other values that start as 0 (in the resampler, dithering, CELT, AAC and MP3) belong to tables that each codec builds when it first needs them.

`test_constants` is among the first of the suite, before any init call: it works out each value as `shravan_init_constants()` did and compares the bits, then writes and reads WAV, AIFF and FLAC. With the zeros of 2.12.7 it fails 17 comparisons and four of the five files.
