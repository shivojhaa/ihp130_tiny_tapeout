#!/usr/bin/env python3
"""Generate the sample packets for dsp_top and the outputs each mode should give.

    python3 vectors/gen_packets.py           write the .hex files next to this script
    python3 vectors/gen_packets.py --check   fail if the .hex files are out of date

The bit-level format is defined in docs/interface.md. Python 3 only, no packages.
"""
import sys
from pathlib import Path

PREAMBLE = 0xEB90
TARGET_ID = 3       # cfg_target_id the expected outputs assume
PRICE_THRESH = 20   # cfg_price_thresh the expected outputs assume
SHIFTS = (0, 1, 3, 7)  # QPSK symbols the stream is delayed by

# Chirp mode: Word 0 is one of 16 chirp words, and PREAMBLE fills the idle time.
CHIRP_MASK = 0x2BC6    # puts every chirp word at least 8 flips from PREAMBLE
CHIRP_FLIPS = 2        # a word this close to the target's chirp fires
IDLE_FLIPS = 4         # a word this close to PREAMBLE is idle, not a packet

# HAMMING_BIT[p] is the bit of Word 1 that holds Hamming position p.
# Position 0 is the overall parity bit; 1, 2, 4 and 8 are the check bits.
HAMMING_BIT = [0, 1, 2, 5, 3, 6, 7, 8, 4, 9, 10, 11, 12, 13, 14, 15]


def syndrome(word1):
    s = 0
    for pos in range(1, 16):
        if word1 >> HAMMING_BIT[pos] & 1:
            s ^= pos
    return s


def parity(word):
    return bin(word).count("1") & 1


def header(instr_id, price):
    """Word 1: instrument ID, signed price delta and the 5 Hamming bits."""
    word = instr_id << 13 | (price & 0xFF) << 5
    s = syndrome(word)
    for check in (1, 2, 4, 8):
        if s & check:
            word |= 1 << HAMMING_BIT[check]
    return word | parity(word)


def correct(word1):
    """Return (corrected Word 1, double_err)."""
    s = syndrome(word1)
    if parity(word1):                # odd number of flips: treat as one, fix it
        return word1 ^ 1 << HAMMING_BIT[s], False
    return word1, s != 0


def crc16(words):
    """CRC-16/CCITT-FALSE over 16-bit words, most significant bit first."""
    crc = 0xFFFF
    for word in words:
        crc ^= word
        for _ in range(16):
            crc = (crc << 1 ^ 0x1021 if crc & 0x8000 else crc << 1) & 0xFFFF
    return crc


def packet(instr_id, price, qty, seq):
    w1, w2 = header(instr_id, price), qty << 8 | seq
    return [PREAMBLE, w1, w2, crc16([w1, w2])]


def chirp_word(instr_id, big):
    """Word 0 in chirp mode: 8 QPSK symbols whose phase is a quadratic (a chirp).

    Symbol n turns by k*k quarter turns, or k*k - k for a big move, where k is
    the number of 1 bits in n. The instrument ID adds half turns.
    """
    word = 0
    for n in range(8):
        k = bin(n).count("1")
        phase = (k * k - (k if big else 0) + 2 * parity(instr_id & n)) % 4
        word = word << 2 | (0b00, 0b01, 0b11, 0b10)[phase]   # quarter turns to {I, Q}
    return word ^ CHIRP_MASK


def rotate(word, quarters):
    """The same symbols with the whole constellation turned by quarter turns."""
    for _ in range(quarters % 4):
        word = (word & 0x5555) << 1 | ~word >> 1 & 0x5555
    return word


def flips_between(a, b):
    return bin(a ^ b).count("1")


def expected(words):
    """Outputs per mode as {mode: (spec_trigger, commit_ok, abort_cancel)}."""
    _, w1, w2, w3 = words

    def hit(word1):
        price = word1 >> 5 & 0xFF
        price -= 256 if price > 127 else 0
        return word1 >> 13 == TARGET_ID and price >= PRICE_THRESH

    raw_ok = crc16([w1, w2]) == w3
    fixed, double_err = correct(w1)
    fixed_ok = crc16([fixed, w2]) == w3
    raw_hit, fixed_hit = hit(w1), hit(fixed) and not double_err
    return {
        0: (raw_hit, raw_hit and raw_ok, raw_hit and not raw_ok),
        1: (False, raw_hit and raw_ok, False),
        2: (fixed_hit, fixed_hit and fixed_ok, fixed_hit and not fixed_ok),
    }


