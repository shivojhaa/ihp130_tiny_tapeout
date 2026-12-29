# Test vectors

`gen_packets.py` writes 20 packets, 10 clean and 10 with one or two flipped bits, and the outputs `dsp_top` should give for each.

| File | Contents |
|---|---|
| `sample_packets.hex` | 80 lines, 4 words per packet. Load with `$readmemh` |
| `sample_packets_shift1.hex`, `_shift3`, `_shift7` | The same packets arriving 1, 3 or 7 symbols late |
| `sample_expected.hex` | One line per packet: three hex digits for modes 2, 1 and 0, each `{0, spec_trigger, commit_ok, abort_cancel}` |

| `chirp_words.hex` | The 16 chirp words: instruments 0 to 7 not big, then 0 to 7 big |
| `sample_chirp.hex` | 26 packets and idle words for chirp mode, one word per line. The fifth digit is `{0, spec_trigger, commit_ok, abort_cancel}` once that word has been clocked in |

The expected outputs assume `cfg_target_id = 3` and `cfg_price_thresh = 20`.

Example: `605` means mode 2 triggers and commits, mode 1 does nothing, and mode 0 triggers and then aborts.

Packets are back to back. Feed a few zero words after the last one so the final result comes out. No flip hits the preamble, so every packet should be found.

To add a case, edit `CASES` or `CHIRP_CASES` in the script and run `make vectors`. Never edit the `.hex` files by hand.
