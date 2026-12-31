# The noise in AAC is another one each time a file is decoded

**Status:** ✅ **RESOLVED** in 2.12.8 (2026-12-30). See Resolution at the end.
**Placement:** unpinned.
**Discovered:** 2026-12-30, films in kiran (phase 7.4).
**Severity:** Low. Every one of them is right by the standard.
**Affects:** shravan 2.12.7 (tag `2.12.7`), `_aac_pns_rand`.
**Needed by:** kiran, which promises the same bits each time. It has a stand-in (`src/film_sound.cyr`, `_kiran_film_noise`, `UPSTREAM(L47)`), for films only.

## Summary

Where an encoder has only written how loud a band of noise is (PNS), the decoder makes the noise up. The comment at `_aac_pns_rand` says that this is "deterministic here so decodes are repeatable". It is for the first decode of a program. `_aac_pns_state` is never set back, so the second begins where the first has ended.

Found with `tests/media/film_noise.mp4` of kiran, a second of noise at 24 kbit/s, decoded twice by `mp4_decode` in one program: 46,528 of its 48,000 samples differ, by up to 0.37.

## What would do

Setting `_aac_pns_state` to 1 at the beginning of `_aac_decode_frames`. For decoding from the middle of a file, a beginning that depends on the packet's number would give the same noise there as from the start; kiran does that.

## Resolution

2.12.8, the second way: `_aac_pns_seed(k)` sets the generator for frame `k`, by SplitMix64 as kiran's `_kiran_film_noise` does, in `_aac_decode_frames` and in the packet decoder. So the noise is the same from the start of a file and after a jump. It is not that of 2.12.7.

`test_aac_noise_repeats` decodes a second of noise at 24 kbit/s twice. Before, all 48,128 samples of the second decode were others.