def expected_chirp(words):
    """Chirp mode with cfg_mode 2: the output digit after each of the 4 words.

    Each digit is {0, spec_trigger, commit_ok, abort_cancel}.
    """
    w0, w1, w2, w3 = words
    assert flips_between(w0, PREAMBLE) > IDLE_FLIPS, "this case would look idle"
    fire = flips_between(w0, chirp_word(TARGET_ID, True)) <= CHIRP_FLIPS
    fixed, double_err = correct(w1)
    price = (fixed >> 5 & 0xFF) - (256 if fixed >> 12 & 1 else 0)
    hit = fixed >> 13 == TARGET_ID and price >= PRICE_THRESH and not double_err
    good = crc16([fixed, w2]) == w3
    return [4 * fire, fire and not hit, 0, 2 * (hit and good) + (fire and hit and not good)]


# (what it tests, instrument, price, [(word, bit) flips])
CASES = [
    ("clean: well above threshold", 3, 45, []),
    ("clean: exactly at threshold", 3, 20, []),
    ("clean: one below threshold", 3, 19, []),
    ("clean: largest price", 3, 127, []),
    ("clean: negative price", 3, -45, []),
    ("clean: most negative price", 3, -128, []),
    ("clean: other instrument, price high", 5, 90, []),
    ("clean: other instrument, one ID bit away", 2, 60, []),
    ("clean: zero price", 3, 0, []),
    ("clean: just above threshold", 3, 21, []),
    ("1-bit: check bit only, real trigger", 3, 45, [(1, 4)]),
    ("1-bit: price 10 reads as 74, false trigger", 3, 10, [(1, 11)]),
    ("1-bit: price 70 reads as 6, missed trigger", 3, 70, [(1, 11)]),
    ("1-bit: instrument 7 reads as 3, false trigger", 7, 50, [(1, 15)]),
    ("1-bit: overall parity bit, syndrome is 0", 3, 33, [(1, 0)]),
    ("1-bit: payload", 3, 45, [(2, 9)]),
    ("1-bit: CRC word", 3, 45, [(3, 2)]),
    ("2-bit: price 3 reads as 99, false trigger", 3, 3, [(1, 10), (1, 11)]),
    ("2-bit: header, real trigger", 3, 64, [(1, 5), (1, 2)]),
    ("2-bit: one in header, one in payload", 3, 80, [(1, 6), (2, 0)]),
]

# Chirp mode: (what it tests, instrument, price, sender says big, [(word, bit) flips],
#              flips in each idle word that follows)
CHIRP_CASES = [
    ("clean: big move, target", 3, 45, True, [], [0]),
    ("clean: target, not big", 3, 19, False, [], []),
    ("clean: big move, back to back", 3, 20, True, [], []),
    ("clean: big move, back to back again", 3, 127, True, [], [0, 0]),
    ("clean: other instrument, big", 5, 90, True, [], [0]),
    ("clean: negative price", 3, -45, False, [], [1]),
    ("chirp: 1 flip still fires", 3, 45, True, [(0, 15)], [2]),
    ("chirp: 2 flips still fire", 3, 45, True, [(0, 0), (0, 9)], [3]),
    ("chirp: 3 flips do not fire, commit comes late", 3, 45, True, [(0, 1), (0, 6), (0, 12)], [4]),
    ("chirp: other instrument with 2 flips", 2, 60, True, [(0, 3), (0, 4)], []),
    ("chirp: target not big with 2 flips", 3, 10, False, [(0, 7), (0, 14)], [0]),
    ("header: 1 flip, repaired", 3, 45, True, [(1, 11)], []),
    ("header: 2 flips, cancel at once", 3, 45, True, [(1, 5), (1, 2)], [0]),
    ("header: price below the receiver's threshold, cancel", 3, 10, True, [], []),
    ("header: price above it but sender said not big, commit only", 3, 70, False, [], [0]),
    ("payload: 1 flip, abort", 3, 45, True, [(2, 9)], []),
    ("CRC word: 1 flip, abort", 3, 45, True, [(3, 2)], [0]),
    ("one flip in chirp and header", 3, 64, True, [(0, 8), (1, 6)], [0, 0]),
] + [(f"instrument {i}, big", i, 100, True, [], []) for i in (0, 1, 2, 4, 5, 6, 7)] + [
    ("last: big move, target", 3, 33, True, [], [0, 0, 0]),
]


