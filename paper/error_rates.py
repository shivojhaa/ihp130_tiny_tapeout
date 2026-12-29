#!/usr/bin/env python3
"""Expected trigger errors per mode, calculated from the packet format.

    python3 paper/error_rates.py

Assumes independent bit errors, uniformly random instrument and price, and a
sender that calls a move big when it reaches the receiver's threshold. Every
one of the 65,536 error patterns in a word is counted, so there is no sampling
noise. Needs numpy.
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent.parent / "vectors"))
import gen_packets as g  # noqa: E402

ALL = np.arange(1 << 16)
FLIPS = np.array([bin(x).count("1") for x in ALL])


def header_hits(word):
    price = word >> 5 & 0xFF
    price = np.where(price > 127, price - 256, price)
    return (word >> 13 == g.TARGET_ID) & (price >= g.PRICE_THRESH)


def count(decide, sent):
    """Wrong decisions by number of flips. sent = [(word, should trigger, weight)]."""
    false, missed = np.zeros(17), np.zeros(17)
    real = sum(weight for _, wanted, weight in sent if wanted)
    for word, wanted, weight in sent:
        fires = decide[word ^ ALL]
        if wanted:
            missed += np.bincount(FLIPS[~fires], minlength=17) * weight / real
        else:
            false += np.bincount(FLIPS[fires], minlength=17) * weight
    return false, missed


def main():
    headers = [(g.header(d >> 8, d & 0xFF), d) for d in range(1 << 11)]
    sent = [(w, bool(header_hits(np.array(w))), 1 / 2048) for w, _ in headers]
    fixed = np.array([g.correct(int(w)) for w in ALL])
    big = sum(1 for p in range(-128, 128) if p >= g.PRICE_THRESH) / 256
    chirps = [(g.chirp_word(i, b), (i, b) == (g.TARGET_ID, 1), (big if b else 1 - big) / 8)
              for i in range(8) for b in (0, 1)]
    target = g.chirp_word(g.TARGET_ID, 1)
    results = {
        "mode 0": count(header_hits(ALL), sent),
        "mode 2": count(header_hits(fixed[:, 0]) & (fixed[:, 1] == 0), sent),
        "chirp": count(FLIPS[ALL ^ target] <= g.CHIRP_FLIPS, chirps),
    }
    k = np.arange(17)
    print("bit error rate  mode     false triggers per packet   missed share of real hits")
    for ber in (1e-4, 1e-3, 3e-3, 1e-2, 3e-2):
        weight = ber ** k * (1 - ber) ** (16 - k)
        for mode, (false, missed) in results.items():
            print(f"{ber:<15g} {mode:<8} {false @ weight:<27.3g} {missed @ weight:.3g}")


if __name__ == "__main__":
    main()
