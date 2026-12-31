# The sound of a film, packet by packet

**Status:** ✅ **RESOLVED** in 2.12.8 (2026-12-30). See Resolution at the end.
**Placement:** unpinned.
**Discovered:** 2026-12-30, films in kiran (phase 7.4).
**Severity:** Medium: a gap, and no mistake.
**Affects:** shravan 2.12.7 (tag `2.12.7`), `mp4_decode_track`.
**Needed by:** kiran 2.0.0. It has a stand-in (`src/film_sound.cyr`, `UPSTREAM(L47)`).

## Summary

WAV, AIFF and FLAC have decoders that are fed piece by piece. A track of an MP4 or QuickTime file can only be decoded whole, by `mp4_decode_track`. For a game that plays a film this is

- a pause: a second of AAC in stereo takes about 8 ms, so a film of three minutes 1.4 s;
- memory: 0.8 MB for each second at 48,000 frames in stereo;
- an end: more than 2^26 samples (12.7 minutes at 44,100 in stereo) are `ERR_TOO_LARGE`, already in `mp4_demux_track`, which decodes nothing;
- reading the pictures too: the functions want the whole file in memory, of which the sound is a small part.

## What kiran does meanwhile

It reads only the `moov` box and puts it into a buffer that looks like the whole file, asks `mp4_demux` for the packets, and decodes one at a time as it is needed. A packet takes no new memory. The samples are those of `mp4_decode_track` to the last bit (`tests/media/films.tcyr`).

For that it uses private names: `_aac_decode_block`, `_aac_select_swb`, `_aac_sr_index_exact`, `_aac_block_pce`, `_aac_layout_config`, `_aac_layout_settle`, `_aac_frame_begin`, `_aac_frame_end`, `_aac_init_swb`, `_alac_decode_frame`, `_alac_state_new`, `_vec_new_cap`, `_mp4_gapless_ranges`, `_aac_pns_state` and `_shravan_max_samples`. Each of them can change with any version.

## What would do

1. `mp4_demux` of the `moov` box alone, with the offsets into the file as they are, and without the ceiling for what is decoded at once.
2. A decoder for one packet after the other: made from what `mp4_demux_track` gives, fed the bytes of a packet, which returns its frames. It keeps the overlap of AAC, and has a call that forgets it, for another place in the film.
3. The ranges that are heard (`_mp4_gapless_ranges`) by a public name, and how long the empty edits last that a track begins with. `mp4_decode_track` leaves those out, as its comment says. In a film the sound has to wait for them: kiran reads them from the edit list itself.

## Resolution

2.12.8 has all three, in `src/mp4.cyr`:

1. `mp4_moov_demux(moov, len, file_len, index)`: `moov` is what the box holds after its header. The result is that of `mp4_demux_track`, the ceiling does not apply, and 2^24 packets are the most.
2. `mp4_packets_new(dx, first, first_len)`, `mp4_packets_decode(pd, p, len)`, `mp4_packets_samples(pd)` and `mp4_packets_seek(pd, k)`, which forgets the overlap. After a jump to `k - 1` and that packet, packet `k` is as in its place.
3. `mp4_heard_ranges(dx, out, max)` and `mp4_track_delay(dx)`.

The README shows them together. What to know:

- A damaged packet is an error of its own, and the ranges keep its place. `mp4_decode_track` leaves an AAC packet like that out and closes the gap.
- How AAC channels are laid out can depend on the first packet, so `mp4_packets_new` wants its bytes. `mp4_decode_track` looks at up to 64 packets when the first has no audio in it.

`src/mp4_packet_tests.cyr` holds the packets of 13 files and a film of noise to `mp4_decode_track`, bit for bit, forwards and after jumps. The interop sweep does it for each of its 124 MP4 tracks, and the six of kiran's test films that have sound shravan reads agree as well. `fuzz_decode` damages the `moov`.