def build_chirp():
    """The chirp stream: one line per word, the word and then the output digit."""
    text = (f"// Generated by gen_packets.py, do not edit. Chirp mode, cfg_mode=2,\n"
            f"// cfg_target_id={TARGET_ID}, cfg_price_thresh={PRICE_THRESH}, "
            f"cfg_preamble={PREAMBLE:04x}.\n"
            "// Each line is a word, then the outputs once it has been clocked in:\n"
            "// {0, spec_trigger, commit_ok, abort_cancel}.\n")

    def idle(count):
        word = PREAMBLE
        for i in range(count):
            word ^= 1 << (5 * i + 1) % 16
        return f"{word:04x}0 // idle, {count} flips\n"

    text += idle(0) * 4
    for n, (name, instr_id, price, big, flips, gap) in enumerate(CHIRP_CASES):
        words = packet(instr_id, price, qty=10 + n, seq=n)
        words[0] = chirp_word(instr_id, big)
        for word, bit in flips:
            words[word] ^= 1 << bit
        digits = expected_chirp(words)
        text += "".join(f"{w:04x}{int(d):x} // packet {n}, word {i}: {name}\n"
                        for i, (w, d) in enumerate(zip(words, digits)))
        text += "".join(idle(count) for count in gap)
    return text


def build():
    """Return {file name: text} for every generated file."""
    head = (f"// Generated by gen_packets.py, do not edit. Expected outputs assume\n"
            f"// cfg_target_id={TARGET_ID}, cfg_price_thresh={PRICE_THRESH}, "
            f"cfg_preamble={PREAMBLE:04x}.\n")
    data, stream = head, []
    want = head + ("// One line per packet, one hex digit per mode: {mode 2, mode 1, mode 0}.\n"
                   "// Each digit is {0, spec_trigger, commit_ok, abort_cancel}.\n")
    for n, (name, instr_id, price, flips) in enumerate(CASES):
        words = packet(instr_id, price, qty=10 + n, seq=n)
        for word, bit in flips:
            words[word] ^= 1 << bit
        stream += words
        result = expected(words)
        digits = "".join(f"{result[m][0] << 2 | result[m][1] << 1 | result[m][2]:x}"
                         for m in (2, 1, 0))
        data += f"// packet {n}: {name}\n" + "".join(f"{w:04x}\n" for w in words)
        want += f"{digits} // packet {n}: {name}\n"

    files = {"sample_packets.hex": data, "sample_expected.hex": want,
             "sample_chirp.hex": build_chirp(),
             "chirp_words.hex": "// Generated by gen_packets.py, do not edit. Line 8*big + ID.\n"
             + "".join(f"{chirp_word(i, big):04x}\n" for big in (0, 1) for i in range(8))}
    bits = "".join(f"{w:016b}" for w in stream)
    for shift in SHIFTS[1:]:
        late = "00" * shift + bits
        late += "0" * (-len(late) % 16)
        files[f"sample_packets_shift{shift}.hex"] = (
            head + f"// Same packets, delayed by {shift} QPSK symbol(s).\n"
            + "".join(f"{int(late[i:i + 16], 2):04x}\n" for i in range(0, len(late), 16)))
    return files


def self_test():
    assert crc16([0x3132, 0x3334, 0x3536, 0x3738]) == 0xA12B  # "12345678"
    for data in range(1 << 11):
        good = header(data >> 8, data & 0xFF)
        assert correct(good) == (good, False)
        for a in range(16):
            assert correct(good ^ 1 << a) == (good, False)
            for b in range(a):
                assert correct(good ^ 1 << a ^ 1 << b)[1]

    # The distances that chirp mode relies on
    words = {(i, big): chirp_word(i, big) for i in range(8) for big in (0, 1)}
    for (i, a), u in words.items():
        assert flips_between(u, PREAMBLE) >= 8
        assert flips_between(u, words[i, 1 - a]) == 10
        for (j, b), v in words.items():
            assert (i, a) == (j, b) or flips_between(u, v) >= (8 if a == b else 6)
    # Repeated idle words must not look right at a wrong alignment or rotation
    for shift in range(8):
        moved = (PREAMBLE << 2 * shift | PREAMBLE >> 16 - 2 * shift) & 0xFFFF
        for quarters in range(4):
            assert (shift, quarters) == (0, 0) or \
                flips_between(rotate(moved, quarters), PREAMBLE) >= 4


def main():
    self_test()
    here, stale = Path(__file__).parent, []
    for name, text in build().items():
        path = here / name
        if "--check" not in sys.argv:
            path.write_text(text, newline="\n")
        elif not path.exists() or path.read_text() != text:
            stale.append(name)
    if stale:
        sys.exit(f"out of date: {', '.join(stale)} (run: make vectors)")
    print("vectors: OK")


if __name__ == "__main__":
    main()
