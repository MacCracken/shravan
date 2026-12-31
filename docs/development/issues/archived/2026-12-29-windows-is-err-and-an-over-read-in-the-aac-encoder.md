# On Windows no codec builds (`is_err`), and the AAC encoder reads past its window table

**Status:** ✅ **RESOLVED** in 2.12.8 (2026-12-30). See Resolution at the end.
**Placement:** unpinned.
**Discovered:** 2026-12-29, giving dhvani a core bundle for kiran (dhvani 2.12.5). The second fault was found while reproducing the first.
**Severity:** High on Windows, where a program that reaches a codec is refused. Low elsewhere: the over-read is in every build of the AAC encoder, but the value it reads is thrown away.
**Affects:** shravan 2.12.7 (tag `2.12.7`, `e6dba27`, also `main`), built with cyrius 6.7.24. The first fault has been noted in the CHANGELOG since 2.8.2, with "Windows is not a shravan target".
**Needed by:** kiran 2.0.0. Its `audio` feature takes shravan, and it ships for x86_64 Linux, aarch64 Linux and Windows, with a gate that allows no warning.

## Summary

Two repairs, both small, make shravan work on Windows. With them the whole suite passes as a Windows program (19,189 of 19,189, under wine), and WAV, FLAC and AAC give the same bits as on Linux.

1. **`is_err` does not exist there.** The library calls it 283 times, in 12 of the 20 `[lib]` modules, and takes it from the stdlib's `syscalls`. The Linux, macOS and agnos variants define it, and `syscalls_windows.cyr` does not.
2. **`_ae_fullscale_energy` reads past the end of the window table,** by 1,024 entries (8 KB) in the long window and 128 in the short one. On Linux that lands in the heap. On Windows it can reach memory that is not mapped, and the program ends with a page fault.

## Repro

`main.cyr`, in a project whose `[deps] stdlib` has `syscalls`, `string`, `alloc`, `str`, `fmt`, `vec`, `io`, `math`, `ganita`, `result`, `tagged`, `fnptr`, `hashmap`, `bayan`, `freelist`, `assert` and `thread`, with sankoch 2.10.2 and shravan 2.12.7 in `lib/`:

```cyrius
include "lib/sankoch.cyr"
include "lib/shravan.cyr"

fn main(): i64 {
    alloc_init();
    var x = vec_new();
    for (var i = 0; i < 4410; i = i + 1) { vec_push(x, f64_mul(0.5, f64_sin(f64_mul(0.0626893, f64_from(i))))); }
    var out = alloc(1000000);
    println_int(vec_len(decode_result_samples(codec_open(out, wav_encode(x, 44100, 1, PCM_I16, out)))));
    println_int(vec_len(decode_result_samples(codec_open(out, flac_encode(x, 44100, 1, 16, out)))));
    println_int(vec_len(decode_result_samples(codec_open(out, aac_encode(x, 44100, 1, 96000, out)))));
    return 0;
}
var r = main();
sys_exit_group(r);
```

```sh
cyrius build main.cyr build/repro && build/repro              # 4410, 4410, 6144
cyrius build --win main.cyr build/repro.exe
```

```
warning: undefined function 'is_err'
warning: undefined function 'is_err' (reachable call site)
error: refusing to emit binary with 1 reachable undefined function(s) (pass --allow-undef to downgrade)
```

A program that includes shravan and calls none of it still builds, with the first of those warnings.

With `fn is_err(r) { if (r < 0) { return 1; } return 0; }` put in front of the includes, it builds and prints 4410 and 4410. Then it stops in `aac_encode`:

```
wine: Unhandled page fault on read access to 0000000002843000
```

The address is entry 1,534 of a table that has 1,024. The symbol map (`CYRIUS_SYMS=<file>`) names `_ae_fullscale_energy`, called from `_ae_band_coefs`.

## Where

**1.** The comment at `src/shravan.cyr:93` says where the name comes from. The calls, by module: aac 121, flac 70, shravan 32, mp4 17, mp3 12, stream 9, ogg 7, tag, opus_enc and resample 4 each, opus 2, silk_enc 1.

**2.** `src/aac.cyr:948`. The table holds the rising half, `n / 2` entries. The loop runs to `n` and reads first, then corrects:

```cyrius
        var wv = load64(rise + i * 8);
        if (i >= half) { wv = load64(rise + (n - 1 - i) * 8); }
```

## Suggested fix

**1.** A private copy, such as `_shr_is_err`, for all 283 calls. A public `is_err` in the bundle would be a second definition on every target that has the stdlib's. The comment at `src/shravan.cyr:93` goes with it. A program on Windows can test a result with shravan's own `res_ok`.

The stdlib could define `is_err` for Windows as well. That is cyrius's to decide, and shravan needs nothing from it with a name of its own.

**2.** Work out the index before the read:

```cyrius
        var at = i;
        if (i >= half) { at = n - 1 - i; }
        var wv = load64(rise + at * 8);
```

**The suite** has one more name that Windows lacks: `err_code`, at `src/main.cyr:51`. It is in no `[lib]` module.

## Checked

In a scratch copy of 2.12.7 with both repairs, and a stand-in for the suite's `err_code`:

| | Linux x86_64 | Windows (wine) |
|---|---|---|
| the suite | 19,189 passed, 0 failed | 19,189 passed, 0 failed |
| WAV, FLAC and AAC, there and back: a hash of every decoded sample | the same as unrepaired 2.12.7 | the same as on Linux |

The warnings of `cyrius build --win` are down to `detect_format`, which sankoch and shravan both define on every target, and the advice on static data. Nothing was run on a real Windows machine, and `decode_file` was not tried on a Windows path.

## To close

- Both repairs, with the suite built and run for Windows (`--win`) in the gate, so that the next such name or read shows.
- A test that fails on the over-read by itself: it is invisible on Linux. A window table that ends at the edge of mapped memory would do it, or the Windows run.
- "Windows is not a shravan target" in the CHANGELOG's older notes stays as history. The README or CLAUDE.md should say what is supported now.

## Resolution

2.12.8, both as suggested:

- `_shr_is_err` (`src/shravan.cyr`) for all calls of the library and its suite.
- `_ae_fullscale_energy` works out the index before it reads.

What was to close it:

- `scripts/test-all.sh --win` builds the suite for Windows and runs it under wine, `--aarch64` for aarch64 under qemu. A build that names an undefined function fails, called or not. CI runs both.
- `test_aac_encoder_window_end` puts each window table at the end of a mapping, in a process of its own: with the old read it ends with a segmentation fault, on Linux.
- The README says which targets are supported.

All 78 fixtures of the suite, a resampling and an AAC encoding give the same bits on x86_64 Linux, on Windows under wine and on aarch64 under qemu. It was not run on a real Windows machine, and `decode_file` was not tried on a Windows path.
